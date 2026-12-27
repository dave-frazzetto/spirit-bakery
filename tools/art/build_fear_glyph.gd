extends SceneTree
## Builds the ghost glyph of Oni's Fear (the meter's icon and the cost in a card's rules text, "(ghost)2: ..."):
## assets/art/ui/fear_glyph.png, white with a dark outline from the project palette so a view can tint it.
## Run: $GODOT --headless --path . -s tools/art/build_fear_glyph.gd   (then --import so Godot picks the PNG up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")
const PATH := "res://assets/art/ui/fear_glyph.png"
const PX := 64


func _init() -> void:
	var palette := ArtPalette.new()
	var body: Color = palette.named("Witch white light")
	var line: Color = palette.named("Neutral dark")
	var canvas := Canvas.new(128, 4)
	canvas.fill(Canvas.ghost(Vector2(64, 64), 108.0), body, 7.0, line)
	for x: float in [49.0, 79.0]:
		canvas.fill(Canvas.ellipse(Vector2(x, 52), Vector2(8.0, 12.0)), line)
	var image: Image = canvas.finish()
	image.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	Canvas.snap(image, [body, line])
	var error: Error = Ownership.new().save_png(image, PATH)
	print("%s: %s" % [PATH, "ok" if error == OK else error_string(error)])
	quit()
