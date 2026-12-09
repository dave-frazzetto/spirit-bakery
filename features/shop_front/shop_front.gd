class_name ShopFront
extends Node3D
## The bakery's shop front (PRD bakery-day-loop FR-10, PRD cafe-and-popularity FR-12..FR-22): a walkable 2.5D room
## with the counter, the display shelf, the front entrance and the door back to the kitchen. The witch walks it like a
## dungeon room (core/world pieces); Obi follows her.
##
## Closed before tonight's Pastry Time and once today's session was held; open (sign OPEN) while
## [method DayCycle.shop_available]. The live session runs on a node-free [CafeSession] built by
## [method CafeBridge.start]; its events are recorded with [method CafeBridge.apply].
## TODO(stage 2 scene): open the session at the sign, play order spirits, guests, chairs, bubbles, the counter tray,
## Close shop and the end card on top of [CafeSession]. Until then this scene only shows the room and the sign.

## The customer prefab.
@export var shopper_scene: PackedScene
## The speech bubble prefab.
@export var bubble_scene: PackedScene
## From one place in the line to the next one, in metres (the counter spot is place 0).
@export var queue_step: Vector3 = Vector3(0, 0, 1.1)
## Customers in the line at once, the one at the counter included.
@export_range(1, 10) var max_in_line: int = 4
## Metres above a spirit's head where its bubble's tail points.
@export_range(0.0, 2.0, 0.05) var bubble_height: float = 0.25

@export_group("Sign")
@export var open_sign_text: String = "OPEN"
@export var closed_sign_text: String = "CLOSED"
@export var open_sign_color: Color = Color(0.55, 1.0, 0.55)
@export var closed_sign_color: Color = Color(1.0, 0.45, 0.4)

@export_group("Speech bubbles")
## Lines use {name}, {qty} and {pastry}.
@export var order_thanks_line: String = "Thank you! {qty} x {pastry}, as ordered."
@export var order_failed_line: String = "No {pastry}...? I ordered {qty}..."
@export var walk_in_line: String = "One {pastry}, please!"
@export var nothing_left_line: String = "Nothing left...?"

@onready var _witch: WorldWitch = %Witch
@onready var _obi: WorldObi = %Obi
@onready var _camera: FollowCamera = %Camera
@onready var _hud: ShopHud = %ShopHud
@onready var _door: KitchenDoor = %KitchenDoor
@onready var _sign: Label3D = %ShopSign
@onready var _prompt: Label3D = %InteractPrompt
@onready var _customers: Node3D = %Customers
@onready var _counter_spot: Marker3D = %CounterSpot
@onready var _entrance_inside: Marker3D = %EntranceInside
@onready var _entrance_outside: Marker3D = %EntranceOutside
@onready var _witch_spawn: Marker3D = %WitchSpawn
@onready var _cafe_tables: Node3D = %CafeTables

## Today's live session, null until the witch opens the shop (stage 2 scene work).
var session: CafeSession = null
var _interaction: String = ""
var _left: bool = false


func _ready() -> void:
	_camera.target = _witch
	_obi.target = _witch
	_witch.global_position = _witch_spawn.global_position * Vector3(1, 0, 1)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
	_witch.input_enabled = true
	_prompt.visible = false
	EventBus.bakery_upgrades_changed.connect(_refresh_cafe)
	_refresh_cafe()
	_refresh_state()


func _process(_delta: float) -> void:
	_check_door()


#region Host / test API
## True while the shop can hold today's session (Pastry Time done, session not held yet).
func is_open() -> bool:
	return DayCycle.shop_available()


func get_hud() -> ShopHud:
	return _hud


func get_witch() -> WorldWitch:
	return _witch


func get_door() -> KitchenDoor:
	return _door


## True when the cafe tables and chairs are shown (Open Cafe).
func has_cafe_tables() -> bool:
	return _cafe_tables.visible


func get_sign_text() -> String:
	return _sign.text


## Goes back to the kitchen (the kitchen door).
func go_to_kitchen() -> void:
	if _left:
		return
	_left = true
	_witch.input_enabled = false
	if session != null:
		CafeBridge.apply(session.close())
	SceneRouter.goto(&"bakery")
#endregion


func _refresh_cafe() -> void:
	_cafe_tables.visible = BakeryModifiers.current().cafe_tables


func _check_door() -> void:
	var verb: String = ""
	if not _left and _door.is_in_reach(_witch):
		verb = "kitchen"
	if verb != _interaction:
		_interaction = verb
		_hud.set_interaction(verb)
	# Touch mode has an on-screen button that names the action, so the floating prompt is keyboard only.
	_prompt.visible = not verb.is_empty() and not InputMode.is_touch()
	if verb.is_empty():
		return
	_prompt.global_position = _door.global_position + Vector3(0, 4.2, 0.3)
	_prompt.text = "E: kitchen"
	if Input.is_action_just_pressed(&"interact"):
		go_to_kitchen()


func _refresh_state() -> void:
	var open: bool = DayCycle.shop_available()
	_sign.text = open_sign_text if open else closed_sign_text
	_sign.modulate = open_sign_color if open else closed_sign_color
	if open:
		_hud.show_open("")
	else:
		_hud.show_closed()


func _screen_point(world: Vector3) -> Vector2:
	if _camera.is_position_behind(world):
		return get_viewport().get_visible_rect().get_center()
	return _camera.unproject_position(world)
