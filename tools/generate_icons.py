#!/usr/bin/env python3
"""Generate Windows (.ico), Linux (.png), and Android (launcher & adaptive .png) icons from icon.svg."""

from pathlib import Path
import struct
import tempfile

import gi
gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf  # noqa: E402


ROOT = Path(__file__).resolve().parent.parent
ICON_SVG = ROOT / "icon.svg"
OUT_DIR = ROOT / "assets" / "icons"


def rasterize_svg_to_png(svg_path: Path, png_path: Path, size: int) -> None:
    pb = GdkPixbuf.Pixbuf.new_from_file_at_scale(str(svg_path), size, size, True)
    pb.savev(str(png_path), "png", [], [])


def rasterize_svg_bytes_to_png(svg_content: str, png_path: Path, size: int) -> None:
    with tempfile.NamedTemporaryFile("w", suffix=".svg", encoding="utf-8", delete=True) as tmp:
        tmp.write(svg_content)
        tmp.flush()
        rasterize_svg_to_png(Path(tmp.name), png_path, size)


def build_ico(svg_path: Path, ico_path: Path, sizes: tuple[int, ...] = (16, 24, 32, 48, 64, 128, 256)) -> None:
    frames: list[tuple[int, bytes]] = []
    with tempfile.TemporaryDirectory() as tmpdir:
        for sz in sizes:
            png_file = Path(tmpdir) / f"icon_{sz}.png"
            rasterize_svg_to_png(svg_path, png_file, sz)
            frames.append((sz, png_file.read_bytes()))

    # ICONDIR: reserved=0 (2B), type=1 (2B), count (2B)
    header = struct.pack("<HHH", 0, 1, len(frames))
    offset = 6 + 16 * len(frames)
    entries = bytearray()
    payload = bytearray()

    for sz, png_bytes in frames:
        dim = 0 if sz >= 256 else sz
        entry = struct.pack(
            "<BBBBHHII",
            dim,            # bWidth
            dim,            # bHeight
            0,              # bColorCount
            0,              # bReserved
            1,              # wPlanes
            32,             # wBitCount
            len(png_bytes), # dwBytesInRes
            offset,         # dwImageOffset
        )
        entries.extend(entry)
        payload.extend(png_bytes)
        offset += len(png_bytes)

    ico_path.write_bytes(header + bytes(entries) + bytes(payload))


def make_adaptive_background_svg() -> str:
    return """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432" width="432" height="432">
  <defs>
    <radialGradient id="bg" cx="50%" cy="44%" r="65%">
      <stop offset="0%" stop-color="#1e293b"/>
      <stop offset="55%" stop-color="#0f172a"/>
      <stop offset="100%" stop-color="#070b12"/>
    </radialGradient>
  </defs>
  <rect width="432" height="432" fill="url(#bg)"/>
  <circle cx="216" cy="216" r="168" fill="none" stroke="#7f1d1d" stroke-width="3" stroke-dasharray="14 10" opacity="0.65"/>
  <circle cx="216" cy="216" r="154" fill="none" stroke="#b45309" stroke-width="2" opacity="0.4"/>
</svg>
"""


def make_adaptive_foreground_svg() -> str:
    return """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432" width="432" height="432">
  <defs>
    <linearGradient id="glassGrad" x1="20%" y1="10%" x2="80%" y2="90%">
      <stop offset="0%" stop-color="#334155"/>
      <stop offset="38%" stop-color="#141e2e"/>
      <stop offset="72%" stop-color="#0a0f18"/>
      <stop offset="100%" stop-color="#1e1b2e"/>
    </linearGradient>
    <linearGradient id="silverGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#e2e8f0"/>
      <stop offset="45%" stop-color="#94a3b8"/>
      <stop offset="100%" stop-color="#475569"/>
    </linearGradient>
    <radialGradient id="amberGlow" cx="50%" cy="50%" r="50%">
      <stop offset="0%" stop-color="#fef08a"/>
      <stop offset="35%" stop-color="#f59e0b"/>
      <stop offset="75%" stop-color="#b45309" stop-opacity="0.45"/>
      <stop offset="100%" stop-color="#78350f" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="crimsonAura" cx="50%" cy="54%" r="48%">
      <stop offset="0%" stop-color="#dc2626" stop-opacity="0.45"/>
      <stop offset="65%" stop-color="#7f1d1d" stop-opacity="0.2"/>
      <stop offset="100%" stop-color="#450a0a" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="bladeGrad" x1="0%" y1="0%" x2="100%" y2="100%">
      <stop offset="0%" stop-color="#f8fafc"/>
      <stop offset="50%" stop-color="#cbd5e1"/>
      <stop offset="100%" stop-color="#64748b"/>
    </linearGradient>
    <clipPath id="mirrorClip">
      <path d="M256 76 C318 112 362 162 362 224 L362 376 L256 436 L150 376 L150 224 C150 162 194 112 256 76 Z"/>
    </clipPath>
  </defs>

  <!-- Scaled to ~64% safe zone centered at (216, 216) -->
  <g transform="translate(52.16, 52.16) scale(0.64)">
    <path d="M256 54 C332 98 382 156 382 226 L382 388 L256 458 L130 388 L130 226 C130 156 180 98 256 54 Z"
          fill="#0b1018" stroke="url(#silverGrad)" stroke-width="14" stroke-linejoin="round"/>
    <path d="M256 76 C318 112 362 162 362 224 L362 376 L256 436 L150 376 L150 224 C150 162 194 112 256 76 Z"
          fill="url(#glassGrad)" stroke="#475569" stroke-width="4"/>

    <g clip-path="url(#mirrorClip)">
      <circle cx="256" cy="270" r="130" fill="url(#crimsonAura)"/>
      <g stroke="#d97706" stroke-width="2.5" fill="none" opacity="0.65">
        <rect x="192" y="192" width="128" height="128"/>
        <rect x="192" y="192" width="128" height="128" transform="rotate(45 256 256)"/>
        <circle cx="256" cy="256" r="92"/>
      </g>
      <path d="M256 150 C295 150 322 182 320 225 C318 258 300 282 294 316 C288 345 298 370 278 394 C268 374 264 360 256 360 C248 360 244 374 234 394 C214 370 224 345 218 316 C212 282 194 258 192 225 C190 182 217 150 256 150 Z"
            fill="#05070b" stroke="#991b1b" stroke-width="2.5" opacity="0.92"/>
      <circle cx="256" cy="258" r="76" fill="url(#amberGlow)"/>
      <path d="M256 214 C272 238 278 256 272 276 C267 290 256 296 256 296 C256 296 245 290 240 276 C234 256 240 238 256 214 Z"
            fill="#fef08a" stroke="#f59e0b" stroke-width="2"/>
      <path d="M214 206 L238 214 L222 222 Z" fill="#f59e0b"/>
      <path d="M298 206 L274 214 L290 222 Z" fill="#f59e0b"/>
    </g>

    <g transform="rotate(34 256 266)">
      <polygon points="256,82 266,282 256,292 246,282" fill="url(#bladeGrad)" stroke="#1e293b" stroke-width="2"/>
      <path d="M218 282 L294 282 L286 294 L226 294 Z" fill="#cbd5e1" stroke="#0f172a" stroke-width="2"/>
      <rect x="250" y="294" width="12" height="36" rx="3" fill="#451a03" stroke="#0f172a" stroke-width="2"/>
      <circle cx="256" cy="336" r="9" fill="#d97706" stroke="#0f172a" stroke-width="2"/>
    </g>

    <polygon points="256,34 270,58 256,74 242,58" fill="#e2e8f0" stroke="#1e293b" stroke-width="3"/>
    <polygon points="256,474 268,452 256,438 244,452" fill="#94a3b8" stroke="#1e293b" stroke-width="3"/>
  </g>
</svg>
"""


def make_adaptive_monochrome_svg() -> str:
    return """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432" width="432" height="432">
  <g transform="translate(52.16, 52.16) scale(0.64)">
    <path d="M256 54 C332 98 382 156 382 226 L382 388 L256 458 L130 388 L130 226 C130 156 180 98 256 54 Z"
          fill="none" stroke="#ffffff" stroke-width="18" stroke-linejoin="round"/>
    <path d="M256 214 C272 238 278 256 272 276 C267 290 256 296 256 296 C256 296 245 290 240 276 C234 256 240 238 256 214 Z"
          fill="#ffffff"/>
    <path d="M214 206 L238 214 L222 222 Z" fill="#ffffff"/>
    <path d="M298 206 L274 214 L290 222 Z" fill="#ffffff"/>
    <g transform="rotate(34 256 266)">
      <polygon points="256,82 268,282 256,294 244,282" fill="#ffffff"/>
      <path d="M216 282 L296 282 L286 296 L226 296 Z" fill="#ffffff"/>
      <rect x="249" y="294" width="14" height="42" rx="4" fill="#ffffff"/>
    </g>
  </g>
</svg>
"""


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # Linux & general high-res PNGs
    rasterize_svg_to_png(ICON_SVG, OUT_DIR / "icon_512.png", 512)
    rasterize_svg_to_png(ICON_SVG, OUT_DIR / "icon_256.png", 256)

    # Windows multi-resolution .ico
    build_ico(ICON_SVG, OUT_DIR / "icon.ico")

    # Android launcher & adaptive icons
    rasterize_svg_to_png(ICON_SVG, OUT_DIR / "android_icon_192.png", 192)
    rasterize_svg_bytes_to_png(make_adaptive_background_svg(), OUT_DIR / "android_adaptive_background_432.png", 432)
    rasterize_svg_bytes_to_png(make_adaptive_foreground_svg(), OUT_DIR / "android_adaptive_foreground_432.png", 432)
    rasterize_svg_bytes_to_png(make_adaptive_monochrome_svg(), OUT_DIR / "android_adaptive_monochrome_432.png", 432)

    print("Generated icons in:", OUT_DIR)
    for p in sorted(OUT_DIR.iterdir()):
        print(f"  - {p.name} ({p.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
