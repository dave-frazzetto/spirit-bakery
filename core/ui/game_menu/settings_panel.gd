class_name SettingsPanel
extends Control
## The Settings panel of the GameMenu (ADR player-settings-...): a "Graphics" heading with the switch "Disable
## camera movements" and an "Audio" heading with "Mute in the background". It reads and writes [PlayerSettings] and works while the tree is paused.

## Back or Esc: the menu closes the panel and shows itself again.
signal back_requested

@onready var _check: CheckButton = %DisableCameraCheck
@onready var _mute: CheckButton = %MuteInBackgroundCheck
@onready var _back: Button = %BackButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_check.button_pressed = PlayerSettings.disable_camera_movements
	_check.toggled.connect(PlayerSettings.set_disable_camera_movements)
	_mute.button_pressed = PlayerSettings.mute_in_background
	_mute.toggled.connect(PlayerSettings.set_mute_in_background)
	PlayerSettings.changed.connect(_on_setting_changed)
	_back.pressed.connect(back_requested.emit)
	_check.grab_focus()


func _exit_tree() -> void:
	if PlayerSettings.changed.is_connected(_on_setting_changed):
		PlayerSettings.changed.disconnect(_on_setting_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _on_setting_changed(_key: String) -> void:
	_check.set_pressed_no_signal(PlayerSettings.disable_camera_movements)
	_mute.set_pressed_no_signal(PlayerSettings.mute_in_background)
