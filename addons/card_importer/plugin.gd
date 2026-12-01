@tool
extends EditorPlugin
## Adds Project > Tools > Import Cards from CSV, which opens [CardImportPanel] in a window.

const MENU_ITEM := "Import Cards from CSV…"
const PANEL_SCENE := preload("res://addons/card_importer/card_import_panel.tscn")

var _window: Window


func _enter_tree() -> void:
	add_tool_menu_item(MENU_ITEM, _open)


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_ITEM)
	if _window != null:
		_window.queue_free()
		_window = null


func _open() -> void:
	if _window == null:
		_window = Window.new()
		_window.title = "Import Cards from CSV"
		_window.wrap_controls = true
		_window.transient = true
		_window.exclusive = false
		_window.close_requested.connect(_window.hide)
		var panel: Control = PANEL_SCENE.instantiate()
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		_window.add_child(panel)
		EditorInterface.get_base_control().add_child(_window)
	_window.popup_centered_ratio(0.75)
