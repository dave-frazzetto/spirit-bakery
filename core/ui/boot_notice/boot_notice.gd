class_name BootNotice
extends Control
## The first screen of every launch (PRD save-game): a stirring cauldron, the same one the corner indicator shows while
## the game saves, and a notice that the game saves by itself. Fades to the main menu after [member hold_sec]; a key,
## a click or a touch skips it at once. Never saved, never reads the save (SaveGame loads it behind this screen).

## Seconds the notice stays before it fades out by itself.
@export var hold_sec: float = 3.0
## Seconds of the fade to the main menu.
@export var fade_sec: float = 0.5

var _leaving: bool = false


func _ready() -> void:
	var timer: SceneTreeTimer = get_tree().create_timer(hold_sec)
	timer.timeout.connect(_leave)


func _unhandled_input(event: InputEvent) -> void:
	var skip: bool = false
	if event is InputEventKey:
		skip = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventMouseButton:
		skip = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		skip = (event as InputEventScreenTouch).pressed
	if skip:
		get_viewport().set_input_as_handled()
		_leave()


## Fades out and routes to the main menu, once.
func _leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_sec)
	await tween.finished
	SceneRouter.goto(&"main_menu")
