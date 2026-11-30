extends Control
## Perk scene placeholder (SDD 8.4). Returns to the caller (the dungeon map).

@onready var _done_button: Button = %DoneButton


func _ready() -> void:
	_done_button.pressed.connect(leave)


func leave() -> void:
	SceneRouter.return_to_caller({}, &"dungeon_map")
