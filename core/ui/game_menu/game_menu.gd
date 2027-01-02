extends CanvasLayer
## GameMenu autoload (ADR game-menu-is-a-global-overlay-autoload): the in-game menu, reachable from every gameplay
## scene with Esc or the pause button ([PauseButton], the same place in every scene). It pauses the tree while open and offers Resume, Main menu and Debug, plus
## the actions the current scene adds ([method add_scene_action], dropped when another scene becomes current).
## Scenes that use Esc themselves (closing a panel) consume it first; the menu only gets the Esc nobody used.
## Contract: [signal EventBus.game_menu_opened] / [signal EventBus.game_menu_closed] (resumed = Resume or Esc, not a
## scene switch), so scenes with their own clock (Pastry Time's song) pause and resume with it.
## Debug opens the debug menu as an overlay over the still paused scene (not a scene switch): its Back (or Esc) comes
## back to this menu with the scene exactly as it was; a debug action that routes elsewhere closes it.

## Scene id of the debug menu, shown as an overlay over the paused scene.
@export var debug_scene_id: StringName = &"debug_menu"
## Scenes with no menu (they are menus themselves): no pause button, Esc is theirs.
@export var hidden_in_scenes: Array[StringName] = [&"studio_logo", &"boot_notice", &"main_menu", &"debug_menu", &"grimoire"]

@onready var _pause_button: PauseButton = %PauseButton
@onready var _overlay: Control = %Overlay
@onready var _actions_box: VBoxContainer = %SceneActions
@onready var _resume_button: Button = %ResumeButton
@onready var _save_button: Button = %SaveButton
@onready var _main_menu_button: Button = %MainMenuButton
@onready var _debug_button: Button = %DebugButton
@onready var _settings_button: Button = %SettingsButton
@onready var _confirm_panel: ConfirmPanel = %ConfirmPanel

const SETTINGS_PANEL: PackedScene = preload("res://core/ui/game_menu/settings_panel.tscn")

## Label -> Callable of the current scene's extra actions, in insertion order.
var _scene_actions: Dictionary[String, Callable] = {}
## Label -> what the [ConfirmPanel] says before the action runs, for the actions that ask first.
var _confirm_notes: Dictionary[String, String] = {}
## Label of the action the panel is asking about, else "".
var _asked_action: String = ""
## The debug menu while it is shown over the paused scene, else null.
var _debug_overlay: Node = null
## The Settings panel while it is shown over the paused scene, else null.
var _settings_overlay: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_overlay.hide()
	_pause_button.pressed.connect(_toggle)
	_resume_button.pressed.connect(close)
	_save_button.pressed.connect(_on_save_pressed)
	_main_menu_button.pressed.connect(func() -> void: _leave_to(&"main_menu"))
	_debug_button.pressed.connect(open_debug)
	_settings_button.pressed.connect(open_settings)
	_confirm_panel.confirmed.connect(func() -> void: _run_scene_action(_asked_action))
	_confirm_panel.declined.connect(_on_confirm_declined)
	SceneRouter.scene_changed.connect(_on_scene_changed)
	_on_scene_changed.call_deferred(SceneRouter.current_scene_id)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or event.is_echo() or is_debug_open() or is_settings_open():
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


## True when a press at [param screen_position] belongs to the pause button (scenes that read raw touches skip it).
func is_over_pause_button(screen_position: Vector2) -> bool:
	return _pause_button.visible and _pause_button.tap_rect().has_point(screen_position - _pause_button.global_position)


## The pause button itself (tests, screenshots).
func pause_button() -> PauseButton:
	return _pause_button


## Adds an action for the current scene, listed under Resume; [param action] must be a method of the scene's root
## (the menu drops it when another scene becomes current). With a [param confirm_note] (what is lost) the menu asks
## "Are you sure?" with it first.
func add_scene_action(label: String, action: Callable, confirm_note: String = "") -> void:
	_scene_actions[label] = action
	if confirm_note.is_empty():
		_confirm_notes.erase(label)
	else:
		_confirm_notes[label] = confirm_note
	_rebuild_scene_actions()


## Takes the action [param label] away again (it no longer makes sense in the scene that added it).
func remove_scene_action(label: String) -> void:
	if _scene_actions.erase(label):
		_confirm_notes.erase(label)
		_rebuild_scene_actions()


func has_scene_action(label: String) -> bool:
	return _scene_actions.has(label)


## Presses the scene action [param label] as its button would (tests). Returns false when there is none.
func press_scene_action(label: String) -> bool:
	if not _scene_actions.has(label):
		return false
	_on_scene_action_pressed(label)
	return true


## The "Are you sure?" over the menu (tests).
func confirm_panel() -> ConfirmPanel:
	return _confirm_panel


## Opens the menu and pauses the game (does nothing where the menu is not available or already open).
func open() -> void:
	if is_open() or not is_available():
		return
	_overlay.show()
	_refresh_save_button()
	get_tree().paused = true
	EventBus.game_menu_opened.emit()
	_resume_button.grab_focus()


## The pause button opens the menu and closes it again, also from the Settings panel over it.
func _toggle() -> void:
	if is_open() or is_settings_open():
		close()
	else:
		open()


## True while the debug menu is shown over the paused scene.
func is_debug_open() -> bool:
	return _debug_overlay != null


## Swaps the open menu for the debug menu, over the scene that stays paused. Back returns to this menu.
func open_debug() -> void:
	if not is_open() or is_debug_open():
		return
	_debug_overlay = SceneRouter.instantiate(debug_scene_id, {&"overlay": true})
	if _debug_overlay == null:
		return
	InputMode.hide_tooltip()
	_overlay.hide()
	_pause_button.hide()
	_debug_overlay.connect(&"back_requested", close_debug)
	add_child(_debug_overlay)


## Closes the debug menu and shows this menu again, the scene still paused as it was.
func close_debug() -> void:
	if not is_debug_open():
		return
	InputMode.hide_tooltip()
	_free_debug_overlay()
	_overlay.show()
	_refresh_save_button()
	_resume_button.grab_focus()


func _free_debug_overlay() -> void:
	if is_instance_valid(_debug_overlay):
		# Not remove_child: Back calls this from inside the overlay's own signal.
		_debug_overlay.queue_free()
	_debug_overlay = null
	_pause_button.visible = is_available()


## True while the Settings panel is shown over the paused scene.
func is_settings_open() -> bool:
	return _settings_overlay != null


## Swaps the open menu for the Settings panel. Back (or Esc) returns to this menu.
func open_settings() -> void:
	if not is_open() or is_settings_open() or is_debug_open():
		return
	_settings_overlay = SETTINGS_PANEL.instantiate()
	InputMode.hide_tooltip()
	_overlay.hide()
	_settings_overlay.connect(&"back_requested", close_settings)
	add_child(_settings_overlay)
	# The pause button stays on top of the dimmed screen.
	move_child(_pause_button, -1)


## Closes the Settings panel and shows this menu again.
func close_settings() -> void:
	if not is_settings_open():
		return
	InputMode.hide_tooltip()
	_free_settings_overlay()
	_overlay.show()
	_refresh_save_button()
	_resume_button.grab_focus()


func _free_settings_overlay() -> void:
	if is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
	_settings_overlay = null


## Closes the menu and resumes the game.
func close() -> void:
	_close(true)


func _close(resumed: bool) -> void:
	if not is_open() and not is_settings_open():
		return
	_free_settings_overlay()
	_asked_action = ""
	_confirm_panel.hide()
	_overlay.hide()
	get_tree().paused = false
	_pause_button.visible = is_available()
	EventBus.game_menu_closed.emit(resumed)


## Save game is offered only where the live scene can be resumed faithfully (never the prologue or the intro).
func _refresh_save_button() -> void:
	_save_button.visible = SaveGame.enabled and SaveScenes.can_manual_save()
	_save_button.text = "Save game"


func _on_save_pressed() -> void:
	if SaveGame.save_now(&"manual"):
		_save_button.text = "Saved"
	else:
		_save_button.text = "Could not save"


func _leave_to(scene_id: StringName) -> void:
	if scene_id == &"main_menu":
		# Main menu from in game saves first (silently: the scene is about to go).
		SaveGame.save_now(&"main_menu", false)
	_close(false)
	SceneRouter.goto(scene_id)


func _on_scene_action_pressed(label: String) -> void:
	if _confirm_notes.has(label):
		_asked_action = label
		_confirm_panel.ask(_confirm_notes[label])
	else:
		_run_scene_action(label)


func _run_scene_action(label: String) -> void:
	var action: Callable = _scene_actions.get(label, Callable())
	_close(false)
	if action.is_valid():
		action.call()


func _on_confirm_declined() -> void:
	_asked_action = ""
	_resume_button.grab_focus()


func _on_scene_changed(_scene_id: StringName) -> void:
	if is_debug_open():
		# A debug action routed elsewhere (fresh game, go to bakery, Combat Test): leave it like Main menu would.
		_free_debug_overlay()
		get_tree().paused = false
		EventBus.game_menu_closed.emit(false)
	_close(false)
	# Keep only the actions of the scene now current (it adds them in _ready, before this signal).
	for label: String in _scene_actions.keys():
		var owner_node: Object = _scene_actions[label].get_object()
		if not is_instance_valid(owner_node) or owner_node != SceneRouter.current_scene_node:
			_scene_actions.erase(label)
			_confirm_notes.erase(label)
	_rebuild_scene_actions()
	_pause_button.visible = is_available()


func _rebuild_scene_actions() -> void:
	_asked_action = ""
	_confirm_panel.hide()
	for child: Node in _actions_box.get_children():
		_actions_box.remove_child(child)
		child.queue_free()
	for label: String in _scene_actions:
		var button := Button.new()
		button.text = label
		button.custom_minimum_size = _resume_button.custom_minimum_size
		button.theme_type_variation = _resume_button.theme_type_variation
		button.pressed.connect(_on_scene_action_pressed.bind(label))
		_actions_box.add_child(button)
	_actions_box.visible = not _scene_actions.is_empty()
