extends SceneTree
## Builds the jinxed pastry overlay (PRD pastry-time-timing-bar): assets/art/ui/jinx_wisp.png, a small curl of green
## smoke that [ItemIcon] draws over any pastry icon when [member ItemIcon.jinxed] is on. One shared overlay, no art per
## pastry. Replace the PNG with final art, no code change needed.
## Run: $GODOT --headless --path . -s tools/art/build_jinx_wisp.gd   (then --import so Godot picks the PNG up)

const Canvas := preload("res://tools/art/icon_canvas.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")
const PATH := "res://assets/art/ui/jinx_wisp.png"
const PX := 96


func _init() -> void:
	# Green is the colour of bad things (the enemies' ramp).
	var palette := ArtPalette.new()
	var outline: Color = palette.named("Parasite green dark")
	var dark: Color = palette.named("Parasite green shadow")
	var light: Color = palette.named("Parasite green base")
	var canvas := Canvas.new(128, 4)
	# Three puffs rising from the bottom left, then a curling tail to the top right.
	var puffs: Array[Array] = [[Vector2(34, 100), 20.0], [Vector2(56, 80), 17.0], [Vector2(46, 58), 14.0]]
	for puff: Array in puffs:
		canvas.fill(Canvas.circle(puff[0], puff[1]), dark, 5.0, outline)
	var tail := PackedVector2Array()
	for i: int in 25:
		var t: float = i / 24.0
		var a: float = PI * 0.9 + t * PI * 1.7
		var r: float = lerpf(18.0, 8.0, t)
		tail.append(Vector2(70, 38) + Vector2(cos(a), sin(a)) * r + Vector2(t * 24.0, -t * 12.0))
	for band: PackedVector2Array in Canvas.polyline_band(tail, 9.0):
		canvas.fill(band, dark, 4.0, outline)
	for band: PackedVector2Array in Canvas.polyline_band(tail, 9.0):
		canvas.fill(band, dark)
	for puff: Array in puffs:
		canvas.fill(Canvas.circle(puff[0], puff[1]), dark)
		canvas.fill(Canvas.circle(puff[0] + Vector2(-puff[1] * 0.3, -puff[1] * 0.3), puff[1] * 0.45), light)
	var image: Image = canvas.finish()
	image.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	var error: Error = image.save_png(PATH)
	print("%s: %s" % [PATH, "ok" if error == OK else error_string(error)])
	quit()
