@tool
class_name TextStyleEditor
extends Control
## The one place to set the game's fonts and text sizes. Open text_style.tscn, select the root node and change the
## values in the Inspector: the preview follows at once. Save the scene (Ctrl/Cmd+S) to bake them into the game.
## The values belong to data/ui/text_style.tres ([TextStyle]); this node only shows and edits them.
## Run the scene (F6) to see the same preview with the game's own scripts running.

const GAME_THEME: Theme = preload("res://data/ui/base_theme.tres")

const NOT_STYLE: Array[StringName] = [&"script", &"resource_path", &"resource_name", &"resource_local_to_scene", &"resource_scene_unique_id"]

var _style: TextStyle = TextStyle.current()


func _ready() -> void:
	_refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_PRE_SAVE:
		TextStyleBaker.bake(_style)
		var fonts: PackedStringArray = TextStyleBaker.prepare_fonts(_style)
		if not fonts.is_empty():
			_reimport.call_deferred(fonts)


func _reimport(fonts: PackedStringArray) -> void:
	# Looked up by name: EditorInterface does not exist in an exported game.
	var editor: Object = Engine.get_singleton(&"EditorInterface")
	editor.call(&"get_resource_filesystem").call(&"reimport_files", fonts)
	_refresh()


## Shows the style's own properties on this node, without storing them in the scene.
func _get_property_list() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for property: Dictionary in _style.get_property_list():
		var usage: int = property.usage
		if usage & PROPERTY_USAGE_GROUP and property.name in ["Fonts", "Sizes", "Special"]:
			list.append(property)
		elif usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR:
			var shown: Dictionary = property.duplicate()
			shown.usage = PROPERTY_USAGE_EDITOR
			list.append(shown)
	return list


func _get(property: StringName) -> Variant:
	return _style.get(property) if _is_style_property(property) else null


func _set(property: StringName, value: Variant) -> bool:
	if not _is_style_property(property):
		return false
	_style.set(property, value)
	_refresh()
	return true


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	for slot: StringName in [&"regular", &"italic", &"bold", &"bold_italic"]:
		var font: Font = _style.get(slot)
		if font == null:
			warnings.append("No %s font: drop a .ttf or .otf file on it." % slot)
			continue
		if not font.resource_path.begins_with("res://") or font.resource_path.contains("::"):
			warnings.append("The %s font must be a file of the project (Dialogic loads it by its path)." % slot)
	return warnings


func _is_style_property(property: StringName) -> bool:
	return _style != null and property in _style and property not in NOT_STYLE


func _refresh() -> void:
	_style.apply_to_theme(GAME_THEME)
	if not is_node_ready():
		return
	update_configuration_warnings()
	var dialogue: RichTextLabel = %DialogueText
	for item: StringName in [&"normal_font_size", &"italics_font_size", &"bold_font_size"]:
		dialogue.add_theme_font_size_override(item, _style.size_of(TextStyle.Role.HEADING))
	for sign_text: Label3D in find_children("*", "Label3D"):
		sign_text.font = _style.bold
		sign_text.font_size = _style.world
