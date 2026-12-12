"""Preview a sprite sheet on a dark swamp-green background, enlarged with NEAREST.
python3 tools/art/preview_sheet.py sheet.png out.png [zoom]"""
import sys
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
zoom = float(sys.argv[3]) if len(sys.argv) > 3 else 1
im = Image.open(src).convert("RGBA")
bg = Image.new("RGBA", im.size, (34, 44, 36, 255)); bg.alpha_composite(im)
bg.resize((int(im.width * zoom), int(im.height * zoom)), Image.NEAREST).save(out)
