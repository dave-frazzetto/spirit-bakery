extends SceneTree
## A picture to judge drawings by: each piece beside the witch and an enemy, standing on one line, four times enlarged (as
## large as concept_art/dungeon/pieces.png), with all of them again at true size in the top left corner. Infected
## drawings follow their clean one. It writes only the picture.
##   $GODOT --headless --path . -s tools/art/scenery/contact_sheet.gd -- <picture.png> <PNG or folder> [...]
##       [--concept=<pieces.png>:<x>,<y>,<width>,<height>] [--zoom=4] [--ground=Bakery warm dark]
## `--concept` puts that part of a concept picture under the pieces. Good only when it ends with CONTACT_SHEET_DONE.

const ArtPalette := preload("res://tools/art/art_palette.gd")
const Files := preload("res://tools/art/scenery/drawing_files.gd")
const WITCH := "res://assets/art/characters/witch/frames/idle_front.png"
const WITCH_FRAME := Vector2i(24, 32)
const ENEMY := "res://assets/art/enemies/strange_creature/strange_creature.png"
const CONCEPT_ZOOM := 4
const GAP := 8
const MAX_WIDTH := 480


func _init() -> void:
	var pictures: Array[Image] = [_load(WITCH).get_region(Rect2i(Vector2i.ZERO, WITCH_FRAME)), _load(ENEMY)]
	var paths: PackedStringArray = []
	var concepts: Array[Image] = []
	var zoom: int = CONCEPT_ZOOM
	var ground: String = "Neutral shadow"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--concept="):
			var cut: PackedStringArray = arg.trim_prefix("--concept=").rsplit(":", true, 1)
			var area: PackedStringArray = cut[1].split(",")
			concepts.append(_load(cut[0]).get_region(Rect2i(int(area[0]), int(area[1]), int(area[2]), int(area[3]))))
		elif arg.begins_with("--zoom="):
			zoom = maxi(int(arg.trim_prefix("--zoom=")), 1)
		elif arg.begins_with("--ground="):
			ground = arg.trim_prefix("--ground=")
		else:
			paths.append(arg)
	var files: PackedStringArray = Files.pngs(paths.slice(1))
	if files.is_empty():
		printerr("CONTACT_SHEET_REFUSED: give the picture to write and at least one PNG or folder that holds some")
		quit(1)
		return
	for file: String in files:
		pictures.append(_load(file))
	var fill: Color = ArtPalette.new().named(ground)
	var row: Image = _rows(pictures, fill)
	var large: Image = row.duplicate()
	large.resize(row.get_width() * zoom, row.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	var size := Vector2i(large.get_width(), row.get_height() + large.get_height())
	for concept: Image in concepts:
		if zoom != CONCEPT_ZOOM:
			concept.resize(concept.get_width() * zoom / CONCEPT_ZOOM, concept.get_height() * zoom / CONCEPT_ZOOM,
					Image.INTERPOLATE_NEAREST)
		size = Vector2i(maxi(size.x, concept.get_width()), size.y + concept.get_height())
	var sheet := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	sheet.fill(fill)
	var y: int = 0
	for part: Image in [row, large] + concepts:
		sheet.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(0, y))
		y += part.get_height()
	if sheet.save_png(Files.absolute(paths[0])) == OK:
		print("CONTACT_SHEET_DONE %d drawings" % files.size())
		quit(0)
	else:
		printerr("CONTACT_SHEET_REFUSED: cannot write %s" % paths[0])
		quit(1)


## The pictures side by side on a dark line, a new row where one is full.
func _rows(pictures: Array[Image], fill: Color) -> Image:
	var rows: Array[Array] = [[]]
	var x: int = GAP
	var width: int = 0
	for picture: Image in pictures:
		if x + picture.get_width() + GAP > MAX_WIDTH and not rows[-1].is_empty():
			rows.append([])
			x = GAP
		rows[-1].append(picture)
		x += picture.get_width() + GAP
		width = maxi(width, x)
	var heights: PackedInt32Array = []
	var height: int = 0
	for row: Array in rows:
		var tallest: int = 0
		for picture: Image in row:
			tallest = maxi(tallest, picture.get_height())
		heights.append(tallest + 2 * GAP)
		height += tallest + 2 * GAP
	var out := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	out.fill(fill)
	var line: Color = ArtPalette.new().named("Neutral dark")
	var foot: int = 0
	for i: int in rows.size():
		foot += heights[i]
		out.fill_rect(Rect2i(0, foot - GAP, width, 1), line)
		x = GAP
		for picture: Image in rows[i]:
			out.blend_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(x, foot - GAP - picture.get_height()))
			x += picture.get_width() + GAP
	return out


func _load(path: String) -> Image:
	var image: Image = Image.load_from_file(Files.absolute(path))
	image.convert(Image.FORMAT_RGBA8)
	return image
