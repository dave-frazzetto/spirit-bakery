extends SceneTree
## Builds the jinxed pastry overlay (PRD pastry-time-timing-bar): assets/art/ui/jinx_wisp.png, a small curl of red
## smoke that [ItemIcon] draws over any pastry icon when [member ItemIcon.jinxed] is on. One shared overlay, no art per
## pastry. Replace the PNG with final art, no code change needed.
## Run: $GODOT --headless --path . -s tools/art/build_jinx_wisp.gd   (then --import so Godot picks the PNG up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")
const PATH := "res://assets/art/ui/jinx_wisp.png"
const PX := 96


func _init() -> void:
	# Red is the colour of the parasite and of the jinx.
	var palette := ArtPalette.new()
	var outline: Color = palette.named("Parasite red dark")
	var dark: Color = palette.named("Parasite red shadow")
	var light: Color = palette.named("Parasite red base")
	var canvas := Canvas.new(128, 4)
	# Two ribbons of smoke winding up from the bottom left, each curling over at its tip. No round puffs: in red they
	# read as cherries on a pastry.
	var ribbons: Array[Array] = [
		[_ribbon(Vector2(42, 118), 9.0, Vector2(60, 50), 17.0), 8.5],
		[_ribbon(Vector2(76, 122), -8.0, Vector2(96, 62), 12.0), 6.5]]
	for ribbon: Array in ribbons:
		_draw_ribbon(canvas, ribbon[0], float(ribbon[1]) + 3.5, outline)
		_draw_ribbon(canvas, ribbon[0], ribbon[1], dark)
		_draw_ribbon(canvas, ribbon[0], float(ribbon[1]) * 0.42, light)
	var image: Image = canvas.finish()
	image.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	var error: Error = Ownership.new().save_png(image, PATH)
	print("%s: %s" % [PATH, "ok" if error == OK else error_string(error)])
	quit()


## A wavy line from [param foot] up (swinging [param swing] px sideways), then a spiral of radius
## [param curl] around [param eye].
func _ribbon(foot: Vector2, swing: float, eye: Vector2, curl: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var start: Vector2 = eye + Vector2.LEFT * curl
	for i: int in 16:
		var t: float = i / 16.0
		points.append(Vector2(lerpf(foot.x, start.x, t * t * (3.0 - 2.0 * t)) + sin(t * TAU) * swing, lerpf(foot.y, start.y, t)))
	for i: int in 25:
		var t: float = i / 24.0
		points.append(eye + Vector2.from_angle(PI + t * TAU * 1.15) * curl * (1.0 - 0.72 * t))
	return points


## The line as a ribbon: thin at the foot, [param width] in the middle, thin again at the tip.
func _draw_ribbon(canvas: Canvas, points: PackedVector2Array, width: float, color: Color) -> void:
	for i: int in points.size() - 1:
		var t: float = float(i) / float(points.size() - 1)
		canvas.fill(Canvas.capsule(points[i], points[i + 1], width * (0.35 + 0.65 * sin(PI * clampf(t * 0.8 + 0.12, 0.0, 1.0)))), color)
