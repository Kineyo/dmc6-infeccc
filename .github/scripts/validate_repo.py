#!/usr/bin/env python3
"""Static integrity validator for Proyect Mirror (Godot 4.7)."""

from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
IGNORED_PARTS = {".git", ".godot", "builds", "dist", "release-assets"}


def iter_project_files(pattern: str) -> list[pathlib.Path]:
    files: list[pathlib.Path] = []
    for p in ROOT.rglob(pattern):
        if any(part in IGNORED_PARTS for part in p.parts):
            continue
        files.append(p)
    return sorted(files)


def check_res_references() -> list[str]:
    errors: list[str] = []
    targets = (
        [ROOT / "project.godot"]
        + iter_project_files("*.tscn")
        + iter_project_files("*.tres")
        + iter_project_files("*.gd")
    )
    checked = 0
    for f in targets:
        if not f.exists():
            continue
        text = f.read_text(encoding="utf-8", errors="ignore")
        for match in re.findall(r"res://([A-Za-z0-9_./-]+)", text):
            checked += 1
            if not (ROOT / match).exists():
                errors.append(f"{f.relative_to(ROOT)}: missing res://{match}")
    print(f"[validate] Checked {checked} res:// references.")
    return errors


def check_tscn_and_tres_integrity() -> list[str]:
    errors: list[str] = []
    scenes = iter_project_files("*.tscn")
    tres_files = iter_project_files("*.tres")
    for res_file in scenes + tres_files:
        text = res_file.read_text(encoding="utf-8")
        rel = res_file.relative_to(ROOT)

        ext_ids = set(re.findall(r'\[ext_resource [^\]]*id="([^"]+)"', text))
        sub_ids = set(re.findall(r'\[sub_resource [^\]]*id="([^"]+)"', text))

        m_ls = re.search(r"load_steps=(\d+)", text)
        expected_ls = len(ext_ids) + len(sub_ids) + 1
        if m_ls and int(m_ls.group(1)) != expected_ls:
            errors.append(f"{rel}: load_steps={m_ls.group(1)} expected={expected_ls}")

        for ref in re.findall(r'ExtResource\("([^"]+)"\)', text):
            if ref not in ext_ids:
                errors.append(f"{rel}: undefined ExtResource('{ref}')")

        for ref in re.findall(r'SubResource\("([^"]+)"\)', text):
            if ref not in sub_ids:
                errors.append(f"{rel}: undefined SubResource('{ref}')")

        if res_file.suffix == ".tscn":
            seen_nodes: set[tuple[str, str]] = set()
            for name, parent in re.findall(r'\[node name="([^"]+)"[^\]]*?parent="([^"]+)"', text):
                key = (parent, name)
                if key in seen_nodes:
                    errors.append(f"{rel}: duplicate sibling node '{name}' under parent='{parent}'")
                seen_nodes.add(key)

    print(f"[validate] Checked {len(scenes)} .tscn and {len(tres_files)} .tres files.")
    return errors


def check_import_validity() -> list[str]:
    errors: list[str] = []
    imports = iter_project_files("*.import")
    for imp in imports:
        text = imp.read_text(encoding="utf-8", errors="ignore")
        if re.search(r"^\s*valid\s*=\s*false\s*$", text, flags=re.MULTILINE):
            errors.append(f"{imp.relative_to(ROOT)}: marked valid=false (corrupted/invalid asset)")
    print(f"[validate] Checked {len(imports)} .import metadata files.")
    return errors


def check_gdscript_guards() -> list[str]:
    errors: list[str] = []
    scripts = iter_project_files("*.gd")
    for script in scripts:
        rel = script.relative_to(ROOT)
        lines = script.read_text(encoding="utf-8").splitlines()
        for idx, line in enumerate(lines, start=1):
            stripped = line.strip()
            if stripped.startswith("#"):
                continue
            if re.search(r"\bself\s+(is|as)\s+", line):
                errors.append(f"{rel}:{idx}: invalid static check/cast directly on self")
            if re.search(r":=.*\belse\s+null\b", line):
                errors.append(f"{rel}:{idx}: ':=' cannot infer type when ternary branch is null")
            if re.search(r":=.*\b(get_setting|get_value|get_var|\.get\(|get_meta)\(", line):
                errors.append(f"{rel}:{idx}: ':=' cannot infer Variant return from dynamic getter")
    print(f"[validate] Checked {len(scripts)} .gd scripts for static guards.")
    return errors


def check_temp_pollution() -> list[str]:
    errors: list[str] = []
    for p in ROOT.rglob("*"):
        if any(part in IGNORED_PARTS for part in p.parts):
            continue
        if p.name.startswith("preview_") and p.suffix == ".png":
            errors.append(f"Temporary preview image inside repo: {p.relative_to(ROOT)}")
        if p.name == "banner_source.jpg":
            errors.append(f"Temporary source JPG inside repo: {p.relative_to(ROOT)}")
    return errors


def main() -> int:
    all_errors: list[str] = []
    all_errors.extend(check_res_references())
    all_errors.extend(check_tscn_and_tres_integrity())
    all_errors.extend(check_import_validity())
    all_errors.extend(check_gdscript_guards())
    all_errors.extend(check_temp_pollution())

    if all_errors:
        print("\n[validate] FAILED with errors:")
        for err in all_errors:
            print(f"  - {err}")
        return 1

    print("[validate] ALL CHECKS PASSED (0 errors).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
