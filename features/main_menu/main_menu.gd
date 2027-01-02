extends Control
## Main menu (SDD 6). Continue (only with a save, PRD save-game) goes back to the saved scene; New Game resets
## GameState and starts the prologue (which hands over to the intro), and with a save present asks twice because it
## deletes the save; Grimoire browses every card; Settings opens the settings panel over the menu; Debug (a small button in
## the bottom-right corner, outside the button column, so the layout never depends on it) opens the debug menu (every
## build during the prototype, ADR debug-menu-in-the-main-menu), which hosts the Combat Test.

## Seconds the armed New Game button waits for its second press.
@export var new_game_confirm_sec: float = 4.0
## Seconds the "save was removed" notice stays up.
@export var discard_notice_sec: float = 8.0

@onready var _continue_button: Button = %ContinueButton
@onready var _new_game_button: Button = %NewGameButton
@onready var _grimoire_button: Button = %GrimoireButton
@onready var _settings_button: Button = %SettingsButton
@onready var _debug_button: Button = %DebugButton
@onready var _quit_button: Button = %QuitButton
@onready var _discard_notice: Control = %DiscardNotice

const SETTINGS_PANEL: PackedScene = preload("res://core/ui/game_menu/settings_panel.tscn")

var _settings_overlay: Control = null
var _new_game_armed: bool = false
var _arm_serial: int = 0


func _ready() -> void:
	_continue_button.pressed.connect(func() -> void: SaveGame.continue_game())
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_grimoire_button.pressed.connect(func() -> void: SceneRouter.goto(&"grimoire"))
	_settings_button.pressed.connect(open_settings)
	_debug_button.pressed.connect(func() -> void: SceneRouter.goto(&"debug_menu"))
	_quit_button.pressed.connect(func() -> void: get_tree().quit())
	for button: Button in [_continue_button, _grimoire_button, _settings_button, _debug_button, _quit_button]:
		button.pressed.connect(_disarm_new_game)
	_new_game_button.focus_exited.connect(_disarm_new_game)
	_new_game_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var has_save: bool = SaveGame.has_save_file()
	_continue_button.visible = has_save
	(_continue_button if has_save else _new_game_button).grab_focus()
	if SaveGame.consume_discard_notice():
		_show_discard_notice()


## True while the settings panel is shown over the menu.
func is_settings_open() -> bool:
	return _settings_overlay != null


func open_settings() -> void:
	if is_settings_open():
		return
	_settings_overlay = SETTINGS_PANEL.instantiate()
	_settings_overlay.connect(&"back_requested", close_settings)
	add_child(_settings_overlay)


## Back or Esc in the panel: it goes away and the Settings button gets the focus back.
func close_settings() -> void:
	if not is_settings_open():
		return
	_settings_overlay.queue_free()
	_settings_overlay = null
	_settings_button.grab_focus()


## Whether the next New Game press is the confirming one (tests).
func is_new_game_armed() -> bool:
	return _new_game_armed


func start_new_game() -> void:
	GameState.start_new_game()
	SceneRouter.goto(&"prologue")


## Without a save one press starts. With a save the first press asks, the second deletes the save and starts.
func _on_new_game_pressed() -> void:
	if not SaveGame.has_save_file():
		start_new_game()
		return
	if not _new_game_armed:
		_new_game_armed = true
		_new_game_button.theme_type_variation = &"ButtonHeadingWarning"
		_new_game_button.text = "Start a new game? Your saved game will be lost."
		_arm_serial += 1
		var serial: int = _arm_serial
		get_tree().create_timer(new_game_confirm_sec).timeout.connect(func() -> void:
			if serial == _arm_serial:
				_disarm_new_game())
		return
	_disarm_new_game()
	SaveGame.delete_save()
	start_new_game()


func _disarm_new_game() -> void:
	_arm_serial += 1
	_new_game_armed = false
	_new_game_button.theme_type_variation = &"ButtonHeading"
	_new_game_button.text = "New Game"


func _show_discard_notice() -> void:
	_discard_notice.show()
	get_tree().create_timer(discard_notice_sec).timeout.connect(func() -> void:
		if is_instance_valid(_discard_notice):
			_discard_notice.hide())


func _unhandled_input(event: InputEvent) -> void:
	if _discard_notice.visible and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_discard_notice.hide()
