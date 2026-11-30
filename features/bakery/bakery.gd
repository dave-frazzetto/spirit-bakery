extends Control
## Bakery kitchen (SDD 9). Placeholder: the door starts a dungeon run.

@onready var _info: Label = %Info
@onready var _door_button: Button = %DoorButton


func _ready() -> void:
	_door_button.pressed.connect(enter_dungeon)
	_info.text = "Ingredients: %s" % [GameState.ingredients]


func enter_dungeon() -> void:
	SceneRouter.goto(&"dungeon_map")
