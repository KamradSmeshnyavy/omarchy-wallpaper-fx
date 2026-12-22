#!/usr/bin/env python3
"""shaders/hex-atlas.png — лента цифр 0…f для дождя HEX (HxRain.qml): клетка 32×40, шрифт — первый аргумент (TTF).

  uv run --with pillow python3 -I scripts/hex-atlas.py ~/.local/share/fonts/dotmatrix-build/DotMatrixTerm-Bold.ttf
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

W, H, SIZE = 32, 40, 32
im = Image.new("L", (W * 16, H))
d, f = ImageDraw.Draw(im), ImageFont.truetype(sys.argv[1], SIZE)
for i, c in enumerate("0123456789abcdef"):
    d.text((i * W + (W - f.getlength(c)) / 2, (H - sum(f.getmetrics())) / 2), c, font=f, fill=255)
im.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "shaders", "hex-atlas.png"), optimize=True)
