"""tools/maps/routes.luau's rows as a picture: left the floors by height, right where routes pile up (white, then red).

    python3 tools/maps/routes.py <rows.txt> <out.png>"""
import colorsys
import sys

from PIL import Image

SIZE, REACH = 261, 130


def main(rows, out):
    left = Image.new("RGB", (SIZE, SIZE), (20, 24, 34))
    right = left.copy()
    data = [[float(v) for v in line.split()] for line in open(rows)]
    top = sorted(row[5] for row in data)[-60] or 1
    for x, y, z, home, links, load in sorted(data, key=lambda row: row[1]):
        at = (int(x / 2) + REACH, int(z / 2) + REACH)
        shade = max(0, min(1, (y - 5) / 60))
        bright = 1 if links == 8 else 0.72
        color = colorsys.hsv_to_rgb(0.62 * (1 - shade), 0.75, bright) if home >= 0 else (0.28, 0.28, 0.3)
        left.putpixel(at, tuple(int(c * 255) for c in color))
        hot = min(1, load / top)
        right.putpixel(at, (int(70 + 185 * min(1, hot * 2)), int(80 + 175 * min(1, hot * 2) - 220 * max(0, hot - 0.5)), int(90 + 120 * min(1, hot * 2) - 200 * max(0, hot - 0.5))) if home >= 0 else (40, 40, 44))
    sheet = Image.new("RGB", (SIZE * 8 + 8, SIZE * 4))
    sheet.paste(left.resize((SIZE * 4, SIZE * 4), 0), (0, 0))
    sheet.paste(right.resize((SIZE * 4, SIZE * 4), 0), (SIZE * 4 + 8, 0))
    sheet.save(out)


if __name__ == "__main__":
    main(*sys.argv[1:])
