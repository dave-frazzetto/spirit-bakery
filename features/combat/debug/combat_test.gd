extends Control
## Combat test scene (SDD 7.10). Placeholder: starts a fight with the current deck.

@onready var _info: Label = %Info
@onready var _start_button: Button = %StartButton
@onready var _menu_button: Button = %MenuButton

var _payload: Dictionary = {}


func receive_payload(payload: Dictionary) -> void:
	_payload = payload


func _ready() -> void:
	_start_button.pressed.connect(start_fight)
	_menu_button.pressed.connect(func() -> void: SceneRouter.goto(&"main_menu"))
	var result: CombatResult = _payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	if result != null:
		_info.text = "Result: %s" % ("win" if result.won else "loss")


func start_fight() -> void:
	var request := CombatRequest.new()
	request.deck = GameState.deck.duplicate()
	SceneRouter.goto(&"combat", {
		SceneRouter.KEY_COMBAT_REQUEST: request,
		SceneRouter.KEY_RETURN_SCENE: &"combat_test",
	})
