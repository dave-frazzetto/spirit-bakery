extends SceneTree
## Lists all the game's art: every drawing under assets/art and every place still shown as a labelled box, each as
## missing, Claude's or the owner's (tools/art/claude_art.txt, see art_ownership.gd), with its size, the file to save
## and where it is set.
##   $GODOT --headless --path . -s tools/art/art_report.gd [-- --missing] [--palette]
## `--missing` lists what the owner has not drawn: the missing and Claude's. Under the table it warns about a drawing
## of another size than expected, colours outside the palette (older art outside the dungeon and the characters is
## summed per folder; `--palette` lists its files) and an import that would blur pixel art.
## The dungeon's scenery is read from the biomes (data/dungeon/biomes): every slot of each, an empty one too; a piece that
## several biomes share is listed once, with all their names. `INFECTED` drawings (clean piece's name + _infected_1 / _2) are
## listed for the groups that have them, never for a piece
## the witch can use (`SceneryArt.usable`). Boxes made by code (gathering spots, the well, the features of perk rooms) are
## built once and read; the guests of the shop are not listed.

const Palette := preload("res://tools/art/art_palette.gd")
const Ownership := preload("res://tools/art/art_ownership.gd")
const PIXELS_PER_METRE := 32
const ART_ROOT := "res://assets/art/dungeon"
const BIOME_DIR := "res://data/dungeon/biomes"
## Property of a biome that holds drawings (straight, or in a set) -> their group, their folder of assets/art/dungeon and
## whether they have infected drawings.
const BIOME_ART: Dictionary[StringName, Array] = {
	&"gates": ["gate", "gates", false],
	&"floor_tiles": ["floor", "floor", false],
	&"inner_walls": ["wall", "walls", true],
	&"clusters": ["cluster", "clusters", false],
	&"tall_grass": ["cluster", "clusters", true],
	&"birds_left": ["bird", "birds", false],
	&"birds_right": ["bird", "birds", false],
	&"huge_left": ["huge creature", "birds", false],
	&"huge_right": ["huge creature", "birds", false],
	&"growths_flat": ["growth", "growths", false],
	&"growths_standing": ["growth", "growths", false],
}
## Flying creatures -> the property that is 0 in a biome without any, which has no use for their drawings.
const FLYING: Dictionary[StringName, StringName] = {&"birds_left": &"bird_count", &"birds_right": &"bird_count",
		&"huge_left": &"huge_every_seconds", &"huge_right": &"huge_every_seconds"}
const INFECTED: Array[StringName] = [&"infected_1", &"infected_2"]
const GLOW_DIR := "res://data/dungeon/scenery/glows"
const PROP_LIBRARY := "res://data/dungeon/props/prop_library.tres"
## The effects on the platform: resource, and its properties that hold a strip or an array of strips.
const EFFECTS: Dictionary[String, Array] = {
	"res://data/combat/cast_settings.tres": [&"ward_strip", &"ward_spark_strip", &"tier_glow_textures", &"flame_strip", &"firework_strips"],
	"res://data/dungeon/gather_fx_settings.tres": [&"bush:bolt_strip", &"bush:particle_strip", &"tree:bolt_strip",
			&"tree:particle_strip", &"barrel:particle_strip", &"poof_strip"],
}
const ENEMY_DIR := "res://data/enemies"
## The block an enemy is drawn on, in metres, before its `sprite_scale`.
const ENEMY_BLOCK := Vector2(0.8, 1.0)
## Data with one picture each: folder -> the property that holds it (and the folder of assets/art it goes in).
const ICON_DATA: Dictionary[String, Array] = {
	"res://data/ingredients": [&"icon", "ingredients"],
	"res://data/recipes": [&"icon", "pastries"],
	"res://data/drinks": [&"icon", "drinks"],
	"res://data/statuses": [&"icon", "statuses"],
	"res://data/familiars": [&"portrait", "familiars"],
}
## The size every drawing of a folder of assets/art has (a portrait is 64x80, wherever it is).
const FOLDER_SIZES: Dictionary[String, Vector2i] = {
	"ingredients": Vector2i(128, 128), "pastries": Vector2i(128, 128), "drinks": Vector2i(128, 128),
	"statuses": Vector2i(128, 128), "portraits": Vector2i(64, 80),
}
const PORTRAIT_SIZE := Vector2i(64, 80)
const CHARACTER_FRAME := Vector2i(24, 32)
const DIALOGUE_DIR := "res://features/dialogue/characters"
const BILLBOARD := "res://core/world/placeholder_billboard.tscn"
const SPOT := "res://features/dungeon/world/gathering_spot.tscn"
const SPOT_SCRIPT := "res://features/dungeon/world/gathering_spot.gd"
const SPOT_KEYS: Array[StringName] = [&"label_text", &"block_size", &"color", &"decoration"]
const SUPPLY_SCRIPT := "res://features/dungeon/world/recipe_supply_spots.gd"
const CENTREPIECE := "res://features/dungeon/world/centrepiece.gd"
const MAP_NODE := "res://features/dungeon/data_types/map_node_data.gd"
const WELL := "res://features/dungeon/world/sacrificial_well.gd"
const PENTAGRAM := "res://features/dungeon/world/pentagram.gd"
const WAY_HOME := "res://data/dungeon/scenery/shared/pentagram_way_home.tres"
const BOSS_SUMMON := "res://data/dungeon/boss_summon.tres"
const SCENE_DIRS: PackedStringArray = ["res://core", "res://features", "res://data"]
const REFERENCE_DIRS: PackedStringArray = ["res://core", "res://features", "res://data"]
## Pixel art, shown sharp: warned about one by one, and about its import.
const PIXEL_ART: PackedStringArray = ["dungeon/", "enemies/", "characters/"]
const HEADER: PackedStringArray = ["GROUP", "PIECE", "SIZE PX", "STATUS", "FILE TO SAVE", "SET ON (resource : property)"]

var _rows: Array[PackedStringArray] = []
var _warnings: PackedStringArray = []
var _palette := Palette.new()
var _art := Ownership.new()
var _counts: Dictionary[String, int] = {"missing": 0, "Claude": 0, "owner": 0}
var _missing_only: bool = false
var _list_palette: bool = false
## Files under assets/art that already have a row.
var _listed_files: Dictionary[String, bool] = {}
## Looks of gathering spots that already have a row.
var _spots: Dictionary[String, bool] = {}
## Files already checked for colours and import.
var _checked: Dictionary[String, bool] = {}
## Folder of older art -> its files with colours outside the palette.
var _old_palette: Dictionary[String, PackedStringArray] = {}


func _initialize() -> void:
	# Deferred, so the project's autoloads exist by the time the resources (and their scripts) are loaded.
	_report.call_deferred()


func _report() -> void:
	_missing_only = "--missing" in OS.get_cmdline_user_args()
	_list_palette = "--palette" in OS.get_cmdline_user_args()
	var files: PackedStringArray = _files_under(Ownership.ROOT, ["png", "pxo"])
	for file: String in files:
		if _art.is_lfs_pointer(_art.relative(file)):
			printerr("ART_REPORT_STOPPED: %s: %s" % [file, Ownership.LFS_HELP])
			quit(1)
			return
	_add_biomes()
	_add_glows()
	_add_props()
	_add_features()
	_add_effects()
	_add_enemies()
	_add_icons()
	_add_portraits()
	_add_billboards()
	_add_other_files(files)
	for lost: String in _art.gone():
		_warnings.append("%s: listed in %s but gone" % [lost, Ownership.LIST_PATH])
	_print_table()
	# What was built for the report goes before the program does.
	await process_frame
	await process_frame
	quit(0)


## The scenery of all biomes: resource by resource, each once.
func _add_biomes() -> void:
	# Group -> piece's path -> [the piece, the names of its biomes]; an empty slot has no piece.
	var found: Dictionary[String, Dictionary] = {}
	var files: PackedStringArray = _files_under(BIOME_DIR, ["tres"])
	for file: String in files:
		var biome: Resource = _load(file)
		# Their abyss looks lie in the same folder.
		if biome == null or not _is_a(biome, &"DungeonBiome"):
			continue
		var biome_id: String = str(biome.get(&"id"))
		for property: StringName in BIOME_ART:
			if not property in biome:
				_warnings.append("%s has no property %s: put BIOME_ART of art_report.gd right" % [file, property])
				continue
			if FLYING.has(property) and float(biome.get(FLYING[property])) <= 0.0:
				continue
			# Only the forest has any: elsewhere it is not missing.
			if property == &"tall_grass" and biome.get(property) == null:
				continue
			if not property.begins_with("growths") or not (biome.get(property) as Array).is_empty() \
					or bool(biome.get(&"for_final_room")):
				var pieces: Dictionary = found.get_or_add(property, {})
				_collect(biome, property, file, biome_id, pieces)
	for property: StringName in BIOME_ART:
		for key: String in found.get(property, {}):
			var entry: Dictionary = found[property][key]
			var group: String = "%s (%s)" % [BIOME_ART[property][0], ", ".join(entry.biomes)]
			if entry.art == null:
				_add(group, entry.slot, Vector2i.ZERO, null, "%s/%s/%s_%s.png" % [ART_ROOT, BIOME_ART[property][1],
						entry.biomes[0], entry.slot], key)
			else:
				_add_scenery(group, BIOME_ART[property][1], entry.art, BIOME_ART[property][2])


## Every drawing under one property of [param holder], also inside the sets and lists it holds, whatever they are called.
func _collect(holder: Resource, property: StringName, path: String, biome_id: String, into: Dictionary) -> void:
	var value: Variant = holder.get(property)
	var items: Array = value if value is Array else [value]
	if items.is_empty() or items == [null]:
		_note("%s : %s" % [path, property], null, property, biome_id, into)
	for item: Variant in items:
		var held: Resource = item as Resource
		if held == null:
			continue
		if _is_a(held, &"SceneryArt"):
			_note(held.resource_path, held, property, biome_id, into)
			continue
		var where: String = held.resource_path if not held.resource_path.is_empty() else path
		for inner: Dictionary in held.get_property_list():
			if inner.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and inner.usage & PROPERTY_USAGE_STORAGE and _holds_art(held, inner):
				_collect(held, inner.name, where, biome_id, into)


## True for a slot (or list) of drawings, and for a list of sets that hold some.
func _holds_art(holder: Resource, property: Dictionary) -> bool:
	if String(property.get("class_name", "")) == "SceneryArt" or "SceneryArt" in String(property.hint_string):
		return true
	var value: Variant = holder.get(property.name)
	return value is Array and not (value as Array).is_empty() and _is_a((value as Array)[0], &"FloorTileGroup")


func _note(key: String, art: Resource, slot: StringName, biome_id: String, into: Dictionary) -> void:
	var entry: Dictionary = into.get_or_add(key, {"art": art, "slot": String(slot), "biomes": PackedStringArray()})
	if not biome_id in entry.biomes:
		entry.biomes.append(biome_id)


func _add_scenery(group: String, folder: String, art: Resource, infected: bool) -> void:
	var id: String = String(art.get(&"id"))
	if id.is_empty():
		id = art.resource_path.get_file().get_basename()
	var expected: Vector2i = art.get(&"size_px")
	var texture: Texture2D = art.get(&"texture") as Texture2D
	_check_size(id, texture, expected)
	_add(group, id, expected, texture, "%s/%s/%s.png" % [ART_ROOT, folder, id], "%s : texture" % art.resource_path)
	if infected:
		_add_infected(group, id, expected, art, "%s/%s" % [ART_ROOT, folder])


## The two drawings of a piece attacked by the parasite, once its clean one is there.
func _add_infected(group: String, id: String, expected: Vector2i, art: Resource, folder: String) -> void:
	# What the witch can use, and a gate, is never infected.
	if art.get(&"texture") == null or art.get(&"usable") == true:
		return
	for slot: StringName in INFECTED:
		if not slot in art:
			continue
		var texture: Texture2D = art.get(slot) as Texture2D
		_check_size("%s_%s" % [id, slot], texture, expected)
		_add(group, "%s_%s" % [id, slot], expected, texture, "%s/%s_%s.png" % [folder, id, slot], "%s : %s" % [art.resource_path, slot])


## A glow's size is free: its strips are listed as they are, all frames together.
func _add_glows() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(GLOW_DIR)
	files.sort()
	for file: String in files:
		var look: Resource = _load("%s/%s" % [GLOW_DIR, file]) if file.get_extension() == "tres" else null
		if look == null:
			continue
		for property: StringName in [&"halo", &"pool"]:
			var strip: Texture2D = look.get(property) as Texture2D
			if strip != null:
				var id: String = "%s_%s" % [file.get_basename(), property]
				_add("glow", id, Vector2i(strip.get_size()), strip, "%s/glow/%s.png" % [ART_ROOT, id],
						"%s : %s" % [look.resource_path, property])


func _add_props() -> void:
	var library: Resource = _load(PROP_LIBRARY)
	if library == null:
		return
	for prop: Resource in library.get(&"props"):
		var id: String = String(prop.get(&"id"))
		var expected := Vector2i(roundi(float(prop.get(&"width")) * PIXELS_PER_METRE),
				roundi(float(prop.get(&"height")) * PIXELS_PER_METRE))
		var art: Resource = prop.get(&"art") as Resource
		var texture: Texture2D = art.get(&"texture") as Texture2D if art != null else null
		var file: String = "%s/props/%s.png" % [ART_ROOT, id]
		if texture != null:
			id = texture.resource_path.get_file().get_basename()
			file = texture.resource_path
			expected = Vector2i(art.get(&"size_px"))
			_check_size(id, texture, expected)
		_add("prop", id, expected, texture, file, "%s : art" % prop.resource_path)
		if art != null:
			_add_infected("prop", id, expected, art, file.get_base_dir())


## What the rooms build in code: the features of the perk rooms, the well, the pentagram, the dark circle the boss rises
## out of. Each is built and read here.
func _add_features() -> void:
	var kinds: Dictionary = (load(MAP_NODE) as GDScript).get_script_constant_map().Kind
	for kind: String in ["CAMPFIRE", "CAULDRON", "ALTAR", "SHOP"]:
		var feature: Node3D = (load(CENTREPIECE) as GDScript).new()
		feature.set(&"kind", kinds[kind])
		_add_made(feature, "feature", "features", kind.to_lower(), "%s : %s" % [CENTREPIECE, kind])
	_add_made((load(WELL) as GDScript).new() as Node3D, "feature", "features", "well", WELL)
	var pentagram: Node3D = (load(PENTAGRAM) as GDScript).new()
	var side: int = roundi(float(pentagram.get(&"radius")) * 2.0 * PIXELS_PER_METRE)
	for state: String in ["dormant", "active"]:
		var art: Resource = pentagram.get(StringName(state + "_art")) as Resource
		var texture: Texture2D = art.get(&"texture") as Texture2D if art != null else null
		_add("feature", "pentagram_%s" % state, Vector2i(side, side), texture, "%s/features/pentagram_%s.png" % [ART_ROOT, state], PENTAGRAM)
	pentagram.free()
	var way_home: Resource = _load(WAY_HOME)
	if way_home != null:
		_add("feature", "pentagram_way_home", Vector2i(way_home.get(&"size_px")), way_home.get(&"texture") as Texture2D,
				"%s/features/pentagram_way_home.png" % ART_ROOT, WAY_HOME)
	var summon: Resource = _load(BOSS_SUMMON)
	var circle: Texture2D = summon.get(&"circle") as Texture2D if summon != null else null
	if circle != null:
		var frames: int = int(summon.get(&"grow_frames")) + int(summon.get(&"live_frames"))
		_add("feature", "summon_circle", Vector2i(circle.get_height() * frames, circle.get_height()), circle,
				"%s/features/summon_circle.png" % ART_ROOT, "%s : circle" % BOSS_SUMMON)


## Puts [param made] into the tree, so that it builds its billboards, lists each of them and frees it.
func _add_made(made: Node3D, group: String, folder: String, fallback: String, set_on: String) -> void:
	root.add_child(made)
	var unnamed: int = 0
	for child: Node in made.get_children(true):
		if not _is_a(child, &"PlaceholderBillboard") or child.is_queued_for_deletion():
			continue
		var id: String = String(child.get(&"label_text")).to_snake_case().replace(" ", "_")
		if id.is_empty():
			unnamed += 1
			id = fallback if group == "spot" else "%s_part_%d" % [fallback, unnamed]
		var expected := Vector2i((Vector2(child.get(&"block_size")) * PIXELS_PER_METRE).round())
		var texture: Texture2D = child.get(&"texture") as Texture2D
		var file: String = "%s/%s/%s.png" % [ART_ROOT, folder, id]
		if texture != null:
			id = texture.resource_path.get_file().get_basename()
			file = texture.resource_path
		_check_size(id, texture, expected)
		_add(group, id, expected, texture, file, set_on)
	made.free()


## A gathering spot as a scene places it; each look (name and size) is listed once.
func _add_spot(values: Dictionary[StringName, Variant], file: String) -> void:
	var spot: Node3D = (load(SPOT) as PackedScene).instantiate() as Node3D
	for key: StringName in values:
		if key in SPOT_KEYS:
			spot.set(key, values[key])
	var look: String = "%s %s" % [spot.get(&"label_text"), spot.get(&"block_size")]
	if _spots.has(look):
		spot.free()
		return
	_spots[look] = true
	_add_made(spot, "spot", "spots", String(spot.get(&"label_text")), "%s (first seen in %s)" % [SPOT_SCRIPT, file.get_file()])


## An effect's drawing may have any size: it is shown as large as it is drawn (the frames of a strip are squares).
func _add_effects() -> void:
	for path: String in EFFECTS:
		var settings: Resource = _load(path)
		if settings == null:
			continue
		for property: StringName in EFFECTS[path]:
			var value: Variant = settings.get_indexed(NodePath(property))
			var strips: Array = value if value is Array else [value]
			for strip: Texture2D in strips:
				if strip == null:
					_warnings.append("%s : %s has no drawing, the effect is not shown" % [path, property])
					continue
				var id: String = strip.resource_path.get_file().get_basename()
				if strip.get_width() % strip.get_height() != 0:
					_warnings.append("%s: the frames of a strip are squares side by side" % id)
				_add("effect", id, Vector2i(strip.get_size()), strip, "%s/effects/%s.png" % [ART_ROOT, id],
						"%s : %s" % [path, property])


func _add_enemies() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(ENEMY_DIR)
	files.sort()
	for file: String in files:
		if file.get_extension() != "tres":
			continue
		var enemy: Resource = _load("%s/%s" % [ENEMY_DIR, file])
		if enemy == null:
			continue
		var id: String = file.get_basename()
		var scale: float = float(enemy.get(&"sprite_scale"))
		var expected := Vector2i(roundi(ENEMY_BLOCK.x * PIXELS_PER_METRE * scale),
				roundi(ENEMY_BLOCK.y * PIXELS_PER_METRE * scale))
		# The animated frames win over the still in the dungeon.
		var texture: Texture2D = _first_frame(enemy.get(&"sprite_frames") as SpriteFrames)
		if texture == null:
			texture = enemy.get(&"sprite") as Texture2D
		# A billboard is sized by its width: a drawing's height is its own.
		if texture != null:
			expected.y = texture.get_height()
			_check_size(id, texture, expected)
		_add("enemy", id, expected, texture, "res://assets/art/enemies/%s/%s.png" % [id, id],
				"%s : sprite" % enemy.resource_path)
		# Its frames and still come from the project: that is the file to save over (then character_frames/build.sh).
		var project: String = "res://assets/art/enemies/%s/%s.pxo" % [id, id]
		if FileAccess.file_exists(project):
			for png: String in _files_under(project.get_base_dir(), ["png"]):
				_listed_files[png] = true
				_check_file(id, png)
			if not _rows.is_empty() and _rows.back()[1] == id:
				_rows.back()[4] = project


func _add_icons() -> void:
	for folder: String in ICON_DATA:
		var property: StringName = ICON_DATA[folder][0]
		var kind: String = ICON_DATA[folder][1]
		for file: String in _files_under(folder, ["tres"]):
			var data: Resource = _load(file)
			# A folder may also hold a roster or a menu, which has no picture of its own.
			if data == null or not property in data:
				continue
			var id: String = file.get_file().get_basename()
			var texture: Texture2D = data.get(property) as Texture2D
			var expected: Vector2i = FOLDER_SIZES.get(kind, Vector2i.ZERO)
			_add(kind, id, expected, texture, "res://assets/art/%s/%s.png" % [kind, id], "%s : %s" % [file, property])


## Dialogue portraits: the ones with no `texture` override are drawn as coloured blocks.
func _add_portraits() -> void:
	for file: String in _files_under(DIALOGUE_DIR, ["dch"]):
		var character: Resource = _load(file)
		if character == null:
			continue
		var who: String = file.get_file().get_basename()
		var portraits: Dictionary = character.get(&"portraits")
		for portrait: String in portraits:
			var overrides: Dictionary = portraits[portrait].get("export_overrides", {})
			var found: RegExMatch = RegEx.create_from_string("res://[^\"]+\\.png").search(String(overrides.get("texture", "")))
			var texture: Texture2D = load(found.get_string()) if found != null else null
			_add("portrait", "%s_%s" % [who, portrait], PORTRAIT_SIZE, texture,
					"res://assets/art/characters/%s/portraits/%s_%s.png" % [who, who, portrait],
					"%s : portraits/%s/texture" % [file, portrait])


## Boxes placed in the scenes: a PlaceholderBillboard with no art (without a name on it, the node's name), and the
## gathering spots.
func _add_billboards() -> void:
	for dir: String in SCENE_DIRS:
		for file: String in _files_under(dir, ["tscn"]):
			var scene: PackedScene = load(file) as PackedScene
			if scene == null:
				continue
			var state: SceneState = scene.get_state()
			for node: int in state.get_node_count():
				var instance: PackedScene = state.get_node_instance(node)
				var set_values: Dictionary[StringName, Variant] = {}
				for i: int in state.get_node_property_count(node):
					set_values[state.get_node_property_name(node, i)] = state.get_node_property_value(node, i)
				var script: Script = set_values.get(&"script") as Script
				if script != null and script.resource_path == SUPPLY_SCRIPT:
					# Its spots are barrels, made when the room loads.
					var supply: Dictionary[StringName, Variant] = {&"label_text": "barrel"}
					for key: StringName in [&"block_size", &"color", &"decoration"]:
						supply[key] = set_values.get(key, script.get_property_default_value(key))
					_add_spot(supply, file)
				if instance == null:
					continue
				if instance.resource_path == SPOT:
					_add_spot(set_values, file)
				if instance.resource_path != BILLBOARD:
					continue
				var label: String = set_values.get(&"label_text", "")
				if label.is_empty():
					label = String(state.get_node_name(node))
				if set_values.get(&"texture") != null or set_values.get(&"sprite_frames") != null:
					continue
				var block: Vector2 = set_values.get(&"block_size", Vector2(0.8, 1.0))
				var id: String = label.to_snake_case().replace(" ", "_")
				_add("box", id, Vector2i((block * PIXELS_PER_METRE).round()), null,
						"res://assets/art/%s/%s.png" % [file.get_file().get_basename(), id],
						"%s : %s : texture" % [file, state.get_node_path(node)])


## Every drawing no slot above has named.
func _add_other_files(files: PackedStringArray) -> void:
	var used: Dictionary[String, PackedStringArray] = _references()
	for file: String in files:
		if file.get_extension() != "png" or _listed_files.has(file):
			continue
		var relative: String = _art.relative(file)
		var folder: String = relative.get_base_dir()
		var image: Image = _image(file)
		var size: Vector2i = image.get_size()
		var id: String = file.get_file().get_basename()
		var expected: Vector2i = FOLDER_SIZES.get(folder.get_file(), FOLDER_SIZES.get(folder.get_slice("/", 0), size))
		if expected != size:
			_warnings.append("%s: the drawing is %dx%d, expected %dx%d" % [relative, size.x, size.y, expected.x, expected.y])
		if folder.begins_with("characters/") and folder.ends_with("/frames") \
				and (size.y != CHARACTER_FRAME.y or size.x % CHARACTER_FRAME.x != 0):
			_warnings.append("%s: a strip of %dx%d frames is expected" % [relative, CHARACTER_FRAME.x, CHARACTER_FRAME.y])
		var set_on: PackedStringArray = used.get(file, PackedStringArray())
		_row(folder, id, size, _status(file), file, ", ".join(set_on) if not set_on.is_empty() else "-")
		_check_file(relative, file)


## Drawing -> the files of the game that name it (by path: a scene, a resource, a script or a timeline).
func _references() -> Dictionary[String, PackedStringArray]:
	var out: Dictionary[String, PackedStringArray] = {}
	var path := RegEx.create_from_string("res://assets/art/[\\w/]+\\.png")
	for dir: String in REFERENCE_DIRS:
		for file: String in _files_under(dir, ["tres", "tscn", "gd", "dch", "dtl"]):
			for found: RegExMatch in path.search_all(FileAccess.get_file_as_string(file)):
				var names: PackedStringArray = out.get(found.get_string(), PackedStringArray())
				if not file in names:
					names.append(file)
				out[found.get_string()] = names
	return out


## By name: naming a class of the game in this script would load it before the autoloads exist.
static func _is_a(object: Object, name: StringName) -> bool:
	var script: Script = object.get_script() as Script if object != null else null
	while script != null and script.get_global_name() != name:
		script = script.get_base_script()
	return script != null


static func _files_under(dir: String, extensions: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var files: PackedStringArray = DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if file.get_extension() in extensions:
			out.append(dir.path_join(file))
	var folders: PackedStringArray = DirAccess.get_directories_at(dir)
	folders.sort()
	for folder: String in folders:
		if dir == Ownership.ROOT and folder == Ownership.DRAFTS:
			continue
		out.append_array(_files_under(dir.path_join(folder), extensions))
	return out


static func _image(file: String) -> Image:
	var image: Image = Image.load_from_file(ProjectSettings.globalize_path(file))
	image.convert(Image.FORMAT_RGBA8)
	return image


static func _first_frame(frames: SpriteFrames) -> Texture2D:
	if frames == null:
		return null
	for anim: String in frames.get_animation_names():
		if frames.get_frame_count(anim) > 0:
			return frames.get_frame_texture(anim, 0)
	return null


func _load(path: String) -> Resource:
	var found: Resource = load(path) if ResourceLoader.exists(path) else null
	if found == null:
		_warnings.append("cannot load %s" % path)
	return found


## One slot: [param png] is where a missing drawing is to be saved; a drawn one shows the file it has.
func _add(group: String, id: String, expected: Vector2i, texture: Texture2D, png: String, set_on: String) -> void:
	var source: Texture2D = texture
	if source is AtlasTexture:
		source = (source as AtlasTexture).atlas
	var file: String = source.resource_path if source != null else ""
	var status: String = "missing"
	if texture != null:
		status = _status(file)
		if file.begins_with(Ownership.ROOT):
			_listed_files[file] = true
			png = file
		_check_file(id, file)
	_row(group, id, expected, status, png, set_on)


func _status(file: String) -> String:
	var relative: String = _art.relative(file)
	return "Claude" if not relative.is_empty() and _art.owner_of(relative) == Ownership.Owner.CLAUDE else "owner"


func _row(group: String, id: String, size: Vector2i, status: String, file: String, set_on: String) -> void:
	_counts[status] += 1
	if _missing_only and status == "owner":
		return
	var shown: String = "%dx%d" % [size.x, size.y] if size != Vector2i.ZERO else "any"
	_rows.append(PackedStringArray([group, id, shown, status, file, set_on]))


## Colours (project rule: every art asset uses only the game's palette) and, for pixel art, the import.
func _check_file(id: String, file: String) -> void:
	if _checked.has(file) or not file.begins_with(Ownership.ROOT):
		return
	_checked[file] = true
	var relative: String = _art.relative(file)
	var pixel_art: bool = false
	for folder: String in PIXEL_ART:
		pixel_art = pixel_art or relative.begins_with(folder)
	if pixel_art:
		_check_import(id, file)
	var foreign: int = _palette.foreign_pixels(_image(file))
	if foreign == 0:
		return
	if pixel_art or _list_palette:
		_warnings.append("%s: %d pixels use a colour outside the palette (%s)" % [relative, foreign, Palette.PATH])
	else:
		var folder: String = relative.get_base_dir()
		var names: PackedStringArray = _old_palette.get(folder, PackedStringArray())
		names.append(relative.get_file())
		_old_palette[folder] = names


func _check_size(id: String, texture: Texture2D, expected: Vector2i) -> void:
	if texture != null and Vector2i(texture.get_size()) != expected:
		_warnings.append("%s: the drawing is %dx%d, expected %dx%d (pixel art is never rescaled)"
				% [id, texture.get_width(), texture.get_height(), expected.x, expected.y])


func _check_import(id: String, file: String) -> void:
	var path: String = file + ".import"
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	if int(config.get_value("params", "compress/mode", 0)) != 0:
		_warnings.append("%s: %s has compress/mode != 0 (set it to Lossless)" % [id, path])
	if int(config.get_value("params", "detect_3d/compress_to", 0)) != 0:
		_warnings.append("%s: %s has detect_3d/compress_to != 0 (set it to Disabled)" % [id, path])


func _print_table() -> void:
	var widths: PackedInt32Array = []
	for column: int in HEADER.size():
		var width: int = HEADER[column].length()
		for row: PackedStringArray in _rows:
			width = maxi(width, row[column].length())
		widths.append(width)
	print(_line(HEADER, widths))
	for row: PackedStringArray in _rows:
		print(_line(row, widths))
	print("")
	print("Size in pixels (the dungeon's at %d px per metre; boss and miniboss enemies are drawn larger in the room)."
			% PIXELS_PER_METRE)
	print("Total: %d, %d missing, %d Claude's, %d the owner's." % [_counts.missing + _counts.Claude + _counts.owner,
			_counts.missing, _counts.Claude, _counts.owner])
	if not _warnings.is_empty():
		print("")
		for warning: String in _warnings:
			print("WARNING: ", warning)
	if not _old_palette.is_empty():
		print("")
		print("Older art with colours outside the palette, to bring over when redrawn (--palette lists the files):")
		for folder: String in _old_palette:
			print("  %s: %d files" % [folder, _old_palette[folder].size()])
	print("ART_REPORT_DONE")


static func _line(cells: PackedStringArray, widths: PackedInt32Array) -> String:
	var parts: PackedStringArray = []
	for column: int in cells.size():
		parts.append(cells[column].rpad(widths[column]))
	return "  ".join(parts).strip_edges(false, true)
