class_name ShopFront
extends Node3D
## The bakery's shop front (PRD bakery-day-loop FR-10, PRD cafe-and-popularity FR-12..FR-22, ADR
## the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): a walkable 2.5D room with the big counter (one
## [PastryTray] per pastry stack in stock, the shop sign, the sink, the espresso machine), the front entrance, the cafe
## tables and the door back to the kitchen. The witch walks it like a dungeon room (core/world pieces); Obi follows her.
##
## The shop stays closed until the witch opens it at the sign, once a day after Pastry Time
## ([method DayCycle.shop_available]). Opening starts today's live session: a node-free [CafeSession] built by
## [method CafeBridge.start] that this scene drives with [method CafeSession.advance] every frame and the witch's
## commands. Every event the session returns is animated here and recorded into GameState with
## [method CafeBridge.apply_one] (the end event with the end card, everything else at once).
## [br]Guests arrive from the first day: one per chair walks in at opening, sits down (a [CafeTable] seat), shows an
## order bubble ([GuestBubble]: the pastry's icon and a patience clock) and waits. The other guests line up at the
## counter's left end, where the familiar (Obi, the only one she has) stands behind the counter for the whole shift and
## sells them a pastry each by himself; he follows her again once the shop closes. The witch has two hands: at a tray (interact, or a click on it)
## she takes one pastry into a free hand, right first; with both hands full the tray of a pastry she holds takes one
## back. What she carries floats at her right and left. At a table one interaction hands over everything she holds
## that the guest asked for; nothing fits and the guest shakes its head (nothing lost). The shift runs on a small clock
## (the HUD's [ShiftClock]); at zero the shop closes, guests leave with no penalty and held items go back. Close shop
## (HUD) ends the session early; leaving through the kitchen door asks first. Every session ends with its card
## ([SessionEndCard]).
## [br]With the Espresso Machine owned ([member BakeryModifiers.espresso_machine]) the machine stands on the counter:
## using it with empty hands while the shop is open brings up the espresso mini game ([EspressoGame], FR-23..FR-27), a
## full-screen overlay (it needs a free hand); the session keeps running underneath and the witch stands still. With the Milk Steamer too
## ([member BakeryModifiers.milk_steamer]) its milk station works (stage 4: cappuccinos). Stage 5 (FR-23, FR-26,
## FR-29): guests' bubbles may ask for a drink (its own patience clock). At the machine with empty hands, no open drink
## bubble opens the game with no ticket, one opens it on that bubble's ticket, several bring up the ticket rail
## ([TicketRail], oldest first) to pick one; the overlay shows the ticket's drink and its guest's patience clock. The
## finished drink goes into a free hand ([method CafeSession.hold_item]), not bound to the ticket's guest: she serves
## it at a table like a pastry (the chair whose drink bubble it matches first). A drink nobody wants is poured away at
## the sink (or at the machine with both hands full), one per interaction, the last taken first.
## [br]Onboarding ([ShopOnboarding], each part once per save): on the first visit with pastries Obi shows the trays
## and the sign, at the first seated guest's bubble he shows how to serve with two hands and points at the shift clock
## (the cafe and its clock are frozen meanwhile), and after the first session's end card he points at the Go to sleep
## moon. The lines are [TourSteps] data.

## The spirit prefab (guests).
@export var shopper_scene: PackedScene
## The speech bubble prefab (guests turned away).
@export var bubble_scene: PackedScene
## The seated guest's order bubble prefab.
@export var guest_bubble_scene: PackedScene
## Guests who arrive in the same moment (the chairs fill at once) wait in single file outside the door, this far apart.
@export_range(0.0, 3.0, 0.05) var arrival_spacing: float = 0.8
## Metres above a spirit's head where its bubble's tail points.
@export_range(0.0, 2.0, 0.05) var bubble_height: float = 0.25
## How far a seated guest's bubble leans away from its table neighbour's (share of the bubble's width).
@export_range(0.0, 0.4, 0.01) var seat_bubble_lean: float = 0.3
## Seconds a leaving guest's bubble stays up while it walks away.
@export_range(0.0, 5.0, 0.1) var leaving_bubble_seconds: float = 1.4
## Seconds a refused delivery's line shows.
@export_range(0.0, 5.0, 0.1) var refused_seconds: float = 1.6
## Pixels left and right of the witch's body centre where the items in her hands float.
@export_range(0.0, 300.0, 1.0) var hand_offset_px: float = 78.0
## Share of the witch's height (from her feet) where the items in her hands float.
@export_range(0.0, 1.0, 0.01) var hand_height: float = 0.45
## Screen pixels round a tray's pile within which a click uses that tray (the witch must be in its reach).
@export_range(0.0, 300.0, 1.0) var tray_click_radius_px: float = 70.0

@export_group("Counter")
## From one place in the counter's line to the next one, in metres (the CounterLineSpot marker is place 0).
@export var counter_line_step: Vector3 = Vector3(0, 0, 0.85)
## A served counter guest first steps aside by this much, so it does not walk back through the line.
@export var counter_exit_step: Vector3 = Vector3(1.0, 0, 0.5)
## Walking speed of the counter's guests once the last seated guest has left, times the normal one.
@export_range(1.0, 6.0, 0.1) var last_call_walk_scale: float = 3.0

@export_group("Tours")
## First visit with the shop ready to open.
@export var open_tour: TourSteps = preload("res://data/bakery/shop_open_tour.tres")
## The first seated guest who wants a pastry.
@export var serve_tour: TourSteps = preload("res://data/bakery/shop_serve_tour.tres")
## The first guest at the counter.
@export var counter_tour: TourSteps = preload("res://data/bakery/shop_counter_tour.tres")
## After the first session.
@export var sleep_tour: TourSteps = preload("res://data/bakery/sleep_tour.tres")
## Size in metres of the box highlighted round the counter's trays, the sign and a guest's table.
@export var trays_box: Vector3 = Vector3(4.6, 1.0, 1.0)
@export var sign_box: Vector3 = Vector3(1.8, 0.8, 0.3)
@export var table_box: Vector3 = Vector3(3.0, 2.0, 1.2)
## The same round the familiar at his post.
@export var familiar_box: Vector3 = Vector3(1.6, 0.8, 0.4)

@export_group("Sign")
@export var open_sign_text: String = "OPEN"
@export var closed_sign_text: String = "CLOSED"
@export var open_sign_color: Color = Color(0.55, 1.0, 0.55)
@export var closed_sign_color: Color = Color(1.0, 0.45, 0.4)

@export_group("Prompts")
## Floating prompts (keyboard).
@export var open_prompt: String = "E: open the shop"
@export var kitchen_prompt: String = "E: kitchen"
## At a tray with a hand free (the tray shows what she takes).
@export var take_prompt: String = "E: take"
## At the tray of a pastry she holds, both hands full.
@export var put_back_prompt: String = "E: put back"
@export var serve_prompt: String = "E: serve"
## At the espresso machine.
@export var espresso_prompt: String = "E: espresso machine"
## Carrying a drink at the sink (or at the machine with both hands full): one is poured away.
@export var pour_away_prompt: String = "E: pour away"
## Shown at the sign (keyboard and touch) when the shop cannot open.
@export var bake_first_text: String = "Bake tonight's pastries first"
@export var closed_today_text: String = "Closed for today"
## Shown at the sign when today's session is still available but there are no pastries and no drinks to sell.
@export var nothing_to_sell_text: String = "Nothing to sell: no pastries left"
## At an empty tray with a hand free.
@export var tray_empty_text: String = "Nothing left on this tray"
## At a tray (or the espresso machine) with both hands full of other things.
@export var hands_full_text: String = "Hands full"
## Shown at the espresso machine (keyboard and touch) while the shop is not open.
@export var espresso_closed_text: String = "Open the shop to brew espresso"
## The touch interact button's words.
@export var open_verb: String = "open shop"
@export var kitchen_verb: String = "kitchen"
@export var take_verb: String = "take"
@export var put_back_verb: String = "put back"
@export var serve_verb: String = "serve"
@export var espresso_verb: String = "espresso"
@export var pour_away_verb: String = "pour away"

@export_group("Status")
@export var ready_text: String = "Pastries ready: open the shop at the sign."
@export var done_text: String = "Closed for today. Open again after tomorrow's Pastry Time."
## {arrived}, {total}, {waiting} (in the counter's line).
@export var guests_status: String = "Guests: {arrived} / {total}    at the counter: {waiting}"
@export var last_orders_status: String = "Serving the last customers"

@export_group("Speech bubbles")
## Guest lines.
@export var served_line: String = "Thank you!"
@export var eating_line: String = "Mmm..."
## A guest who hated a jinxed pastry.
@export var jinx_hated_line: String = "Eww, it's jinxed!"
@export var expired_line: String = "Too slow..."
## Nothing the witch holds is what the guest asked for (it shakes its head).
@export var refused_line: String = "That's not mine..."
@export var turned_away_line: String = "Nothing for me today..."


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


@onready var _witch: WorldWitch = %Witch
@onready var _obi: WorldObi = %Obi
@onready var _camera: FollowCamera = %Camera
@onready var _hud: ShopHud = %ShopHud
@onready var _door: WorldDoor = %KitchenDoor
@onready var _sign: Label3D = %ShopSign
@onready var _sign_spot: WorldSpot = %SignSpot
@onready var _trays: CounterTrays = %Trays
@onready var _sink_spot: WorldSpot = %SinkSpot
@onready var _customers: Node3D = %Customers
@onready var _counter_line_spot: Marker3D = %CounterLineSpot
@onready var _familiar_post: Marker3D = %FamiliarPost
@onready var _entrance_inside: Marker3D = %EntranceInside
@onready var _entrance_outside: Marker3D = %EntranceOutside
@onready var _witch_spawn: Marker3D = %WitchSpawn
@onready var _tables_root: Node3D = %CafeTables
@onready var _espresso_machine: Node3D = %EspressoMachine
@onready var _espresso_spot: WorldSpot = %EspressoSpot
@onready var _sign_star: InteractionStar = %SignStar
@onready var _espresso_star: InteractionStar = %EspressoStar
@onready var _espresso: EspressoGame = %EspressoGame
@onready var _tour: GuidedTour = %GuidedTour

## Today's live session, null until the witch opens the shop.
var session: CafeSession = null
var _guests: Dictionary[int, GuestView] = {}
## Guest ids standing in the counter's line, front first.
var _counter_line: Array[int] = []
## Guests spawned by the current batch of events, to spread simultaneous arrivals along the approach to the door.
var _arrivals_in_batch: int = 0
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
var _interaction: String = ""
var _status_shown: String = ""
var _panels_hidden: bool = false
var _left: bool = false
## The drink bubbles the ticket rail shows, oldest first.
var _rail_bubbles: Array[CafeSession.Bubble] = []
## The guest the serving tour talks about, -1 for none.
var _tour_guest: int = -1
## [method has_something_to_sell], kept for the checks of every frame; it changes only with the stock and the upgrades.
var _something_to_sell: bool = false


func _ready() -> void:
	_camera.target = _witch
	_obi.target = _witch
	_witch.global_position = _witch_spawn.global_position * Vector3(1, 0, 1)
	_witch.stop()
	_obi.place_near(_witch.global_position)
	_camera.snap()
	_witch.input_enabled = true
	_hud.close_shop_pressed.connect(close_shop)
	_hud.leave_confirmed.connect(leave_now)
	_hud.ticket_picked.connect(func(index: int) -> void: pick_ticket(index))
	_hud.ticket_rail_closed.connect(close_ticket_rail)
	_hud.end_card_continued.connect(continue_after_card)
	_espresso.drink_finished.connect(_on_drink_finished)
	_espresso.tour_started.connect(_freeze_guests.bind(true))
	_espresso.tour_ended.connect(func(_skipped: bool) -> void: _freeze_guests(false))
	_tour.ended.connect(func(_skipped: bool) -> void: _freeze_guests(false))
	_tour.target_pressed.connect(_on_tour_target_pressed)
	EventBus.bakery_upgrades_changed.connect(_refresh_cafe)
	EventBus.bakery_upgrades_changed.connect(_refresh_something_to_sell)
	EventBus.crafted_goods_changed.connect(_refresh_something_to_sell)
	_refresh_something_to_sell()
	# Before the shop opens the trays follow GameState (a debug change shows at once); a session lays them out anew.
	EventBus.crafted_goods_changed.connect(func() -> void:
		if session == null:
			_lay_out_trays())
	_lay_out_trays()
	_refresh_cafe()
	_refresh_state()
	# A quit inside a session lands here closed: the session already counts as done once it starts.
	SaveScenes.register(self, &"shop_front", func() -> Dictionary: return {})
	SaveGame.save_now(&"shop")


func _process(delta: float) -> void:
	_check_onboarding()
	# The onboarding (Obi's tour, the espresso demo) freezes the whole cafe (clocks, arrivals, walkers) while it plays.
	if (is_session_running() or _ending()) and not _espresso.is_tour_playing() and not _tour.is_running():
		_tick(delta)
	_place_bubbles()
	_place_hands()
	_check_interactions()
	_refresh_stars()


## A click (or a tap) on a tray the witch can reach uses it, like the interact key there.
func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT or _left or _panel_open() \
			or not is_session_running():
		return
	var tray: PastryTray = _tray_at(click.position)
	if tray != null and tray.is_in_reach(_witch) and _tray_option(tray).action.is_valid():
		get_viewport().set_input_as_handled()
		use_tray(tray)


## The tray whose pile is nearest [param screen_point], within [member tray_click_radius_px]; null for none.
func _tray_at(screen_point: Vector2) -> PastryTray:
	var best: PastryTray = null
	var best_distance: float = tray_click_radius_px
	for tray: PastryTray in _trays.trays():
		if _camera.is_position_behind(tray.pile_center()):
			continue
		var d: float = _camera.unproject_position(tray.pile_center()).distance_to(screen_point)
		if d <= best_distance:
			best = tray
			best_distance = d
	return best


func _exit_tree() -> void:
	SaveScenes.unregister(&"shop_front", self)
	_close_session_quietly()


#region Host / test API
## True when the witch can open the shop at the sign now (today's session not held yet, Pastry Time done) and there
## is something to sell (a pastry, or a drink the espresso machine brews): an empty shop would close at once and
## lose today's session.
func can_open() -> bool:
	return session == null and DayCycle.shop_available() and has_something_to_sell()


## True when guests could order anything today: a pastry in stock or an unlocked drink.
func has_something_to_sell() -> bool:
	return DayCycle.has_something_to_sell()


## True while today's session runs (opened, not ended).
func is_session_running() -> bool:
	return session != null and not session.is_ended()


func get_session() -> CafeSession:
	return session


func get_hud() -> ShopHud:
	return _hud


func get_witch() -> WorldWitch:
	return _witch


func get_door() -> WorldDoor:
	return _door


## Chairs the session gets (the placed tables' seats).
func seat_count() -> int:
	return _seat_positions.size()


## The placed cafe tables.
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


## The names of what the witch carries, right hand first (empty hands left out).
func held_item_names() -> Array[String]:
	var out: Array[String] = []
	for hand: int in CafeSession.HANDS:
		var item_name: String = _hud.get_hand_badge(hand).item_name()
		if not item_name.is_empty():
			out.append(item_name)
	return out


## The counter's trays, left to right.
func get_trays() -> Array[PastryTray]:
	return _trays.trays()


## The tray of [param recipe_id]'s normal or jinxed stack, null for none.
func tray_of(recipe_id: StringName, jinxed: bool = false) -> PastryTray:
	return _trays.tray_of(recipe_id, jinxed)


## The time on the shift clock ("" while no session runs).
func shift_clock_text() -> String:
	return _hud.get_shift_clock().time_text()


## The order bubble of guest [param guest_id], null when it has none.
func guest_bubble(guest_id: int) -> GuestBubble:
	var view: GuestView = _guests.get(guest_id, null)
	return view.bubble if view != null and is_instance_valid(view.bubble) else null


## Guests standing in the counter's line, front first (ids).
func counter_line() -> Array[int]:
	return _counter_line.duplicate()


## Where guest [param guest_id] is walking to or stands, for tests (Vector3.INF when it is not in the room).
func guest_destination(guest_id: int) -> Vector3:
	var view: GuestView = _guests.get(guest_id, null)
	return view.shopper.destination() if view != null and is_instance_valid(view.shopper) else Vector3.INF


## The familiar: behind the counter while the shop is open, else at the witch's side.
func get_familiar() -> WorldObi:
	return _obi


func is_end_card_shown() -> bool:
	return _hud.get_end_card().visible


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
	return has_espresso_machine() and is_session_running() and session.can_take() and not _espresso.is_open() \
			and not is_ticket_rail_open()


func _open_espresso_on(bubble: CafeSession.Bubble) -> void:
	var steamer: bool = BakeryModifiers.current().milk_steamer
	_espresso.open(DayCycle.bakery_settings(), DayCycle.drink_menu(), steamer, ticket_for(bubble))
	# The onboarding demo, each part once per game (FR-31): seen as soon as it starts, so skipping counts.
	var parts: Array[EspressoTourPlan.Part] = EspressoTourPlan.parts(steamer,
			GameState.get_flag(EspressoTourPlan.ESPRESSO_SEEN), GameState.get_flag(EspressoTourPlan.MILK_SEEN))
	if parts.is_empty():
		return
	for part: EspressoTourPlan.Part in parts:
		GameState.set_flag(EspressoTourPlan.flag_for(part))
	_espresso.play_tour(parts)


## An onboarding started or ended: the guests stop or go on walking.
func _freeze_guests(frozen: bool) -> void:
	_customers.process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT


func _open_ticket_rail(bubbles: Array[CafeSession.Bubble]) -> void:
	_rail_bubbles = bubbles.duplicate()
	var entries: Array[Dictionary] = []
	for i: int in bubbles.size():
		var drink: DrinkData = DayCycle.drink_menu().find(bubbles[i].id)
		entries.append({"item": drink, "detail": str(i + 1)})
	_hud.get_ticket_rail().open(entries)


## The sign's action: opens today's session (FR-12). False when the shop cannot open.
func open_shop() -> bool:
	if not can_open():
		return false
	session = CafeBridge.start(seat_count())
	if session == null:
		return false
	# Guests walk to their chair; their patience clocks start when they sit down there.
	session.set_guests_walk_to_seats(true)
	_obi.hop_to(_familiar_post.global_position)
	_lay_out_trays()
	SaveGame.save_now(&"shop_open", false)
	_refresh_state()
	# The first guest comes at once.
	_handle(session.advance(0.0))
	_refresh_status()
	return true


## Close shop: ends the session now, without penalty, and shows the end card.
func close_shop() -> void:
	if not is_session_running():
		return
	_handle(session.close())
	_finish_session()


## The kitchen door: leaves for the bakery, after a confirm while a session runs.
func go_to_kitchen() -> void:
	if _left:
		return
	if is_session_running():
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


## Takes one [param recipe_id] from its tray into a free hand (right first), from the jinxed tray when
## [param jinxed]. True when she took it.
func pick_up(recipe_id: StringName, jinxed: bool = false) -> bool:
	if not is_session_running():
		return false
	var events: Array[CafeSession.Event] = session.pick_up(recipe_id, jinxed)
	_handle(events)
	return not events.is_empty()


## Puts one held item back: with a [param recipe_id] one held pastry of that tray (jinxed or not), otherwise the last
## taken item (a drink is poured away). True when something was put back.
func put_back(recipe_id: StringName = &"", jinxed: bool = false) -> bool:
	if not is_session_running():
		return false
	var events: Array[CafeSession.Event] = session.put_back(recipe_id, jinxed)
	_handle(events)
	return not events.is_empty()


## Pours away one held drink, the last taken first. True when one was poured away.
func pour_away() -> bool:
	if not is_session_running():
		return false
	var events: Array[CafeSession.Event] = session.pour_away()
	_handle(events)
	return not events.is_empty()


## Uses [param tray] as the interact key would: takes one with a hand free, puts one back with both hands full when
## she holds that pastry. True when something happened.
func use_tray(tray: PastryTray) -> bool:
	if tray == null or not is_session_running():
		return false
	if session.has_free_hand():
		return pick_up(tray.recipe_id, tray.jinxed)
	return put_back(tray.recipe_id, tray.jinxed)


## Serves what she carries at [param table] (FR-18: the nearer chair whose bubble a held item matches, else the nearer
## seated guest, who shakes its head). Returns the chair served, -1 when nobody there could take it.
func deliver_at(table: CafeTable) -> int:
	var seat: int = _seat_for(table)
	if seat >= 0:
		deliver(seat)
	return seat


## Hands the guest on chair [param seat] everything held that it asked for. Returns the session's events.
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
	if is_session_running() and session.is_last_call():
		_hurry_the_counter()
	_refresh_guest_bubbles()
	if _end_event != null and not _card_shown:
		_finish_session()
	_refresh_status()


## Ended by the rules, the end card not shown yet.
func _ending() -> bool:
	return session != null and session.is_ended() and not _card_shown


## Animates [param events] and records into GameState the ones that are not deferred (the end event waits for the
## end card).
func _handle(events: Array[CafeSession.Event]) -> void:
	_arrivals_in_batch = 0
	for event: CafeSession.Event in events:
		match event.kind:
			CafeSession.EventKind.SESSION_ENDED:
				_end_event = event
			_:
				CafeBridge.apply_one(event)
				_animate_guest_event(event)
	if not events.is_empty():
		# A delivery empties hands without its own event.
		_refresh_held()
		_refresh_tray_counts()
		# Earnings so far survive a closed tab (silent, throttled).
		SaveGame.save_soon(&"shop_progress")


func _animate_guest_event(event: CafeSession.Event) -> void:
	match event.kind:
		CafeSession.EventKind.GUEST_ARRIVED:
			_on_guest_arrived(event)
		CafeSession.EventKind.COUNTER_QUEUED:
			_counter_line.append(event.guest_id)
			_layout_counter_line()
		CafeSession.EventKind.COUNTER_SOLD, CafeSession.EventKind.COUNTER_UNSOLD:
			_on_counter_guest_done(event)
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
			if view != null and is_instance_valid(view.shopper):
				view.shopper.shake_head()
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
	close_ticket_rail()
	_espresso.close_without_drink()
	_hud.hide_leave_confirm()
	_apply_end()
	SaveGame.save_now(&"shop_end")
	_refresh_held()
	_obi.hop_back()
	_hud.get_end_card().show_summary(session.summary())
	_refresh_state()


func _apply_end() -> void:
	if _end_event != null and not _end_applied:
		_end_applied = true
		CafeBridge.apply_one(_end_event)


## Leaving or freed mid-session: everything the session decided reaches GameState, with no animation.
func _close_session_quietly() -> void:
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


#region Guests
func _on_guest_arrived(event: CafeSession.Event) -> void:
	if shopper_scene == null:
		return
	var view := GuestView.new()
	view.shopper = _spawn(event.customer_name, event.customer_color)
	var approach: Vector3 = _entrance_outside.global_position - _entrance_inside.global_position
	approach.y = 0.0
	if _arrivals_in_batch > 0 and approach.length() > 0.01:
		view.shopper.global_position += approach.normalized() * arrival_spacing * _arrivals_in_batch
	_arrivals_in_batch += 1
	view.shopper.walk([_entrance_inside.global_position] as Array[Vector3])
	_guests[event.guest_id] = view


func _on_guest_sat(event: CafeSession.Event) -> void:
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
			bubble.add_item(drink)
			continue
		var recipe: RecipeData = _recipe(b.id)
		bubble.add_item(recipe)
	view.bubble = bubble
	_anchor(bubble, view.shopper)
	bubble.point_at(_screen_point(view.shopper.top(bubble_height)))
	_refresh_guest_bubble(guest_id, view)


func _on_guest_turned_away(event: CafeSession.Event) -> void:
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
			view.bubble.set_line(jinx_hated_line, SpeechBubble.Mood.SAD)
		_:
			view.bubble.set_line(expired_line, SpeechBubble.Mood.SAD)


func _on_guest_left(event: CafeSession.Event) -> void:
	var view: GuestView = _guests.get(event.guest_id, null)
	if view == null:
		return
	_guests.erase(event.guest_id)
	_counter_line.erase(event.guest_id)
	if is_instance_valid(view.bubble):
		view.bubble.dismiss_after(leaving_bubble_seconds)
	_walk_out(view.shopper)


func _layout_counter_line() -> void:
	for i: int in _counter_line.size():
		var view: GuestView = _guests.get(_counter_line[i], null)
		if view != null:
			_walk_to(view.shopper, _counter_line_spot.global_position + counter_line_step * i)


## The front of the counter's line bought a pastry (its icon with a tick, coins) or found nothing left (a sold out one
## with a cross), and leaves.
func _on_counter_guest_done(event: CafeSession.Event) -> void:
	_counter_line.erase(event.guest_id)
	_layout_counter_line()
	var view: GuestView = _guests.get(event.guest_id, null)
	if view == null:
		return
	_guests.erase(event.guest_id)
	var bought: bool = event.kind == CafeSession.EventKind.COUNTER_SOLD
	if event.obols > 0:
		_hud.pop_coins(_screen_point(view.shopper.top(0.0)), event.obols)
	if guest_bubble_scene != null:
		var bubble := guest_bubble_scene.instantiate() as GuestBubble
		# Leans left, clear of the familiar behind the counter.
		bubble.tail_shift = seat_bubble_lean
		_hud.add_bubble(bubble)
		bubble.pop_in()
		bubble.show_counter_result(_recipe(event.recipe_id) if bought else _sold_out_recipe(), bought)
		_anchor(bubble, view.shopper)
		bubble.point_at(_screen_point(view.shopper.top(bubble_height)))
		bubble.dismiss_after(leaving_bubble_seconds)
	view.shopper.walk([_counter_line_spot.global_position + counter_exit_step, _entrance_inside.global_position,
			_entrance_outside.global_position] as Array[Vector3])
	view.shopper.arrived.connect(view.shopper.vanish, CONNECT_ONE_SHOT)


## The pastry a guest who finds nothing left is shown: one of today's trays, else the first recipe of the book.
func _sold_out_recipe() -> RecipeData:
	for tray: PastryTray in _trays.trays():
		var recipe: RecipeData = _recipe(tray.recipe_id)
		if recipe != null and not tray.jinxed:
			return recipe
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null:
			return recipe
	return null


## The last seated guest has left: nothing more to carry or brew, and the counter's guests walk faster.
func _hurry_the_counter() -> void:
	close_ticket_rail()
	_espresso.close_without_drink()
	for id: int in _counter_line:
		var view: GuestView = _guests.get(id, null)
		if view != null and is_instance_valid(view.shopper):
			view.shopper.speed_scale = last_call_walk_scale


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


#region Onboarding
## Starts the part of Obi's tour that is due now, once nothing else is in the way.
func _check_onboarding() -> void:
	_hud.get_day_hud().set_sleep_hint_blocked(_left or _panel_open())
	if _left or _panel_open() or SceneRouter.is_changing():
		return
	if session == null and ShopOnboarding.open_tour_due() and can_open():
		_tour.play(open_tour, _tour_area, ShopOnboarding.OPEN_FLAG)
	elif is_session_running() and ShopOnboarding.counter_tour_due() and _counter_guest_waits():
		if _tour.play(counter_tour, _tour_area, ShopOnboarding.COUNTER_FLAG):
			_freeze_guests(true)
	elif is_session_running() and ShopOnboarding.serve_tour_due():
		_tour_guest = _first_pastry_guest()
		if _tour_guest >= 0 and _tour.play(serve_tour, _tour_area, ShopOnboarding.SERVE_FLAG):
			_freeze_guests(true)
	elif not is_session_running() and not _ending() and ShopOnboarding.sleep_tour_due():
		if _tour.play(sleep_tour, _tour_area, ShopOnboarding.SLEEP_FLAG):
			_hud.get_day_hud().sleep_button().set_hint(true)


## True when a guest stands at the front of the counter's line and the familiar's post is on screen.
func _counter_guest_waits() -> bool:
	if _counter_line.is_empty():
		return false
	var view: GuestView = _guests.get(_counter_line[0], null)
	return view != null and is_instance_valid(view.shopper) and not view.shopper.is_walking() \
			and get_viewport().get_visible_rect().encloses(_tour_area(&"familiar"))


## A guest whose bubble shows and still asks for a pastry, -1 for none.
func _first_pastry_guest() -> int:
	for id: int in _guests:
		var guest: CafeSession.Guest = session.guest(id)
		if guest == null or not is_instance_valid(_guests[id].bubble):
			continue
		for bubble: CafeSession.Bubble in guest.bubbles:
			if bubble.kind == CafeSession.ItemKind.PASTRY and bubble.state == CafeSession.BubbleState.OPEN:
				return id
	return -1


## Where the tour's areas are on screen.
func _tour_area(area: StringName) -> Rect2:
	match area:
		&"pastries", &"counter":
			return _screen_box(_trays.global_position, trays_box)
		&"sign":
			return _screen_box(_sign.global_position - Vector3.UP * sign_box.y * 0.5, sign_box)
		&"familiar":
			return _screen_box(_familiar_post.global_position, familiar_box)
		&"clock":
			var clock: ShiftClock = _hud.get_shift_clock()
			return clock.get_global_rect() if clock.visible else Rect2()
		&"bubble":
			var bubble: GuestBubble = guest_bubble(_tour_guest)
			return bubble.get_global_rect() if bubble != null else Rect2()
		&"table":
			var guest: CafeSession.Guest = session.guest(_tour_guest) if session != null else null
			var table: CafeTable = table_of_seat(guest.seat) if guest != null else null
			return _screen_box(table.global_position, table_box) if table != null else Rect2()
		&"sleep":
			return _hud.get_day_hud().sleep_button().get_global_rect()
	return Rect2()


## The screen rectangle round a box of [param box] metres standing on [param foot].
func _screen_box(foot: Vector3, box: Vector3) -> Rect2:
	var world := AABB(foot - Vector3(box.x, 0.0, box.z) * 0.5, box)
	var rect := Rect2(_screen_point(world.get_endpoint(0)), Vector2.ZERO)
	for i: int in range(1, 8):
		rect = rect.expand(_screen_point(world.get_endpoint(i)))
	return rect


## The moon was clicked while Obi pointed at it.
func _on_tour_target_pressed(area: StringName) -> void:
	if area == &"sleep":
		_hud.get_day_hud().sleep_button().go_to_sleep()
#endregion


#region Witch, interactions, state
func _refresh_held() -> void:
	var hands: Array[CafeSession.Item] = [null, null]
	if session != null and not _card_shown:
		hands = session.hands()
	for hand: int in CafeSession.HANDS:
		var badge: HeldItemBadge = _hud.get_hand_badge(hand)
		var item: CafeSession.Item = hands[hand]
		if item == null:
			badge.clear()
		elif item.kind == CafeSession.ItemKind.DRINK:
			badge.show_item(DayCycle.drink_menu().find(item.id))
		else:
			badge.show_item(_recipe(item.id), item.jinxed)


## The items float at the witch's sides: the right hand on screen right, the left hand on screen left.
func _place_hands() -> void:
	var visual: PlaceholderBillboard = _witch.get_visual()
	var body: Vector3 = visual.get_top_global(-visual.get_block_height() * (1.0 - hand_height))
	var centre: Vector2 = _screen_point(body)
	for hand: int in CafeSession.HANDS:
		var badge: HeldItemBadge = _hud.get_hand_badge(hand)
		if badge.visible:
			var side: float = 1.0 if hand == CafeSession.Hand.RIGHT else -1.0
			badge.place(centre + Vector2(side * hand_offset_px, 0.0))


## Builds the counter's trays: from GameState before the shop opens, from the session's stock once it runs.
func _lay_out_trays() -> void:
	if session != null:
		_trays.lay_out(session.stock(), session.jinxed_stock(), DayCycle.book())
	else:
		_trays.lay_out(GameState.crafted_goods, GameState.jinxed_goods, DayCycle.book())


func _refresh_tray_counts() -> void:
	# Also after the end: the held pastries go back to the stock in the same batch as SESSION_ENDED.
	if session != null:
		_trays.show_counts(session.stock(), session.jinxed_stock())
	else:
		_trays.show_counts(GameState.crafted_goods, GameState.jinxed_goods)


func _panel_open() -> bool:
	return is_ticket_rail_open() or _hud.is_leave_confirm_shown() or is_end_card_shown() \
			or is_espresso_open() or _tour.is_running()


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
		if is_ticket_rail_open() and Input.is_action_just_pressed(&"interact"):
			close_ticket_rail()
		return
	var choice: WorldInteraction = null if _left else _pick_interaction()
	_set_interaction(choice)
	if choice != null and choice.action.is_valid() and not panel_last_frame \
			and Input.is_action_just_pressed(&"interact"):
		choice.action.call()


func _set_interaction(choice: WorldInteraction) -> void:
	var verb: String = choice.verb if choice != null else ""
	if verb != _interaction:
		_interaction = verb
		_hud.set_interaction(verb)
	# Touch mode has an on-screen button that names the action, so the floating prompt shows only what is not one.
	var shown: bool = choice != null and not choice.text.is_empty() \
			and (choice.verb.is_empty() or not InputMode.is_touch()) and not _camera.is_position_behind(choice.at)
	_hud.show_prompt(choice.text if shown else "", _camera.unproject_position(choice.at) if shown else Vector2.ZERO)


## The cafe's only stars: the sign while the shop can open, and in the shift each tray and the espresso machine while the
## witch's hands could use it. Guests and tables have none, their bubbles say what they want.
func _refresh_stars() -> void:
	var running: bool = is_session_running()
	_sign_star.usable = session == null and _something_to_sell and DayCycle.shop_available()
	var can_take: bool = running and session.can_take()
	_espresso_star.usable = can_take or running and session.holds_drink()
	for tray: PastryTray in _trays.trays():
		# As _tray_option: one to take with a hand free, else one of hers to put back.
		tray.set_usable(_left_on(tray) > 0 if can_take else running and session.holds_pastry(tray.recipe_id, tray.jinxed))


func _refresh_something_to_sell() -> void:
	_something_to_sell = has_something_to_sell()


## Pastries the running session still has on [param tray].
func _left_on(tray: PastryTray) -> int:
	return session.jinxed_of(tray.recipe_id) if tray.jinxed else session.stock_of(tray.recipe_id)


## The nearest thing the witch can use (or read) where she stands.
func _pick_interaction() -> WorldInteraction:
	var options: Array[WorldInteraction] = []
	if _door.is_in_reach(_witch):
		options.append(_option(kitchen_verb, kitchen_prompt, go_to_kitchen, _door.prompt_position(),
				_door.ground_distance(_witch)))
	if _sign_spot.is_in_reach(_witch) and not is_session_running():
		if can_open():
			options.append(_option(open_verb, open_prompt, open_shop, _sign_spot.prompt_position(),
					_sign_spot.ground_distance(_witch)))
		else:
			var reason: String = bake_first_text if not GameState.shop_open \
					else (nothing_to_sell_text if DayCycle.shop_available() else closed_today_text)
			options.append(_option("", reason, Callable(), _sign_spot.prompt_position(),
					_sign_spot.ground_distance(_witch)))
	if has_espresso_machine() and _espresso_spot.is_in_reach(_witch):
		var distance: float = _espresso_spot.ground_distance(_witch)
		var at: Vector3 = _espresso_spot.prompt_position()
		if not is_session_running():
			options.append(_option("", espresso_closed_text, Callable(), at, distance))
		elif session.can_take():
			options.append(_option(espresso_verb, espresso_prompt, open_espresso, at, distance))
		elif session.holds_drink():
			options.append(_option(pour_away_verb, pour_away_prompt, pour_away, at, distance))
		elif session.is_full():
			options.append(_option("", hands_full_text, Callable(), at, distance))
	if is_session_running():
		if session.holds_drink() and _sink_spot.is_in_reach(_witch):
			options.append(_option(pour_away_verb, pour_away_prompt, pour_away, _sink_spot.prompt_position(),
					_sink_spot.ground_distance(_witch)))
		var tray: PastryTray = _trays.nearest_in_reach(_witch)
		if tray != null and (session.can_take() or session.is_full()):
			options.append(_tray_option(tray))
		if session.is_holding():
			for table: CafeTable in _table_seats:
				if table.is_in_reach(_witch) and _seat_for(table) >= 0:
					options.append(_option(serve_verb, serve_prompt,
							func() -> void: deliver_at(table),
							table.global_position + Vector3.UP * table.prompt_height, table.ground_distance(_witch)))
	var best: WorldInteraction = null
	for option: WorldInteraction in options:
		if best == null or option.distance < best.distance:
			best = option
	return best


## What [param tray] offers now: take one with a hand free (or "empty"), put one back with both hands full when she
## holds that pastry, else "hands full".
func _tray_option(tray: PastryTray) -> WorldInteraction:
	var distance: float = tray.ground_distance(_witch)
	var at: Vector3 = tray.prompt_position()
	if session.can_take():
		if _left_on(tray) > 0:
			return _option(take_verb, take_prompt, use_tray.bind(tray), at, distance)
		return _option("", tray_empty_text, Callable(), at, distance)
	if session.holds_pastry(tray.recipe_id, tray.jinxed):
		return _option(put_back_verb, put_back_prompt, use_tray.bind(tray), at, distance)
	return _option("", hands_full_text, Callable(), at, distance)


func _option(verb: String, text: String, action: Callable, at: Vector3, distance: float) -> WorldInteraction:
	return WorldInteraction.make(verb, text, action, at, distance)


func _refresh_cafe() -> void:
	var mods: BakeryModifiers = BakeryModifiers.current()
	_espresso_machine.visible = mods.espresso_machine
	if not mods.espresso_machine:
		_espresso.close_without_drink()
	# The chairs are counted when the session starts; a mid-session change (debug) only shows or hides the tables.
	if session != null:
		return
	_seat_positions.clear()
	_table_seats.clear()
	for child: Node in _tables_root.get_children():
		var table := child as CafeTable
		if table == null:
			continue
		var seats: Array = []
		for marker: Marker3D in table.seat_markers():
			seats.append(_seat_positions.size())
			_seat_positions.append(marker.global_position * Vector3(1, 0, 1))
		_table_seats[table] = seats


func _refresh_state() -> void:
	var running: bool = is_session_running()
	_sign.text = open_sign_text if running else closed_sign_text
	_sign.modulate = open_sign_color if running else closed_sign_color
	_hud.get_day_hud().sleep_button().enabled = not running and not _ending()
	_status_shown = ""
	if running:
		_refresh_status()
	elif session != null or GameState.shop_session_done_today:
		_hud.show_closed(done_text)
	elif DayCycle.shop_available():
		_hud.show_closed(ready_text if has_something_to_sell() else nothing_to_sell_text)
	else:
		_hud.show_closed()


func _refresh_status() -> void:
	if not is_session_running():
		if _ending() and _sign.text != closed_sign_text:
			# Ended by the rules, the end card not shown yet: the sign closes already.
			_sign.text = closed_sign_text
			_sign.modulate = closed_sign_color
			_hud.show_closed(last_orders_status)
		return
	if session.has_clock():
		_hud.get_shift_clock().show_time(session.time_left(), session.time_left_ratio())
	var text: String
	if session.guests_total() > 0:
		text = guests_status.format({"arrived": session.guests_arrived(), "total": session.guests_total(),
				"waiting": session.counter_line().size()})
	else:
		text = last_orders_status
	if text != _status_shown:
		_status_shown = text
		_hud.show_open(text)


func _recipe(id: StringName) -> RecipeData:
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null and recipe.id == id:
			return recipe
	return null


func _screen_point(world: Vector3) -> Vector2:
	if _camera.is_position_behind(world):
		return get_viewport().get_visible_rect().get_center()
	return _camera.unproject_position(world)
#endregion
