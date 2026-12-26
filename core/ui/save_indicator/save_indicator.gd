extends CanvasLayer
## SaveIndicator autoload (PRD save-game): a small stirring cauldron in the bottom-right corner that fades in while the
## game saves and fades out again. No text: a red brew means the save failed. Above every other layer (Dialogic 20,
## the story fade 15, the prologue 50), always processing so it shows over the paused game menu, and it never takes
## input.

## Seconds the icon stays fully visible.
@export var display_sec: float = 1.5
## Seconds of the fade in and of the fade out.
@export_range(0.05, 1.0, 0.05) var fade_sec: float = 0.2
## How red the pot turns when the save failed ([member Cauldron.jinx_mix]; a red tint over the green brew would go brown).
@export_range(0.0, 1.0, 0.05) var failed_red: float = 1.0

@onready var _root: Control = %Root
@onready var _cauldron: Cauldron = %Cauldron

var _tween: Tween
var _failed: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.modulate.a = 0.0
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
	_tween = create_tween()
	_tween.tween_property(_root, "modulate:a", 1.0, fade_sec)
	_tween.tween_interval(display_sec)
	_tween.tween_property(_root, "modulate:a", 0.0, fade_sec)
