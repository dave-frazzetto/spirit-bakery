extends SceneTree
## Booby-trapped Pixelorama projects against extension/pxo_check.gd, for security_check.mjs. Run by it:
##   $GODOT --headless --path <empty project> -s <this file> -- <extension folder> <scratch folder> [real .pxo files ...]
## Prints one "ok" or "FAIL" line per check and ends with PXO_ATTACKS_DONE.

const RAN := &"pxo_attack_ran"
const SCRIPT := "extends RefCounted\nfunc _init() -> void:\n\tEngine.set_meta(&\"pxo_attack_ran\", true)\n"

var _checker: GDScript
var _file: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_checker = load(args[0].path_join("pxo_check.gd"))
	_file = args[1].path_join("attack.pxo")
	_let_in("a plain project", _project())
	_let_in("texts with brackets and the word object", _with(["layers", 0, "name"], "Object (copy)"))
	_let_in("an animated layer", _with(["layers", 0, "animated_params"],
			var_to_str({"opacity": {0: {"value": 1.5, "at": Vector2(1, -2), "ease": "in"}}} as Dictionary[String, Dictionary])))
	for path: String in args.slice(2):
		_report("%s of the repo is let in" % path.get_file(), _checker.check(path).get("plain") == true)

	var payloads: Dictionary[String, String] = {}
	var gaps: Dictionary[String, String] = {"nothing": "", "a space": " ", "a control character": "\u0001", "a comment": ";x\n"}
	for gap: String in gaps:
		payloads["Object and %s" % gap] = _bomb(gaps[gap])
	payloads["an object inside an array"] = "[%s]" % _bomb("\u0001")
	for name: String in payloads:
		# Proves that the attack is a real one, so that refusing it means something.
		Engine.set_meta(RAN, false)
		str_to_var(payloads[name])
		_report("%s does run code when nobody checks" % name, Engine.get_meta(RAN))
		for place: Array in [["frames", 0, "cels", 0, "image_size"], ["frames", 0, "cels", 0, "offset"],
				["frames", 0, "cels", 0, "ui_color"], ["layers", 0, "ui_color"], ["layers", 0, "animated_params"],
				["symmetry_points", 2], ["export_profile", "file_name"], ["export_profile", "name"], ["a_new_field"]]:
			_refused("%s in %s" % [name, "/".join(PackedStringArray(place.map(str)))], _with(place, payloads[name]))
		_refused("%s in a palette" % name, _with(["palettes"], [_palette(payloads[name])]))
	var escaped: Dictionary = _palette(_bomb(""))
	escaped.a = (escaped.a as String).replace("Object", "\\u004fbject")
	_refused("an object spelled with escapes in a palette", _with(["palettes"], [escaped]))
	for value: String in ["Resource(\"res://a.tres\")", "ExtResource\u0001(\"1\")", "SubResource;x\n(\"1\")", "Array[Object]([])"]:
		_refused(JSON.stringify(value), _with(["frames", 0, "cels", 0, "image_size"], value))
	_refused("a tileset", _with(["tilesets"], [{"tile_size": "(8, 8)", "tile_amount": 0}]))
	_refused("a layer effect", _with(["layers", 0, "effects"], [{}]))
	_refused("a 3D layer", _with(["layers", 0, "type"], 2))
	_refused("a scene in the file", _project(), "scene/0")
	print("     (a script error may follow: a malformed file must be refused by it, not let in)")
	_refused("effects that are a number", _with(["layers", 0, "effects"], 5))
	DirAccess.remove_absolute(_file)
	print("PXO_ATTACKS_DONE")
	quit()


func _bomb(gap: String) -> String:
	return "Object%s(RefCounted,\"script\":Object%s(GDScript,\"script/source\":%s))" % [gap, gap, var_to_str(SCRIPT)]


func _palette(colour: String) -> Dictionary:
	return {"a": JSON.stringify({"comment": "", "width": 1, "height": 1, "colors": [{"color": colour, "index": 0}]})}


func _project() -> Dictionary:
	return {"pxo_version": 8, "size_x": 8, "size_y": 8, "color_mode": Image.FORMAT_RGBA8,
		"layers": [{"name": "Layer 1", "type": 0, "effects": [], "ui_color": "(0.0, 0.0, 0.0, 1e-05)"}],
		"frames": [{"cels": [{"image_size": "Vector2i(8, 8)", "offset": "(-1, 0)", "opacity": 1.0, "metadata": {}}]}],
		"tags": [{"name": "idle", "color": "5aa0d6ff", "from": 1, "to": 1}], "palettes": [_palette("(1.0, 0.5, 0.0, 1.0)")],
		"symmetry_points": [7, 7, "Vector2(4, 4)", "Vector2(4, 4)"], "tilesets": [],
		"export_profile": {"file_name": "\"idle\"", "resize": "100", "export_json": "false"}}


func _with(place: Array, value: Variant) -> Dictionary:
	var project: Dictionary = _project()
	var at: Variant = project
	for step: Variant in place.slice(0, -1):
		at = at[step]
	at[place[-1]] = value
	return project


func _check(project: Dictionary, extra_entry: String) -> Dictionary:
	var zip := ZIPPacker.new()
	zip.open(_file)
	zip.start_file("data.json")
	zip.write_file(JSON.stringify(project).to_utf8_buffer())
	zip.close_file()
	if not extra_entry.is_empty():
		zip.start_file(extra_entry)
		zip.close_file()
	zip.close()
	return _checker.check(_file)


func _let_in(name: String, project: Dictionary) -> void:
	_report("%s is let in" % name, _check(project, "").get("plain") == true)


func _refused(name: String, project: Dictionary, extra_entry: String = "") -> void:
	_report("%s is refused" % name.c_escape(), _check(project, extra_entry).get("plain") != true)


func _report(name: String, good: bool) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", name])
