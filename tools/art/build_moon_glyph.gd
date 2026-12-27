extends SceneTree
## Builds the moon glyph of a card's Moonlight cost in its rules text ("(moon)2: Draw 2 cards"; PRD new-moonlight-meter
## FR-22): assets/art/ui/moon_glyph.png, the MoonIcon crescent in white with a dark outline, so the card view can tint it
## lit or grey with [img color=...]. Replace the PNG with final art, no code change needed.
## Run: $GODOT --headless --path . -s tools/art/build_moon_glyph.gd   (then --import so Godot picks the PNG up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")
const PATH := "res://assets/art/ui/moon_glyph.png"
const PX := 64
const OUTLINE := Color(0.05, 0.03, 0.08)


func _init() -> void:
	var canvas := Canvas.new(128, 4)
	var pts := PackedVector2Array()
	# The crescent in unit space, a little inset so the outline fits.
	for p: Vector2 in MoonIcon.crescent():
		pts.append(Vector2(64, 64) + (p - Vector2(0.5, 0.5)) * 112.0)
	canvas.fill(pts, Color.WHITE, 6.0, OUTLINE)
	var image: Image = canvas.finish()
	image.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	var error: Error = Ownership.new().save_png(image, PATH)
	print("%s: %s" % [PATH, "ok" if error == OK else error_string(error)])
	quit()
