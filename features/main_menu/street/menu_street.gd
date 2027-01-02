class_name MenuStreet
extends Control
## The night street behind the main menu: flat pieces drawn by tools/art/street, hung from the middle of the screen's bottom
## edge at one pixel size, so a wider screen shows more street and a taller one more sky. The chimney smokes and the two
## shop windows flicker: a [Timer] changes their frames a few times a second, nothing runs each frame.

## Seconds between two pictures of the smoke.
@export_range(0.05, 2.0, 0.01) var smoke_step_sec: float = 0.24
## How likely a window changes its light with each picture of the smoke.
@export_range(0.0, 1.0, 0.01) var flicker_chance: float = 0.22

@onready var _smoke: Sprite2D = %Smoke
@onready var _windows: Array[Sprite2D] = [%WindowLeft, %WindowRight]


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = smoke_step_sec
	timer.timeout.connect(_step)
	add_child(timer)
	timer.start()


func _step() -> void:
	_smoke.frame = (_smoke.frame + 1) % _smoke.hframes
	for window: Sprite2D in _windows:
		if randf() < flicker_chance:
			window.frame = randi() % window.hframes
