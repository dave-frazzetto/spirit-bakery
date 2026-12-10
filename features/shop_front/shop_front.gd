class_name ShopFront
extends Node3D
## The bakery's shop front (PRD bakery-day-loop FR-10, PRD cafe-and-popularity FR-12..FR-22): a walkable 2.5D room
## with the counter, the shop sign, the display shelf, the front entrance, the cafe tables (Open Cafe) and the door
## back to the kitchen. The witch walks it like a dungeon room (core/world pieces); Obi follows her.
##
## Order spirits come first (ADR cafe-session-is-a-fixed-time-window): the first time the witch enters after Pastry
## Time, every order not collected yet comes at once ([method CafeBridge.order_pickup]). The spirits walk in together,
## line up at the counter and collect in turn (speech bubble, coins to the Obols counter, the sale recorded there);
## fast forward speeds them up, then serves them all at once.
## [br]The sign opens the cafe (Open Cafe owned, once a day after Pastry Time, [method CafeBridge.can_start]): a
## node-free [CafeSession] built by [method CafeBridge.start] that this scene drives with [method CafeSession.advance]
## every frame and the witch's commands. Every event it returns is animated here and recorded into GameState with
## [method CafeBridge.apply_one] (the happy bonus with the end card, everything else at once). The session is a time
## window: an [Hourglass] (its own canvas layer, above the espresso overlay) shows the time left; when it runs out
## everyone leaves with no penalty. Fast forward during the cafe runs the time out at once.
## [br]Guests arrive at the popularity's pace: they stand in a
## seat queue inside the entrance, walk to a free chair (a [CafeTable] seat), show an order bubble ([GuestBubble]:
## the pastry's icon and a patience clock) and wait. The witch takes a pastry from the counter tray, carries it
## (its badge floats above her head) and serves it at a table. Close shop (HUD) ends the session early; leaving through the
## kitchen door asks first. Every session ends with its card ([SessionEndCard]).
## [br]With the Espresso Machine owned ([member BakeryModifiers.espresso_machine]) the machine stands on the counter:
## using it with empty hands while the cafe is open brings up the espresso mini game ([EspressoGame], FR-23..FR-27), a
## full-screen overlay; the session keeps running underneath and the witch stands still. With the Milk Steamer too
## ([member BakeryModifiers.milk_steamer]) its milk station works (stage 4: cappuccinos). Stage 5 (FR-23, FR-26,
## FR-29): guests' bubbles may ask for a drink (its own patience clock). At the machine with empty hands, no open drink
## bubble opens the game with no ticket, one opens it on that bubble's ticket, several bring up the ticket rail
## ([TicketRail], oldest first) to pick one; the overlay shows the ticket's drink and its guest's patience clock. The
## finished drink goes into her hands ([method CafeSession.hold_item]), not bound to the ticket's guest: she serves it
## at a table like a pastry (the chair whose drink bubble it matches first). A drink nobody wants is poured away at
## the counter or the machine. When the time runs out the overlay closes and her hands are emptied.

## The spirit prefab (order spirits and guests).
@export var shopper_scene: PackedScene
## The speech bubble prefab (order spirits, guests turned away).
@export var bubble_scene: PackedScene
## The seated guest's order bubble prefab.
@export var guest_bubble_scene: PackedScene
## From one place in the counter line to the next one, in metres (the counter spot is place 0).
@export var queue_step: Vector3 = Vector3(0, 0, 1.1)
## From one place in the guests' seat queue to the next one, in metres (the SeatQueueSpot marker is place 0).
@export var seat_queue_step: Vector3 = Vector3(0, 0, -0.95)
## Metres above a spirit's head where its bubble's tail points.
@export_range(0.0, 2.0, 0.05) var bubble_height: float = 0.25
## How far a seated guest's bubble leans away from its table neighbour's (share of the bubble's width).
@export_range(0.0, 0.4, 0.01) var seat_bubble_lean: float = 0.3
## Seconds an order spirit stays at the counter after its sale.
@export_range(0.0, 10.0, 0.1) var order_service_seconds: float = 1.6
## How much faster the order spirits walk and collect while fast forward is on.
@export_range(1.0, 10.0, 0.5) var fast_forward_speed: float = 4.0
## Metres between two order spirits as they walk in together.
@export_range(0.0, 5.0, 0.1) var order_spawn_gap: float = 1.2
## Seconds a leaving guest's bubble stays up while it walks away.
@export_range(0.0, 5.0, 0.1) var leaving_bubble_seconds: float = 1.4
## Seconds a refused delivery's line shows.
@export_range(0.0, 5.0, 0.1) var refused_seconds: float = 1.6
## How far the hourglass moves while the espresso mini game is open (its ticket clock sits at the top centre).
@export var espresso_hourglass_shift: Vector2 = Vector2(110, 0)
## Metres above the witch's head where the carried item's badge hangs.
@export_range(0.0, 2.0, 0.05) var held_item_height: float = 0.3

@export_group("Sign")
@export var open_sign_text: String = "OPEN"
@export var closed_sign_text: String = "CLOSED"
@export var open_sign_color: Color = Color(0.55, 1.0, 0.55)
@export var closed_sign_color: Color = Color(1.0, 0.45, 0.4)

@export_group("Prompts")
## Floating prompts (keyboard). {pastry} is the carried pastry.
@export var open_prompt: String = "E: open the cafe"
@export var kitchen_prompt: String = "E: kitchen"
@export var counter_prompt: String = "E: counter"
@export var put_back_prompt: String = "E: put back {pastry}"
@export var serve_prompt: String = "E: serve {pastry}"
## At the espresso machine.
@export var espresso_prompt: String = "E: espresso machine"
## Carrying a drink at the counter or the machine: it is poured away. {pastry} is the drink.
@export var pour_away_prompt: String = "E: pour away {pastry}"
## Shown at the sign (keyboard and touch) when the shop cannot open.
@export var bake_first_text: String = "Bake tonight's pastries first"
@export var closed_today_text: String = "Closed for today"
## Shown at the sign (keyboard and touch) without the Open Cafe upgrade.
@export var no_cafe_text: String = "The cafe needs the Open Cafe upgrade"
@export var counter_empty_text: String = "Nothing left on the counter"
## Shown at the espresso machine (keyboard and touch) while the cafe is not open.
@export var espresso_closed_text: String = "Open the cafe to brew espresso"
## Shown at the espresso machine while the witch carries a pastry.
@export var espresso_hands_full_text: String = "Hands full"
## The touch interact button's words.
@export var open_verb: String = "open cafe"
@export var kitchen_verb: String = "kitchen"
@export var counter_verb: String = "counter"
@export var put_back_verb: String = "put back"
@export var serve_verb: String = "serve"
@export var espresso_verb: String = "espresso"
@export var pour_away_verb: String = "pour away"

@export_group("Status")
@export var ready_text: String = "Pastries ready: open the cafe at the sign."
@export var done_text: String = "Closed for today. Open again after tomorrow's Pastry Time."
## Pastry Time done, the orders collected, no Open Cafe.
@export var orders_only_text: String = "Today's orders are collected. Guests come once the cafe is open (Open Cafe)."
## {left}: order spirits still collecting.
@export var orders_status: String = "Order spirits collecting: {left}"
## {arrived}, {waiting}.
@export var guests_status: String = "Guests: {arrived}    waiting for a chair: {waiting}"
## Added under the status while the witch carries something; {pastry}.
@export var carrying_status: String = "Carrying: {pastry}"

@export_group("Speech bubbles")
## Order spirit lines use {name}, {qty} and {pastry}.
@export var order_thanks_line: String = "Thank you! {qty} x {pastry}, as ordered."
@export var order_failed_line: String = "No {pastry}...? I ordered {qty}..."
## Guest lines.
@export var served_line: String = "Thank you!"
@export var eating_line: String = "Mmm..."
@export var wrong_item_line: String = "That's not what I ordered..."
@export var expired_line: String = "Too slow..."
@export var refused_line: String = "I didn't ask for that."
@export var turned_away_line: String = "Nothing for me today..."


## An order spirit on its way to the counter (or standing at it).
class OrderVisit:
	extends RefCounted
	var shopper: Shopper
	## Its ORDER_COLLECTED / ORDER_FAILED event, recorded when it reaches the counter.
	var outcome: CafeSession.Event
	var served: bool = false
	var service_left: float = 0.0


## A cafe guest in the room.
class GuestView:
	extends RefCounted
	var shopper: Shopper
	var bubble: GuestBubble


## A bubble hanging over a spirit. Bubbles and spirits free themselves on their own tweens, so the fields are
## untyped: a freed object must never reach a typed variable, a typed parameter or a typed Dictionary key (Godot
## raises "previously freed instance" there, which halts the game in the editor). Check is_instance_valid first.
class BubbleAnchor:
	extends RefCounted
	var bubble: Object
	var shopper: Object


## What the witch can do (or read) where she stands.
class Interaction:
	extends RefCounted
	var verb: String = ""
	var text: String = ""
	var action: Callable
	var at: Vector3
	var distance: float = INF


## Placeholder colours of an unknown pastry or drink.
const PASTRY_COLOR := Color(0.9, 0.8, 0.6)
const DRINK_COLOR := Color(0.4, 0.25, 0.15)

@onready var _witch: WorldWitch = %Witch
@onready var _obi: WorldObi = %Obi
@onready var _camera: FollowCamera = %Camera
@onready var _hud: ShopHud = %ShopHud
@onready var _door: KitchenDoor = %KitchenDoor
@onready var _sign: Label3D = %ShopSign
@onready var _sign_spot: ShopSpot = %SignSpot
@onready var _tray_spot: ShopSpot = %TraySpot
@onready var _customers: Node3D = %Customers
@onready var _counter_spot: Marker3D = %CounterSpot
@onready var _seat_queue_spot: Marker3D = %SeatQueueSpot
@onready var _entrance_inside: Marker3D = %EntranceInside
@onready var _entrance_outside: Marker3D = %EntranceOutside
@onready var _witch_spawn: Marker3D = %WitchSpawn
@onready var _cafe_tables: Node3D = %CafeTables
@onready var _espresso_machine: Node3D = %EspressoMachine
@onready var _espresso_spot: ShopSpot = %EspressoSpot
@onready var _espresso: EspressoGame = %EspressoGame
@onready var _hourglass: Hourglass = %Hourglass

## Today's cafe session, null until the witch opens the cafe.
var session: CafeSession = null
## Order spirits walking in or at the counter, front first.
var _line: Array[OrderVisit] = []
## Order index -> its visit, until the sale is recorded.
var _visits: Dictionary[int, OrderVisit] = {}
var _guests: Dictionary[int, GuestView] = {}
## Guest ids standing in the seat queue, front first.
var _seat_line: Array[int] = []
## Bubbles hanging over a spirit (see BubbleAnchor).
var _anchors: Array[BubbleAnchor] = []
## Chair -> where its guest sits.
var _seat_positions: Array[Vector3] = []
## Placed table -> its chairs (indices into _seat_positions).
var _table_seats: Dictionary[CafeTable, Array] = {}
var _end_event: CafeSession.Event = null
var _end_applied: bool = false
var _card_shown: bool = false
var _leave_after_card: bool = false
var _fast: bool = false
var _interaction: String = ""
var _status_shown: String = ""
var _panels_hidden: bool = false
var _left: bool = false
## The drink bubbles the ticket rail shows, oldest first.
var _rail_bubbles: Array[CafeSession.Bubble] = []


func _ready() -> void:
	_camera.target = _witch
	_obi.target = _witch
	_witch.global_position = _witch_spawn.global_position * Vector3(1, 0, 1)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
	_witch.input_enabled = true
	_hud.fast_forward_pressed.connect(fast_forward)
	_hud.close_shop_pressed.connect(close_shop)
	_hud.leave_confirmed.connect(leave_now)
	_hud.pastry_picked.connect(func(id: StringName) -> void: pick_up(id))
	_hud.tray_closed.connect(close_tray)
	_hud.ticket_picked.connect(func(index: int) -> void: pick_ticket(index))
	_hud.ticket_rail_closed.connect(close_ticket_rail)
	_hud.end_card_continued.connect(continue_after_card)
	_espresso.drink_finished.connect(_on_drink_finished)
	EventBus.bakery_upgrades_changed.connect(_refresh_cafe)
	_refresh_cafe()
	_refresh_state()
	_welcome_order_spirits()


func _process(delta: float) -> void:
	if is_session_running() or _ending():
		_tick(delta)
	if not _line.is_empty():
		_update_line(delta)
		_refresh_status()
	_place_bubbles()
	_place_held()
	_check_interactions()


func _exit_tree() -> void:
	_close_session_quietly()


#region Host / test API
## True when the witch can open the cafe at the sign now (Open Cafe owned, Pastry Time done, not held yet today).
func can_open() -> bool:
	return session == null and CafeBridge.can_start()


## True while order spirits are in the room (walking in, or at the counter before their sale).
func has_order_spirits() -> bool:
	return not _line.is_empty() or not _visits.is_empty()


## The hourglass over the cafe (shown while the session runs).
func get_hourglass() -> Hourglass:
	return _hourglass


## True while today's session runs (opened, not ended).
func is_session_running() -> bool:
	return session != null and not session.is_ended()


func get_session() -> CafeSession:
	return session


func get_hud() -> ShopHud:
	return _hud


func get_witch() -> WorldWitch:
	return _witch


func get_door() -> KitchenDoor:
	return _door


## True when the cafe tables and chairs are shown (Open Cafe).
func has_cafe_tables() -> bool:
	return _cafe_tables.visible


## Chairs the session gets (the placed tables' seats; 0 without Open Cafe).
func seat_count() -> int:
	return _seat_positions.size()


## The placed cafe tables (none without Open Cafe).
func get_tables() -> Array[CafeTable]:
	var out: Array[CafeTable] = []
	out.assign(_table_seats.keys())
	return out


## The table chair [param seat] belongs to, null for none.
func table_of_seat(seat: int) -> CafeTable:
	for table: CafeTable in _table_seats:
		if _table_seats[table].has(seat):
			return table
	return null


func get_sign_text() -> String:
	return _sign.text


## The carried item's name shown above the witch ("" with empty hands).
func held_item_text() -> String:
	return _hud.get_held_badge().item_name()


## The order bubble of guest [param guest_id], null when it has none.
func guest_bubble(guest_id: int) -> GuestBubble:
	var view: GuestView = _guests.get(guest_id, null)
	return view.bubble if view != null and is_instance_valid(view.bubble) else null


## Guests standing in the seat queue, front first (ids).
func seat_line() -> Array[int]:
	return _seat_line.duplicate()


func is_end_card_shown() -> bool:
	return _hud.get_end_card().visible


func is_tray_open() -> bool:
	return _hud.get_tray().visible


## True when the espresso machine stands on the counter (Espresso Machine owned).
func has_espresso_machine() -> bool:
	return _espresso_machine.visible


func is_espresso_open() -> bool:
	return _espresso.is_open()


func get_espresso() -> EspressoGame:
	return _espresso


## The espresso machine (FR-23): while the session runs and the witch's hands are empty, opens the mini game with no
## ticket when no drink bubble is open, on the only open drink bubble's ticket, or shows the ticket rail when several
## are open (the game opens once one is picked). The milk station works with the Milk Steamer owned. False when
## neither could open.
func open_espresso() -> bool:
	if not _can_use_espresso():
		return false
	close_tray()
	var open: Array[CafeSession.Bubble] = session.open_drink_bubbles()
	if open.size() > 1:
		_open_ticket_rail(open)
		return true
	_open_espresso_on(open[0] if not open.is_empty() else null)
	return true


func is_ticket_rail_open() -> bool:
	return _hud.get_ticket_rail().visible


## The drink bubbles the ticket rail shows, oldest first (empty while it is closed).
func ticket_rail_bubbles() -> Array[CafeSession.Bubble]:
	return _rail_bubbles.duplicate() if is_ticket_rail_open() else [] as Array[CafeSession.Bubble]


## The ticket rail's pick: opens the mini game on ticket [param index] (oldest first). False when it cannot.
func pick_ticket(index: int) -> bool:
	if not is_ticket_rail_open() or index < 0 or index >= _rail_bubbles.size():
		return false
	var bubble: CafeSession.Bubble = _rail_bubbles[index]
	close_ticket_rail()
	if not _can_use_espresso():
		return false
	_open_espresso_on(bubble)
	return true


func close_ticket_rail() -> void:
	_rail_bubbles.clear()
	_hud.get_ticket_rail().close()


## The ticket the mini game opens with for [param bubble] (an empty ticket for null): its drink and a Callable giving
## its guest's patience left (0 once the bubble is no longer open).
func ticket_for(bubble: CafeSession.Bubble) -> Dictionary:
	if bubble == null:
		return {}
	return {EspressoGame.TICKET_DRINK: bubble.id, EspressoGame.TICKET_PATIENCE: func() -> float:
		return bubble.patience_ratio() if bubble.state == CafeSession.BubbleState.OPEN else 0.0}


func _can_use_espresso() -> bool:
	return has_espresso_machine() and is_session_running() and not session.is_holding() and not _espresso.is_open() \
			and not is_ticket_rail_open()


func _open_espresso_on(bubble: CafeSession.Bubble) -> void:
	_espresso.open(DayCycle.bakery_settings(), DayCycle.drink_menu(), BakeryModifiers.current().milk_steamer,
			ticket_for(bubble))


func _open_ticket_rail(bubbles: Array[CafeSession.Bubble]) -> void:
	_rail_bubbles = bubbles.duplicate()
	var entries: Array[Dictionary] = []
	for bubble: CafeSession.Bubble in bubbles:
		var drink: DrinkData = DayCycle.drink_menu().find(bubble.id)
		var g: CafeSession.Guest = session.guest(bubble.guest_id)
		entries.append({"texture": drink.icon if drink != null else null,
				"color": drink.placeholder_color if drink != null else DRINK_COLOR,
				"name": _drink_name(bubble.id), "detail": g.customer_name if g != null else ""})
	_hud.get_ticket_rail().open(entries)


## The sign's action: opens today's cafe session (FR-12), its hourglass starts. Order spirits still in the room
## collect at once first. False when the cafe cannot open.
func open_shop() -> bool:
	if not can_open():
		return false
	if has_order_spirits():
		serve_orders_now()
	session = CafeBridge.start(seat_count())
	if session == null:
		return false
	# Guests walk to their chair; their patience clocks start when they sit down there.
	session.set_guests_walk_to_seats(true)
	_refresh_state()
	# The first guest comes at once.
	_handle(session.advance(0.0))
	_refresh_hourglass()
	_refresh_status()
	return true


## Close shop: ends the session now, without penalty, and shows the end card.
func close_shop() -> void:
	if not is_session_running():
		return
	close_tray()
	_handle(session.close())
	_finish_session()


## The kitchen door: leaves for the bakery, after a confirm while a session runs.
func go_to_kitchen() -> void:
	if _left:
		return
	if is_session_running():
		close_tray()
		_hud.show_leave_confirm()
		return
	_leave()


## The confirm's Leave: closes the shop (end card), then leaves on Continue.
func leave_now() -> void:
	_hud.hide_leave_confirm()
	if not is_session_running():
		_leave()
		return
	_leave_after_card = true
	close_shop()


## The end card's Continue.
func continue_after_card() -> void:
	_hud.get_end_card().hide_card()
	if _leave_after_card:
		_leave()
		return
	_refresh_state()


## Fast forward: with order spirits in the room the first press speeds them up and the second serves them all at
## once; during the cafe it runs the time out (the session ends as when the hourglass empties).
func fast_forward() -> void:
	# The F shortcut reaches the HUD button even behind a panel (tray, espresso game): it must not act unseen.
	if _panel_open():
		return
	if has_order_spirits():
		if not _fast:
			_fast = true
			for visit: OrderVisit in _line:
				visit.shopper.speed_scale = fast_forward_speed
		else:
			serve_orders_now()
	elif is_session_running():
		run_out_now()
	_refresh_status()


## The cafe's time runs out now (fast forward): everyone leaves with no penalty, then the end card.
func run_out_now() -> void:
	if not is_session_running():
		return
	close_tray()
	_handle(session.run_out())
	_finish_session()


## Every order spirit in the room collects at once (no walk); one coin burst flies from the counter.
func serve_orders_now() -> void:
	var obols: int = 0
	for visit: OrderVisit in _line:
		if not visit.served:
			obols += visit.outcome.obols if visit.outcome != null else 0
			_record_visit(visit)
			_drop_bubbles_of(visit.shopper)
			visit.shopper.vanish()
		else:
			_send_away(visit.shopper)
	_line.clear()
	for visit: OrderVisit in _visits.values():
		obols += visit.outcome.obols if visit.outcome != null else 0
		_record_visit(visit)
	_visits.clear()
	_fast = false
	if obols > 0:
		_hud.pop_coins(_screen_point(_counter_spot.global_position + Vector3.UP * 1.2), obols)
	_refresh_state()


## Advances the session by [param seconds] in steps of [param step] (tests: time passes without waiting).
func step_session(seconds: float, step: float = 0.5) -> void:
	var left: float = seconds
	while left > 0.0 and (is_session_running() or _ending()):
		var dt: float = minf(step, left)
		_tick(dt)
		left -= dt


## Test API: every seated guest still walking to its chair sits down at once (its request bubble pops up).
func seat_guests_now() -> void:
	for id: int in _guests.keys():
		var view: GuestView = _guests[id]
		if is_instance_valid(view.shopper) and not is_instance_valid(view.bubble):
			var guest: CafeSession.Guest = session.guest(id) if session != null else null
			if guest != null and guest.state == CafeSession.GuestState.SEATED and guest.walking:
				view.shopper.finish_walk()
				_handle(session.sit_down(id))


## Opens the counter tray (interact at the counter with empty hands).
func open_tray() -> void:
	if not is_session_running() or session.is_holding():
		return
	var entries: Array[Dictionary] = []
	var stock: Dictionary[StringName, int] = session.stock()
	var ids: Array[StringName] = []
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and stock.has(recipe.id):
			ids.append(recipe.id)
	for id: StringName in stock:
		if not ids.has(id):
			ids.append(id)
	for id: StringName in ids:
		var recipe: RecipeData = _recipe(id)
		entries.append({"id": id, "texture": recipe.icon if recipe != null else null,
				"color": recipe.placeholder_color if recipe != null else PASTRY_COLOR,
				"name": _pastry_name(id), "count": stock[id]})
	_hud.get_tray().open(entries)


func close_tray() -> void:
	_hud.get_tray().close()


## Takes one [param recipe_id] from the counter into the witch's hands (a tray slot). True when she took it.
func pick_up(recipe_id: StringName) -> bool:
	close_tray()
	if not is_session_running():
		return false
	var events: Array[CafeSession.Event] = session.pick_up(recipe_id)
	_handle(events)
	return not events.is_empty()


## Puts the carried pastry back on the counter. True when something was put back.
func put_back() -> bool:
	if not is_session_running():
		return false
	var events: Array[CafeSession.Event] = session.put_back()
	_handle(events)
	return not events.is_empty()


## Serves the carried item at [param table] (FR-18: the nearer chair whose bubble matches, else the nearer seated
## guest). Returns the chair served, -1 when nobody there could take it.
func deliver_at(table: CafeTable) -> int:
	var seat: int = _seat_for(table)
	if seat >= 0:
		deliver(seat)
	return seat


## Hands the carried item to the guest on chair [param seat]. Returns the session's events.
func deliver(seat: int) -> Array[CafeSession.Event]:
	if not is_session_running():
		return [] as Array[CafeSession.Event]
	var events: Array[CafeSession.Event] = session.deliver(seat)
	_handle(events)
	return events
#endregion


#region Session
func _tick(delta: float) -> void:
	if is_session_running():
		_handle(session.advance(delta))
	_refresh_guest_bubbles()
	_refresh_hourglass()
	if _end_event != null and not _card_shown:
		_finish_session()
	_refresh_status()


## Ended by the rules, end card not shown yet.
func _ending() -> bool:
	return session != null and session.is_ended() and not _card_shown


func _refresh_hourglass() -> void:
	var running: bool = is_session_running()
	_hourglass.visible = running
	if running:
		_hourglass.set_time(session.time_left(), session.duration())
		_hourglass.offset = espresso_hourglass_shift if is_espresso_open() else Vector2.ZERO


## Animates [param events] and records into GameState the ones that are not deferred (an order's sale waits for
## its spirit at the counter, the happy bonus for the end card).
func _handle(events: Array[CafeSession.Event]) -> void:
	for event: CafeSession.Event in events:
		match event.kind:
			CafeSession.EventKind.ORDER_SPIRIT_ARRIVED:
				_on_order_arrived(event)
			CafeSession.EventKind.ORDER_COLLECTED, CafeSession.EventKind.ORDER_FAILED:
				_on_order_outcome(event)
			CafeSession.EventKind.SESSION_ENDED:
				_end_event = event
				_fast = false
			_:
				CafeBridge.apply_one(event)
				_animate_guest_event(event)
	if not events.is_empty():
		# A delivery empties the hands without its own event.
		_refresh_held()


func _animate_guest_event(event: CafeSession.Event) -> void:
	match event.kind:
		CafeSession.EventKind.GUEST_ARRIVED:
			_on_guest_arrived(event)
		CafeSession.EventKind.GUEST_QUEUED:
			if not _seat_line.has(event.guest_id):
				_seat_line.append(event.guest_id)
			_layout_seat_line()
		CafeSession.EventKind.GUEST_SAT:
			_on_guest_sat(event)
		CafeSession.EventKind.GUEST_SETTLED:
			var g: CafeSession.Guest = session.guest(event.guest_id)
			_show_guest_bubble(event.guest_id, g.seat if g != null else event.seat)
		CafeSession.EventKind.GUEST_TURNED_AWAY:
			_on_guest_turned_away(event)
		CafeSession.EventKind.BUBBLE_SERVED, CafeSession.EventKind.BUBBLE_FAILED, \
				CafeSession.EventKind.BUBBLE_EXPIRED:
			_on_bubble_resolved(event)
		CafeSession.EventKind.DELIVERY_REFUSED:
			var view: GuestView = _guests.get(event.guest_id, null)
			if view != null and is_instance_valid(view.bubble):
				view.bubble.flash_line(refused_line, refused_seconds)
		CafeSession.EventKind.GUEST_EATING:
			var view: GuestView = _guests.get(event.guest_id, null)
			if view != null and is_instance_valid(view.bubble):
				view.bubble.set_line(eating_line, SpeechBubble.Mood.HAPPY)
		CafeSession.EventKind.GUEST_LEFT:
			_on_guest_left(event)


## The mini game closed: a finished drink goes into the witch's hands.
func _on_drink_finished(drink: DrinkData) -> void:
	if drink == null or not is_session_running():
		return
	_handle(session.hold_item(CafeSession.ItemKind.DRINK, drink.id))
	_refresh_status()


func _finish_session() -> void:
	if _card_shown:
		return
	_card_shown = true
	_fast = false
	close_tray()
	close_ticket_rail()
	_espresso.close_without_drink()
	_hud.hide_leave_confirm()
	_apply_end()
	_refresh_held()
	_hourglass.visible = false
	_hud.get_end_card().show_summary(session.summary())
	_refresh_state()


func _apply_end() -> void:
	if _end_event != null and not _end_applied:
		_end_applied = true
		CafeBridge.apply_one(_end_event)


## Leaving or freed mid-session: everything decided reaches GameState, with no animation (order spirits' sales and
## the cafe session's end).
func _close_session_quietly() -> void:
	for visit: OrderVisit in _visits.values():
		_record_visit(visit)
	_visits.clear()
	if session == null:
		return
	if not session.is_ended():
		for event: CafeSession.Event in session.close():
			if event.kind == CafeSession.EventKind.SESSION_ENDED:
				_end_event = event
			else:
				CafeBridge.apply_one(event)
	_apply_end()


func _leave() -> void:
	if _left:
		return
	_left = true
	_witch.input_enabled = false
	_close_session_quietly()
	SceneRouter.goto(&"bakery")
#endregion


#region Order spirits
## On entry: today's order spirits not collected yet all come in together (none before Pastry Time).
func _welcome_order_spirits() -> void:
	_handle(CafeBridge.order_pickup())
	_refresh_state()


func _on_order_arrived(event: CafeSession.Event) -> void:
	var visit := OrderVisit.new()
	_visits[event.order_index] = visit
	if shopper_scene == null:
		return
	var place: int = _line.size()
	visit.shopper = _spawn(event.customer_name, event.customer_color)
	# They come in together: each starts a step further out, so they walk in single file.
	var outward: Vector3 = (_entrance_outside.global_position - _entrance_inside.global_position).normalized()
	visit.shopper.global_position = _entrance_outside.global_position + outward * order_spawn_gap * place
	visit.shopper.speed_scale = fast_forward_speed if _fast else 1.0
	visit.shopper.walk([_entrance_inside.global_position, _slot(place)] as Array[Vector3])
	_line.append(visit)


func _on_order_outcome(event: CafeSession.Event) -> void:
	var visit: OrderVisit = _visits.get(event.order_index, null)
	if visit == null:
		CafeBridge.apply_one(event)
		return
	visit.outcome = event
	if visit.shopper == null:
		_record_visit(visit)


## The front spirit reached the counter: its sale happens now; it leaves after a moment.
func _update_line(delta: float) -> void:
	if _line.is_empty():
		return
	var front: OrderVisit = _line[0]
	if not front.served:
		if front.outcome != null and not front.shopper.is_walking():
			_serve_visit(front)
		return
	front.service_left -= delta * front.shopper.speed_scale
	if front.service_left <= 0.0:
		_line.pop_front()
		_send_away(front.shopper)
		_move_line_up()
		if _line.is_empty():
			_fast = false
			_refresh_state()


func _serve_visit(visit: OrderVisit) -> void:
	visit.service_left = order_service_seconds
	_record_visit(visit)
	if visit.outcome == null or visit.shopper == null:
		return
	_say(visit.shopper, line_for(visit.outcome), SpeechBubble.Mood.HAPPY
			if visit.outcome.kind == CafeSession.EventKind.ORDER_COLLECTED else SpeechBubble.Mood.SAD)
	if visit.outcome.obols > 0:
		_hud.pop_coins(_screen_point(visit.shopper.top(0.0)), visit.outcome.obols, visit.shopper.speed_scale)


func _record_visit(visit: OrderVisit) -> void:
	visit.served = true
	if visit.outcome == null:
		return
	_visits.erase(visit.outcome.order_index)
	CafeBridge.apply_one(visit.outcome)


## What an order spirit says at the counter.
func line_for(event: CafeSession.Event) -> String:
	var values: Dictionary = {"name": event.customer_name, "qty": event.quantity,
			"pastry": _pastry_name(event.recipe_id)}
	return (order_thanks_line if event.kind == CafeSession.EventKind.ORDER_COLLECTED else order_failed_line) \
			.format(values)


func _move_line_up() -> void:
	for i: int in _line.size():
		_walk_to(_line[i].shopper, _slot(i))


func _slot(index: int) -> Vector3:
	return _counter_spot.global_position + queue_step * index
#endregion


#region Guests
func _on_guest_arrived(event: CafeSession.Event) -> void:
	if shopper_scene == null:
		return
	var view := GuestView.new()
	view.shopper = _spawn(event.customer_name, event.customer_color)
	view.shopper.walk([_entrance_inside.global_position] as Array[Vector3])
	_guests[event.guest_id] = view


func _on_guest_sat(event: CafeSession.Event) -> void:
	_seat_line.erase(event.guest_id)
	_layout_seat_line()
	var view: GuestView = _guests.get(event.guest_id, null)
	if view == null:
		return
	if event.seat >= 0 and event.seat < _seat_positions.size():
		_walk_to(view.shopper, _seat_positions[event.seat])
	# At the chair the guest sits down: the session starts its clocks and its request bubble pops up (GUEST_SETTLED).
	if view.shopper.is_walking():
		view.shopper.arrived.connect(_on_guest_reached_chair.bind(event.guest_id), CONNECT_ONE_SHOT)
	else:
		_on_guest_reached_chair(event.guest_id)


func _on_guest_reached_chair(guest_id: int) -> void:
	# The one-shot connection may outlive the walk (settled by the time limit, or sent away mid-walk): only a guest
	# still walking to its chair sits down.
	var g: CafeSession.Guest = session.guest(guest_id) if session != null else null
	if g != null and g.state == CafeSession.GuestState.SEATED and g.walking:
		_handle(session.sit_down(guest_id))


## Pops up a seated guest's request bubble (one item per bubble of the guest, with its patience clock).
func _show_guest_bubble(guest_id: int, seat: int) -> void:
	var view: GuestView = _guests.get(guest_id, null)
	if view == null or not is_instance_valid(view.shopper) or is_instance_valid(view.bubble):
		return
	var guest: CafeSession.Guest = session.guest(guest_id) if session != null else null
	if guest == null or guest_bubble_scene == null or not guest.state in [CafeSession.GuestState.SEATED,
			CafeSession.GuestState.EATING]:
		return
	var bubble := guest_bubble_scene.instantiate() as GuestBubble
	bubble.tail_shift = _seat_tail_shift(seat)
	_hud.add_bubble(bubble)
	bubble.pop_in()
	for b: CafeSession.Bubble in guest.bubbles:
		if b.kind == CafeSession.ItemKind.DRINK:
			var drink: DrinkData = DayCycle.drink_menu().find(b.id)
			bubble.add_item(drink.icon if drink != null else null,
					drink.placeholder_color if drink != null else DRINK_COLOR, _drink_name(b.id))
			continue
		var recipe: RecipeData = _recipe(b.id)
		bubble.add_item(recipe.icon if recipe != null else null,
				recipe.placeholder_color if recipe != null else PASTRY_COLOR, _pastry_name(b.id))
	view.bubble = bubble
	_anchor(bubble, view.shopper)
	bubble.point_at(_screen_point(view.shopper.top(bubble_height)))
	_refresh_guest_bubble(guest_id, view)


func _on_guest_turned_away(event: CafeSession.Event) -> void:
	_seat_line.erase(event.guest_id)
	_layout_seat_line()
	var view: GuestView = _guests.get(event.guest_id, null)
	if view == null:
		return
	_guests.erase(event.guest_id)
	var bubble: SpeechBubble = _say(view.shopper, turned_away_line, SpeechBubble.Mood.SAD)
	if bubble != null:
		var tween: Tween = bubble.create_tween()
		tween.tween_interval(leaving_bubble_seconds)
		tween.tween_callback(bubble.dismiss)
	_walk_out(view.shopper)


func _on_bubble_resolved(event: CafeSession.Event) -> void:
	var view: GuestView = _guests.get(event.guest_id, null)
	if view == null:
		return
	_refresh_guest_bubble(event.guest_id, view)
	if event.obols > 0:
		_hud.pop_coins(_screen_point(view.shopper.top(0.0)), event.obols)
	if not is_instance_valid(view.bubble):
		return
	match event.kind:
		CafeSession.EventKind.BUBBLE_SERVED:
			view.bubble.set_line(served_line, SpeechBubble.Mood.HAPPY)
		CafeSession.EventKind.BUBBLE_FAILED:
			view.bubble.set_line(wrong_item_line, SpeechBubble.Mood.SAD)
		_:
			view.bubble.set_line(expired_line, SpeechBubble.Mood.SAD)


func _on_guest_left(event: CafeSession.Event) -> void:
	_seat_line.erase(event.guest_id)
	_layout_seat_line()
	var view: GuestView = _guests.get(event.guest_id, null)
	if view == null:
		return
	_guests.erase(event.guest_id)
	if is_instance_valid(view.bubble):
		view.bubble.dismiss_after(leaving_bubble_seconds)
	_walk_out(view.shopper)


func _layout_seat_line() -> void:
	for i: int in _seat_line.size():
		var view: GuestView = _guests.get(_seat_line[i], null)
		if view != null:
			_walk_to(view.shopper, _seat_queue_spot.global_position + seat_queue_step * i)


func _refresh_guest_bubbles() -> void:
	for id: int in _guests:
		_refresh_guest_bubble(id, _guests[id])


func _refresh_guest_bubble(guest_id: int, view: GuestView) -> void:
	if session == null or view.bubble == null or not is_instance_valid(view.bubble):
		return
	var g: CafeSession.Guest = session.guest(guest_id)
	if g == null:
		return
	for i: int in g.bubbles.size():
		var b: CafeSession.Bubble = g.bubbles[i]
		var mark: PatienceClock.Mark = PatienceClock.Mark.CLOCK
		if b.state == CafeSession.BubbleState.SERVED:
			mark = PatienceClock.Mark.CHECK
		elif b.state == CafeSession.BubbleState.FAILED:
			mark = PatienceClock.Mark.CROSS
		view.bubble.set_item_patience(i, b.patience_ratio(), mark)


## Neighbours at one table lean their bubbles apart: a chair left of its table's centre hangs its bubble to the left.
func _seat_tail_shift(seat: int) -> float:
	var table: CafeTable = table_of_seat(seat)
	if table == null or seat < 0 or seat >= _seat_positions.size():
		return 0.0
	return seat_bubble_lean if _seat_positions[seat].x < table.global_position.x else -seat_bubble_lean


## The chair of [param table] a delivery goes to (nearest chairs to the witch first), -1 for none.
func _seat_for(table: CafeTable) -> int:
	if session == null or table == null or not _table_seats.has(table):
		return -1
	var seats: Array[int] = []
	seats.assign(_table_seats[table])
	var witch: Vector3 = _witch.global_position
	seats.sort_custom(func(a: int, b: int) -> bool:
		return _seat_positions[a].distance_squared_to(witch) < _seat_positions[b].distance_squared_to(witch))
	return session.best_seat_for(seats)
#endregion


#region Spirits and bubbles
func _spawn(customer_name: String, color: Color) -> Shopper:
	var shopper := shopper_scene.instantiate() as Shopper
	shopper.setup(customer_name, color)
	_customers.add_child(shopper)
	shopper.global_position = _entrance_outside.global_position
	shopper.appear()
	return shopper


## Walks [param shopper] to [param target], through the entrance first while it is still coming in.
func _walk_to(shopper: Shopper, target: Vector3) -> void:
	if shopper == null or shopper.destination().distance_to(target) < 0.01:
		return
	var path: Array[Vector3] = [target]
	if shopper.is_walking() and shopper.next_point().distance_to(_entrance_inside.global_position) < 0.01:
		path.push_front(_entrance_inside.global_position)
	shopper.walk(path)


func _send_away(shopper: Shopper) -> void:
	if shopper == null:
		return
	_drop_bubbles_of(shopper)
	_walk_out(shopper)


func _walk_out(shopper: Shopper) -> void:
	if shopper == null:
		return
	shopper.walk([_entrance_inside.global_position, _entrance_outside.global_position] as Array[Vector3])
	if not shopper.arrived.is_connected(shopper.vanish):
		shopper.arrived.connect(shopper.vanish, CONNECT_ONE_SHOT)


func _say(shopper: Shopper, text: String, mood: SpeechBubble.Mood) -> SpeechBubble:
	if bubble_scene == null or shopper == null:
		return null
	_drop_bubbles_of(shopper)
	var bubble := bubble_scene.instantiate() as SpeechBubble
	_hud.add_bubble(bubble)
	_anchor(bubble, shopper)
	bubble.say(text, mood)
	bubble.point_at(_screen_point(shopper.top(bubble_height)))
	return bubble


func _anchor(bubble: SpeechBubble, shopper: Shopper) -> void:
	var anchor := BubbleAnchor.new()
	anchor.bubble = bubble
	anchor.shopper = shopper
	_anchors.append(anchor)


func _drop_bubbles_of(shopper: Shopper) -> void:
	for anchor: BubbleAnchor in _anchors.duplicate():
		if not is_instance_valid(anchor.shopper) or anchor.shopper != shopper:
			continue
		_anchors.erase(anchor)
		if _is_live(anchor.bubble):
			(anchor.bubble as SpeechBubble).dismiss()


func _place_bubbles() -> void:
	for anchor: BubbleAnchor in _anchors.duplicate():
		if not _is_live(anchor.bubble):
			_anchors.erase(anchor)
			continue
		var bubble := anchor.bubble as SpeechBubble
		if not _is_live(anchor.shopper):
			_anchors.erase(anchor)
			bubble.dismiss()
			continue
		var at: Vector3 = (anchor.shopper as Shopper).top(bubble_height)
		bubble.visible = not _camera.is_position_behind(at)
		bubble.point_at(_camera.unproject_position(at))
	_hud.sort_bubbles()
#endregion


static func _is_live(node: Variant) -> bool:
	return is_instance_valid(node) and not (node as Node).is_queued_for_deletion()


#region Witch, interactions, state
func _refresh_held() -> void:
	var item: CafeSession.Item = session.held_item() if session != null and not _card_shown else null
	if item == null:
		_hud.get_held_badge().clear()
		return
	if item.kind == CafeSession.ItemKind.DRINK:
		var drink: DrinkData = DayCycle.drink_menu().find(item.id)
		_hud.get_held_badge().show_item(drink.icon if drink != null else null,
				drink.placeholder_color if drink != null else DRINK_COLOR, _item_name(item))
		return
	var recipe: RecipeData = _recipe(item.id)
	_hud.get_held_badge().show_item(recipe.icon if recipe != null else null,
			recipe.placeholder_color if recipe != null else PASTRY_COLOR, _pastry_name(item.id))


func _place_held() -> void:
	var badge: HeldItemBadge = _hud.get_held_badge()
	if badge.visible:
		badge.place(_screen_point(_witch.get_visual().get_top_global(held_item_height)))


func _panel_open() -> bool:
	return is_tray_open() or is_ticket_rail_open() or _hud.is_leave_confirm_shown() or is_end_card_shown() \
			or is_espresso_open()


func _check_interactions() -> void:
	var panel: bool = _panel_open()
	# The key that just closed a panel (Space is also ui_accept) must not use the spot the witch stands at too.
	var panel_last_frame: bool = _panels_hidden
	_witch.input_enabled = not _left and not panel
	if panel != _panels_hidden:
		_panels_hidden = panel
		_hud.set_touch_controls_hidden(panel)
	if panel:
		_set_interaction(null)
		if is_tray_open() and Input.is_action_just_pressed(&"interact"):
			close_tray()
		elif is_ticket_rail_open() and Input.is_action_just_pressed(&"interact"):
			close_ticket_rail()
		return
	var choice: Interaction = null if _left else _pick_interaction()
	_set_interaction(choice)
	if choice != null and choice.action.is_valid() and not panel_last_frame \
			and Input.is_action_just_pressed(&"interact"):
		choice.action.call()


func _set_interaction(choice: Interaction) -> void:
	var verb: String = choice.verb if choice != null else ""
	if verb != _interaction:
		_interaction = verb
		_hud.set_interaction(verb)
	# Touch mode has an on-screen button that names the action, so the floating prompt shows only what is not one.
	var shown: bool = choice != null and not choice.text.is_empty() \
			and (choice.verb.is_empty() or not InputMode.is_touch()) and not _camera.is_position_behind(choice.at)
	_hud.show_prompt(choice.text if shown else "", _camera.unproject_position(choice.at) if shown else Vector2.ZERO)


## The nearest thing the witch can use (or read) where she stands.
func _pick_interaction() -> Interaction:
	var options: Array[Interaction] = []
	if _door.is_in_reach(_witch):
		options.append(_option(kitchen_verb, kitchen_prompt, go_to_kitchen,
				_door.global_position + Vector3(0, 4.2, 0.3), _ground_distance(_door)))
	if _sign_spot.is_in_reach(_witch) and not is_session_running():
		if can_open():
			options.append(_option(open_verb, open_prompt, open_shop, _sign_spot.prompt_position(),
					_sign_spot.ground_distance(_witch)))
		else:
			options.append(_option("", _sign_text(), Callable(), _sign_spot.prompt_position(),
					_sign_spot.ground_distance(_witch)))
	if has_espresso_machine() and _espresso_spot.is_in_reach(_witch):
		var distance: float = _espresso_spot.ground_distance(_witch)
		var at: Vector3 = _espresso_spot.prompt_position()
		if not is_session_running():
			options.append(_option("", espresso_closed_text, Callable(), at, distance))
		elif not session.is_holding():
			options.append(_option(espresso_verb, espresso_prompt, open_espresso, at, distance))
		elif session.held_item().kind == CafeSession.ItemKind.DRINK:
			options.append(_option(pour_away_verb, pour_away_prompt.format({"pastry": _item_name(session.held_item())}),
					put_back, at, distance))
		else:
			options.append(_option("", espresso_hands_full_text, Callable(), at, distance))
	if is_session_running():
		var pastry: String = _item_name(session.held_item()) if session.is_holding() else ""
		if _tray_spot.is_in_reach(_witch):
			var distance: float = _tray_spot.ground_distance(_witch)
			if session.is_holding() and session.held_item().kind == CafeSession.ItemKind.DRINK:
				options.append(_option(pour_away_verb, pour_away_prompt.format({"pastry": pastry}), put_back,
						_tray_spot.prompt_position(), distance))
			elif session.is_holding():
				options.append(_option(put_back_verb, put_back_prompt.format({"pastry": pastry}), put_back,
						_tray_spot.prompt_position(), distance))
			elif not session.stock().is_empty():
				options.append(_option(counter_verb, counter_prompt, open_tray, _tray_spot.prompt_position(),
						distance))
			else:
				options.append(_option("", counter_empty_text, Callable(), _tray_spot.prompt_position(), distance))
		if session.is_holding():
			for table: CafeTable in _table_seats:
				if table.is_in_reach(_witch) and _seat_for(table) >= 0:
					options.append(_option(serve_verb, serve_prompt.format({"pastry": pastry}),
							func() -> void: deliver_at(table),
							table.global_position + Vector3.UP * table.prompt_height, table.ground_distance(_witch)))
	var best: Interaction = null
	for option: Interaction in options:
		if best == null or option.distance < best.distance:
			best = option
	return best


func _option(verb: String, text: String, action: Callable, at: Vector3, distance: float) -> Interaction:
	var option := Interaction.new()
	option.verb = verb
	option.text = text
	option.action = action
	option.at = at
	option.distance = distance
	return option


func _ground_distance(node: Node3D) -> float:
	return Vector2(node.global_position.x, node.global_position.z).distance_to(Vector2(_witch.global_position.x,
			_witch.global_position.z))


func _refresh_cafe() -> void:
	var mods: BakeryModifiers = BakeryModifiers.current()
	var cafe: bool = mods.cafe_tables
	_cafe_tables.visible = cafe
	_espresso_machine.visible = mods.espresso_machine
	if not mods.espresso_machine:
		_espresso.close_without_drink()
	# The chairs are counted when the session starts; a mid-session change (debug) only shows or hides the tables.
	if session != null:
		return
	_seat_positions.clear()
	_table_seats.clear()
	if not cafe:
		return
	for child: Node in _cafe_tables.get_children():
		var table := child as CafeTable
		if table == null:
			continue
		var seats: Array = []
		for marker: Marker3D in table.seat_markers():
			seats.append(_seat_positions.size())
			_seat_positions.append(marker.global_position * Vector3(1, 0, 1))
		_table_seats[table] = seats


## Why the sign cannot open the cafe now.
func _sign_text() -> String:
	if not GameState.shop_open:
		return bake_first_text
	if not BakeryModifiers.current().cafe_tables:
		return no_cafe_text
	return closed_today_text


func _refresh_state() -> void:
	var running: bool = is_session_running()
	_sign.text = open_sign_text if running else closed_sign_text
	_sign.modulate = open_sign_color if running else closed_sign_color
	_hud.get_day_hud().sleep_button().enabled = not running and not _ending() and not has_order_spirits()
	_status_shown = ""
	_refresh_status()


func _refresh_status() -> void:
	var text: String
	if is_session_running():
		text = guests_status.format({"arrived": session.guests_arrived(), "waiting": session.queue().size()})
		if session.is_holding():
			text += "\n" + carrying_status.format({"pastry": _item_name(session.held_item())})
	elif has_order_spirits():
		text = orders_status.format({"left": _visits.size()})
	elif session != null or GameState.shop_session_done_today:
		text = done_text
	elif not GameState.shop_open:
		text = ""
	elif can_open():
		text = ready_text
	else:
		text = orders_only_text
	var key: String = ("open:" if is_session_running() else "closed:") + text
	if key != _status_shown:
		_status_shown = key
		if is_session_running():
			_hud.show_open(text)
		else:
			_hud.show_closed(text)
	_hud.set_fast_forward(has_order_spirits() or is_session_running(), _fast and has_order_spirits(),
			is_session_running())


func _recipe(id: StringName) -> RecipeData:
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id == id:
			return recipe
	return null


func _pastry_name(id: StringName) -> String:
	var recipe: RecipeData = _recipe(id)
	return recipe.display_name if recipe != null else String(id).capitalize()


## The name of a carried item: a pastry's recipe or a drink of the menu.
func _item_name(item: CafeSession.Item) -> String:
	if item == null:
		return ""
	if item.kind == CafeSession.ItemKind.DRINK:
		return _drink_name(item.id)
	return _pastry_name(item.id)


func _drink_name(id: StringName) -> String:
	var drink: DrinkData = DayCycle.drink_menu().find(id)
	return drink.display_name if drink != null else String(id).capitalize()


func _screen_point(world: Vector3) -> Vector2:
	if _camera.is_position_behind(world):
		return get_viewport().get_visible_rect().get_center()
	return _camera.unproject_position(world)
#endregion
