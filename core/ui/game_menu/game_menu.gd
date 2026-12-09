extends CanvasLayer
## GameMenu autoload (ADR game-menu-is-a-global-overlay-autoload): the in-game menu, reachable from every gameplay
## scene with Esc or the corner button. It pauses the tree while open and offers Resume, Main menu and Debug, plus
## the actions the current scene adds ([method add_scene_action], dropped when another scene becomes current).
## Scenes that use Esc themselves (closing a panel) consume it first; the menu only gets the Esc nobody used.
## Contract: [signal EventBus.game_menu_opened] / [signal EventBus.game_menu_closed] (resumed = Resume or Esc, not a
## scene switch), so scenes with their own clock (Pastry Time's song) pause and resume with it.

## Scenes with no menu (they are menus themselves): no corner button, Esc is theirs.
@export var hidden_in_scenes: Array[StringName] = [&"main_menu", &"debug_menu", &"grimoire"]
## Top-left position of the corner button, in pixels of the 1920x1080 design view.
@export var corner_position: Vector2 = Vector2(12, 12)
## Per scene id: where the corner button goes instead, so it stays clear of that scene's own HUD (the dungeon spot also
## clears the combat overlay's sequence column, since a fight there keeps the scene id).
@export var corner_position_by_scene: Dictionary[StringName, Vector2] = {
	&"bakery": Vector2(440, 14),
	&"shop_front": Vector2(576, 14),
	&"dungeon": Vector2(276, 112),
	&"prologue": Vector2(276, 112),
	&"combat": Vector2(276, 14),
}

@onready var _corner_button: Button = %CornerButton
@onready var _overlay: Control = %Overlay
@onready var _actions_box: VBoxContainer = %SceneActions
@onready var _resume_button: Button = %ResumeButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _debug_button: Button = %DebugButton

## Label -> Callable of the current scene's extra actions, in insertion order.
var _scene_actions: Dictionary[String, Callable] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.hide()
	_corner_button.pressed.connect(open)
	_resume_button.pressed.connect(close)
	_main_menu_button.pressed.connect(func() -> void: _leave_to(&"main_menu"))
	_debug_button.pressed.connect(func() -> void: _leave_to(&"debug_menu"))
	SceneRouter.scene_changed.connect(_on_scene_changed)
	_on_scene_changed.call_deferred(SceneRouter.current_scene_id)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or event.is_echo():
		return
	if is_open():
		close()
	elif is_available():
		open()
	else:
		return
	get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _overlay.visible


## True when the current scene has the menu (not one of [member hidden_in_scenes]).
func is_available() -> bool:
	return not hidden_in_scenes.has(SceneRouter.current_scene_id)


## True when [param screen_position] is over the corner button (scenes that read raw touches skip it).
func is_over_corner_button(screen_position: Vector2) -> bool:
	return _corner_button.visible and _corner_button.get_global_rect().has_point(screen_position)


## Adds an action for the current scene, listed under Resume; [param action] must be a method of the scene's root
## (the menu drops it when another scene becomes current).
func add_scene_action(label: String, action: Callable) -> void:
	_scene_actions[label] = action
	_rebuild_scene_actions()


## Opens the menu and pauses the game (does nothing where the menu is not available or already open).
func open() -> void:
	if is_open() or not is_available():
		return
	_overlay.show()
	_corner_button.hide()
	get_tree().paused = true
	EventBus.game_menu_opened.emit()
	_resume_button.grab_focus()


## Closes the menu and resumes the game.
func close() -> void:
	_close(true)


func _close(resumed: bool) -> void:
	if not is_open():
		return
	_overlay.hide()
	get_tree().paused = false
	_corner_button.visible = is_available()
	EventBus.game_menu_closed.emit(resumed)


func _leave_to(scene_id: StringName) -> void:
	_close(false)
	SceneRouter.goto(scene_id)


func _run_scene_action(action: Callable) -> void:
	_close(false)
	action.call()


func _on_scene_changed(_scene_id: StringName) -> void:
	_close(false)
	# Keep only the actions of the scene now current (it adds them in _ready, before this signal).
	for label: String in _scene_actions.keys():
		var owner_node: Object = _scene_actions[label].get_object()
		if not is_instance_valid(owner_node) or owner_node != SceneRouter.current_scene_node:
			_scene_actions.erase(label)
	_rebuild_scene_actions()
	_corner_button.visible = is_available()
	_corner_button.position = corner_position_by_scene.get(SceneRouter.current_scene_id, corner_position)


func _rebuild_scene_actions() -> void:
	for child: Node in _actions_box.get_children():
		child.queue_free()
	for label: String in _scene_actions:
		var button := Button.new()
		button.text = label
		button.custom_minimum_size = _resume_button.custom_minimum_size
		button.add_theme_font_size_override(&"font_size", _resume_button.get_theme_font_size(&"font_size"))
		var action: Callable = _scene_actions[label]
		button.pressed.connect(func() -> void: _run_scene_action(action))
		_actions_box.add_child(button)
	_actions_box.visible = not _scene_actions.is_empty()
