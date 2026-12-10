#!/usr/bin/env python3
"""Build the image sets for the optional Christmas look (version 1.0.1).

Run from the repository root: ``python3 Tools/artwork/build_christmas_theme.py``

Sources (supplied art, never redrawn):
  Design/Reference/Supplied/Christmas/bg_menu_tall.png -> xmas_bg_menu_tall (Home, Setup, Parents; portrait)
  Design/Reference/Supplied/Christmas/bg_menu_wide.png -> xmas_bg_menu_wide (the same screens; landscape)
  Design/Reference/Supplied/Christmas/wordmark.png    -> xmas_wordmark    (snowy title on Home)
  Design/Reference/Supplied/Christmas/bg_board.png    -> xmas_bg_board    (game board, pause)
  Design/Reference/Supplied/Christmas/bg_results.png  -> xmas_bg_results  (results)
  Design/Reference/Supplied/Christmas/tree.png        -> xmas_tree        (shown at 50 % opacity)
  Design/Reference/Supplied/Christmas/Decorations/holly_corner.png -> xmas_holly_corner
  Design/Reference/Supplied/Christmas/card_back.webp  -> xmas_card_back   (back of every card, Christmas look)
  Design/Reference/Supplied/<id>_santa.png            -> xmas_home_<id>   (Home characters)

The backgrounds are opaque paintings (9:16, 16:9 and 3:4), so they are stored as JPEG
(quality 85) at their supplied size to keep the download small. The tree, the
holly corner and the Home characters keep their alpha: they are cleaned like
the card art (``clean_rgba``), trimmed to their visible pixels and scaled down
uniformly (never stretched, mirrored or recoloured). The Home characters are
trimmed so the bottom edge is the feet, exactly like ``build_home_characters``;
their aspect ratios go to ``Tools/home/home_characters_christmas.json`` and are
checked for collisions by ``Tools/home/home_layout.py --check --theme christmas``.
"""
from __future__ import annotations

import json
from pathlib import Path

from PIL import Image

from build_artwork import clean_rgba

ROOT = Path(__file__).resolve().parents[2]
SUPPLIED = ROOT / "Design/Reference/Supplied"
SOURCE = SUPPLIED / "Christmas"
CATALOG = ROOT / "AnimalPairs/Assets.xcassets/Christmas"
ASPECTS = ROOT / "Tools/home/home_characters_christmas.json"
IDS = ["momo", "iris", "nori", "sprout", "mochi", "sunny", "maple", "clover", "rusty", "pebble"]
BACKGROUNDS = {"xmas_bg_menu_tall": "bg_menu_tall.png", "xmas_bg_menu_wide": "bg_menu_wide.png",
               "xmas_bg_board": "bg_board.png", "xmas_bg_results": "bg_results.png"}
RETIRED = ["xmas_bg_menu"]   # the first 3:4 menu backdrop, replaced by the tall/wide pair
WORDMARK_MAX_SIDE = 1600     # as the everyday wordmark
HOME_MAX_SIDE = 1024
TREE_MAX_SIDE = 1024
DECOR_MAX_SIDE = 640
CARD_BACK_MAX_SIDE = 1024    # as the everyday card_back


def write_set(name: str, filename: str) -> Path:
    folder = CATALOG / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.iterdir():
        if old.name != filename and old.suffix in {".png", ".jpg"}:
            old.unlink()
    (folder / "Contents.json").write_text(json.dumps({
        "images": [{"filename": filename, "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    return folder / filename


def trimmed(path: Path, max_side: int) -> Image.Image:
    image = clean_rgba(Image.open(path))
    image = image.crop(image.getchannel("A").getbbox())
    scale = min(1.0, max_side / max(image.size))
    if scale < 1:
        image = image.resize((round(image.width * scale), round(image.height * scale)), Image.LANCZOS)
    return image


def main() -> None:
    CATALOG.mkdir(parents=True, exist_ok=True)
    for name in RETIRED:
        folder = CATALOG / f"{name}.imageset"
        if folder.is_dir():
            for f in folder.iterdir():
                f.unlink()
            folder.rmdir()
    (CATALOG / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

    for name, source in BACKGROUNDS.items():
        image = Image.open(SOURCE / source).convert("RGB")
        out = write_set(name, f"{name}.jpg")
        image.save(out, "JPEG", quality=85, optimize=True, progressive=False)
        print(f"{name}: {image.size}  {out.stat().st_size // 1024} KB")

    for name, source, side in (("xmas_tree", SOURCE / "tree.png", TREE_MAX_SIDE),
                               ("xmas_holly_corner", SOURCE / "Decorations/holly_corner.png", DECOR_MAX_SIDE),
                               ("xmas_card_back", SOURCE / "card_back.webp", CARD_BACK_MAX_SIDE),
                               ("xmas_wordmark", SOURCE / "wordmark.png", WORDMARK_MAX_SIDE)):
        image = trimmed(source, side)
        out = write_set(name, f"{name}.png")
        image.save(out, optimize=True)
        print(f"{name}: {image.size}  aspect {image.width / image.height:.4f}  {out.stat().st_size // 1024} KB")

    aspects = {}
    for cid in IDS:
        image = trimmed(SUPPLIED / f"{cid}_santa.png", HOME_MAX_SIDE)
        name = f"xmas_home_{cid}"
        out = write_set(name, f"{name}.png")
        image.save(out, optimize=True)
        aspects[cid] = round(image.width / image.height, 4)
        print(f"{name}: {image.size}  aspect {aspects[cid]}  {out.stat().st_size // 1024} KB")
    ASPECTS.write_text(json.dumps({"aspect_ratio_width_over_height": aspects}, indent=2) + "\n")


if __name__ == "__main__":
    main()
