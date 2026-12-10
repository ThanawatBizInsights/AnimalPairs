#!/usr/bin/env python3
"""Layout previews of the setup screen ("Let's set up!") in both looks.

    python3 Tools/setup/setup_preview.py OUT_DIR

Draws SetupView's arrangement from the bundled strings, artwork and
backgrounds, using the same sizes as the SwiftUI code (points x2): the picture
sets each look offers (Normal: Animal Friends, Music, Sports; Christmas adds
Christmas), the mode and board cards, the friends row and the Start bar.
Each device is drawn at the top of the list and scrolled to the end, where the
friends row must sit fully above the Start button.

These are layout previews, NOT simulator screenshots: the font is DejaVu, not
SF Rounded, and shadows are left out. Check the real screen in the simulator.
"""
from __future__ import annotations

import json
import sys
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "AnimalPairs/Assets.xcassets"
S = 2  # pixels per point

# Palette (AnimalPairs/Design/Theme.swift)
IVORY, IVORY_DEEP = (255, 248, 236), (251, 235, 211)
CREAM, SNOW = (255, 253, 248), (251, 253, 255)
LAVENDER, LAVENDER_DEEP, LAVENDER_MIST = (201, 184, 232), (157, 137, 206), (230, 222, 246)
MINT, MINT_DEEP = (168, 224, 197), (43, 133, 94)
PEACH, PEACH_DEEP = (255, 180, 140), (227, 128, 85)
BERRY, BERRY_DEEP = (239, 169, 163), (181, 82, 79)
FROST = (234, 243, 250)
BROWN, BROWN_SOFT = (74, 46, 33), (107, 72, 54)

CATEGORIES = {  # ArtworkCategory: poses, example pose, seasonal
    "animals": ({"signature", "play", "nap", "wave", "celebrate", "football", "golf", "cooking"}, "signature", False),
    "christmas": ({"santa"}, "santa", True),
    "music": ({"violin"}, "violin", False),
    "sports": ({"football", "golf"}, "football", False),
}


@dataclass
class Device:
    name: str
    width: int
    height: int
    safe_top: int
    safe_bottom: int
    regular: bool  # horizontal size class


DEVICES = [Device("ipad_air_11inch_portrait", 820, 1180, 24, 20, True),
           Device("iphone_16_portrait", 393, 852, 59, 34, False)]


def strings() -> dict[str, str]:
    data = json.loads((ROOT / "AnimalPairs/Resources/Localizable.xcstrings").read_text())["strings"]
    out = {}
    for key, entry in data.items():
        unit = entry.get("localizations", {}).get("en", {}).get("stringUnit")
        if unit:
            out[key] = unit["value"]
    return out


def available(theme: str) -> list[str]:
    """ArtworkCategory.available(in:)."""
    return [c for c, (_, _, seasonal) in CATEGORIES.items() if not seasonal or theme == "christmas"]


def font(size: float, bold: bool = False) -> ImageFont.FreeTypeFont:
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/{name}", int(size * S * 0.92))


def imageset(name: str) -> Image.Image:
    folder = next(CATALOG.rglob(f"{name}.imageset"))
    contents = json.loads((folder / "Contents.json").read_text())
    return Image.open(folder / contents["images"][0]["filename"]).convert("RGBA")


def fit(img: Image.Image, w: float, h: float) -> Image.Image:
    scale = min(w * S / img.width, h * S / img.height)
    return img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.LANCZOS)


def fill(img: Image.Image, w: int, h: int) -> Image.Image:
    scale = max(w / img.width, h / img.height)
    big = img.resize((int(img.width * scale) + 1, int(img.height * scale) + 1), Image.LANCZOS)
    x, y = (big.width - w) // 2, (big.height - h) // 2
    return big.crop((x, y, x + w, y + h))


def wrap(text: str, f: ImageFont.FreeTypeFont, width: float) -> list[str]:
    words, lines, line = text.split(), [], ""
    for word in words:
        trial = f"{line} {word}".strip()
        if f.getlength(trial) <= width * S or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    return lines + [line] if line else lines


class Canvas:
    """Draws content in points onto a tall layer; y grows down the list."""

    def __init__(self, width: int, height: int):
        self.img = Image.new("RGBA", (width * S, height * S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def rrect(self, x, y, w, h, r, fill_rgb, edge=None, edge_w=0, alpha=255):
        box = [x * S, y * S, (x + w) * S - 1, (y + h) * S - 1]
        self.d.rounded_rectangle(box, radius=r * S, fill=fill_rgb + (alpha,))
        if edge:
            self.d.rounded_rectangle(box, radius=r * S, outline=edge, width=int(edge_w * S))

    def text(self, x, y, s, f, color=BROWN, anchor="la"):
        self.d.text((x * S, y * S), s, font=f, fill=color + (255,), anchor=anchor)

    def paste(self, art: Image.Image, cx, cy):
        self.img.alpha_composite(art, (int(cx * S - art.width / 2), int(cy * S - art.height / 2)))

    def circle(self, cx, cy, r, color):
        self.d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=color + (255,))


def momo(pose: str) -> Image.Image:
    return imageset(f"momo_{pose}")


def draw_list(dev: Device, theme: str, t: dict[str, str], manifest: dict) -> tuple[Image.Image, float, float]:
    """The scrolling content. Returns the layer, the friends row's bottom and the list height (points)."""
    inner = min(dev.width - 48, 900 - 48)
    left = (dev.width - inner) / 2
    c = Canvas(dev.width, 1800)
    y = 24.0
    title_f, head_f, sub_f, body_f = font(22, True), font(17, True), font(15), font(17)

    def section(title: str) -> None:
        nonlocal y
        c.text(left, y, title, title_f)
        y += 28 + 12

    # Which pictures?
    section(t["setup.category"])
    options = available(theme)
    row_mode = len(options) <= 3 and dev.regular
    cols = len(options) if row_mode else max(1, int((inner + 16) // (150 + 16)))
    cw = (inner - 16 * (cols - 1)) / cols
    cards = []
    for option in options:
        lines = wrap(t[f"category.{option}.detail"], sub_f, cw - 28)
        cards.append((option, lines, max(150, 14 + 72 + 8 + 22 + 8 + 20 * len(lines) + 14)))
    for row_start in range(0, len(cards), cols):
        row = cards[row_start:row_start + cols]
        row_h = max(h for _, _, h in row)
        for i, (option, lines, h) in enumerate(row):
            x, top = left + i * (cw + 16), y + (row_h - h) / 2
            selected = option == "animals"
            c.rrect(x, top, cw, h, 22, LAVENDER_MIST if selected else CREAM,
                    LAVENDER_DEEP if selected else LAVENDER, 4 if selected else 2)
            c.circle(x + cw / 2, top + 14 + 36, 36, CREAM)
            c.paste(fit(momo(CATEGORIES[option][1]), 72, 72), x + cw / 2, top + 14 + 36)
            ty = top + 14 + 72 + 8
            c.text(x + cw / 2, ty, t[f"category.{option}"], head_f, anchor="ma")
            for j, line in enumerate(lines):
                c.text(x + cw / 2, ty + 30 + 20 * j, line, sub_f, BROWN_SOFT, anchor="ma")
        y += row_h + 16
    y += 28 - 16

    # How to play (stacked, as on the iPad screenshot)
    section(t["setup.mode"])
    for mode, rows in (("classic", 1), ("exactPose", 2)):
        h = 120 if rows == 1 else 150
        selected = mode == "classic"
        c.rrect(left, y, inner, h, 22, LAVENDER_MIST if selected else CREAM,
                LAVENDER_DEEP if selected else LAVENDER, 4 if selected else 2)
        side = 64 if rows == 1 else 52
        for r in range(rows):
            cy = y + h / 2 + (0 if rows == 1 else (r - 0.5) * (side + 6))
            for k, pose in enumerate([CATEGORIES["animals"][1], "signature" if r == 0 else "play"]):
                cx = left + 18 + side / 2 + k * (side + 4)
                c.rrect(cx - side / 2, cy - side / 2, side, side, 12, CREAM, LAVENDER, 2)
                c.paste(fit(momo(pose), side - 4, side - 4), cx, cy)
        tx = left + 18 + 2 * side + 8 + 50 + 16
        c.text(tx, y + h / 2 - 26, t[f"mode.{mode}"], font(20, True))
        c.text(tx, y + h / 2 + 4, t[f"mode.{mode}.detail"], body_f, BROWN_SOFT)
        y += h + 16
    y += 28 - 16

    # How many cards?
    section(t["setup.board"])
    sizes = [(6, 2, 3), (12, 3, 4), (16, 4, 4), (20, 4, 5)]
    cols = max(1, int((inner + 16) // (150 + 16)))
    cw = (inner - 16 * (cols - 1)) / cols
    for row_start in range(0, len(sizes), cols):
        row = sizes[row_start:row_start + cols]
        heights = [max(130, 14 + r * 18 + (r - 1) * 4 + 10 + 22 + 14) for _, r, _ in row]
        row_h = max(heights)
        for i, ((count, rows, columns), h) in enumerate(zip(row, heights)):
            x, top = left + i * (cw + 16), y + (row_h - h) / 2
            selected = count == 6
            c.rrect(x, top, cw, h, 22, LAVENDER_MIST if selected else CREAM,
                    LAVENDER_DEEP if selected else LAVENDER, 4 if selected else 2)
            gw = columns * 14 + (columns - 1) * 4
            for rr in range(rows):
                for cc in range(columns):
                    c.rrect(x + cw / 2 - gw / 2 + cc * 18, top + 14 + rr * 22, 14, 18, 3, LAVENDER)
            c.text(x + cw / 2, top + 14 + rows * 22 + 8, t["setup.cards"].replace("%lld", str(count)), head_f, anchor="ma")
        y += row_h + 16
    y += 28 - 16

    # Animal friends: one picture per friend in the chosen set (Animal Friends).
    section(t["setup.animals"])
    x = left
    for character in manifest["characters"]:
        if x + 84 > dev.width:  # the row scrolls sideways past the edge
            break
        c.circle(x + 42, y + 4 + 42, 42, CREAM)
        c.paste(fit(imageset(f"{character['id']}_{character['defaultPoseID']}"), 84, 84), x + 42, y + 4 + 42)
        c.text(x + 42, y + 4 + 84 + 4, t[f"character.{character['id']}.name"], font(15, True), anchor="ma")
        x += 84 + 12
    row_bottom = y + 4 + 84 + 4 + 20 + 4
    y = row_bottom + 12
    poses = CATEGORIES["animals"][0]
    count = sum(1 for a in manifest["artworks"] if a["poseID"] in poses)
    c.text(left, y, t["setup.artCount"].replace("%lld", str(count)), sub_f, BROWN_SOFT)
    y += 20 + 24
    return c.img.crop((0, 0, dev.width * S, int(y * S))), row_bottom, y


def background(dev: Device, theme: str) -> Image.Image:
    w, h = dev.width * S, dev.height * S
    if theme == "christmas":
        bg = fill(imageset("xmas_bg_menu_tall").convert("RGB"), w, h).convert("RGBA")
        side = min(max(min(dev.width, dev.height) * 0.3, 120), 300)
        holly = fit(imageset("xmas_holly_corner"), side, side)
        holly.putalpha(holly.getchannel("A").point(lambda a: int(a * 0.9)))
        bg.alpha_composite(holly, (0, 0))
        bg.alpha_composite(holly.rotate(180), (w - holly.width, h - holly.height))
        return bg
    bg = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(bg)
    for yy in range(h):
        k = yy / h
        d.line([(0, yy), (w, yy)], fill=tuple(int(IVORY[i] + (IVORY_DEEP[i] - IVORY[i]) * k) for i in range(3)))
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    for color, alpha, diameter, cx, cy in ((LAVENDER_MIST, 0.55, 0.5, 0.05, 0.1), (MINT, 0.22, 0.45, 0.98, 0.92),
                                           (PEACH, 0.16, 0.3, 0.92, 0.12)):
        r = w * diameter / 2
        ld.ellipse([w * cx - r, h * cy - r, w * cx + r, h * cy + r], fill=color + (int(255 * alpha),))
    bg.alpha_composite(layer)
    return bg


def render(dev: Device, theme: str, scrolled_to_end: bool, t: dict, manifest: dict) -> Image.Image:
    img = background(dev, theme)
    content, row_bottom, list_h = draw_list(dev, theme, t, manifest)
    header_bottom = dev.safe_top + 12 + 60
    bar_h = 16 + 60 + 20                       # padding, button, padding (above the home indicator)
    bar_top = dev.height - dev.safe_bottom - bar_h
    visible = bar_top - header_bottom          # safeAreaInset: content is inset by the bar
    offset = max(0.0, list_h - visible) if scrolled_to_end else 0.0
    window = content.crop((0, int(offset * S), content.width, int((offset + dev.height - header_bottom) * S)))
    img.alpha_composite(window, (0, header_bottom * S))

    d = ImageDraw.Draw(img)
    # Header: Home button and title (not scrolled).
    cx, cy = 24 + 30, dev.safe_top + 12 + 30
    d.ellipse([(cx - 30) * S, (cy - 30) * S, (cx + 30) * S, (cy + 30) * S], fill=CREAM + (255,),
              outline=LAVENDER_DEEP + (102,), width=2 * S)
    d.text((cx * S, cy * S), "⌂", font=font(30, True), fill=BROWN + (255,), anchor="mm")
    d.text((dev.width / 2 * S, cy * S), t["setup.title"], font=font(34, True), fill=BROWN + (255,), anchor="mm")

    # Start bar: a fade from transparent to 90 % cream (Normal) or snow (Christmas).
    fade = SNOW if theme == "christmas" else CREAM
    bar = Image.new("RGBA", (dev.width * S, (dev.height - bar_top) * S), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bar)
    for yy in range(bar.height):
        k = yy / (bar_h * S)
        a = 0.9 * min(1.0, k / 0.4)
        bd.line([(0, yy), (bar.width, yy)], fill=fade + (int(255 * a),))
    img.alpha_composite(bar, (0, bar_top * S))
    bw, bh = 280, 60
    bx, by = (dev.width - bw) / 2, bar_top + 16
    fill_c, edge_c = (BERRY, BERRY_DEEP) if theme == "christmas" else (PEACH, PEACH_DEEP)
    d.rounded_rectangle([bx * S, by * S, (bx + bw) * S, (by + bh) * S], radius=bh / 2 * S,
                        fill=fill_c + (255,), outline=edge_c + (140,), width=2 * S)
    d.text(((bx + bw / 2) * S, (by + bh / 2) * S), "▶ " + t["setup.start"], font=font(22, True),
           fill=BROWN + (255,), anchor="mm")

    if scrolled_to_end:
        row_on_screen = header_bottom + row_bottom - offset
        assert row_on_screen <= bar_top + 0.5, f"{dev.name} {theme}: friends row under the Start bar"
    return img.convert("RGB")


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    t = strings()
    manifest = json.loads((ROOT / "AnimalPairs/Resources/ArtworkManifest.json").read_text())
    for dev in DEVICES:
        for scrolled in (False, True):
            frames = [render(dev, theme, scrolled, t, manifest) for theme in ("classic", "christmas")]
            gap = 24 * S
            sheet = Image.new("RGB", (sum(f.width for f in frames) + gap, frames[0].height), (60, 60, 60))
            sheet.paste(frames[0], (0, 0))
            sheet.paste(frames[1], (frames[0].width + gap, 0))
            name = f"setup_normal_vs_christmas_{dev.name}_{'end' if scrolled else 'top'}.jpg"
            sheet.resize((sheet.width // 2, sheet.height // 2), Image.LANCZOS).save(out / name, quality=88)
            print(out / name)
    print("Setup previews OK: Normal offers", ", ".join(available("classic")),
          "| Christmas offers", ", ".join(available("christmas")), "| friends row clear of Start when scrolled")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
