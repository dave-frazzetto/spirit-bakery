extends SceneTree
## Checks many scenery drawings at once, before or after they are installed: only palette colours, no half-covered pixels,
## only the muted ramps (.claude/rules/art.md) but for the vivid accents listed here, the size its resource asks for, and for an
## infected drawing that it is its clean one with nothing but red laid over it. It changes nothing.
##   $GODOT --headless --path . -s tools/art/check_scenery.gd -- <PNG or folder> [...]
## Good only when it ends with SCENERY_CHECK_PASSED. "LOOK" lines are hints, they fail nothing.

const ArtPalette := preload("res://tools/art/art_palette.gd")
const Files := preload("res://tools/art/scenery/drawing_files.gd")
const MUTED: PackedStringArray = ["Earth", "Moss", "Dungeon cold", "Bakery warm", "Neutral"]
## The vivid ramps a drawing may use besides, by a part of its name. Add a line only for a flame, magic, food, danger or a
## character, as the art rules say.
const ACCENTS: Dictionary[String, Array] = {
	"gate_open": ["Moonlight yellow"],
	"lantern": ["Moonlight yellow"],
	"candle": ["Moonlight yellow"],
	"campfire": ["Moonlight yellow"],
	"bell": ["Moonlight yellow"],
	"light_shaft": ["Moonlight yellow"],
	"nest": ["Moonlight yellow", "Witch white"],
	"egg": ["Witch white"],
	"shiny": ["Moonlight yellow"],
	"dead_bird": ["Moonlight yellow", "Witch white"],
	"bone": ["Witch white"],
	"soul_flame": ["Obi blue", "Witch white"],
	"mushroom": ["Obi blue", "Witch white"],
	"cauldron": ["Green"],
	"altar": ["Parasite red"],
	"well": ["Parasite red"],
	"offering": ["Link pink", "Moonlight yellow", "Witch white"],
	"bush": ["Obi blue", "Link pink", "Witch purple"],
	"tea": ["Link pink", "Moonlight yellow", "Witch white"],
	"pastries": ["Link pink", "Moonlight yellow", "Witch white"],
	"spirit": ["Witch purple", "Witch white"],
	"pentagram": ["Parasite red", "Moonlight yellow"],
	"growth": ["Parasite red", "Moonlight yellow"],
	"parasite_eye": ["Parasite red", "Moonlight yellow"],
}
const INFECTED := "_infected_"
## The parasite's own colours: its red and the eye.
const PARASITE: PackedStringArray = ["Parasite red", "Moonlight yellow"]
## See-through steps are what these folders are for.
const SEE_THROUGH: PackedStringArray = ["shadows", "glow"]
## Share of the clean drawing's pixels under the red: light, heavy (least, most).
const RED_SHARE: Array[Vector2] = [Vector2(0.02, 0.35), Vector2(0.1, 0.85)]
const DATA_DIR := "res://data/dungeon"

var _palette := ArtPalette.new()
var _shades: Dictionary[int, Dictionary] = _palette.shades()
## Drawing's name -> the size its SceneryArt gives.
var _sizes: Dictionary[String, Vector2i] = {}
## Names of the drawings the witch can use, and gates (SceneryArt.usable): the parasite never touches them.
var _usable: Dictionary[String, bool] = {}


func _init() -> void:
	var files: PackedStringArray = Files.pngs(OS.get_cmdline_user_args())
	_read_sizes(DATA_DIR)
	var failed: int = 0
	for file: String in files:
		var problems: PackedStringArray = _check(file)
		failed += 0 if problems.is_empty() else 1
		print("%s %s" % ["ok    " if problems.is_empty() else "WRONG ", file])
		for problem: String in problems:
			print("         " + problem)
	var passed: bool = failed == 0 and not files.is_empty()
	print("%s: %d drawings, %d wrong" % ["SCENERY_CHECK_PASSED" if passed else "SCENERY_CHECK_FAILED", files.size(), failed])
	quit(0 if passed else 1)


func _check(file: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	var id: String = file.get_file().get_basename()
	var image: Image = _load(file)
	if image == null:
		return ["cannot read it (a Git LFS pointer? run `git lfs pull`)"]
	var infected: bool = INFECTED in id
	var allowed: PackedStringArray = MUTED + (PARASITE if infected else PackedStringArray())
	for part: String in ACCENTS:
		if part in id:
			allowed.append_array(PackedStringArray(ACCENTS[part]))
	var foreign: int = 0
	var soft: int = 0
	var vivid: Dictionary[String, int] = {}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			if pixel.a8 == 0:
				continue
			soft += 1 if pixel.a8 < 255 else 0
			var ramp: String = _ramp(pixel)
			if ramp.is_empty():
				foreign += 1
			elif not ramp in allowed:
				vivid[ramp] = vivid.get(ramp, 0) + 1
	if foreign > 0:
		problems.append("%d pixels outside the palette" % foreign)
	if soft > 0 and not file.get_base_dir().get_file() in SEE_THROUGH:
		problems.append("%d half-covered pixels" % soft)
	for ramp: String in vivid:
		problems.append("%d pixels of %s: scenery wears the muted ramps (exceptions: ACCENTS in check_scenery.gd)" % [vivid[ramp], ramp])
	var clean_id: String = id.get_slice(INFECTED, 0)
	if _sizes.has(clean_id) and _sizes[clean_id] != image.get_size():
		problems.append("%s, its resource says %s" % [image.get_size(), _sizes[clean_id]])
	if infected and _usable.has(clean_id):
		problems.append("the witch can use it (SceneryArt.usable): no infected drawings")
	if infected:
		problems.append_array(_check_red(file, image, clean_id))
	elif image.get_used_rect().size == Vector2i.ZERO:
		problems.append("empty")
	return problems


## The infected drawing against its clean one, which lies beside it.
func _check_red(file: String, image: Image, clean_id: String) -> PackedStringArray:
	var clean_file: String = file.get_base_dir().path_join(clean_id + ".png")
	var clean: Image = _load(clean_file) if FileAccess.file_exists(clean_file) else null
	if clean == null:
		return ["no clean drawing %s.png beside it" % clean_id]
	if clean.get_size() != image.get_size():
		return ["%s, the clean one is %s" % [image.get_size(), clean.get_size()]]
	var solid: int = 0
	var red: int = 0
	var changed: int = 0
	for y: int in image.get_height():
		for x: int in image.get_width():
			var before: Color = clean.get_pixel(x, y)
			var after: Color = image.get_pixel(x, y)
			solid += 1 if before.a8 > 0 else 0
			if before.to_rgba32() == after.to_rgba32() or (before.a8 == 0 and after.a8 == 0):
				continue
			var ramp: String = _ramp(after)
			# The eye's outline and slit are the dark neutral.
			var is_parasite: bool = after.a8 == 255 and (ramp in PARASITE or (ramp == "Neutral" and _shades[after.to_rgba32() >> 8].shade == 0))
			changed += 0 if is_parasite else 1
			red += 1 if is_parasite and before.a8 > 0 else 0
	var problems: PackedStringArray = []
	if changed > 0:
		problems.append("%d pixels differ from the clean drawing without being the parasite's" % changed)
	var level: int = clampi(int(file.get_file().get_basename().get_slice(INFECTED, 1)), 1, 2)
	var share: float = float(red) / maxi(solid, 1)
	if share < RED_SHARE[level - 1].x or share > RED_SHARE[level - 1].y:
		print("LOOK   %s: %d%% of it is red" % [file.get_file(), roundi(share * 100)])
	return problems


func _ramp(pixel: Color) -> String:
	return _shades.get(pixel.to_rgba32() >> 8, {}).get("ramp", "")


## Read as text: a check needs no scripts of the game.
func _read_sizes(dir: String) -> void:
	var size := RegEx.create_from_string("(?m)^size_px = Vector2i\\((\\d+), (\\d+)\\)")
	var texture := RegEx.create_from_string("path=\"res://assets/art/[^\"]*/([\\w-]+)\\.png\" id=\"([^\"]+)\"")
	var slot := RegEx.create_from_string("(?m)^texture = ExtResource\\(\"([^\"]+)\"\\)")
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() != "tres":
			continue
		var text: String = FileAccess.get_file_as_string(dir.path_join(file))
		var found: RegExMatch = size.search(text)
		var used: RegExMatch = slot.search(text)
		if found == null or used == null:
			continue
		for picture: RegExMatch in texture.search_all(text):
			if picture.get_string(2) == used.get_string(1):
				_sizes[picture.get_string(1)] = Vector2i(int(found.get_string(1)), int(found.get_string(2)))
				if text.contains("\nusable = true"):
					_usable[picture.get_string(1)] = true
	for folder: String in DirAccess.get_directories_at(dir):
		_read_sizes(dir.path_join(folder))


func _load(path: String) -> Image:
	var image: Image = Image.load_from_file(path)
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
	return image
