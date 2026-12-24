"""All eight drafts on one sheet, two across, in the order of docs/world-drafts.md."""
import sys

from PIL import Image

from common import save

files, out = sys.argv[2:], sys.argv[1]
w, h, gap = 512, 288, 8
rows = (len(files) + 1) // 2
sheet = Image.new("RGB", (2 * w + 3 * gap, rows * h + (rows + 1) * gap), (24, 24, 28))
for i, name in enumerate(files):
    small = Image.open(name).convert("RGB").resize((w, h), Image.LANCZOS)
    sheet.paste(small, (gap + (i % 2) * (w + gap), gap + (i // 2) * (h + gap)))
save(sheet, out)
