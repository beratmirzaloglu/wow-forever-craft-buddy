"""tools/icon/app-icon.png -> CraftBuddy/Media/Textures/app-icon.tga (32-bit, uncompressed, bottom-left origin)."""
import os
from PIL import Image

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "app-icon.png")
dst = os.path.join(here, "..", "..", "CraftBuddy", "Media", "Textures", "app-icon.tga")
img = Image.open(src).convert("RGBA").resize((128, 128), Image.LANCZOS)
img.save(dst, format="TGA", rle=False, orientation=-1)
print(dst, img.size)
