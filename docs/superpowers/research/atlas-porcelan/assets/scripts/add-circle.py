"""add-circle.py <raw> <lifted, untrimmed> <out> <cx,cy,r> — puts a round ball from the raw picture back beside the cut-out."""
import sys
from PIL import Image, ImageDraw
raw, cut = Image.open(sys.argv[1]).convert('RGBA'), Image.open(sys.argv[2]).convert('RGBA')
cx, cy, r = map(float, sys.argv[4].split(','))
k = 4
m = Image.new('L', (raw.width * k, raw.height * k))
ImageDraw.Draw(m).ellipse([(cx - r) * k, (cy - r) * k, (cx + r) * k, (cy + r) * k], fill=255)
ball = raw.copy(); ball.putalpha(m.resize(raw.size, Image.LANCZOS))
cut.alpha_composite(ball); cut.save(sys.argv[3])
