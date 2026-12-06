#!/usr/bin/env python3
"""Bind PNG albedo and emissive textures into Francisco and Yamagh GLB files.

Idempotent: if a GLB already has textures bound, automatically rebuilds the
clean UV-mapped source GLB from its `.forma` script first via `forma eval` so
UV coordinates never double-remap and BIN chunks never bloat on re-run.
Writes atomically, preserves PBR + `KHR_materials_emissive_strength`, and
keeps glTF 2.0 chunks 4-byte aligned.
"""
import json
import os
import shutil
import struct
import subprocess
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures", "characters")
MOD_DIR = os.path.join(ROOT, "assets", "models", "characters")
FORMA_DIR = os.path.join(ROOT, "assets", "forma", "characters")


def _read_exact(f, n):
    data = f.read(n)
    if len(data) != n:
        raise EOFError(f"Unexpected EOF: expected {n} bytes, got {len(data)}")
    return data


def read_glb(path):
    with open(path, "rb") as f:
        magic, version, length = struct.unpack("<III", _read_exact(f, 12))
        if magic != 0x46546C67 or version != 2:
            raise ValueError(f"Not a glTF 2.0 GLB: {path}")
        gltf = None
        bin_data = bytearray()
        offset = 12
        while offset < length:
            clen, ctype = struct.unpack("<II", _read_exact(f, 8))
            payload = _read_exact(f, clen)
            offset += 8 + clen
            if ctype == 0x4E4F534A:
                gltf = json.loads(payload.decode("utf-8"))
            elif ctype == 0x004E4942:
                bin_data = bytearray(payload)
        if gltf is None:
            raise ValueError(f"Missing JSON chunk in {path}")
    return gltf, bin_data


def write_glb_atomic(path, gltf, bin_data):
    while len(bin_data) % 4 != 0:
        bin_data.append(0)
    if gltf.get("buffers"):
        gltf["buffers"][0]["byteLength"] = len(bin_data)
    json_bytes = bytearray(json.dumps(gltf, separators=(",", ":")).encode("utf-8"))
    while len(json_bytes) % 4 != 0:
        json_bytes.append(0x20)
    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_data)

    fd, tmp_path = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".tmp_", suffix=".glb")
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
            f.write(json_bytes)
            f.write(struct.pack("<II", len(bin_data), 0x004E4942))
            f.write(bin_data)
        os.replace(tmp_path, path)
    finally:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)


def embed_png(gltf, bin_data, png_path, name, sampler_idx):
    with open(png_path, "rb") as f:
        png_bytes = f.read()
    while len(bin_data) % 4 != 0:
        bin_data.append(0)
    offset = len(bin_data)
    bin_data.extend(png_bytes)
    while len(bin_data) % 4 != 0:
        bin_data.append(0)

    bv_idx = len(gltf.setdefault("bufferViews", []))
    gltf["bufferViews"].append({
        "buffer": 0,
        "byteOffset": offset,
        "byteLength": len(png_bytes),
    })
    img_idx = len(gltf.setdefault("images", []))
    gltf["images"].append({
        "name": name,
        "mimeType": "image/png",
        "bufferView": bv_idx,
    })
    tex_idx = len(gltf.setdefault("textures", []))
    gltf["textures"].append({
        "name": name,
        "sampler": sampler_idx,
        "source": img_idx,
    })
    return tex_idx


def remap_uv_accessor(gltf, bin_data, acc_idx, uv_rect, clone_needed):
    """Remap [0,1]^2 UVs into (u0, v0, u1, v1)."""
    u0, v0, u1, v1 = uv_rect
    if u0 == 0.0 and v0 == 0.0 and u1 == 1.0 and v1 == 1.0:
        return acc_idx

    acc = gltf["accessors"][acc_idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    count = acc.get("count", 0)
    if count == 0:
        return acc_idx
    if acc.get("componentType") != 5126 or acc.get("type") != "VEC2":
        raise ValueError(f"Unsupported TEXCOORD_0 format in accessor {acc_idx}")
    stride = bv.get("byteStride", 8)
    src_offset = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)

    if clone_needed:
        while len(bin_data) % 4 != 0:
            bin_data.append(0)
        new_offset = len(bin_data)
        new_bytes = bytearray(count * 8)
        min_u, min_v = 1e9, 1e9
        max_u, max_v = -1e9, -1e9
        for i in range(count):
            u, v = struct.unpack_from("<ff", bin_data, src_offset + i * stride)
            nu = u0 + max(0.0, min(1.0, u)) * (u1 - u0)
            nv = v0 + max(0.0, min(1.0, v)) * (v1 - v0)
            struct.pack_into("<ff", new_bytes, i * 8, nu, nv)
            min_u, min_v = min(min_u, nu), min(min_v, nv)
            max_u, max_v = max(max_u, nu), max(max_v, nv)
        bin_data.extend(new_bytes)
        new_bv = len(gltf["bufferViews"])
        gltf["bufferViews"].append({
            "buffer": 0,
            "byteOffset": new_offset,
            "byteLength": len(new_bytes),
            "target": 34962,
        })
        new_acc = len(gltf["accessors"])
        gltf["accessors"].append({
            "bufferView": new_bv,
            "componentType": 5126,
            "count": count,
            "type": "VEC2",
            "min": [min_u, min_v],
            "max": [max_u, max_v],
        })
        return new_acc

    min_u, min_v = 1e9, 1e9
    max_u, max_v = -1e9, -1e9
    for i in range(count):
        pos = src_offset + i * stride
        u, v = struct.unpack_from("<ff", bin_data, pos)
        nu = u0 + max(0.0, min(1.0, u)) * (u1 - u0)
        nv = v0 + max(0.0, min(1.0, v)) * (v1 - v0)
        struct.pack_into("<ff", bin_data, pos, nu, nv)
        min_u, min_v = min(min_u, nu), min(min_v, nv)
        max_u, max_v = max(max_u, nu), max(max_v, nv)
    acc["min"] = [min_u, min_v]
    acc["max"] = [max_u, max_v]
    return acc_idx


def _rebuild_from_forma_if_needed(glb_path, forma_path, gltf):
    already_bound = bool(gltf.get("asset", {}).get("extras", {}).get("textures_bound", False)) or bool(gltf.get("images"))
    if not already_bound:
        return gltf, None
    forma_bin = shutil.which("forma") or "/home/kineyo/.local/bin/forma"
    if not os.path.exists(forma_path) or not os.path.exists(forma_bin):
        raise RuntimeError(f"{os.path.basename(glb_path)} already has bound textures and cannot rebuild cleanly without {forma_path}")
    subprocess.run([forma_bin, "eval", "--scene", "--strict", "--out", glb_path, forma_path], check=True)
    return read_glb(glb_path)


def bind_model(glb_path, forma_path, tex_specs, mat_specs):
    gltf, bin_data = read_glb(glb_path)
    rebuilt_gltf, rebuilt_bin = _rebuild_from_forma_if_needed(glb_path, forma_path, gltf)
    if rebuilt_bin is not None:
        gltf, bin_data = rebuilt_gltf, rebuilt_bin

    gltf["samplers"] = [
        {"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071},
    ]
    gltf["images"] = []
    gltf["textures"] = []

    tex_ids = {}
    for key, fname in tex_specs.items():
        png_path = os.path.join(TEX_DIR, fname)
        if not os.path.exists(png_path):
            raise FileNotFoundError(png_path)
        tex_ids[key] = embed_png(gltf, bin_data, png_path, key, 0)

    remapped_once = set()
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            attrs = prim.get("attributes", {})
            if "TEXCOORD_0" not in attrs or "material" not in prim:
                continue
            mat_name = gltf["materials"][prim["material"]].get("name", "")
            spec = mat_specs.get(mat_name)
            if not spec:
                continue
            uv_rect = spec.get("uv_rect", (0.0, 0.0, 1.0, 1.0))
            acc_idx = attrs["TEXCOORD_0"]
            clone_needed = acc_idx in remapped_once
            new_acc = remap_uv_accessor(gltf, bin_data, acc_idx, uv_rect, clone_needed)
            attrs["TEXCOORD_0"] = new_acc
            remapped_once.add(acc_idx)

    uses_emissive_strength = False
    for mat in gltf.get("materials", []):
        name = mat.get("name", "")
        spec = mat_specs.get(name)
        if not spec:
            continue
        pbr = mat.setdefault("pbrMetallicRoughness", {})
        pbr.pop("baseColorTexture", None)
        mat.pop("emissiveTexture", None)
        mat.pop("emissiveFactor", None)
        if "extensions" in mat:
            mat["extensions"].pop("KHR_materials_emissive_strength", None)
            if not mat["extensions"]:
                mat.pop("extensions")

        if "baseColorFactor" in spec:
            pbr["baseColorFactor"] = spec["baseColorFactor"]
        if "metallicFactor" in spec:
            pbr["metallicFactor"] = spec["metallicFactor"]
        if "roughnessFactor" in spec:
            pbr["roughnessFactor"] = spec["roughnessFactor"]
        if "base_tex" in spec:
            pbr["baseColorTexture"] = {"index": tex_ids[spec["base_tex"]], "texCoord": 0}
        if "emissive_tex" in spec:
            mat["emissiveTexture"] = {"index": tex_ids[spec["emissive_tex"]], "texCoord": 0}
        if "emissiveFactor" in spec:
            raw_em = spec["emissiveFactor"]
            peak = max(raw_em) if raw_em else 0.0
            if peak > 1.0:
                mat["emissiveFactor"] = [round(c / peak, 6) for c in raw_em]
                mat.setdefault("extensions", {})["KHR_materials_emissive_strength"] = {
                    "emissiveStrength": round(peak, 4),
                }
                uses_emissive_strength = True
            else:
                mat["emissiveFactor"] = raw_em

    if uses_emissive_strength:
        exts = gltf.setdefault("extensionsUsed", [])
        if "KHR_materials_emissive_strength" not in exts:
            exts.append("KHR_materials_emissive_strength")

    gltf.setdefault("asset", {}).setdefault("extras", {})["textures_bound"] = True
    write_glb_atomic(glb_path, gltf, bin_data)
    tris = sum(
        gltf["accessors"][p["indices"]]["count"] // 3
        for m in gltf.get("meshes", [])
        for p in m.get("primitives", [])
        if "indices" in p
    )
    print(f"Bound {os.path.basename(glb_path)}: {tris} tris, {len(gltf['images'])} embedded PNGs, {len(gltf['materials'])} materials")


def main():
    francisco_tex = {
        "coat": "francisco_coat_albedo.png",
        "gear": "francisco_gear_albedo.png",
        "skin": "francisco_skin_albedo.png",
    }
    francisco_mats = {
        "coat_charcoal": {
            "base_tex": "coat",
            "uv_rect": (0.02, 0.02, 0.98, 0.98),
            "baseColorFactor": [0.85, 0.85, 0.90, 1.0],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.86,
        },
        "exorcist_vest": {
            "base_tex": "coat",
            "uv_rect": (0.02, 0.02, 0.98, 0.98),
            "baseColorFactor": [1.0, 0.92, 0.95, 1.0],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.82,
        },
        "rune_crimson": {
            "base_tex": "coat",
            "uv_rect": (0.02, 0.02, 0.98, 0.98),
            "baseColorFactor": [0.90, 0.16, 0.18, 1.0],
            "emissiveFactor": [0.22, 0.03, 0.03],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.68,
        },
        "leather_dark": {
            "base_tex": "gear",
            "uv_rect": (0.02, 0.02, 0.98, 0.46),
            "baseColorFactor": [0.82, 0.78, 0.78, 1.0],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.72,
        },
        "leather_worn": {
            "base_tex": "gear",
            "uv_rect": (0.02, 0.02, 0.98, 0.46),
            "baseColorFactor": [1.0, 0.88, 0.78, 1.0],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.68,
        },
        "brass_tarnished": {
            "base_tex": "gear",
            "uv_rect": (0.02, 0.52, 0.48, 0.98),
            "baseColorFactor": [1.0, 0.96, 0.88, 1.0],
            "metallicFactor": 0.82,
            "roughnessFactor": 0.36,
        },
        "silver_worn": {
            "base_tex": "gear",
            "uv_rect": (0.52, 0.52, 0.98, 0.98),
            "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
            "metallicFactor": 0.90,
            "roughnessFactor": 0.26,
        },
        "skin_pale": {
            "base_tex": "skin",
            "uv_rect": (0.18, 0.10, 0.82, 0.42),
            "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.68,
        },
        "hair_dark": {
            "base_tex": "skin",
            "uv_rect": (0.02, 0.52, 0.98, 0.98),
            "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.88,
        },
        "lantern_glow": {
            "base_tex": "gear",
            "uv_rect": (0.54, 0.54, 0.96, 0.96),
            "baseColorFactor": [1.0, 0.76, 0.26, 1.0],
            "emissiveFactor": [1.25, 0.68, 0.16],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.22,
        },
    }

    yamagh_tex = {
        "obsidian": "yamagh_obsidian_albedo.png",
        "runes": "yamagh_runes_emissive.png",
    }
    yamagh_mats = {
        "yamagh_shell": {
            "base_tex": "obsidian",
            "uv_rect": (0.02, 0.02, 0.98, 0.98),
            "baseColorFactor": [0.76, 0.74, 0.84, 1.0],
            "metallicFactor": 0.25,
            "roughnessFactor": 0.58,
        },
        "yamagh_horns": {
            "base_tex": "obsidian",
            "uv_rect": (0.02, 0.02, 0.98, 0.98),
            "baseColorFactor": [1.0, 0.92, 0.86, 1.0],
            "metallicFactor": 0.12,
            "roughnessFactor": 0.48,
        },
        "yamagh_runes": {
            "base_tex": "runes",
            "emissive_tex": "runes",
            "uv_rect": (0.35, 0.35, 0.65, 0.65),
            "baseColorFactor": [1.0, 0.82, 0.55, 1.0],
            "emissiveFactor": [1.35, 0.62, 0.22],
            "metallicFactor": 0.35,
            "roughnessFactor": 0.28,
        },
        "yamagh_eyes": {
            "base_tex": "runes",
            "emissive_tex": "runes",
            "uv_rect": (0.42, 0.42, 0.58, 0.58),
            "baseColorFactor": [1.0, 0.38, 0.14, 1.0],
            "emissiveFactor": [1.80, 0.42, 0.10],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.20,
        },
    }

    bind_model(os.path.join(MOD_DIR, "francisco.glb"), os.path.join(FORMA_DIR, "francisco.forma"), francisco_tex, francisco_mats)
    bind_model(os.path.join(MOD_DIR, "yamagh.glb"), os.path.join(FORMA_DIR, "yamagh.forma"), yamagh_tex, yamagh_mats)


if __name__ == "__main__":
    main()
