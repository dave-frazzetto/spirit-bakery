#!/usr/bin/env python3
"""Writes the cosmetic props of the spirit dungeon: data/dungeon/props/<id>.tres and prop_library.tres.

    godot --headless --path . -s tools/art/build_prop_art.gd      # the placeholder pictures (data/dungeon/props/art)
    python3 tools/rooms/build_props.py                            # from the project root

The .tres files are plain CosmeticProp resources: afterwards a designer edits them in the Inspector (weight, size, levels)
or swaps a PNG. To add a prop, save a new CosmeticProp and list it in prop_library.tres.
"""
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "dungeon" / "props"
FLOOR, WALL = 1, 2
S, M, L = 1, 2, 3

# id, name, size, placements, weight, min level, max level, max per room
PROPS = [
    ("spirit_candles", "Spirit candles", S, FLOOR | WALL, 1.2, 1, 99, 2),
    ("paper_lantern", "Paper lantern", M, FLOOR | WALL, 1.0, 1, 99, 2),
    ("stone_lantern", "Stone lantern", M, FLOOR, 0.9, 1, 99, 2),
    ("offering_bowl", "Offering bowl", S, FLOOR, 1.0, 1, 99, 2),
    ("jizo_statue", "Jizo statue", M, FLOOR, 0.8, 1, 99, 1),
    ("fox_statue", "Fox shrine statue", M, FLOOR, 0.7, 2, 99, 1),
    ("soul_flames", "Wandering soul flames", S, FLOOR, 1.0, 2, 99, 2),
    ("charm_stake", "Charm stake", S, FLOOR | WALL, 0.9, 1, 99, 2),
    ("grave_marker", "Grave marker", M, FLOOR, 1.0, 1, 99, 2),
    ("bone_pile", "Bone pile", S, FLOOR, 1.1, 1, 99, 3),
    ("glow_mushrooms", "Glow mushrooms", S, FLOOR | WALL, 1.2, 1, 99, 3),
    ("wind_chime", "Wind chime", M, WALL, 0.7, 1, 99, 1),
    ("spirit_mirror", "Spirit mirror", M, FLOOR | WALL, 0.5, 3, 99, 1),
    ("torii_fragment", "Broken torii", L, FLOOR, 0.5, 2, 99, 1),
]


def png_width(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return struct.unpack(">I", head[16:20])[0]


def main():
    for pid, name, size, placements, weight, lo, hi, cap in PROPS:
        width = png_width(OUT / "art" / (pid + ".png")) / 100.0
        text = "\n".join([
            '[gd_resource type="Resource" script_class="CosmeticProp" format=3]', "",
            '[ext_resource type="Script" path="res://features/dungeon/data_types/cosmetic_prop.gd" id="1"]',
            '[ext_resource type="Texture2D" path="res://data/dungeon/props/art/%s.png" id="2"]' % pid, "",
            "[resource]", 'script = ExtResource("1")', 'id = &"%s"' % pid, 'display_name = "%s"' % name,
            'texture = ExtResource("2")', "width = %s" % width, "size = %d" % size, "placements = %d" % placements,
            "weight = %s" % weight, "min_level = %d" % lo, "max_level = %d" % hi, "max_per_room = %d" % cap, ""])
        (OUT / (pid + ".tres")).write_text(text)
    lines = ['[gd_resource type="Resource" script_class="CosmeticPropLibrary" format=3]', "",
             '[ext_resource type="Script" path="res://features/dungeon/data_types/cosmetic_prop_library.gd" id="lib"]']
    for i, p in enumerate(PROPS):
        lines.append('[ext_resource type="Resource" path="res://data/dungeon/props/%s.tres" id="p%d"]' % (p[0], i))
    lines += ["", "[resource]", 'script = ExtResource("lib")',
              "props = Array[ExtResource(\"1\")]([])"]
    # The array's element type is the CosmeticProp script; reference it through its own ext_resource.
    lines = lines[:3] + ['[ext_resource type="Script" path="res://features/dungeon/data_types/cosmetic_prop.gd" id="prop"]'] + lines[3:]
    lines[-1] = 'props = Array[ExtResource("prop")]([%s])' % ", ".join('ExtResource("p%d")' % i for i in range(len(PROPS)))
    (OUT / "prop_library.tres").write_text("\n".join(lines) + "\n")
    print("wrote %d props" % len(PROPS))


if __name__ == "__main__":
    main()
