#!/usr/bin/env python3
"""
Convert a generated white-background black-line illustration into a crisp
1280x800 transparent-background RGBA coloring page PNG matching the
Storybook Coloring Studio style (#231F20 charcoal ink, smooth AA edges),
and validate ink density and closed fillable regions.

Usage:
    python3 tools/process_coloring_page.py <input_image> <output_png>
"""

import sys
import os
from collections import deque
from PIL import Image, ImageOps

OUT_W, OUT_H = 1280, 800
INK_RGB = (35, 31, 32)  # Warm storybook charcoal-black #231F20


def process_image(in_path: str, out_path: str) -> dict:
    img = Image.open(in_path).convert("RGB")
    # Center-crop/fit cleanly to exact 16:10 (1280x800) with high-quality LANCZOS
    fitted = ImageOps.fit(
        img,
        (OUT_W, OUT_H),
        method=Image.Resampling.LANCZOS,
        centering=(0.5, 0.5),
    )
    gray = fitted.convert("L")

    rgba = Image.new("RGBA", (OUT_W, OUT_H), (INK_RGB[0], INK_RGB[1], INK_RGB[2], 0))
    src = gray.load()
    dst = rgba.load()

    opaque_px = 0
    semi_px = 0
    for y in range(OUT_H):
        for x in range(OUT_W):
            lum = src[x, y]
            if lum < 238:
                # Map [0..238] -> [255..0] with slight contrast boost for bold outlines
                alpha = min(255, int((242 - lum) * 1.25))
                if alpha > 20:
                    dst[x, y] = (INK_RGB[0], INK_RGB[1], INK_RGB[2], alpha)
                    if alpha > 200:
                        opaque_px += 1
                    else:
                        semi_px += 1

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    rgba.save(out_path, "PNG", optimize=True)

    regions = count_fillable_regions(rgba)
    total = OUT_W * OUT_H
    ink_pct = 100.0 * opaque_px / total
    return {
        "out_path": out_path,
        "size": rgba.size,
        "opaque_px": opaque_px,
        "semi_px": semi_px,
        "ink_pct": round(ink_pct, 2),
        "fillable_regions": regions,
    }


def count_fillable_regions(rgba_img: Image.Image) -> int:
    pix = rgba_img.load()
    visited = bytearray(OUT_W * OUT_H)
    regions = 0
    for y in range(0, OUT_H, 4):
        for x in range(0, OUT_W, 4):
            idx = y * OUT_W + x
            if visited[idx] or pix[x, y][3] >= 120:
                continue
            q = deque([(x, y)])
            visited[idx] = 1
            area = 0
            while q:
                cx, cy = q.popleft()
                area += 1
                for nx, ny in ((cx + 4, cy), (cx - 4, cy), (cx, cy + 4), (cx, cy - 4)):
                    if 0 <= nx < OUT_W and 0 <= ny < OUT_H:
                        nidx = ny * OUT_W + nx
                        if not visited[nidx] and pix[nx, ny][3] < 120:
                            visited[nidx] = 1
                            q.append((nx, ny))
            if area >= 20:
                regions += 1
    return regions


def main():
    if len(sys.argv) != 3:
        print("Usage: python3 tools/process_coloring_page.py <input_image> <output_png>", file=sys.stderr)
        sys.exit(2)
    stats = process_image(sys.argv[1], sys.argv[2])
    print(
        f"OK {stats['out_path']} | {stats['size'][0]}x{stats['size'][1]} RGBA | "
        f"ink={stats['ink_pct']}% | regions={stats['fillable_regions']}"
    )


if __name__ == "__main__":
    main()
