"""atlas-sheet.py <out.jpg> <raw picture> … — a labelled contact sheet for looking at a round (8 per sheet is readable)."""
import sys, os
from PIL import Image, ImageDraw, ImageFont
out, files = sys.argv[1], sys.argv[2:]
cols = 4 if len(files) > 3 else len(files); rows = -(-len(files) // cols); W, H = 440, 592
font = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 24)
sheet = Image.new('RGB', (cols * W, rows * (H + 34)), (30, 34, 40)); d = ImageDraw.Draw(sheet)
for i, f in enumerate(files):
    im = Image.open(f).convert('RGB'); im.thumbnail((W, H), Image.LANCZOS)
    x, y = (i % cols) * W, (i // cols) * (H + 34)
    sheet.paste(im, (x + (W - im.width) // 2, y + 34))
    d.text((x + 8, y + 5), os.path.basename(f).replace('pc-fig-', '').replace('-a1', '').rsplit('.', 1)[0], font=font, fill=(240, 240, 240))
sheet.save(out, quality=86)
