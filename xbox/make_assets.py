#!/usr/bin/env python3
"""Write simple PNG tiles for the MSIX. No third-party imaging library."""

from __future__ import annotations

import struct
import sys
import zlib
from pathlib import Path

BG = (16, 20, 28, 255)
SNAKE = (61, 255, 138, 255)
FOOD = (255, 77, 109, 255)


def _chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def write_png(path: Path, width: int, height: int) -> None:
    rows = []
    for y in range(height):
        row = bytearray([0])
        for x in range(width):
            color = BG
            # A chunky snake and a food pip, scaled to the tile.
            sx0, sx1 = int(width * 0.18), int(width * 0.72)
            sy0, sy1 = int(height * 0.42), int(height * 0.58)
            if sx0 <= x < sx1 and sy0 <= y < sy1:
                color = SNAKE
            fx0, fx1 = int(width * 0.74), int(width * 0.86)
            fy0, fy1 = int(height * 0.28), int(height * 0.42)
            if fx0 <= x < fx1 and fy0 <= y < fy1:
                color = FOOD
            row.extend(color)
        rows.append(bytes(row))
    raw = b"".join(rows)
    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr) + _chunk(b"IDAT", zlib.compress(raw, 9)) + _chunk(b"IEND", b"")
    path.write_bytes(png)


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "Assets")
    out.mkdir(parents=True, exist_ok=True)
    sizes = {
        "StoreLogo.png": (50, 50),
        "Square44x44Logo.png": (44, 44),
        "Square150x150Logo.png": (150, 150),
        "Wide310x150Logo.png": (310, 150),
        "SplashScreen.png": (620, 300),
    }
    for name, (w, h) in sizes.items():
        write_png(out / name, w, h)
        print(f"wrote {out / name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
