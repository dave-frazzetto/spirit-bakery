class_name EspressoGame
extends CanvasLayer
## The espresso mini game (PRD cafe-and-popularity FR-23..FR-27): a full-screen 2D overlay over the shop front, laid
## out left to right as cup stack, grinder, espresso machine, milk station and trash bin, with the order ticket
## top-left, its guest's patience clock top-centre and the Done button. The rules are an [EspressoBrew]; this scene shows its state and forwards the player's clicks and
## drags. The shop keeps running underneath (nothing is paused). The screen never closes by itself: Done reports
## the finished drink (null with nothing finished), Esc closes with nothing, both through [signal drink_finished].
##
## Stage 4 (FR-25), only when [method open] is told the Milk Steamer is owned (otherwise the milk station is a locked
## shelf and the game plays as stage 3): hold the oat milk carton to fill the [MilkJug] (the fill [MilkGauge] shows
## the target zone; past it the milk spills), press Steam and press it again (Stop) with the thermometer inside its
## band (past it the milk scalds), then drag the jug onto the brewed cup; the latte art panel ([LatteArtCanvas],
## unscored) closes with Confirm. A ruined jug goes into the trash bin. Done hands over whatever is finished (FR-26),
## a cup with milk even before the art is confirmed.
##
## Stage 5 (FR-23): [method open] takes an optional ticket (the drink a guest asked for and its patience) shown on the
## ticket, which zooms on a click to read the drink's name, with the guest's patience clock; without one (no drink
## bubble open) the ticket reads "No ticket". The finished drink is whatever was brewed, not bound to the ticket.
##
## No text explains the steps (FR-31): the first time, the host plays the wordless onboarding demo ([EspressoTour],
## [method play_tour]); a ruined jug shows what went wrong on itself, a drink nobody orders gets a red cross, and the
## trash bin pulses until the ruined item goes in.

## The overlay closed: [param drink] is the finished drink the witch now carries, null for nothing.
signal drink_finished(drink: DrinkData)
## The onboarding demo began.
signal tour_started
## The onboarding demo ended ([param skipped] when cut short).
signal tour_ended(skipped: bool)

## Ticket keys for [method open].
const TICKET_DRINK := &"drink_id"
## A Callable returning the ticket guest's patience left, 1 full to 0 expired.
const TICKET_PATIENCE := &"patience"

@export_group("Words")
## Under the cup: its grounds.
@export var single_caption: String = "Single"
@export var double_caption: String = "Double"
@export var no_ticket_text: String = "No ticket"
@export var ticket_text: String = "Ticket"
## The portafilter's words once loaded. {shots}.
@export var portafilter_loaded_text: String = "{shots} shot(s)"
@export var portafilter_empty_text: String = "Portafilter"
@export var steam_text: String = "Steam"
@export var stop_steam_text: String = "Stop"

@export_group("Milk")
## Top of the thermometer in Celsius (its bottom is 0).
@export_range(10.0, 200.0, 1.0) var thermometer_max_celsius: float = 100.0
## Pixels around the cup that still count as a drop of the jug onto it.
@export_range(0.0, 200.0, 1.0) var jug_drop_margin: float = 60.0

@export_group("Motion")
## Seconds the cup takes to slide back to its place after a drop.
@export_range(0.0, 1.0, 0.01) var snap_seconds: float = 0.15
## Pixels the grinder shakes per grind.
@export_range(0.0, 30.0, 0.5) var grind_shake_pixels: float = 7.0
## Scale of the ticket when zoomed in.
@export_range(1.0, 3.0, 0.05) var ticket_zoom: float = 1.8
## The trash bin's pulse while a ruined cup or jug waits for it: extra scale at the peak, and pulses per second.
@export_range(0.0, 0.5, 0.01) var trash_pulse_scale: float = 0.12
@export_range(0.1, 5.0, 0.1) var trash_pulse_rate: float = 1.6


var _brew: EspressoBrew = null
var _settings: BakerySettings = null
var _menu: DrinkMenu = null
var _ticket: Dictionary = {}
var _ticket_zoomed: bool = false
var _trash_pulse: float = 0.0
var _pour_tween: Tween = null
var _open: bool = false

@onready var _root: Control = %Root
@onready var _cup: EspressoCup = %Cup
@onready var _cup_stack: Button = %CupStack
@onready var _grinder: Button = %Grinder
@onready var _grinder_body: Control = %GrinderBody
@onready var _grind_stream: ColorRect = %GrindStream
@onready var _grinder_spot: Control = %GrinderSpot
@onready var _machine: Control = %Machine
@onready var _warmer_spot: Control = %WarmerSpot
@onready var _portafilter: ArtView = %Portafilter
@onready var _pour_stream: ColorRect = %PourStream
@onready var _brew_spot: Control = %BrewSpot
@onready var _brew_button: Button = %BrewButton
@onready var _milk_station: Control = %MilkStation
@onready var _milk_locked: Control = %MilkLocked
@onready var _milk_tools: Control = %MilkTools
@onready var _carton: Button = %Carton
@onready var _milk_stream: ColorRect = %MilkStream
@onready var _steam_button: Button = %SteamButton
@onready var _steam_puff: Label = %SteamPuff
@onready var _jug_spot: Control = %JugSpot
@onready var _fill_gauge: MilkGauge = %FillGauge
@onready var _thermometer: MilkGauge = %Thermometer
@onready var _jug: MilkJug = %Jug
@onready var _latte_art: Control = %LatteArt
@onready var _art_canvas: LatteArtCanvas = %ArtCanvas
@onready var _confirm_art: Button = %ConfirmArt
@onready var _trash: Control = %Trash
@onready var _ticket_button: Button = %Ticket
@onready var _ticket_label: Label = %TicketLabel
@onready var _ticket_icon: ArtView = %TicketIcon
@onready var _clock: PatienceClock = %PatienceClock
@onready var _tour: EspressoTour = %EspressoTour
@onready var _done: Button = %DoneButton


func _ready() -> void:
	_cup.grabbed.connect(_on_cup_grabbed)
	_cup.released.connect(_on_cup_released)
	_cup_stack.pressed.connect(take_cup)
	_grinder.pressed.connect(grind)
	_brew_button.pressed.connect(brew)
	_done.pressed.connect(done)
	_ticket_button.pressed.connect(toggle_ticket_zoom)
	_carton.button_down.connect(start_fill)
	_carton.button_up.connect(stop_fill)
	_steam_button.pressed.connect(toggle_steam)
	_jug.grabbed.connect(func() -> void: _jug.move_to_front())
	_jug.released.connect(_on_jug_released)
	_confirm_art.pressed.connect(confirm_art)
	_pour_stream.visible = false
	_grind_stream.visible = false
	_tour.started.connect(func() -> void: tour_started.emit())
	_tour.ended.connect(func(skipped: bool) -> void: tour_ended.emit(skipped))
	if get_parent() == get_tree().root:
		# Run on its own (F6): a brew with the designer data, milk station included.
		open(DayCycle.bakery_settings(), DayCycle.drink_menu(), true)
	else:
		_set_open(false)


## A screen taken out of the tree (a scene change, a run quit from the game menu) never leaves the next one without 3D.
func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _enter_tree() -> void:
	get_viewport().disable_3d = _open


#region Host API
## Opens the overlay on a fresh brew: [param settings] and [param menu] are injected into the [EspressoBrew];
## [param milk_steamer] (the Milk Steamer owned) opens the milk station (stage 4); the optional [param ticket]
## (stage 5) holds [constant TICKET_DRINK] (a drink id) and [constant TICKET_PATIENCE] (a Callable returning 0..1). A
## clean cup waits under the grinder.
func open(settings: BakerySettings, menu: DrinkMenu, milk_steamer: bool = false, ticket: Dictionary = {}) -> void:
	_settings = settings if settings != null else BakerySettings.new()
	_menu = menu if menu != null else DrinkMenu.new()
	_brew = EspressoBrew.new(_settings, _menu, milk_steamer)
	_brew.take_cup()
	_art_canvas.clear()
	_setup_milk_station()
	_ticket = ticket
	_ticket_zoomed = false
	_stop_pour()
	_set_open(true)
	_refresh_ticket()
	_refresh(true)


func is_open() -> bool:
	return _open


## The brew being played (tests and screenshots), null while closed.
func get_brew() -> EspressoBrew:
	return _brew if _open else null


## Done: closes and hands over the finished drink (null when nothing is finished, or no menu drink matches).
func done() -> void:
	if not _open:
		return
	var result: EspressoBrew.Result = _brew.result()
	_close(result.drink if result != null else null)


## Closes with nothing in the witch's hands (Esc, or the shop closing underneath).
func close_without_drink() -> void:
	if _open:
		_close(null)


## The cup stack: a clean cup under the grinder.
func take_cup() -> void:
	if _open and _brew.take_cup():
		_refresh(true)


## One click on the grinder.
func grind() -> void:
	if not _open:
		return
	if _brew.grind():
		_shake(_grinder_body, grind_shake_pixels)
		_puff_grounds()
	else:
		_shake(_grinder_body, grind_shake_pixels * 0.5)
	_refresh(true)


## The cup was dropped on the machine: its next machine step. True when it was taken.
func drop_cup_on_machine() -> bool:
	if not _open or not _brew.drop_cup_on_machine():
		return false
	_refresh(true)
	return true


## The cup was dropped in the trash bin: the brew starts over. True when there was a cup.
func drop_cup_in_trash() -> bool:
	if not _open or not _brew.can_drag_cup() or not _brew.trash():
		return false
	_stop_pour()
	_refresh(true)
	return true


func brew() -> void:
	if not _open or not _brew.brew():
		return
	_start_pour()
	_refresh(false)


## Stage 4: the carton starts pouring oat milk into the jug (held down).
func start_fill() -> void:
	if _open and _brew.start_fill():
		_refresh_milk()


## Stage 4: the carton is let go.
func stop_fill() -> void:
	if _open and _brew.stop_fill():
		_refresh_milk()


## Stage 4: the steam button: starts steaming, or stops it.
func toggle_steam() -> void:
	if not _open:
		return
	if _brew.jug() == EspressoBrew.Milk.STEAMING:
		_brew.stop_steam()
	else:
		_brew.start_steam()
	_refresh_milk()


## Stage 4: the jug was dropped on the cup: the steamed milk goes in and the latte art opens. True when it was poured.
func drop_jug_on_cup() -> bool:
	if not _open:
		return false
	if not _brew.pour_milk():
		return false
	_art_canvas.clear()
	_refresh(false)
	return true


## Stage 4: the jug was dropped in the trash bin: its milk is thrown away. True when there was milk.
func drop_jug_in_trash() -> bool:
	if not _open or not _brew.trash_jug():
		return false
	_refresh_milk()
	return true


## Stage 4: the latte art's Confirm button.
func confirm_art() -> void:
	if _open and _brew.confirm_art():
		_refresh(false)


## The ticket zooms in to show its drink's name, or back out.
func toggle_ticket_zoom() -> void:
	if _ticket.is_empty():
		return
	_ticket_zoomed = not _ticket_zoomed
	_ticket_button.pivot_offset = Vector2.ZERO
	create_tween().tween_property(_ticket_button, ^"scale", Vector2.ONE * (ticket_zoom if _ticket_zoomed else 1.0),
			0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh_ticket()


## The open ticket's drink id, &"" without a ticket (tests and screenshots).
func ticket_drink_id() -> StringName:
	return _ticket.get(TICKET_DRINK, &"") if _open else &""


## The open ticket guest's patience left, 0 to 1 (-1 without a ticket).
func ticket_patience() -> float:
	var patience: Callable = _ticket.get(TICKET_PATIENCE, Callable()) if _open else Callable()
	return float(patience.call()) if patience.is_valid() else -1.0


## True when the cup or the jug is ruined and belongs in the trash (the bin pulses).
func needs_trash() -> bool:
	if not _open:
		return false
	if _brew.jug() == EspressoBrew.Milk.RUINED:
		return true
	return _brew.stage() == EspressoBrew.Stage.BREWED and _brew.result().drink == null
#endregion


#region Onboarding demo
## Plays the onboarding demo [param parts] on the open overlay (the host picks them, [EspressoTourPlan]); the bench
## ignores the player meanwhile. Returns once it ended.
func play_tour(parts: Array[EspressoTourPlan.Part]) -> void:
	if _open:
		await _tour.play(self, parts)


func is_tour_playing() -> bool:
	return _tour.is_playing()


## Ends the demo now (Skip).
func skip_tour() -> void:
	_tour.skip()


func get_settings() -> BakerySettings:
	return _settings


## The global rect of a spot the demo acts on: &"grinder", &"cup", &"portafilter", &"brew_spot" (where the cup
## stands to brew), &"brew_button", &"carton", &"steam_button", &"jug", &"art_canvas", &"confirm_art", &"done".
func tour_rect(target: StringName) -> Rect2:
	match target:
		&"grinder":
			return _grinder.get_global_rect()
		&"cup":
			return _cup.get_global_rect()
		&"portafilter":
			return _portafilter.get_global_rect()
		&"brew_spot":
			var cup: Rect2 = _cup.get_global_rect()
			return Rect2(_brew_spot.global_position - Vector2(cup.size.x * 0.5, cup.size.y * 0.8), cup.size)
		&"brew_button":
			return _brew_button.get_global_rect()
		&"carton":
			return _carton.get_global_rect()
		&"steam_button":
			return _steam_button.get_global_rect()
		&"jug":
			return _jug.get_global_rect()
		&"art_canvas":
			return _art_canvas.get_global_rect()
		&"confirm_art":
			return _confirm_art.get_global_rect()
		&"done":
			return _done.get_global_rect()
	push_warning("EspressoGame: no tour spot %s" % target)
	return Rect2()


## The demo carries [param item] (&"cup" or &"jug") with its centre on [param at] (global).
func tour_carry(item: StringName, at: Vector2) -> void:
	var node: Control = _cup if item == &"cup" else _jug
	node.move_to_front()
	_tour.move_to_front()
	node.global_position = at - node.size * 0.5


## The demo draws on the latte art at [param at] (global); [param new_stroke] starts a stroke.
func tour_art_point(at: Vector2, new_stroke: bool) -> void:
	_art_canvas.add_point(at - _art_canvas.global_position, new_stroke)


## The milk part played on its own: a single espresso is brewed at once (no hand).
func tour_brew_now() -> void:
	if not _open:
		return
	_brew.grind()
	_brew.drop_cup_on_machine()
	_brew.drop_cup_on_machine()
	_brew.brew()
	_brew.advance(_brew.pour_seconds() + 0.01)
	_refresh(true)


## The demo ended: a clean brew on the same ticket, as when the overlay opened.
func tour_reset() -> void:
	if not _open:
		return
	_brew = EspressoBrew.new(_settings, _menu, _brew.has_milk_steamer())
	_brew.take_cup()
	_art_canvas.clear()
	_stop_pour()
	_refresh(true)
#endregion


func _process(delta: float) -> void:
	if not _open:
		return
	var was_brewing: bool = _brew.is_brewing()
	if _brew.advance(_tour.brew_step(delta)):
		if was_brewing and not _brew.is_brewing():
			_stop_pour()
		_refresh(false)
	if _brew.is_brewing():
		_cup.fill = _brew.pour_ratio()
	if _brew.jug() == EspressoBrew.Milk.POURING or _brew.jug() == EspressoBrew.Milk.STEAMING:
		_refresh_milk_view()
	_pulse_trash(delta)
	if not _ticket.is_empty():
		var patience: Callable = _ticket.get(TICKET_PATIENCE, Callable())
		if patience.is_valid():
			_clock.ratio = float(patience.call())


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _tour.is_playing():
			_tour.skip()
		else:
			close_without_drink()


func _set_open(value: bool) -> void:
	_open = value
	visible = value
	_root.visible = value
	set_process(value)
	# The backdrop hides the whole cafe: while it does, the 3D world is not drawn. The shop itself runs on.
	if is_inside_tree():
		get_viewport().disable_3d = value


func _close(drink: DrinkData) -> void:
	_tour.skip()
	_stop_pour()
	_set_open(false)
	drink_finished.emit(drink)


#region View
## Shows the brew's state; [param place_cup] slides the cup to its stage's place.
func _refresh(place_cup: bool) -> void:
	var stage: EspressoBrew.Stage = _brew.stage()
	_cup.visible = _brew.has_cup()
	_cup.draggable = _brew.can_drag_cup()
	var in_cup: bool = stage == EspressoBrew.Stage.GROUND
	_cup.grounds = _brew.grounds() if in_cup else 0
	_cup.fill = _brew.pour_ratio()
	if in_cup:
		_cup.caption = single_caption if _brew.grounds() == 1 else double_caption
	elif stage == EspressoBrew.Stage.BREWED:
		_cup.caption = ""
	else:
		_cup.caption = ""
	_cup.rejected = stage == EspressoBrew.Stage.BREWED and _brew.result().drink == null
	var loaded: bool = stage in [EspressoBrew.Stage.LOADED, EspressoBrew.Stage.PLACED, EspressoBrew.Stage.BREWING]
	_portafilter.label_text = portafilter_loaded_text.format({"shots": _brew.grounds()}) if loaded \
			else portafilter_empty_text
	_portafilter.color = PixelBatch.colour("Bakery warm dark" if loaded else "Neutral base")
	_brew_button.disabled = not _brew.can_brew()
	_cup_stack.disabled = _brew.has_cup()
	_grinder.disabled = not _brew.can_grind() and stage != EspressoBrew.Stage.GROUND
	_cup.milk = _brew.has_milk()
	_latte_art.visible = _brew.is_art_pending()
	if _latte_art.visible:
		# Over the cup and the jug, which come to the front when dragged.
		_latte_art.move_to_front()
		_tour.move_to_front()
	if place_cup:
		_snap_cup(true)
	_refresh_milk()


func _refresh_ticket() -> void:
	var has_ticket: bool = not _ticket.is_empty()
	_clock.visible = has_ticket
	_ticket_button.disabled = not has_ticket
	_ticket_button.modulate = Color.WHITE if has_ticket else Color(1, 1, 1, 0.55)
	var drink: DrinkData = _menu.find(_ticket.get(TICKET_DRINK, &"")) if has_ticket and _menu != null else null
	_ticket_icon.visible = drink != null
	if drink != null:
		_ticket_icon.texture = drink.icon
		_ticket_icon.color = drink.placeholder_color
	if not has_ticket:
		_ticket_label.text = no_ticket_text
	else:
		_ticket_label.text = ticket_text


## The cup's place for its stage (bottom centre, global).
func _cup_spot() -> Vector2:
	var spot: Control = _grinder_spot
	match _brew.stage():
		EspressoBrew.Stage.LOADED:
			spot = _warmer_spot
		EspressoBrew.Stage.PLACED, EspressoBrew.Stage.BREWING, EspressoBrew.Stage.BREWED:
			spot = _brew_spot
	return spot.global_position


func _snap_cup(animate: bool) -> void:
	var target: Vector2 = _cup_spot() - Vector2(_cup.size.x * 0.5, _cup.size.y * 0.8)
	if not animate or snap_seconds <= 0.0 or not _cup.visible:
		_cup.global_position = target
		return
	var tween: Tween = _cup.create_tween()
	tween.tween_property(_cup, ^"global_position", target, snap_seconds).set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)


func _on_cup_grabbed() -> void:
	_cup.move_to_front()


func _on_cup_released(at: Vector2) -> void:
	if _trash.get_global_rect().has_point(at) and drop_cup_in_trash():
		return
	if _machine.get_global_rect().has_point(at) and drop_cup_on_machine():
		return
	_snap_cup(true)


## Shows the milk station: locked shelf without the steamer, the working tools (carton, jug, gauges, wand) with it;
## the gauges' target bands come from the settings.
func _setup_milk_station() -> void:
	var steamer: bool = _brew.has_milk_steamer()
	_milk_locked.visible = not steamer
	_milk_tools.visible = steamer
	_milk_station.modulate = Color.WHITE if steamer else Color(1, 1, 1, 0.45)
	_jug.visible = steamer
	_fill_gauge.band_min = _settings.milk_fill_target_min
	_fill_gauge.band_max = _settings.milk_fill_target_max
	_thermometer.band_min = _settings.steam_target_min_celsius / thermometer_max_celsius
	_thermometer.band_max = _settings.steam_target_max_celsius / thermometer_max_celsius
	_latte_art.visible = false


## Shows the jug's state, putting the jug back in its place.
func _refresh_milk() -> void:
	_refresh_milk_view()
	if _brew.has_milk_steamer() and not _jug.is_dragging():
		_snap_jug()


## The jug, gauges, carton stream and steam button (every frame while the milk flows or steams).
func _refresh_milk_view() -> void:
	if not _brew.has_milk_steamer():
		return
	var jug: EspressoBrew.Milk = _brew.jug()
	var heat_span: float = maxf(_settings.steam_target_max_celsius - _settings.milk_start_celsius, 0.001)
	_jug.fill = _brew.fill_level()
	_jug.warmth = (_brew.temperature() - _settings.milk_start_celsius) / heat_span
	_jug.foamed = jug == EspressoBrew.Milk.STEAMED
	_jug.ruined = jug == EspressoBrew.Milk.RUINED
	_jug.scalded = jug == EspressoBrew.Milk.RUINED and not _brew.is_overfilled()
	_jug.draggable = _brew.can_drag_jug()
	_fill_gauge.value = _brew.fill_level()
	_thermometer.value = _brew.temperature() / thermometer_max_celsius
	_milk_stream.visible = jug == EspressoBrew.Milk.POURING
	_steam_puff.visible = jug == EspressoBrew.Milk.STEAMING
	var steaming: bool = jug == EspressoBrew.Milk.STEAMING
	_steam_button.text = stop_steam_text if steaming else steam_text
	_steam_button.disabled = not steaming and jug != EspressoBrew.Milk.FILLED
	_carton.disabled = jug != EspressoBrew.Milk.EMPTY and jug != EspressoBrew.Milk.POURING


func _snap_jug() -> void:
	var target: Vector2 = _jug_spot.global_position - Vector2(_jug.size.x * 0.5, _jug.size.y)
	if snap_seconds <= 0.0 or not _jug.visible:
		_jug.global_position = target
		return
	_jug.create_tween().tween_property(_jug, ^"global_position", target, snap_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _on_jug_released(at: Vector2) -> void:
	if _trash.get_global_rect().has_point(at) and drop_jug_in_trash():
		return
	var on_cup: bool = _cup.get_global_rect().grow(jug_drop_margin).has_point(at) \
			or _machine.get_global_rect().has_point(at)
	if on_cup and drop_jug_on_cup():
		return
	_snap_jug()


## The trash bin pulses while [method needs_trash], and settles back otherwise.
func _pulse_trash(delta: float) -> void:
	_trash.pivot_offset = _trash.size * Vector2(0.5, 1.0)
	if needs_trash():
		_trash_pulse += delta
		var wave: float = 0.5 - 0.5 * cos(_trash_pulse * TAU * trash_pulse_rate)
		_trash.scale = Vector2.ONE * (1.0 + trash_pulse_scale * wave)
		_trash.modulate = Color.WHITE.lerp(Color(1.0, 0.75, 0.55), wave)
	elif _trash_pulse > 0.0:
		_trash_pulse = 0.0
		_trash.scale = Vector2.ONE
		_trash.modulate = Color.WHITE


func _shake(node: Control, pixels: float) -> void:
	var home: float = node.position.x
	var tween: Tween = node.create_tween()
	for i: int in 3:
		tween.tween_property(node, ^"position:x", home + pixels, 0.04)
		tween.tween_property(node, ^"position:x", home - pixels, 0.04)
	tween.tween_property(node, ^"position:x", home, 0.04)


func _puff_grounds() -> void:
	_grind_stream.visible = true
	_grind_stream.modulate.a = 1.0
	var tween: Tween = _grind_stream.create_tween()
	tween.tween_interval(0.2)
	tween.tween_property(_grind_stream, ^"modulate:a", 0.0, 0.2)
	tween.tween_callback(func() -> void: _grind_stream.visible = false)


func _start_pour() -> void:
	_stop_pour()
	_pour_stream.visible = true
	_pour_stream.scale = Vector2(1.0, 0.0)
	_pour_tween = _pour_stream.create_tween()
	_pour_tween.tween_property(_pour_stream, ^"scale:y", 1.0, 0.2)
	_pour_tween.tween_property(_pour_stream, ^"modulate:a", 0.7, 0.25)
	_pour_tween.tween_property(_pour_stream, ^"modulate:a", 1.0, 0.25)
	_pour_tween.set_loops()


func _stop_pour() -> void:
	if _pour_tween != null and _pour_tween.is_valid():
		_pour_tween.kill()
	_pour_tween = null
	if _pour_stream != null:
		_pour_stream.visible = false
		_pour_stream.modulate.a = 1.0
#endregion
