class_name LevelReveal
extends Control
## The screen of Obi's level-up offers (PRD `level-up-crystal-ball-reveal`). It covers the dungeon, sinks into a foggy
## crystal ball until the fog clears on the offer's card backs (the ritual, once per batch of levels), and turns them
## over one by one in ascending rarity; then the player picks on the same cards ([RewardPicker], a child of this scene).
## It stays up for the whole batch.
##
## The ball is pixel art that is never stretched: one shader draws it, with the night and the cushion, at the radius it has
## now ([code]crystal_ball.gdshader[/code], one full-screen quad), a second the mist in front of the cards. Everything
## moves and grows by whole drawn pixels ([constant LevelRevealSettings.PIXEL]); the cards come closer with the ball.
##
## The host ([DungeonRun]) owns the offers: it calls [method play] for each one, [method redeal] after a reroll,
## [method show_ready] for an offer restored from a save and [method close] when none is left, and listens to the
## picker's signals. Offers come in already sorted ([method LevelRevealPlan.sorted]).

## The cards are face up and can be picked.
signal revealed()

const CARD_FLIGHT: PackedScene = preload("res://features/dungeon/ui/card_flight.tscn")
const REWARD_CARD: PackedScene = preload("res://features/dungeon/ui/reward_card.tscn")
## The ball size "LEVEL UP!" is laid out for.
const TITLE_BALL := 1024.0

@export var settings: LevelRevealSettings

@onready var _ball: ColorRect = %Ball
@onready var _mist: ColorRect = %Mist
## "LEVEL UP!" inside the ball: it comes closer with the ball and goes with the fog.
@onready var _title: Label = %Title
@onready var _picker: RewardPicker = %RewardPicker
@onready var _fx: RevealFx = %Fx
@onready var _flight: CardFlight = %CardFlight
@onready var _audio: RevealAudio = %Audio

## Counts the sequences started: one that finds a newer number after a wait has been replaced and stops.
var _sequence: int = 0
var _tween: Tween
## The screen shake of a rare landing.
var _quake: Tween
## The card just taken (it leaves last); -1 when the offer was skipped.
var _taken: int = -1
## Set while the ritual plays and taps count towards skipping it.
var _skip: LevelRevealSkip
## Time towards the next step of the mist, and the steps it has made.
var _mist_clock: float = 0.0
var _mist_steps: int = 0
## Where the two layers of mist have drifted to, in the noise (0..1, it repeats).
var _mist_a: Vector2 = Vector2.ZERO
var _mist_b: Vector2 = Vector2.ZERO
## Where the screen shake has moved everything.
var _jolt: Vector2 = Vector2.ZERO
var _ball_size: float = 0.0
var _zoom: float = 1.0
var _thickness: float = 0.0


func _ready() -> void:
	_picker.card_chosen.connect(func(card: CardData) -> void: _taken = _picker.get_offer().find(card))
	_picker.skipped.connect(func() -> void: _taken = -1)
	resized.connect(_place_ball)
	cancel()


## Taken out of the tree with an offer open (a run quit from the game menu), it never leaves the next scene without 3D.
func _exit_tree() -> void:
	get_viewport().disable_3d = false


func _process(delta: float) -> void:
	if not visible:
		return
	_mist_clock += delta * settings.mist_steps_per_second
	if _mist_clock < 1.0:
		return
	var before_a: Vector2 = _drift_a(_mist_steps)
	var before_b: Vector2 = _drift_b(_mist_steps)
	_mist_steps += int(_mist_clock)
	_mist_clock = fmod(_mist_clock, 1.0)
	# Each step counts at the size the ball has now, so the steps made before do not slide when it grows.
	var radius: float = maxf(_ball_radius(), 1.0)
	_mist_a = (_mist_a + (_drift_a(_mist_steps) - before_a) / radius).posmod(1.0)
	_mist_b = (_mist_b + (_drift_b(_mist_steps) - before_b) / radius).posmod(1.0)
	_set_ball(&"drift_a", _mist_a)
	_set_ball(&"drift_b", _mist_b)
	(_ball.material as ShaderMaterial).set_shader_parameter(&"star_drift", _drift_a(_mist_steps))


## Two layers that slide across each other in small steps, never both at once: the clouds change shape.
func _drift_a(steps: int) -> Vector2:
	return Vector2(floorf(steps / 2.0), floorf(steps / 6.0))


func _drift_b(steps: int) -> Vector2:
	return Vector2(-floorf((steps + 1) / 2.0), floorf(steps / 4.0))


## Taps and clicks anywhere on the screen (the cards ignore the pointer until they can be picked).
func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		tap()


## One tap during the ritual; the last of [member LevelRevealSettings.skip_taps] jumps to the card backs.
func tap() -> void:
	if _skip != null and _skip.tap():
		_skip_ritual()


## Draws the ball, the mist, a card's glow, the ring, the sparkles and a rare card's flight on [param stage] (under
## [FirstUseWarmUp]'s cover), so the first offer does not freeze. Everything goes away with the stage. Returns the materials to keep.
func warm_up(stage: Control) -> Array[Material]:
	var kept: Array[Material] = [_ball.material, _mist.material]
	for material_to_draw: Material in kept:
		var quad := ColorRect.new()
		quad.material = material_to_draw
		quad.size = Vector2(64, 64)
		stage.add_child(quad)
	var card := REWARD_CARD.instantiate() as RewardCard
	stage.add_child(card)
	card.glow_strength = 1.0
	var ring := (load(RevealRing.SCENE_PATH) as PackedScene).instantiate() as RevealRing
	ring.size = Vector2(64, 64)
	stage.add_child(ring)
	var burst := RevealFx.BURST.instantiate() as CPUParticles2D
	stage.add_child(burst)
	burst.emitting = true
	kept.append_array([card.get_glow_material(), ring.material, burst.material])
	var flight := CARD_FLIGHT.instantiate() as CardFlight
	stage.add_child(flight)
	kept.append_array(flight.warm_up())
	return kept


func get_picker() -> RewardPicker:
	return _picker


func get_audio() -> RevealAudio:
	return _audio


## The words written inside the crystal ball ("LEVEL UP!" for an Obi level, another for a miniboss's rare pick).
func set_headline(text: String) -> void:
	_title.text = text


## Deals [param offer] face down and reveals it; the first offer of a batch opens the screen. [param instant]
## (tests): the cards lie face up at once.
func play(offer: Array[CardData], rerolls_left: int = -1, instant: bool = false, skippable: bool = true) -> void:
	if instant:
		show_ready(offer, rerolls_left, skippable)
		return
	var sequence: int = _begin()
	var already_open: bool = visible and _ball.modulate.a >= 1.0
	_open_screen()
	if already_open:
		if not await _clear_table(sequence):
			return
		_inside_the_ball()
		_picker.deal(offer, rerolls_left, skippable)
		if await _lay_backs(sequence):
			await _flip_all(sequence, false)
		return
	_picker.deal(offer, rerolls_left, skippable)
	if await _ritual(sequence):
		await _flip_all(sequence, false)


## A reroll: new backs in place of the cards, then quick flips that are the same for every rarity.
func redeal(offer: Array[CardData], rerolls_left: int = -1, instant: bool = false, skippable: bool = true) -> void:
	if instant:
		show_ready(offer, rerolls_left, skippable)
		return
	var sequence: int = _begin()
	_picker.deal(offer, rerolls_left, skippable)
	_picker.get_buttons().modulate.a = 1.0  # They stay put (closed) while the new cards turn.
	await _flip_all(sequence, true)


## Shows [param offer] face up, with no reveal (an offer restored from a save).
func show_ready(offer: Array[CardData], rerolls_left: int = -1, skippable: bool = true) -> void:
	_begin()
	_open_screen()
	_inside_the_ball()
	_picker.show_offer(offer, rerolls_left, skippable)
	revealed.emit()


## No offer is left: the cards leave and the screen fades out. The pointer reaches the dungeon again at once.
func close(instant: bool = false) -> void:
	if not visible:
		return
	if instant:
		cancel()
		return
	var sequence: int = _begin()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_audio.fade_out()
	if not await _clear_table(sequence):
		return
	_cover_room(false)  # The dungeon shows through the fade.
	_new_tween().tween_property(self, ^"modulate:a", 0.0, settings.fade_out_seconds)
	if await _tween_done(sequence):
		_take_down()


## Takes the screen down and silences it at once, from any step (the run was abandoned).
func cancel() -> void:
	_take_down()
	_audio.stop()


func _take_down() -> void:
	_begin()
	_picker.clear()
	_fx.clear()
	_set_shown(0.0)
	hide()


## How thick the fog is now: 1 = the ball is full, 0 = clear.
func get_fog() -> float:
	return _thickness if _mist.visible else 0.0


func _open_screen() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	modulate.a = 1.0
	show()
	_audio.start_ambient()


#region Ritual
## The dark background and the foggy ball appear, the viewer sinks into the ball and the fog clears on the backs.
func _ritual(sequence: int) -> bool:
	_set_zoom(0.0)
	_set_thickness(1.0)
	_set_shown(0.0)
	_picker.modulate.a = 0.0
	_skip = LevelRevealSkip.new(GameState.get_flag(LevelRevealSkip.SEEN_FLAG), settings.skip_taps)
	_audio.set_chimes(true)
	var clear_at: float = settings.fade_in_seconds + settings.zoom_seconds * settings.fog_clear_start
	var tween: Tween = _new_tween().set_parallel()
	tween.tween_method(_set_shown, 0.0, 1.0, settings.fade_in_seconds)
	tween.tween_method(_set_zoom, 0.0, 1.0, settings.zoom_seconds).set_delay(settings.fade_in_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# The cards are there from the moment the fog starts to clear; until then it hides them.
	tween.tween_property(_picker, ^"modulate:a", 1.0, 0.01).set_delay(clear_at)
	tween.tween_method(_set_thickness, 1.0, 0.0, settings.fog_clear_seconds).set_delay(clear_at)
	if not await _tween_done(sequence):
		return false
	_skip = null
	_audio.set_chimes(false)
	return true


## Jumps to the card backs: the rest of the ritual in a moment. The flips always play.
func _skip_ritual() -> void:
	var sequence: int = _begin()
	var zoom: float = _zoom
	var thickness: float = _thickness
	_picker.modulate.a = 1.0
	var tween: Tween = _new_tween().set_parallel()
	tween.tween_method(_set_shown, _ball.modulate.a, 1.0, settings.skip_seconds)
	tween.tween_method(_set_zoom, zoom, 1.0, settings.skip_seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_method(_set_thickness, thickness, 0.0, settings.skip_seconds)
	if await _tween_done(sequence):
		await _flip_all(sequence, false)


## The state the ritual ends in, at once.
func _inside_the_ball() -> void:
	_set_shown(1.0)
	_set_zoom(1.0)
	_set_thickness(0.0)
	_picker.modulate.a = 1.0


func _set_shown(amount: float) -> void:
	_ball.modulate.a = amount
	_mist.modulate.a = amount
	_title.self_modulate.a = amount
	_cover_room(amount >= 1.0)


## The ball's quad is opaque once it is fully there: the dungeon behind it is not drawn then.
func _cover_room(covered: bool) -> void:
	if is_inside_tree():
		get_viewport().disable_3d = covered


## 0 = the ball as it appears, 1 = inside it. The size grows by a constant factor per step, like walking closer.
func _set_zoom(amount: float) -> void:
	_zoom = amount
	_set_ball_size(settings.ball_start_size * pow(settings.ball_end_size / settings.ball_start_size, amount))


func _set_ball_size(pixels: float) -> void:
	_ball_size = pixels
	_place_ball()
	_picker.set_far(pixels / settings.ball_end_size)
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2.ONE * (pixels / TITLE_BALL)


## The ball's radius now, in whole drawn pixels.
func _ball_radius() -> float:
	return roundf(_ball_size * 0.5 / LevelRevealSettings.PIXEL)


## Draws the ball in the middle of the screen at its size now, in whole drawn pixels.
func _place_ball() -> void:
	var radius: float = _ball_radius()
	var centre: Vector2 = (size * 0.5).round() + _jolt
	_set_ball(&"radius", radius)
	(_ball.material as ShaderMaterial).set_shader_parameter(&"centre", centre)
	_mist.size = Vector2.ONE * radius * 2.0 * LevelRevealSettings.PIXEL
	_mist.position = centre - _mist.size * 0.5
	(_mist.material as ShaderMaterial).set_shader_parameter(&"centre", _mist.size * 0.5)


func _set_thickness(amount: float) -> void:
	_thickness = amount
	(_mist.material as ShaderMaterial).set_shader_parameter(&"thickness", amount)
	_mist.visible = amount > 0.0
	_title.visible = amount > 0.7
	_title.modulate.a = smoothstep(0.7, 1.0, amount)


## Sets [param parameter] of the ball and of its mist.
func _set_ball(parameter: StringName, value: Variant) -> void:
	for layer: ColorRect in [_ball, _mist]:
		(layer.material as ShaderMaterial).set_shader_parameter(parameter, value)
#endregion


#region Cards
## The backs of the next level of a batch appear, with no ritual.
func _lay_backs(sequence: int) -> bool:
	var tween: Tween = _new_tween().set_parallel()
	for view: RewardCard in _picker.get_cards():
		view.get_turn().modulate.a = 0.0
		tween.tween_property(view.get_turn(), ^"modulate:a", 1.0, settings.backs_fade_seconds)
	return await _tween_done(sequence)


## Turns the dealt cards over one by one, then lets the player choose.
func _flip_all(sequence: int, plain: bool) -> void:
	if not plain and not await _wait(sequence, settings.backs_pause_seconds):
		return
	for step: LevelRevealPlan.Step in LevelRevealPlan.steps(_picker.get_offer(), settings, plain):
		if not await _reveal_card(sequence, step) or not await _wait(sequence, step.pause_seconds):
			return
	if not GameState.get_flag(LevelRevealSkip.SEEN_FLAG):
		GameState.set_flag(LevelRevealSkip.SEEN_FLAG)
		SaveGame.save_soon(LevelRevealSkip.SEEN_FLAG)
	if not await _wait(sequence, settings.pick_guard_seconds):
		return
	_picker.open(settings.leave_seconds)
	revealed.emit()


## One card's turn: shake, flight (rare) and flip, as [param step] says.
func _reveal_card(sequence: int, step: LevelRevealPlan.Step) -> bool:
	var view: RewardCard = _picker.get_cards()[step.index]
	if step.shake_seconds > 0.0:
		_audio.play_shake(step.effect)
		view.add_shake(_new_tween(), step.shake_seconds, step.shake_from, step.shake_to)
		if not await _tween_done(sequence):
			return false
	if step.flight_seconds > 0.0:
		_audio.play_flight()
		_flight.add_flight(_new_tween(), view.get_back_rect(), step.flight_seconds, settings.rare_flight_turns, settings.rare_gold)
		view.get_turn().hide()
		if not await _tween_done(sequence):
			return false
		view.get_turn().show()
	view.add_flip(_new_tween(), step.flip_seconds, _on_face_shown.bind(view, step.effect))
	return await _tween_done(sequence)


func _on_face_shown(view: RewardCard, effect: LevelRevealPlan.Effect) -> void:
	_audio.play_face(effect)
	var at: Vector2 = view.get_global_rect().get_center()
	match effect:
		LevelRevealPlan.Effect.COMMON:
			_fx.burst(at, settings.common_color, settings.common_sparkles)
		LevelRevealPlan.Effect.UNCOMMON:
			_fx.burst(at, settings.uncommon_color, settings.uncommon_sparkles, 1.6)
			view.glow(settings.uncommon_color, settings.uncommon_color, settings.uncommon_glow, settings.uncommon_pulse, 0.4)
		LevelRevealPlan.Effect.RARE:
			_fx.burst(at, settings.rare_gold, settings.rare_sparkles, 3.2)
			_fx.burst(at, settings.rare_purple, settings.rare_sparkles, 2.6, true)
			_fx.ring(at, settings.rare_gold, 1500.0, 0.7)
			_fx.ring(at, settings.rare_purple, 1000.0, 0.9)
			_fx.flash(settings.rare_gold.lerp(Color.WHITE, 0.5), settings.rare_flash, settings.rare_flash_seconds)
			view.glow(settings.rare_gold, settings.rare_purple, settings.rare_glow, settings.rare_pulse, 0.15)
			_shake_screen()


func _shake_screen() -> void:
	_stop_quake()
	_quake = create_tween()
	_quake.tween_method(_pose_quake, 1.0, 0.0, settings.rare_quake_seconds)


func _pose_quake(strength: float) -> void:
	var time: float = (1.0 - strength) * settings.rare_quake_seconds
	_move_all(Vector2(sin(time * 83.0), cos(time * 71.0)) * settings.rare_quake * strength * strength)


func _stop_quake() -> void:
	if _quake != null:
		_quake.kill()
	_quake = null
	_move_all(Vector2.ZERO)


## Moves the cards and what is drawn round them, by whole drawn pixels; the night behind keeps filling the screen.
func _move_all(by: Vector2) -> void:
	_jolt = by.snapped(Vector2.ONE * LevelRevealSettings.PIXEL)
	_picker.position = _jolt
	_place_ball()


## The cards not taken fade out, then the taken one rises and goes.
func _clear_table(sequence: int) -> bool:
	var cards: Array[RewardCard] = _picker.get_cards()
	if cards.is_empty():
		return true
	var tween: Tween = _new_tween().set_parallel()
	tween.tween_property(_picker.get_buttons(), ^"modulate:a", 0.0, settings.leave_seconds)
	for i: int in cards.size():
		var turn: Control = cards[i].get_turn()
		var delay: float = settings.leave_seconds if i == _taken else 0.0
		tween.tween_property(turn, ^"modulate:a", 0.0, settings.leave_seconds).set_delay(delay)
		cards[i].add_glow_out(tween, settings.leave_seconds).set_delay(delay)
		if i == _taken:
			tween.tween_method(func(up: float) -> void: turn.position.y = -snappedf(up, LevelRevealSettings.PIXEL),
					0.0, 60.0, settings.leave_seconds * 2.0)
	if not await _tween_done(sequence):
		return false
	_picker.clear()
	return true
#endregion


#region Sequencing
## Starts a new sequence: whatever was playing stops.
func _begin() -> int:
	_sequence += 1
	_skip = null
	_audio.set_chimes(false)
	if _tween != null:
		_tween.kill()
	_tween = null
	_flight.stop()
	_stop_quake()
	return _sequence


func _new_tween() -> Tween:
	_tween = create_tween()
	return _tween


## Waits for the running tween. False when another sequence replaced this one.
func _tween_done(sequence: int) -> bool:
	if _tween != null and _tween.is_valid():
		await _tween.finished
	return sequence == _sequence and is_inside_tree()


func _wait(sequence: int, seconds: float) -> bool:
	if seconds <= 0.0:
		return sequence == _sequence
	_new_tween().tween_interval(seconds)
	return await _tween_done(sequence)
#endregion
