"""Brings gallery images under CurseForge's 2 MB limit (docs/curseforge/PROJECT.md, Galeri).

    python3 -I tools/gallery/shrink.py <png> [<png> ...]

A file over the limit is first saved again with PNG's best compression; if it is still over, as a 256-colour
PNG with Floyd-Steinberg dithering (the map image with the client's tiles needs it; the difference does not
show at 1920 x 1080). Files under the limit are left alone. Needs Pillow.
"""
import os
import sys

from PIL import Image

LIMIT = 2_000_000  # bytes; CurseForge says 2 MB


def shrink(path):
    size = os.path.getsize(path)
    if size <= LIMIT:
        return size
    image = Image.open(path).convert("RGB")
    image.save(path, optimize=True, compress_level=9)
    if os.path.getsize(path) > LIMIT:
        image.quantize(colors=256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).save(path, optimize=True)
    after = os.path.getsize(path)
    print(f"{path}: {size} -> {after} bytes")
    return after


if __name__ == "__main__":
    over = [p for p in sys.argv[1:] if shrink(p) > LIMIT]
    if over:
        sys.exit("still over the limit: " + ", ".join(over))
