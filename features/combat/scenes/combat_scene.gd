extends Control
## Combat scene placeholder (SDD 7.1). Reads a CombatRequest from the payload and
## reports a CombatResult back to the caller.

@onready var _info: Label = %Info
@onready var _win_button: Button = %WinButton
@onready var _lose_button: Button = %LoseButton

var _request: CombatRequest


func receive_payload(payload: Dictionary) -> void:
	_request = payload.get(SceneRouter.KEY_COMBAT_REQUEST) as CombatRequest


func _ready() -> void:
	if _request == null:
		_request = CombatRequest.new()
	_info.text = "Deck: %d cards, health %d/%d" % [_request.deck.size(), _request.health, _request.max_health]
	_win_button.pressed.connect(finish.bind(true))
	_lose_button.pressed.connect(finish.bind(false))


func finish(won: bool) -> void:
	var result := CombatResult.new()
	result.won = won
	result.health = _request.health if won else 0
	SceneRouter.return_to_caller({SceneRouter.KEY_COMBAT_RESULT: result}, &"main_menu")
