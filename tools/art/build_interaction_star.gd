extends SceneTree
## Draws the game's files of the "you can use this" star from the owner's exact pixels in
## concept_art/interaction_star/interaction_star.txt (ADR `usable-things-carry-one-white-star-that-flashes-now-and-then`), into
## assets/art/world/.
##   $GODOT --headless --path . -s tools/art/build_interaction_star.gd   (then --import)

const Ownership := preload("res://tools/art/art_ownership.gd")
const ArtPalette := preload("res://tools/art/art_palette.gd")
const SOURCE := "res://concept_art/interaction_star/interaction_star.txt"
const OUT := "res://assets/art/world/interaction_star_%s.png"
## The same pictures beside the text, to look at.
const REFERENCE := "res://concept_art/interaction_star/interaction_star_%s.png"
## Character -> palette name and opacity.
const COLOURS: Dictionary[String, Array] = {
	"W": ["Witch white light", 1.0],
	"v": ["Witch purple light", 1.0],
	"p": ["Witch purple dark", 1.0],
	"1": ["Witch purple light", 0.30],
	"2": ["Witch purple light", 0.75],
}


func _init() -> void:
	var drawings: Dictionary[String, PackedStringArray] = {}
	var piece: String = ""
	for line: String in FileAccess.get_file_as_string(SOURCE).split("\n"):
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.contains(" "):
			piece = line.get_slice(" ", 0)
			drawings[piece] = PackedStringArray()
		else:
			drawings[piece].append(line)
	var palette := ArtPalette.new()
	var failed: bool = drawings.is_empty()
	for id: String in drawings:
		var rows: PackedStringArray = drawings[id]
		var image := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y: int in rows.size():
			for x: int in rows[y].length():
				if COLOURS.has(rows[y][x]):
					var ink: Array = COLOURS[rows[y][x]]
					image.set_pixel(x, y, Color(palette.named(ink[0]), ink[1]))
		var error: Error = Ownership.new().save_png(image, OUT % id)
		image.save_png(ProjectSettings.globalize_path(REFERENCE % id))
		failed = failed or error != OK
		print("%s: %s" % [id, "ok %s" % image.get_size() if error == OK else error_string(error)])
	print("BUILD_INTERACTION_STAR_FAILED" if failed else "BUILD_INTERACTION_STAR_DONE")
	quit(1 if failed else 0)
