class_name EspressoTour
extends Control
## The espresso onboarding demo (PRD cafe-and-popularity FR-31): a [GhostHand] acts out the routine on the real
## espresso bench, wordless. The espresso part grinds twice, drags the cup into the machine and under the
## portafilter, presses Brew and waits for the pour; the milk part fills the jug into the target zone, steams and
## stops inside the band, drags the jug onto the cup, draws a heart and presses Confirm; the demo ends on a tap on Done
## (not pressed for real). It drives the overlay through its player API ([EspressoGame]), so what it shows is what the
## rules do; when it ends the overlay starts a clean brew ([method EspressoGame.tour_reset]).
##
## While it plays it covers the whole overlay, so the bench ignores the player; the Skip button ends it at once.
## The host decides which parts play and pauses the shop meanwhile ([signal started], [signal ended]).

## The demo began.
signal started
## The demo ended: played through, or [param skipped] (Skip, Esc, the overlay closing).
signal ended(skipped: bool)

@export_group("Pacing")
## Seconds the hand takes to move from one spot to the next.
@export_range(0.1, 3.0, 0.05) var move_seconds: float = 0.6
## Seconds the hand rests after each step.
@export_range(0.0, 3.0, 0.05) var pause_seconds: float = 0.35
## The brew, the milk filling and the steaming run this many times faster while the demo plays.
@export_range(1.0, 8.0, 0.1) var brew_time_scale: float = 2.0
## Longest brew step of one frame while playing, in seconds.
@export_range(0.005, 0.2, 0.005) var max_brew_step: float = 0.05
## Where in the milk's target zone and the steam band the hand lets go, 0 their bottom to 1 their top.
@export_range(0.0, 1.0, 0.05) var target_share: float = 0.4
## Seconds the hand takes to draw the latte art heart.
@export_range(0.2, 5.0, 0.05) var art_seconds: float = 1.4

@onready var _hand: GhostHand = %Hand
@onready var _skip: Button = %SkipButton

var _game: EspressoGame = null
var _playing: bool = false
## Bumped every time a demo starts or ends: a step of an older demo sees it changed and stops.
var _run: int = 0
var _tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_skip.pressed.connect(skip)


func is_playing() -> bool:
	return _playing


## The brew time for a frame of [param delta] seconds: sped up by [member brew_time_scale] while playing, and capped
## at [member max_brew_step] so a slow frame never carries the milk past its band (the demo must never fail).
func brew_step(delta: float) -> float:
	return minf(delta * brew_time_scale, max_brew_step) if _playing else delta


## Plays [param parts] in order on [param game] (already open). Returns once the demo ended.
func play(game: EspressoGame, parts: Array[EspressoTourPlan.Part]) -> void:
	if parts.is_empty() or game == null:
		return
	_run += 1
	var run: int = _run
	_game = game
	_playing = true
	visible = true
	# Over a cup or jug the player dragged earlier (a drag brings it to the front).
	move_to_front()
	_hand.held = false
	var view: Rect2 = get_viewport_rect()
	_hand.point_at(Vector2(view.size.x * 0.5, view.size.y + _hand.size.y))
	started.emit()
	for part: EspressoTourPlan.Part in parts:
		var ok: bool = false
		if part == EspressoTourPlan.Part.ESPRESSO:
			ok = await _espresso_part(run)
		else:
			ok = await _milk_part(run)
		if not ok:
			return
	if await _move(run, _centre(&"done")):
		await _tap(run)
	if await _wait(run, pause_seconds):
		_finish(false)


## Skip: the demo ends now and the bench starts clean.
func skip() -> void:
	if _playing:
		_finish(true)


func _finish(skipped: bool) -> void:
	_run += 1
	_playing = false
	visible = false
	_hand.held = false
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if is_instance_valid(_game):
		_game.tour_reset()
	ended.emit(skipped)


#region Parts
func _espresso_part(run: int) -> bool:
	if not await _move(run, _centre(&"grinder")):
		return false
	for i: int in 2:
		if not await _tap(run):
			return false
		_game.grind()
		if not await _wait(run, pause_seconds):
			return false
	# Into the machine (the grounds go into the portafilter), then under the portafilter.
	for target: StringName in [&"portafilter", &"brew_spot"]:
		if not await _drag(run, &"cup", _centre(target)):
			return false
		_game.drop_cup_on_machine()
		if not await _wait(run, pause_seconds):
			return false
	if not await _move(run, _centre(&"brew_button")) or not await _tap(run):
		return false
	_game.brew()
	if not await _until(run, func() -> bool: return not _game.get_brew().is_brewing()):
		return false
	return await _wait(run, pause_seconds)


func _milk_part(run: int) -> bool:
	var brew: EspressoBrew = _game.get_brew()
	if not brew.is_finished():
		_game.tour_brew_now()
	var settings: BakerySettings = _game.get_settings()
	# Hold the carton until the milk is in the middle of the target zone.
	if not await _move(run, _centre(&"carton")):
		return false
	_hand.held = true
	_game.start_fill()
	var fill_target: float = lerpf(settings.milk_fill_target_min, settings.milk_fill_target_max, target_share)
	if not await _until(run, func() -> bool:
			return brew.jug() != EspressoBrew.Milk.POURING or brew.fill_level() >= fill_target):
		return false
	_game.stop_fill()
	_hand.held = false
	if not await _wait(run, pause_seconds):
		return false
	# Steam, and stop in the middle of the band.
	if not await _move(run, _centre(&"steam_button")) or not await _tap(run):
		return false
	_game.toggle_steam()
	var steam_target: float = lerpf(settings.steam_target_min_celsius, settings.steam_target_max_celsius,
			target_share)
	if not await _until(run, func() -> bool:
			return brew.jug() != EspressoBrew.Milk.STEAMING or brew.temperature() >= steam_target):
		return false
	# Stop at once (the tap plays over it): waiting for the tap would let the milk heat past the band.
	_game.toggle_steam()
	if not await _tap(run):
		return false
	if not await _wait(run, pause_seconds):
		return false
	if not await _drag(run, &"jug", _centre(&"cup")):
		return false
	_game.drop_jug_on_cup()
	if not await _wait(run, pause_seconds):
		return false
	if not await _draw_heart(run):
		return false
	if not await _move(run, _centre(&"confirm_art")) or not await _tap(run):
		return false
	_game.confirm_art()
	return await _wait(run, pause_seconds)
#endregion


#region Steps
## True while demo [param run] is still the one playing on an open overlay.
func _alive(run: int) -> bool:
	return run == _run and _playing and is_instance_valid(_game) and _game.is_open()


func _wait(run: int, seconds: float) -> bool:
	await get_tree().create_timer(maxf(seconds, 0.0), false).timeout
	return _alive(run)


## Waits frame by frame until [param done] returns true. False when the demo stopped meanwhile.
func _until(run: int, done: Callable) -> bool:
	while _alive(run) and not done.call():
		await get_tree().process_frame
	return _alive(run)


func _tip() -> Vector2:
	return _hand.global_position + _hand.tip_offset()


func _centre(target: StringName) -> Vector2:
	return _game.tour_rect(target).get_center()


## Moves the fingertip to [param to]; [param carry] (optional) is called with every fingertip position.
func _move(run: int, to: Vector2, carry: Callable = Callable()) -> bool:
	if not _alive(run):
		return false
	var from: Vector2 = _tip()
	_tween = create_tween()
	_tween.tween_method(func(at: Vector2) -> void:
		_hand.point_at(at)
		if carry.is_valid():
			carry.call(at), from, to, move_seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not await _wait(run, move_seconds):
		return false
	_hand.point_at(to)
	if carry.is_valid():
		carry.call(to)
	return true


func _tap(run: int) -> bool:
	if not _alive(run):
		return false
	_hand.tap()
	return await _wait(run, _hand.tap_seconds)


## Picks up [param item] (&"cup" or &"jug") and carries it to [param to].
func _drag(run: int, item: StringName, to: Vector2) -> bool:
	if not await _move(run, _centre(item)):
		return false
	_hand.held = true
	var ok: bool = await _move(run, to, func(at: Vector2) -> void: _game.tour_carry(item, at))
	_hand.held = false
	return ok


## Draws a heart in the latte art, one stroke, in [member art_seconds].
func _draw_heart(run: int) -> bool:
	var canvas: Rect2 = _game.tour_rect(&"art_canvas")
	var heart_scale: float = minf(canvas.size.x, canvas.size.y) * 0.016
	var steps: int = 40
	var first: Vector2 = canvas.get_center() + _heart(0.0) * heart_scale
	if not await _move(run, first):
		return false
	_hand.held = true
	for i: int in steps + 1:
		var at: Vector2 = canvas.get_center() + _heart(TAU * float(i) / float(steps)) * heart_scale
		_hand.point_at(at)
		_game.tour_art_point(at, i == 0)
		if not await _wait(run, art_seconds / float(steps)):
			_hand.held = false
			return false
	_hand.held = false
	return await _wait(run, pause_seconds)


## A heart curve (about 34 x 30 units, centred), starting at its top dip.
static func _heart(t: float) -> Vector2:
	var x: float = 16.0 * pow(sin(t), 3.0)
	var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
	return Vector2(x, -y + 2.5)
#endregion
