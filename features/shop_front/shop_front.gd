class_name ShopFront
extends Node3D
## The bakery's shop front (PRD bakery-day-loop FR-10): a walkable 2.5D room with the counter, the display shelf,
## the front entrance and the door back to the kitchen. The witch walks it like a dungeon room (core/world pieces);
## Obi follows her.
##
## Closed (before tonight's Pastry Time): the sign reads CLOSED and nobody comes. Open: the day's customers
## ([member GameState.shop_customers], from [member GameState.shop_cursor]) come in one by one through the entrance,
## queue at the counter and, at the moment of the sale, the sale is applied ([method DayCycle.apply_next_customer]):
## a speech bubble tells how it went, coins fly to the Obols counter, and the spirit walks out. Pacing comes from
## [ShopConfig] through [ShopQueue]; the fast-forward button speeds it up, then serves everyone at once. Customers
## not served yet when the witch leaves are served next visit (or settled by Go to sleep).
## With the Open Cafe upgrade tables and chairs stand in the room; walk-ins who bought a drink (cafe upgrades) say
## so in their bubble and pay for it with the pastry.

## Pacing; null reads the designer file through [method DayCycle.shop_config].
@export var shop_config: ShopConfig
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
## Added on a new line when the walk-in also bought a drink.
@export var drink_suffix: String = "+ coffee"
## A walk-in who found no pastry but bought a drink.
@export var drink_only_line: String = "Nothing left...? Just a coffee, then."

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

var _queue: ShopQueue
## Customers walking to or standing in the line, front first.
var _line: Array[Shopper] = []
var _bubbles: Dictionary[Shopper, SpeechBubble] = {}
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
	var config: ShopConfig = shop_config if shop_config != null else DayCycle.shop_config()
	_queue = ShopQueue.new(config.seconds_per_customer, max_in_line)
	_hud.fast_forward_pressed.connect(fast_forward)
	EventBus.bakery_upgrades_changed.connect(_refresh_cafe)
	_refresh_cafe()
	_refresh_state()


func _process(delta: float) -> void:
	_update_customers(delta)
	_place_bubbles()
	_check_door()


#region Host / test API
func is_open() -> bool:
	return GameState.shop_open


## Customers of the day still to be served (walking in or not come yet).
func customers_left() -> int:
	return DayCycle.customers_left()


## Customers currently in the line (walking in or at the counter).
func get_line() -> Array[Shopper]:
	return _line.duplicate()


func get_queue() -> ShopQueue:
	return _queue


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


## The fast-forward button: first everything runs faster, the second press serves everyone at once.
func fast_forward() -> void:
	if not GameState.shop_open:
		return
	var pace: ShopQueue.Pace = _queue.advance_pace()
	if pace == ShopQueue.Pace.INSTANT:
		serve_everyone_now()
	else:
		for shopper: Shopper in _customers_in_room():
			shopper.speed_scale = _queue.speed()
	_refresh_state()


## Serves every customer left at once: the ones walking in vanish, the sales are applied and one coin burst flies.
## Returns the Obols earned.
func serve_everyone_now() -> int:
	_queue.pace = ShopQueue.Pace.INSTANT
	var keep: Array[Shopper] = []
	for shopper: Shopper in _line:
		if shopper.served:
			keep.append(shopper)
		else:
			_drop_bubble(shopper)
			shopper.vanish()
	for shopper: Shopper in keep:
		_send_away(shopper)
	_line.clear()
	var earned: int = 0
	var event: ShopCustomer = DayCycle.apply_next_customer()
	while event != null:
		earned += event.total_obols()
		event = DayCycle.apply_next_customer()
	if earned > 0:
		_hud.pop_coins(_screen_point(_counter_spot.global_position + Vector3.UP * 1.2), earned)
	_refresh_state()
	return earned


## Goes back to the kitchen (the kitchen door). Customers not served yet stay for the next visit.
func go_to_kitchen() -> void:
	if _left:
		return
	_left = true
	_witch.input_enabled = false
	SceneRouter.goto(&"bakery")
#endregion


#region Customers
func _update_customers(delta: float) -> void:
	if not GameState.shop_open or _left:
		return
	_queue.tick(delta)
	if _queue.should_spawn(_still_to_come(), _line.size()):
		_spawn_next()
	if _line.is_empty():
		return
	var front: Shopper = _line[0]
	if not front.served:
		if not front.is_walking():
			_serve(front)
		return
	front.service_left -= delta * _queue.speed()
	if front.service_left <= 0.0:
		_line.pop_front()
		_send_away(front)
		_move_line_up()


## Customers of the day neither served nor in the line yet.
func _still_to_come() -> int:
	var waiting: int = 0
	for shopper: Shopper in _line:
		if not shopper.served:
			waiting += 1
	return DayCycle.customers_left() - waiting


func _spawn_next() -> void:
	var index: int = GameState.shop_cursor + _line.filter(func(s: Shopper) -> bool: return not s.served).size()
	if index >= GameState.shop_customers.size() or shopper_scene == null:
		return
	var event: ShopCustomer = GameState.shop_customers[index]
	var shopper := shopper_scene.instantiate() as Shopper
	shopper.setup(event.customer_name, event.customer_color)
	shopper.event = event
	shopper.speed_scale = _queue.speed()
	_customers.add_child(shopper)
	shopper.global_position = _entrance_outside.global_position
	shopper.appear()
	var path: Array[Vector3] = [_entrance_inside.global_position, _slot(_line.size())]
	shopper.walk(path)
	_line.append(shopper)
	_queue.mark_spawned()


## The front customer reached the counter: the sale happens now.
func _serve(front: Shopper) -> void:
	front.served = true
	var event: ShopCustomer = DayCycle.apply_next_customer()
	if event == null:
		front.service_left = 0.0
		return
	front.event = event
	front.service_left = _queue.service_seconds()
	var bubble := bubble_scene.instantiate() as SpeechBubble if bubble_scene != null else null
	if bubble != null:
		_hud.add_bubble(bubble)
		_bubbles[front] = bubble
		bubble.say(line_for(event), _mood_for(event))
		bubble.point_at(_screen_point(front.top(bubble_height)))
	if event.total_obols() > 0:
		_hud.pop_coins(_screen_point(front.top(0.0)), event.total_obols(), _queue.speed())
	_refresh_state()


## What [param event]'s customer says at the counter.
func line_for(event: ShopCustomer) -> String:
	var values: Dictionary = {"name": event.customer_name, "qty": event.quantity,
			"pastry": _pastry_name(event.recipe_id)}
	if event.kind == ShopCustomer.Kind.ORDER:
		return (order_thanks_line if event.success else order_failed_line).format(values)
	if event.success:
		var line: String = walk_in_line.format(values)
		return line + "\n" + drink_suffix if event.drink_obols > 0 else line
	return drink_only_line.format(values) if event.drink_obols > 0 else nothing_left_line.format(values)


func _mood_for(event: ShopCustomer) -> SpeechBubble.Mood:
	if event.success:
		return SpeechBubble.Mood.HAPPY
	return SpeechBubble.Mood.NEUTRAL if event.drink_obols > 0 else SpeechBubble.Mood.SAD


func _send_away(shopper: Shopper) -> void:
	_drop_bubble(shopper)
	var path: Array[Vector3] = [_entrance_inside.global_position, _entrance_outside.global_position]
	shopper.walk(path)
	shopper.arrived.connect(shopper.vanish, CONNECT_ONE_SHOT)


func _move_line_up() -> void:
	for i: int in _line.size():
		var shopper: Shopper = _line[i]
		var slot: Vector3 = _slot(i)
		if shopper.destination().distance_to(slot) > 0.01:
			# Still coming in: keep the way through the entrance, only the end of the walk changes.
			var path: Array[Vector3] = [slot]
			if shopper.points_left() > 1:
				path.push_front(_entrance_inside.global_position)
			shopper.walk(path)


func _slot(index: int) -> Vector3:
	return ShopQueue.slot_position(_counter_spot.global_position, queue_step, index)


func _customers_in_room() -> Array[Shopper]:
	var all: Array[Shopper] = []
	for child: Node in _customers.get_children():
		if child is Shopper and not child.is_queued_for_deletion():
			all.append(child as Shopper)
	return all


func _drop_bubble(shopper: Shopper) -> void:
	if _bubbles.has(shopper):
		var bubble: SpeechBubble = _bubbles[shopper]
		_bubbles.erase(shopper)
		if is_instance_valid(bubble):
			bubble.dismiss()


func _place_bubbles() -> void:
	for shopper: Shopper in _bubbles.keys():
		if not is_instance_valid(shopper) or not is_instance_valid(_bubbles[shopper]):
			_bubbles.erase(shopper)
			continue
		var at: Vector3 = shopper.top(bubble_height)
		var bubble: SpeechBubble = _bubbles[shopper]
		bubble.visible = not _camera.is_position_behind(at)
		bubble.point_at(_camera.unproject_position(at))


func _pastry_name(id: StringName) -> String:
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id == id:
			return recipe.display_name
	return String(id).capitalize()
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
	var open: bool = GameState.shop_open
	_sign.text = open_sign_text if open else closed_sign_text
	_sign.modulate = open_sign_color if open else closed_sign_color
	if open:
		_hud.show_open(DayCycle.customers_left(), _queue.pace)
	else:
		_hud.show_closed()


func _screen_point(world: Vector3) -> Vector2:
	if _camera.is_position_behind(world):
		return get_viewport().get_visible_rect().get_center()
	return _camera.unproject_position(world)
