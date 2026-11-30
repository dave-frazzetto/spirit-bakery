extends Control
## Dungeon node map (SDD 8). Placeholder showing the routing contract:
## combat and perk scenes are "called" with a return scene and payload.

@onready var _info: Label = %Info
@onready var _combat_button: Button = %CombatButton
@onready var _campfire_button: Button = %CampfireButton
@onready var _cauldron_button: Button = %CauldronButton
@onready var _altar_button: Button = %AltarButton
@onready var _leave_button: Button = %LeaveButton

var _payload: Dictionary = {}


func receive_payload(payload: Dictionary) -> void:
	_payload = payload


func _ready() -> void:
	_combat_button.pressed.connect(start_combat)
	_campfire_button.pressed.connect(_open_perk.bind(&"campfire"))
	_cauldron_button.pressed.connect(_open_perk.bind(&"cauldron"))
	_altar_button.pressed.connect(_open_perk.bind(&"altar"))
	_leave_button.pressed.connect(func() -> void: SceneRouter.goto(&"bakery"))
	var result: CombatResult = _payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	if result != null:
		_info.text = "Last combat: %s (health %d)" % ["won" if result.won else "lost", result.health]


func start_combat() -> void:
	var request := CombatRequest.new()
	request.deck = GameState.deck.duplicate()
	request.health = GameState.max_health
	request.max_health = GameState.max_health
	SceneRouter.goto(&"combat", {
		SceneRouter.KEY_COMBAT_REQUEST: request,
		SceneRouter.KEY_RETURN_SCENE: &"dungeon_map",
		SceneRouter.KEY_RETURN_PAYLOAD: {},
	})


func _open_perk(scene_id: StringName) -> void:
	SceneRouter.goto(scene_id, {
		SceneRouter.KEY_RETURN_SCENE: &"dungeon_map",
		SceneRouter.KEY_RETURN_PAYLOAD: {},
	})
