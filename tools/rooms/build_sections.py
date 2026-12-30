#!/usr/bin/env python3
"""Writes the room sections, the section library and the recipes of the stitched rooms (the encounter ramp,
data/dungeon/encounter_ramp.tres, is edited by hand).

    python3 tools/rooms/build_sections.py --only shop_      # from the project root: writes only the scenes shop_*.tscn
    python3 tools/rooms/build_sections.py                   # everything

WARNING: do not rerun it without --only. It overwrites the sections, the section library and the recipes, which have been
edited since (by hand or in the editor), and those edits are lost. With --only the library is left alone: list a new scene
there by hand and raise its version.

The output is plain Godot data (data/dungeon/sections/*.tscn, section_library.tres, recipes/*.tres). It was run once to make the starter set; since then the scenes are edited like any other
(a designer adds a section by saving a RoomSection scene and listing it in the library). Rules every section follows
(checked by SectionLint, in the editor and in tests/unit/test_section_library.gd):

  * the origin is the middle of the footprint, sizes are even metres, so every corner is on the 1 m grid
  * walls stand INSIDE the footprint (four 0.5 m corner blocks + four side walls); a side wall has a gap at each socket
    (and at a door); two joined sections therefore never put walls on the same line
  * a socket sits on the boundary, at the middle of its gap, facing out; widths are 4, 6 or 8
"""
import hashlib
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "data" / "dungeon" / "sections"
N, E, S, W = 0, 1, 2, 3
DIR_NAME = "NESW"
OPP = {N: S, S: N, E: W, W: E}
T = 0.5  # wall thickness
H = 0.7  # wall height
# What a spot gives is rolled by the room's depth when the room is built (IngredientDrops, data/dungeon/
# ingredient_drop_settings.tres, ADR ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth): the scenes
# carry no yields. The ingredient draws (used_ing) are kept only so the generator's random sequence, every layout and the
# socket names stay the same as when the sections were first written.
ENTRY_BASICS = ["ghostwheat", "cobweb_sugar"]
SPECIALS = (["deep_cave_bat_wings", "toad_eyes", "glowing_mushroom", "cursed_wisps"], [0.3, 0.3, 0.2, 0.2])
BASICS = (["ghostwheat", "larva_milk"], [0.2, 0.8])


def entry_bush(section):
    """With one press the entry's bush gives Ghostwheat too, so barrel and bush bake a plain bun (SDD 15)."""
    return ["ghostwheat", section.rng.choices(*SPECIALS)[0]]


DEFAULT_ENCOUNTER = "puffcap_lone"


def fmt(v):
    return ("%.3f" % v).rstrip("0").rstrip(".") if v != int(v) else str(int(v))


def xf(x, z, rot=0):
    """A Transform3D literal. rot: 0, 90, 180 or -90 degrees about Y (row-major, as Godot writes it)."""
    rows = {0: (1, 0, 0, 0, 1, 0, 0, 0, 1), 90: (0, 0, 1, 0, 1, 0, -1, 0, 0),
            180: (-1, 0, 0, 0, 1, 0, 0, 0, -1), -90: (0, 0, -1, 0, 1, 0, 1, 0, 0)}[rot]
    return "Transform3D(%s, %s, 0, %s)" % (", ".join(str(c) for c in rows), fmt(x), fmt(z))


class Section:
    def __init__(self, name, w, d, roles, tags=(), weight=1.0, min_level=1, max_level=99):
        self.name, self.w, self.d = name, w, d
        self.roles, self.tags, self.weight = list(roles), list(tags), weight
        self.min_level, self.max_level = min_level, max_level
        self.sockets = []   # (dir, offset, width)
        self.gaps = []      # (dir, offset, width): wall gaps that are not sockets (doors)
        self.nodes = []     # text blocks
        self.walls = []     # (x, z, sx, sz)
        self.used_ing = set()
        self.rng = random.Random(int(hashlib.md5(name.encode()).hexdigest()[:8], 16))
        self.count = {"spot": 0, "opt": 0}
        self.things = []    # (x, z) of everything a cosmetic slot must keep clear of
        self.cosmetics = [] # (x, z, placement, max_size, fill_chance)
        self.keep_ring_free = False  # props only by the walls and not beside a pillar (a way leads round the pillars)
        self.boss_hall = False  # holds the boss (with its own encounter) and the pentagram

    # --- geometry ---------------------------------------------------------------------------------------
    def socket(self, d, offset=0, width=6):
        self.sockets.append((d, offset, width))

    def wall(self, x, z, sx, sz):
        self.walls.append((x, z, sx, sz))

    def _side_walls(self):
        w, d = self.w, self.d
        for dr in (N, E, S, W):
            horizontal = dr in (N, S)
            length = w if horizontal else d
            lo, hi = -length / 2 + T, length / 2 - T
            gaps = sorted((o - wd / 2, o + wd / 2) for (g, o, wd) in self.sockets + self.gaps if g == dr)
            cur, parts = lo, []
            for a, b in gaps:
                a, b = max(a, lo), min(b, hi)
                if a > cur:
                    parts.append((cur, a))
                cur = max(cur, b)
            if cur < hi:
                parts.append((cur, hi))
            for a, b in parts:
                mid, size = (a + b) / 2, b - a
                if size < 0.01:
                    continue
                if dr == N:
                    self.wall(mid, -d / 2 + T / 2, size, T)
                elif dr == S:
                    self.wall(mid, d / 2 - T / 2, size, T)
                elif dr == E:
                    self.wall(w / 2 - T / 2, mid, T, size)
                else:
                    self.wall(-w / 2 + T / 2, mid, T, size)
        for sx in (-1, 1):
            for sz in (-1, 1):
                self.wall(sx * (w / 2 - T / 2), sz * (d / 2 - T / 2), T, T)

    # --- props ------------------------------------------------------------------------------------------
    def spot(self, kind, x, z, well=False, feature=False, ingredients=None):
        self.count["spot"] += 1
        self.things.append((x, z))
        name = "%s%d" % (kind.capitalize(), self.count["spot"])
        self.used_ing.update(ingredients or [self.rng.choices(*BASICS)[0], self.rng.choices(*SPECIALS)[0]])
        look = {"bush": 'label_text = "bush"\ncolor = Color(0.22, 0.45, 0.25, 1)\nblock_size = Vector2(1.1, 0.8)',
                "tree": 'label_text = "tree"\ncolor = Color(0.2, 0.5, 0.22, 1)\ndecoration = 3\nblock_size = Vector2(1.2, 1.7)',
                "barrel": 'label_text = "barrel"\ncolor = Color(0.55, 0.36, 0.2, 1)\ndecoration = 4\nblock_size = Vector2(0.9, 1)'}[kind]
        groups = []
        if well:
            groups.append("well_candidate")
        if feature:
            groups.append("feature_gather")
        g = (' groups=["%s"]' % '", "'.join(groups)) if groups else ""
        self.nodes.append('[node name="%s" parent="." instance=ExtResource("gs")%s]\ntransform = %s\n%s\n'
                          % (name, g, xf(x, z), look))

    def optional(self, x, z, blocker=False, body=(1.6, 2, 1.6)):
        self.count["opt"] += 1
        self.things.append((x, z))
        g = ' groups=["blocker"]' if blocker else ""
        self.nodes.append('[node name="Opt%d" parent="." instance=ExtResource("en")%s]\ntransform = %s\nencounter = ExtResource("e_default")\nbody_size = Vector3(%s, %s, %s)\n'
                          % (self.count["opt"], g, xf(x, z), fmt(body[0]), fmt(body[1]), fmt(body[2])))

    def pillar(self, x, z, size=1.5):
        self.wall(x, z, size, size)

    def far_door(self, offset=0):
        """An exit door in the far (north) wall at `offset` along it, facing the camera, with its guard in front of it.
        No other wall may hold a door (ADR dungeon-doors-stand-on-the-far-wall-and-face-the-camera)."""
        self.gaps.append((N, offset, 3))
        z = -self.d / 2 + T / 2
        self.things += [(offset, z), (offset, z + 1.8), (offset, z + 1.6)]
        self.nodes.append('[node name="Door" parent="." instance=ExtResource("door")]\ntransform = %s\n' % xf(offset, z))
        self.nodes.append('[node name="Guard" parent="." instance=ExtResource("en")]\ntransform = %s\nencounter = ExtResource("e_default")\nrole = 1\ndoor_slot = 0\nbody_size = Vector3(3.4, 2, 1.8)\n'
                          % xf(offset, z + 1.6))

    def spawn(self, x, z):
        self.things.append((x, z))
        self.nodes.append('[node name="Spawn" type="Marker3D" parent="."]\ntransform = %s\n' % xf(x, z))

    def boss(self, x, z, body=(5, 2, 1.6)):
        """The final room's boss: it carries its own fight (the Abyss Devourer), so the generator never picks one."""
        self.boss_hall = True
        self.things.append((x, z))
        self.nodes.append('[node name="Boss" parent="." instance=ExtResource("en")]\ntransform = %s\nencounter = ExtResource("devourer")\nrole = 2\nbody_size = Vector3(%s, %s, %s)\nactor_size = Vector2(2.074, 2.37)\n'
                          % (xf(x, z), fmt(body[0]), fmt(body[1]), fmt(body[2])))

    def miniboss(self, x, z, body=(6.5, 2, 1.6)):
        """The den's hard extra fight: the generator gives it an encounter from the ramp (as_miniboss)."""
        self.things.append((x, z))
        self.nodes.append('[node name="Miniboss" parent="." instance=ExtResource("en")]\ntransform = %s\nencounter = ExtResource("e_default")\nrole = 3\nbody_size = Vector3(%s, %s, %s)\n'
                          % (xf(x, z), fmt(body[0]), fmt(body[1]), fmt(body[2])))

    def pentagram(self, x, z):
        self.boss_hall = True
        self.things.append((x, z))
        self.nodes.append('[node name="Pentagram" parent="." instance=ExtResource("pg")]\ntransform = %s\n' % xf(x, z))

    def feature(self, x, z):
        self.things.append((x, z))
        self.nodes.append('[node name="FeatureSpot" type="Marker3D" parent="."]\ntransform = %s\nscript = ExtResource("fs")\n' % xf(x, z))

    # --- cosmetic slots ---------------------------------------------------------------------------------
    def _socket_points(self):
        pts = []
        for d, offset, _width in self.sockets:
            pts.append({N: (offset, -self.d / 2), S: (offset, self.d / 2), E: (self.w / 2, offset), W: (-self.w / 2, offset)}[d])
        return pts

    def _clear_of_walls(self, x, z, margin=0.35):
        for wx, wz, sx, sz in self.walls:
            if abs(x - wx) < sx / 2 + margin and abs(z - wz) < sz / 2 + margin:
                return False
        return True

    def _cosmetic_slots(self):
        """Slots along the walls (and a few on the open floor of big rooms): clear of sockets, doors, spots, enemies and
        pillars, which is exactly what SectionLint checks."""
        rng = random.Random(int(hashlib.md5(("cos" + self.name).encode()).hexdigest()[:8], 16))
        w, d = self.w, self.d
        wall_in, floor_in = 1.0, 2.4
        cands = []  # (x, z, placement, max_size)
        for side in (N, S, E, W):
            horizontal = side in (N, S)
            length = w if horizontal else d
            t = -length / 2 + 2.0
            while t <= length / 2 - 2.0 + 1e-6:
                for inset, placement in ((wall_in, 2), (floor_in, 1)):
                    if placement == 1 and (min(w, d) <= 8 or abs(t) > length / 2 - 3.0):
                        continue
                    if horizontal:
                        x, z = t, (-d / 2 + inset if side == N else d / 2 - inset)
                    else:
                        x, z = (-w / 2 + inset if side == W else w / 2 - inset), t
                    cands.append((x, z, placement, rng.choice((1, 2, 2))))
                t += 3.0
        for sx in (-1, 1):
            for sz in (-1, 1):
                cands.append((sx * (w / 2 - 1.3), sz * (d / 2 - 1.3), 2, 2))
        if w * d >= 200:
            cands.append((rng.choice((-1, 1)) * w * 0.28, rng.choice((-1, 1)) * d * 0.28, 1, 3))
        rng.shuffle(cands)
        count = max(1, min(8, round(w * d / 40)))
        sockets = self._socket_points()
        chosen = []
        for x, z, placement, size in cands:
            if len(chosen) >= count:
                break
            if any(((x - sx) ** 2 + (z - sz) ** 2) ** 0.5 < 3.0 for sx, sz in sockets):
                continue
            if any(((x - tx) ** 2 + (z - tz) ** 2) ** 0.5 < 2.0 for tx, tz in self.things):
                continue
            if any(((x - cx) ** 2 + (z - cz) ** 2) ** 0.5 < 2.4 for cx, cz, _p, _s in chosen):
                continue
            if not self._clear_of_walls(x, z, 0.6 if placement == 1 else 0.35):
                continue
            if self.keep_ring_free and (placement == 1 or any(
                    ((x - wx) ** 2 + (z - wz) ** 2) ** 0.5 < 2.6 for wx, wz, wsx, wsz in self.walls if min(wsx, wsz) >= 1.5)):
                continue
            chosen.append((x, z, placement, size))
        for i, (x, z, placement, size) in enumerate(chosen):
            self.cosmetics.append((x, z, placement, size, round(rng.uniform(0.6, 0.9), 2)))

    # --- output -----------------------------------------------------------------------------------------
    def tscn(self):
        self._side_walls()
        self._cosmetic_slots()
        ext = [("Script", "res://features/dungeon/world/room_section.gd", "rs"),
               ("Script", "res://features/dungeon/data_types/section_data.gd", "sd"),
               ("Script", "res://core/world/ground_patch.gd", "gp"),
               ("Script", "res://core/world/wall_block.gd", "wb"),
               ("Script", "res://features/dungeon/world/section_socket.gd", "ss"),
               ("PackedScene", "res://features/dungeon/world/gathering_spot.tscn", "gs"),
               ("PackedScene", "res://features/dungeon/world/world_enemy.tscn", "en"),
               ("PackedScene", "res://features/dungeon/world/exit_door.tscn", "door"),
               ("Script", "res://features/dungeon/world/feature_spot.gd", "fs"),
               ("Script", "res://features/dungeon/world/cosmetic_slot.gd", "cs"),
               ("Resource", "res://data/encounters/%s.tres" % DEFAULT_ENCOUNTER, "e_default")]
        if self.boss_hall:
            ext.append(("PackedScene", "res://features/dungeon/world/pentagram.tscn", "pg"))
            ext.append(("Resource", "res://data/encounters/abyss_devourer.tres", "devourer"))
        out = ["[gd_scene format=3]", ""]
        for kind, path, ident in ext:
            out.append('[ext_resource type="%s" path="%s" id="%s"]' % (kind, path, ident))
        out.append("")
        out.append('[sub_resource type="Resource" id="data"]\nscript = ExtResource("sd")\nroles = Array[String]([%s])\ntags = Array[String]([%s])\nweight = %s\nmin_level = %d\nmax_level = %d\n'
                   % (", ".join('"%s"' % r for r in self.roles), ", ".join('"%s"' % t for t in self.tags), fmt(self.weight), self.min_level, self.max_level))
        out.append('[node name="Section" type="Node3D"]\nscript = ExtResource("rs")\ndata = SubResource("data")\n')
        out.append('[node name="Ground" type="MeshInstance3D" parent="."]\nscript = ExtResource("gp")\nsize = Vector2(%s, %s)\n' % (fmt(self.w), fmt(self.d)))
        out.append('[node name="Walls" type="Node3D" parent="."]\n')
        for i, (x, z, sx, sz) in enumerate(self.walls):
            out.append('[node name="W%d" type="StaticBody3D" parent="Walls"]\ntransform = %s\ncollision_mask = 0\nscript = ExtResource("wb")\nsize = Vector3(%s, %s, %s)\n'
                       % (i, xf(x, z), fmt(sx), fmt(H), fmt(sz)))
        for d, offset, width in self.sockets:
            x, z = {N: (offset, -self.d / 2), S: (offset, self.d / 2), E: (self.w / 2, offset), W: (-self.w / 2, offset)}[d]
            out.append('[node name="Socket%s%d" type="Marker3D" parent="."]\ntransform = %s\nscript = ExtResource("ss")\nfacing = %d\nwidth = %d\n'
                       % (DIR_NAME[d], len(out) + 1 + 2 * len(self.used_ing), xf(x, z), d, width))
        out.extend(self.nodes)
        for i, (x, z, placement, size, chance) in enumerate(self.cosmetics):
            out.append('[node name="Cos%d" type="Marker3D" parent="."]\ntransform = %s\nscript = ExtResource("cs")\nplacement = %d\nmax_size = %d\nfill_chance = %s\n'
                       % (i + 1, xf(x, z), placement, size, fmt(chance)))
        return "\n".join(out) + "\n"


SECTIONS = []


def add(s):
    SECTIONS.append(s)
    return s


def build_sections():
    # ---- entries: a peaceful alcove (one exit) or court (two exits) around the spawn ------------------------
    for d in (N, E, S, W):
        horizontal = d in (E, W)
        w, dd = (14, 10) if horizontal else (10, 14)
        s = add(Section("entry_alcove_%s" % DIR_NAME[d].lower(), w, dd, ["entry"], weight=1.0))
        s.socket(d)
        away = {N: (0, 1), S: (0, -1), E: (-1, 0), W: (1, 0)}[d]
        sx, sz = away[0] * 3.5, away[1] * 3.5
        s.spawn(sx, sz)
        side = (1, 0) if not horizontal else (0, 1)
        s.spot("barrel", sx + side[0] * 2.5 + away[0] * 1.0, sz + side[1] * 2.5 + away[1] * 1.0, ingredients=ENTRY_BASICS)
        s.spot("bush", sx - side[0] * 2.5 + away[0] * 1.0, sz - side[1] * 2.5 + away[1] * 1.0, ingredients=entry_bush(s))
    for a, b in ((E, S), (E, N), (W, S), (W, N)):
        s = add(Section("entry_court_%s%s" % (DIR_NAME[a].lower(), DIR_NAME[b].lower()), 16, 14, ["entry"], weight=0.8))
        s.socket(a)
        s.socket(b)
        sx = -4 if a == E else 4
        sz = 3 if b == N else -3
        s.spawn(sx, sz)
        s.spot("barrel", sx + (1.5 if a == E else -1.5), sz + (-2.5 if b == N else 2.5), ingredients=ENTRY_BASICS)
        s.spot("bush", sx + (-2.0 if a == E else 2.0), sz + (-2.0 if b == N else 2.0), ingredients=entry_bush(s))
        s.pillar(0, 0, 1.5)

    # ---- corridors: straight, two sockets -------------------------------------------------------------------
    for horizontal in (True, False):
        for length in (10, 16, 24):
            for variant in ("plain", "spot", "optional"):
                if variant == "optional" and length == 10:
                    continue
                w, d = (length, 6) if horizontal else (6, length)
                name = "corridor_%s_%d_%s" % ("ew" if horizontal else "ns", length, variant)
                s = add(Section(name, w, d, ["corridor"], weight={"plain": 1.0, "spot": 0.8, "optional": 0.7}[variant],
                                min_level=2 if variant == "optional" else 1))
                if horizontal:
                    s.socket(W)
                    s.socket(E)
                else:
                    s.socket(N)
                    s.socket(S)
                along = length / 4
                if variant == "spot":
                    s.spot("bush" if length == 16 else "barrel", along if horizontal else 1.9, 1.9 if horizontal else along, well=True)
                elif variant == "optional":
                    s.optional(0, 0)
    # gates: the lane pinches to 4 m, a blocker stands in it
    for horizontal in (True, False):
        w, d = (10, 6) if horizontal else (6, 10)
        s = add(Section("gate_%s" % ("ew" if horizontal else "ns"), w, d, ["corridor"], tags=["gate"], weight=0.5, min_level=2))
        if horizontal:
            s.socket(W)
            s.socket(E)
            s.wall(0, -2.25, 1.0, 0.5)
            s.wall(0, 2.25, 1.0, 0.5)
            s.optional(0, 0, blocker=True, body=(1.6, 2, 4.4))
        else:
            s.socket(N)
            s.socket(S)
            s.wall(-2.25, 0, 0.5, 1.0)
            s.wall(2.25, 0, 0.5, 1.0)
            s.optional(0, 0, blocker=True, body=(4.4, 2, 1.6))

    # ---- corners ----------------------------------------------------------------------------------------------
    for a, b in ((N, E), (N, W), (S, E), (S, W)):
        for variant in ("plain", "bush"):
            s = add(Section("corner_%s%s_%s" % (DIR_NAME[a].lower(), DIR_NAME[b].lower(), variant), 8, 8, ["corner"],
                            weight=1.0 if variant == "plain" else 0.6))
            s.socket(a)
            s.socket(b)
            if variant == "bush":
                s.spot("bush", -2.4 if b == E else 2.4, 2.4 if a == N else -2.4, well=True)

    # ---- hubs: three or four sockets ----------------------------------------------------------------------------
    for variant in ("plain", "optional", "pillars"):
        s = add(Section("hub_cross_%s" % variant, 14, 14, ["hub"], weight=0.7))
        for d in (N, E, S, W):
            s.socket(d)
        if variant == "optional":
            s.optional(0, 0)
        elif variant == "pillars":
            for sx, sz in ((-3.5, -3.5), (3.5, -3.5), (-3.5, 3.5), (3.5, 3.5)):
                s.pillar(sx, sz, 1.5)
            s.spot("tree", 0, 0, well=True)
    for missing in (N, E, S, W):
        for variant in ("plain", "optional"):
            s = add(Section("hub_t_%s_%s" % (DIR_NAME[missing].lower(), variant), 14, 14, ["hub"], weight=1.0))
            for d in (N, E, S, W):
                if d != missing:
                    s.socket(d)
            if variant == "optional":
                s.optional(0, 0)
                m = {N: (0, -4.5), S: (0, 4.5), E: (4.5, 0), W: (-4.5, 0)}[missing]
                s.spot("tree", m[0], m[1], well=True)
            else:
                m = {N: (0, -4.5), S: (0, 4.5), E: (4.5, 0), W: (-4.5, 0)}[missing]
                s.spot("bush", m[0], m[1], well=True)
    s = add(Section("hall_cross", 22, 20, ["hub"], tags=["hall"], weight=0.6, min_level=3))
    for d in (N, E, S, W):
        s.socket(d)
    for sx, sz in ((-5, -4.5), (5, -4.5), (-5, 4.5), (5, 4.5)):
        s.pillar(sx, sz, 2)
    s.optional(-7, 0)
    s.optional(7, 0)
    s.spot("tree", 0, 0, well=True)
    s.spot("bush", -8.5, -7.5, well=True)

    # ---- chambers: one socket, a dead end with gathering and optional enemies -----------------------------------
    for d in (N, E, S, W):
        horizontal = d in (E, W)
        w, dd = (12, 10) if horizontal else (10, 12)
        inward = {N: (0, 1), S: (0, -1), E: (-1, 0), W: (1, 0)}[d]
        side = (0, 1) if horizontal else (1, 0)
        a = add(Section("chamber_a_%s" % DIR_NAME[d].lower(), w, dd, ["chamber"], weight=1.0))
        a.socket(d)
        a.spot("bush", inward[0] * 3.2 + side[0] * 2.5, inward[1] * 3.2 + side[1] * 2.5, well=True)
        a.spot("tree", inward[0] * 3.2 - side[0] * 2.5, inward[1] * 3.2 - side[1] * 2.5, well=True)
        a.optional(inward[0] * 0.5, inward[1] * 0.5)
        b = add(Section("chamber_b_%s" % DIR_NAME[d].lower(), w, dd, ["chamber"], weight=0.8, min_level=2))
        b.socket(d)
        b.spot("barrel", inward[0] * 3.6 + side[0] * 2.8, inward[1] * 3.6 + side[1] * 2.8, well=True)
        b.optional(inward[0] * 1.5 + side[0] * 2.5, inward[1] * 1.5 + side[1] * 2.5)
        b.optional(inward[0] * 1.5 - side[0] * 2.5, inward[1] * 1.5 - side[1] * 2.5)

    # ---- door bays: one socket (south, west or east), an exit door with its guard on the far wall ------------------
    # Never a north socket: the door stands there, so a path coming down the screen turns a corner first.
    for variant in ("plain", "optional"):
        s = add(Section("door_n_%s" % variant, 10, 12, ["door"], weight=1.0))
        s.socket(S)
        s.far_door(0 if variant == "plain" else 2)
        if variant == "plain":
            s.spot("barrel", -3.2, -1.5)
        else:
            s.optional(-2.5, -0.5)
        # Entered from the side: 12 m deep like the bay above, so the fight in front of the door has room, with the
        # barrel or the extra enemy in the near half, off the way from the socket to the door.
        for sock in (W, E):
            into = 1 if sock == W else -1  # from the socket into the room
            s = add(Section("door_n_from_%s_%s" % (DIR_NAME[sock].lower(), variant), 12, 12, ["door"], weight=1.0))
            s.socket(sock)
            s.far_door(0 if variant == "plain" else into * 2)
            if variant == "plain":
                s.spot("barrel", into * 3.2, 3.2)
            else:
                s.optional(into * -0.5, 3.2)

    # ---- feature chambers: one socket, the FeatureSpot at the far end ----------------------------------------------
    for sock in (N, E, S, W):
        far = OPP[sock]
        horizontal = sock in (E, W)
        w, dd = (14, 12) if horizontal else (12, 14)
        s = add(Section("feature_%s" % DIR_NAME[far].lower(), w, dd, ["feature"], weight=1.0))
        s.socket(sock)
        away = {N: (0, 1), S: (0, -1), E: (-1, 0), W: (1, 0)}[sock]  # from the socket towards the far end
        side = (0, 1) if horizontal else (1, 0)
        reach = (w if horizontal else dd) / 2 - 2.5
        s.feature(away[0] * reach, away[1] * reach)
        s.pillar(away[0] * (reach - 3) + side[0] * 3.5, away[1] * (reach - 3) + side[1] * 3.5, 1.5)
        s.pillar(away[0] * (reach - 3) - side[0] * 3.5, away[1] * (reach - 3) - side[1] * 3.5, 1.5)
        s.spot("bush", away[0] * (reach - 0.5) + side[0] * 3.8, away[1] * (reach - 0.5) + side[1] * 3.8, feature=True,
               ingredients=["ghostwheat", s.rng.choice(["deep_cave_bat_wings", "toad_eyes", "glowing_mushroom"])])


def build_shop_chambers():
    """The shopkeeper's chambers (ADR the-shopkeeper-stands-between-four-giant-columns-in-chambers-of-his-own): the size of
    the feature chambers, entered through one 6 m socket, the FeatureSpot in the middle of a square of four giant columns
    with a way all round it. The tag `shop` makes the generator offer them to SHOP rooms and to nothing else."""
    half = 2.6  # from him to the middle of a column, both ways
    for sock in (N, E, S, W):
        far = OPP[sock]
        horizontal = sock in (E, W)
        w, dd = (14, 12) if horizontal else (12, 14)
        s = add(Section("shop_%s" % DIR_NAME[far].lower(), w, dd, ["feature"], tags=["shop"], weight=1.0))
        s.keep_ring_free = True
        s.socket(sock)
        away = {N: (0, 1), S: (0, -1), E: (-1, 0), W: (1, 0)}[sock]  # from the socket towards the far end
        side = (0, 1) if horizontal else (1, 0)
        s.feature(0, 0)
        for sx in (-1, 1):
            for sz in (-1, 1):
                s.pillar(sx * half, sz * half, 1.5)
        # In a far corner, out of the way round the columns.
        s.spot("bush", away[0] * 5.3 + side[0] * 4.4, away[1] * 5.3 + side[1] * 4.4, feature=True,
               ingredients=["ghostwheat", "deep_cave_bat_wings"])


def build_boss_halls():
    """The throne dais of the old final room, cut out as a section (ADR the-final-room-is-stitched-around-one-boss-section):
    a 24 x 14 hall entered through one 6 m socket in a long wall, the Abyss Devourer standing between the way in and the
    pentagram, four pillars and a barrel. Its role is `boss` ONLY: the generator offers it to the final room and to
    nothing else. One scene per side the socket faces (sections are never rotated)."""
    for sock in (N, E, S, W):
        far = OPP[sock]
        horizontal = sock in (E, W)
        w, d = (14, 24) if horizontal else (24, 14)
        s = add(Section("boss_hall_%s" % DIR_NAME[far].lower(), w, d, ["boss"], tags=["hall"], weight=1.0))
        s.socket(sock)
        away = {N: (0, 1), S: (0, -1), E: (-1, 0), W: (1, 0)}[sock]   # from the socket towards the far end
        side = (1, 0) if not horizontal else (0, 1)                     # across the hall

        def at(across, along):
            return (side[0] * across + away[0] * along, side[1] * across + away[1] * along)
        # (across, along) with `along` measured from the middle of the hall towards the far wall
        s.pentagram(*at(0, 3.5))
        s.boss(*at(0, -0.5))
        for across, along in ((-9, 5), (9, 5), (-5, -4), (5, -4)):
            s.pillar(*at(across, along), 1.5)
        s.spot("barrel", *at(-10, -5))


def build_miniboss_dens():
    """The den of a miniboss room: an 18 x 12 hall entered through one 6 m socket in a long wall, the hard extra fight
    standing in its middle, four pillars and a barrel. Its role is `miniboss` ONLY: the generator offers it to miniboss
    rooms and to nothing else. One scene per side the socket faces (sections are never rotated)."""
    for sock in (N, E, S, W):
        far = OPP[sock]
        horizontal = sock in (E, W)
        w, d = (12, 18) if horizontal else (18, 12)
        s = add(Section("miniboss_den_%s" % DIR_NAME[far].lower(), w, d, ["miniboss"], tags=["den"], weight=1.0))
        s.socket(sock)
        away = {N: (0, 1), S: (0, -1), E: (-1, 0), W: (1, 0)}[sock]   # from the socket towards the far end
        side = (1, 0) if not horizontal else (0, 1)                     # across the den

        def at(across, along):
            return (side[0] * across + away[0] * along, side[1] * across + away[1] * along)
        s.miniboss(*at(0, 0.5))
        for across, along in ((-6, 2.5), (6, 2.5), (-6, -2.5), (6, -2.5)):
            s.pillar(*at(across, along), 1.5)
        s.spot("barrel", *at(-7, -4.5))


def write_only(prefix):
    """Writes the scenes whose name starts with `prefix` and touches nothing else."""
    chosen = [s for s in SECTIONS if s.name.startswith(prefix)]
    for s in chosen:
        (OUT / ("%s.tscn" % s.name)).write_text(s.tscn())
    print("wrote %s" % (", ".join(s.name for s in chosen) or "nothing: no section starts with '%s'" % prefix))


def write_sections():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.tscn"):
        old.unlink()
    for s in SECTIONS:
        (OUT / ("%s.tscn" % s.name)).write_text(s.tscn())
    names = sorted(s.name for s in SECTIONS)
    lines = ["[gd_resource type=\"Resource\" script_class=\"SectionLibrary\" format=3]", "",
             '[ext_resource type="Script" path="res://features/dungeon/data_types/section_library.gd" id="lib"]']
    for i, n in enumerate(names):
        lines.append('[ext_resource type="PackedScene" path="res://data/dungeon/sections/%s.tscn" id="s%d"]' % (n, i))
    lines += ["", "[resource]", 'script = ExtResource("lib")', "version = 7",
              "sections = Array[PackedScene]([%s])" % ", ".join('ExtResource("s%d")' % i for i in range(len(names)))]
    (ROOT / "data" / "dungeon" / "section_library.tres").write_text("\n".join(lines) + "\n")
    print("wrote %d sections" % len(SECTIONS))


def write_recipes():
    d = ROOT / "data" / "dungeon" / "recipes"
    d.mkdir(parents=True, exist_ok=True)
    head = ['[gd_resource type="Resource" script_class="RoomRecipe" format=3]', "",
            '[ext_resource type="Script" path="res://features/dungeon/data_types/room_recipe.gd" id="recipe"]',
            '[ext_resource type="Resource" path="res://data/dungeon/section_library.tres" id="lib"]',
            '[ext_resource type="Resource" path="res://data/dungeon/encounter_ramp.tres" id="ramp"]',
            '[ext_resource type="Resource" path="res://data/dungeon/props/prop_library.tres" id="props"]',
            '[ext_resource type="Resource" path="res://data/dungeon/generation_settings.tres" id="gen"]', "", "[resource]",
            'script = ExtResource("recipe")', 'library = ExtResource("lib")', 'ramp = ExtResource("ramp")',
            'props = ExtResource("props")', 'settings = ExtResource("gen")']
    (d / "miniboss_room.tres").write_text("\n".join(head + ['display_name = "Miniboss room"', ""]))
    (d / "perk_room.tres").write_text("\n".join(head + ['display_name = "Perk room"', ""]))
    print("wrote 2 recipes")


if __name__ == "__main__":
    build_sections()
    build_shop_chambers()
    build_boss_halls()
    build_miniboss_dens()
    if len(sys.argv) == 3 and sys.argv[1] == "--only":
        write_only(sys.argv[2])
    elif len(sys.argv) == 1:
        write_sections()
        write_recipes()
    else:
        sys.exit("usage: build_sections.py [--only <start of the names>]")
