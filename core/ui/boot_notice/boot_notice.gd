class_name BootNotice
extends Control
## The screen after the studio logo on every launch (PRD save-game): a stirring cauldron, the same one the corner indicator shows while
## the game saves, and a notice that the game saves by itself. Fades to the main menu after [member hold_sec]; a key,
## a click or a touch skips it at once. Never saved, never reads the save (SaveGame loads it behind this screen).
## The game's one long loading happens behind it ([BootWarmUp]): it stays until that is done, whatever is pressed.

## Seconds the notice stays before it fades out by itself.
@export var hold_sec: float = 3.0
## Seconds the notice takes to come out of the black the studio logo ends on.
@export var fade_in_sec: float = 0.5
## Seconds of the fade to the main menu.
@export var fade_sec: float = 0.5
## Shown while the game loads; %d is the percentage.
@export var loading_format: String = "Loading... %d%%"

var _leaving: bool = false
var _loading: bool = false
## The notice was read (its time is over) or skipped: leave as soon as the loading is done.
var _leave_wanted: bool = false
var _fade_in_tween: Tween

## On its own canvas layer, above everything [BootWarmUp] draws.
@onready var _content: Control = %Content
@onready var _loading_label: Label = %Loading
@onready var _fade_in: ColorRect = %FadeIn


func _ready() -> void:
	_fade_in.show()
	_fade_in_tween = create_tween()
	_fade_in_tween.tween_property(_fade_in, "modulate:a", 0.0, fade_in_sec)
	var timer: SceneTreeTimer = get_tree().create_timer(hold_sec)
	timer.timeout.connect(_leave)
	if BootWarmUp.is_due():
		_load_game()


func _load_game() -> void:
	_loading = true
	_show_progress(0.0)
	# The loading freezes frames: the notice is out of the black before it starts, or the screen would stay dark.
	await _fade_in_tween.finished
	var warm_up := BootWarmUp.new()
	add_child(warm_up)
	warm_up.progressed.connect(_show_progress)
	await warm_up.run()
	warm_up.queue_free()
	_loading = false
	_loading_label.hide()
	if _leave_wanted:
		_leave()


func _show_progress(fraction: float) -> void:
	_loading_label.text = loading_format % roundi(fraction * 100.0)


## Before anything else gets it: the screens drawn under the notice must never see a key or a click.
func _input(event: InputEvent) -> void:
	var skip: bool = false
	if event is InputEventKey:
		skip = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventMouseButton:
		skip = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		skip = (event as InputEventScreenTouch).pressed
	if skip or _loading:
		get_viewport().set_input_as_handled()
	if skip:
		_leave()


## Fades out and routes to the main menu, once.
func _leave() -> void:
	_leave_wanted = true
	if _loading or _leaving or not is_inside_tree():
		return
	_leaving = true
	var tween: Tween = create_tween()
	tween.tween_property(_content, "modulate:a", 0.0, fade_sec)
	await tween.finished
	SceneRouter.goto(&"main_menu")
