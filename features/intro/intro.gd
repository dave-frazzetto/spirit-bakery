extends Control
## Intro narrative scene (SDD 6.2). Placeholder: Continue goes to the bakery.

@onready var _continue_button: Button = %ContinueButton


func _ready() -> void:
	_continue_button.pressed.connect(finish)


func finish() -> void:
	GameState.set_flag(&"intro_seen")
	SceneRouter.goto(&"bakery")
