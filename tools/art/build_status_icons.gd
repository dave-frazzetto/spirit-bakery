extends SceneTree
## Builds the placeholder status badge icons in assets/art/statuses/ (one PNG per status id of data/statuses): the
## coloured orb the combat view used to draw in code (a filled disc, a dark rim and a small white glint), one colour
## per status. Real art replaces a PNG file by file; the status's `icon` points at it.
## Existing files are kept (real art may have replaced them); pass `-- --force` to redraw them all.
## Run: $GODOT --headless --path . -s tools/art/build_status_icons.gd   (then --import so Godot picks the PNGs up)

const OUT_DIR := "res://assets/art/statuses/"
const SIZE := 128
const SUPERSAMPLE := 4
const Canvas := preload("res://tools/art/icon_canvas.gd")

## Rim and glint of the old placeholder orb (CombatIcon.Shape.ORB), in 128-unit space.
const RIM := Color(0.05, 0.03, 0.08, 0.9)
const GLINT := Color(1, 1, 1, 0.55)

## status id -> orb colour.
const COLORS := {
	"frail": Color(0.7, 0.6, 0.85),
	"poison": Color(0.45, 0.8, 0.3),
	"bleed": Color(0.78, 0.12, 0.2),
	"sleep": Color(0.55, 0.55, 0.95),
	"tempted": Color(0.95, 0.55, 0.85),
	"craving": Color(0.95, 0.4, 0.6),
	"rally": Color(0.9, 0.5, 0.3),
	"recoil": Color(0.55, 0.78, 0.95),
	"moonlight": Color(0.68, 0.82, 1.0),
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var force: bool = OS.get_cmdline_user_args().has("--force")
	for id: String in COLORS:
		var path: String = OUT_DIR + id + ".png"
		if FileAccess.file_exists(path) and not force:
			print("%s: kept" % path)
			continue
		var image: Image = _draw_orb(COLORS[id])
		var error: Error = image.save_png(path)
		print("%s: %s" % [path, "ok" if error == OK else error_string(error)])
	quit()


func _draw_orb(color: Color) -> Image:
	var c := Canvas.new(SIZE, SUPERSAMPLE)
	var centre := Vector2(64, 64)
	# The placeholder drew a disc of radius 0.44 with a rim 0.07 wide centred on its edge.
	c.fill(Canvas.circle(centre, 0.44 * SIZE + 0.035 * SIZE), RIM)
	c.fill(Canvas.circle(centre, 0.44 * SIZE - 0.035 * SIZE), color)
	c.fill(Canvas.circle(Vector2(0.36, 0.34) * SIZE, 0.12 * SIZE), GLINT)
	return c.finish()
