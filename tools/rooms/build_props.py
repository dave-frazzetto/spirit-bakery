#!/usr/bin/env python3
"""Writes the cosmetic props of the spirit dungeon: data/dungeon/props/<id>.tres and prop_library.tres.

    python3 tools/rooms/build_props.py                            # from the project root

The .tres files are plain CosmeticProp resources: afterwards a designer edits them in the Inspector (weight, size, levels)
or sets a `texture` for real art (without one a prop is a white box with its name). To add a prop, save a new CosmeticProp and list it in prop_library.tres.
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "dungeon" / "props"
FLOOR, WALL = 1, 2
S, M, L = 1, 2, 3

# id, name, size, placements, weight, min level, max level, max per room, width, height (metres, of the placeholder box)
PROPS = [
    ("spirit_candles", "Spirit candles", S, FLOOR | WALL, 1.2, 1, 99, 2, 0.9, 0.7),
    ("paper_lantern", "Paper lantern", M, FLOOR | WALL, 1.0, 1, 99, 2, 0.93, 1.3),
    ("stone_lantern", "Stone lantern", M, FLOOR, 0.9, 1, 99, 2, 0.9, 1.15),
    ("offering_bowl", "Offering bowl", S, FLOOR, 1.0, 1, 99, 2, 0.9, 0.6),
    ("jizo_statue", "Jizo statue", M, FLOOR, 0.8, 1, 99, 1, 0.9, 1.0),
    ("fox_statue", "Fox shrine statue", M, FLOOR, 0.7, 2, 99, 1, 0.9, 0.95),
    ("soul_flames", "Wandering soul flames", S, FLOOR, 1.0, 2, 99, 2, 0.9, 0.85),
    ("charm_stake", "Charm stake", S, FLOOR | WALL, 0.9, 1, 99, 2, 0.9, 1.1),
    ("grave_marker", "Grave marker", M, FLOOR, 1.0, 1, 99, 2, 0.9, 0.95),
    ("bone_pile", "Bone pile", S, FLOOR, 1.1, 1, 99, 3, 0.9, 0.55),
    ("glow_mushrooms", "Glow mushrooms", S, FLOOR | WALL, 1.2, 1, 99, 3, 0.9, 0.6),
    ("wind_chime", "Wind chime", M, WALL, 0.7, 1, 99, 1, 0.95, 1.25),
    ("spirit_mirror", "Spirit mirror", M, FLOOR | WALL, 0.5, 3, 99, 1, 0.9, 1.3),
    ("torii_fragment", "Broken torii", L, FLOOR, 0.5, 2, 99, 1, 1.5, 1.7),
]


def main():
    for pid, name, size, placements, weight, lo, hi, cap, width, height in PROPS:
        text = "\n".join([
            '[gd_resource type="Resource" script_class="CosmeticProp" format=3]', "",
            '[ext_resource type="Script" path="res://features/dungeon/data_types/cosmetic_prop.gd" id="1"]', "",
            "[resource]", 'script = ExtResource("1")', 'id = &"%s"' % pid, 'display_name = "%s"' % name,
            "width = %s" % width, "height = %s" % height, "size = %d" % size, "placements = %d" % placements,
            "weight = %s" % weight, "min_level = %d" % lo, "max_level = %d" % hi, "max_per_room = %d" % cap, ""])
        (OUT / (pid + ".tres")).write_text(text)
    lines = ['[gd_resource type="Resource" script_class="CosmeticPropLibrary" format=3]', "",
             '[ext_resource type="Script" path="res://features/dungeon/data_types/cosmetic_prop_library.gd" id="lib"]',
             '[ext_resource type="Script" path="res://features/dungeon/data_types/cosmetic_prop.gd" id="prop"]']
    for i, p in enumerate(PROPS):
        lines.append('[ext_resource type="Resource" path="res://data/dungeon/props/%s.tres" id="p%d"]' % (p[0], i))
    lines += ["", "[resource]", 'script = ExtResource("lib")',
              'props = Array[ExtResource("prop")]([%s])' % ", ".join('ExtResource("p%d")' % i for i in range(len(PROPS)))]
    (OUT / "prop_library.tres").write_text("\n".join(lines) + "\n")
    print("wrote %d props" % len(PROPS))


if __name__ == "__main__":
    main()
