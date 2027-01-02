extends SceneTree
## Draws the stand-in glows of the dungeon (Trello #130): strips of see-through halos and floor pools in two or three hard steps
## of one palette ramp, at 32 pixels per metre, into assets/art/dungeon/glow/. A finished drawing is saved in
## assets/art/dungeon/glow/ and set on the [GlowLook] in data/dungeon/scenery/glows/.
##   $GODOT --headless --path . -s tools/art/build_glows.gd   (then --import)

const Ownership := preload("res://tools/art/art_ownership.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")
const OUT := "res://assets/art/dungeon/glow/"
const FRAMES := 4
## From the edge to the middle: how far each step reaches (share of the glow) and its opacity.
const HALO_STEPS: Array[Vector2] = [Vector2(1.0, 0.13), Vector2(0.7, 0.24), Vector2(0.42, 0.34)]
## A pool is fainter and flatter: the lower part of its halo lies over it.
const POOL_STEPS: Array[Vector2] = [Vector2(1.0, 0.08), Vector2(0.62, 0.15)]
## The shades of each ramp from the edge to the middle. The lighter greens have so much red that they shine yellow.
const SHADES: Dictionary[String, Array] = {
	"Moonlight yellow": ["shadow", "shadow", "base"],
	"Obi blue": ["shadow", "base", "base"],
	"Green": ["shadow", "shadow", "shadow"],
}

## name, ramp, solid middle (half its size in pixels, for a gate), reach of the halo, reach of the pool (0 = none),
## flame (a restless edge) or not. Reach is that of the largest frame, in pixels.
const GLOWS: Array[Array] = [
	["lantern", "Moonlight yellow", Vector2.ZERO, 22, 34, true],
	["candles", "Moonlight yellow", Vector2.ZERO, 20, 28, true],
	["campfire", "Moonlight yellow", Vector2.ZERO, 46, 72, true],
	["gate", "Moonlight yellow", Vector2(12, 14), 40, 0, false],
	["pentagram", "Moonlight yellow", Vector2.ZERO, 0, 78, false],
	["way_home", "Moonlight yellow", Vector2.ZERO, 0, 48, false],
	["soul_flames", "Obi blue", Vector2.ZERO, 24, 32, true],
	["cauldron", "Green", Vector2.ZERO, 44, 60, false],
]

var _palette := ArtPalette.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for glow: Array in GLOWS:
		if glow[3] > 0:
			_strip(glow, glow[3], HALO_STEPS, "%s_halo" % glow[0])
		if glow[4] > 0:
			_strip(glow, glow[4], POOL_STEPS, "%s_pool" % glow[0])
	print("BUILD_GLOWS_DONE")
	quit()


func _strip(glow: Array, reach: int, steps: Array[Vector2], file: String) -> void:
	var middle: Vector2 = glow[2]
	var half := Vector2i(middle) + Vector2i(reach, reach)
	var image := Image.create_empty(half.x * 2 * FRAMES, half.y * 2, false, Image.FORMAT_RGBA8)
	for frame: int in FRAMES:
		# The largest frame touches the edge; each smaller one is a pixel less all round.
		var wide: float = reach - 1 - (FRAMES - 1 - frame)
		for y: int in half.y * 2:
			for x: int in half.x * 2:
				var at := Vector2(x + 0.5, y + 0.5) - Vector2(half)
				var away: float = (at.abs() - middle).max(Vector2.ZERO).length()
				if glow[5]:
					# A flame's edge: a few soft bulges that sit elsewhere in every frame.
					away += (1.0 + sin(at.angle() * 5.0 + frame * 2.1)) * 0.5
				for step: int in range(steps.size() - 1, -1, -1):
					if away <= wide * steps[step].x:
						var colour: Color = _palette.named("%s %s" % [glow[1], SHADES[glow[1]][step]])
						colour.a = steps[step].y
						image.set_pixel(frame * half.x * 2 + x, y, colour)
						break
	var error: Error = Ownership.new().save_png(image, OUT + file + ".png")
	print("%s: %s" % [file, "ok %s" % image.get_size() if error == OK else error_string(error)])
