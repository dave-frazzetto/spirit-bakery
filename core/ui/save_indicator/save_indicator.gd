extends CanvasLayer
## SaveIndicator autoload (PRD save-game): a small stirring cauldron under the [PauseButton] at the right edge that fades in
## while the game saves and fades out again. The gap between them is for its bubbles.
## Nothing to read or press stands there in any scene. No text: a red brew means the save failed. Above every other layer (Dialogic 20,
## the story fade 15, the prologue 50), always processing so it shows over the paused game menu, and it never takes
## input.

## Seconds the icon stays fully visible.
@export var display_sec: float = 1.5
## Seconds of the fade in and of the fade out.
@export_range(0.05, 1.0, 0.05) var fade_sec: float = 0.2
## How red the pot turns when the save failed ([member Cauldron.jinx_mix]; a red tint over the green brew would go brown).
@export_range(0.0, 1.0, 0.05) var failed_red: float = 1.0

## Steps the cauldron is run through before it first shows.
const SETTLE_STEPS := 20

@onready var _root: Control = %Root
@onready var _cauldron: Cauldron = %Cauldron

var _tween: Tween
var _failed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.modulate.a = 0.0
	_rest()
	# It first shows with its bubbles already up: long enough for the first one to reach the top.
	for i: int in SETTLE_STEPS:
		_cauldron.advance(_cauldron.bubble_rise / _cauldron.bubble_speed / SETTLE_STEPS)
	SaveGame.saving_started.connect(_on_saving_started)


## True while the icon is on screen (fading in, held or fading out).
func is_showing() -> bool:
	return _root.modulate.a > 0.0


## True while the icon is red for a failed save.
func is_failed() -> bool:
	return _failed


func _on_saving_started(_reason: StringName, show_icon: bool, ok: bool) -> void:
	if not show_icon:
		return
	_failed = not ok
	_cauldron.jinx_mix = failed_red if _failed else 0.0
	if _tween != null:
		_tween.kill()
	_root.visible = true
	_cauldron.stepped = false
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, fade_sec)
	_tween.tween_interval(display_sec)
	_tween.tween_property(_root, "modulate:a", 0.0, fade_sec)
	_tween.tween_callback(_rest)


## Off screen the cauldron stands still and is not drawn: hiding it alone would not stop its animation.
func _rest() -> void:
	_root.visible = false
	_cauldron.stepped = true
