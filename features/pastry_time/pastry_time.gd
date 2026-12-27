class_name PastryTimeScene
extends Control
## Pastry Time (SDD 14): the flashy title, Obi's intro (once per save, a story beat), then one bake per filled plan
## slot, in slot order, at the big cauldron: the recipe's icon and name and "2 of 3" on top, its ingredients dropping
## into the cauldron (decoration only), then both gauges go live from zero. Space pumps the heat (one press per key
## press), holding the left mouse button on the cauldron and circling stirs ([StirTracker]); the rules are [CauldronBake]
## with the recipe's own [CauldronBakeData]. The ring full: the pastry pops out "Baked!"; the jinx full: "Jinxed!". There
## is no clock and no way to skip a bake. Then the results screen.
##
## Charge and jinx are shown on the cauldron itself: a ring of light around its rim, a harder boil and a rising hum while
## it fills; red bleeding into the brew, red smoke, a hiss and the gauge in trouble shaking while the jinx builds.
## Touch mode: the [FirePad] (a tap is a press) and the [StirPad] (circle it; the ladle follows) in the bottom corners,
## each following its own finger; the mouse does not stir there.
##
## The bake moves only in _process: the game menu pauses the tree, so everything freezes with it and simply goes on after
## Resume. The title and Obi's intro have no music (the home music fades out); the night shift song fades in with the first
## bake, as one plain loop. The menu lists "Abandon the shift" (nothing baked, nothing
## consumed).
##
## Test API (no audio): payload [constant KEY_INSTANT] skips the title, the intro and the bakes and waits for
## [method finish_instantly]; payload [constant KEY_INSTANT_JINXED] (an Array of bool per slot, or the static
## [member auto_finish_status] for tests that arrive through other scenes) finishes by itself. [method press],
## [method stir_turns], [method step_bake] and [method hold_levels] drive the live bake without input.

signal phase_changed(phase: Phase)
## Slot [param index]'s bake ended, [param jinxed] or baked.
signal bake_resolved(index: int, jinxed: bool)

enum Phase { INTRO, DIALOGUE, BAKES, DONE }
## Where the current bake is: ingredients dropping before the gauges go live, the player baking, the result popping.
enum BakeState { READY, BAKING, RESULT }

## bool: instant mode (no title, intro, bakes or audio); call [method finish_instantly].
const KEY_INSTANT := &"instant"
## Array of bool (jinxed): instant mode that finishes by itself with these outcomes, one per slot (missing = baked).
const KEY_INSTANT_JINXED := &"instant_jinxed"
const RESULTS_SCENE := &"shift_results"
const BAKERY_SCENE := &"bakery"
const ITEM_ICON: PackedScene = preload("res://core/ui/item_icon.tscn")

## Tests that reach this scene through another scene set this to BAKED or JINXED so every slot of the shift ends that
## way and the shift finishes instantly; RUNNING = normal play.
static var auto_finish_status: CauldronBake.Status = CauldronBake.Status.RUNNING

@export var settings: PastryTimeSettings = preload("res://data/night_shift/pastry_time_settings.tres")
## Plan used when the scene runs without a pending shift (F6).
@export var fallback_recipe: RecipeData = preload("res://data/recipes/plain_bun.tres")
## Pastries of [member fallback_recipe] in that plan.
@export_range(1, 99) var fallback_count: int = 3
@export var instant_mode: bool = false
@export_group("Feel")
## Seconds the title stays up after popping in.
@export_range(0.0, 5.0) var title_hold_sec: float = 0.9
## Seconds an ingredient takes to fall into the cauldron. The recipe's ingredients are spread over the rest of
## [member PastryTimeSettings.drop_in_sec], so the last one lands as the gauges go live.
@export_range(0.1, 3.0) var drop_fall_sec: float = 0.4
@export_range(0.0, 3.0) var music_fade_sec: float = 0.6
## "%d of %d": this bake and the number of bakes.
@export var progress_format: String = "%d of %d"
@export var baked_text: String = "Baked!"
@export var jinxed_text: String = "Jinxed!"
@export var baked_color: Color = Color(1.0, 0.85, 0.45)
@export var jinxed_color: Color = Color(1.0, 0.541, 0.4)
## The smoke of a jinxed bake: red is bad (Parasite red base).
@export var smoke_color: Color = Color(0.878, 0.251, 0.227, 0.85)
@export var dust_color: Color = Color(0.95, 0.92, 1.0, 0.7)
## Label of the game menu's scene action that leaves without baking.
@export var abandon_text: String = "Abandon the shift"
@export_group("Stir")
## Where the driven ladle stands before the player has stirred, in degrees (90 = the front of the pot).
@export_range(-180.0, 180.0) var ladle_start_degrees: float = 90.0
## The pot's centre, the point stirring turns around, as a fraction of the cauldron's size.
@export var stir_centre_ratio: Vector2 = Vector2(0.5, 0.53)

@onready var _music: AudioStreamPlayer = %Music
@onready var _cauldron: Cauldron = %Cauldron
@onready var _heat_gauge: BakeGauge = %HeatGauge
@onready var _stir_gauge: BakeGauge = %StirGauge
@onready var _pads: TouchOnly = %TouchPads
@onready var _fire_pad: FirePad = %FirePad
@onready var _stir_pad: StirPad = %StirPad
@onready var _hum: AudioStreamPlayer = %Hum
@onready var _hiss: AudioStreamPlayer = %Hiss
@onready var _result_sound: AudioStreamPlayer = %ResultSound
@onready var _press_sound: AudioStreamPlayer = %PressSound
@onready var _recipe_icon: ItemIcon = %RecipeIcon
@onready var _recipe_name: Label = %RecipeName
@onready var _progress: Label = %Progress
@onready var _drops: Control = %Drops
@onready var _puffs: PuffFx = %Puffs
@onready var _fireworks: FireworksFx = %Fireworks
@onready var _pop: Control = %Pop
@onready var _pop_icon: ItemIcon = %PopIcon
@onready var _pop_count: Label = %PopCount
@onready var _result_label: Label = %ResultLabel
@onready var _title: Control = %Title
@onready var _title_label: Label = %TitleLabel
@onready var _title_cauldron: Cauldron = %TitleCauldron
@onready var _title_glow: GlowFx = %TitleGlow
@onready var _stage: Control = %Stage

var _phase: Phase = Phase.INTRO
var _plan: ShiftPlan
## One entry per resolved slot, in slot order: true = jinxed.
var _outcomes: Array[bool] = []
var _index: int = 0
var _bake: CauldronBake
var _bake_state: BakeState = BakeState.READY
var _tracker: StirTracker
## The left mouse button went down on the cauldron and is still held.
var _stirring: bool = false
var _pointer_position := Vector2.ZERO
## [method hold_levels]: _process no longer moves the bake.
var _held: bool = false
## Seconds in the current bake state.
var _state_time: float = 0.0
## Ingredients of the current recipe dropped so far.
var _drop_index: int = 0
var _instant: bool = false
var _instant_jinxed: Array = []
var _instant_auto: bool = false
var _title_tween: Tween
var _pop_tween: Tween
var _cauldron_tween: Tween
var _music_tween: Tween


func receive_payload(payload: Dictionary) -> void:
	_instant = bool(payload.get(KEY_INSTANT, false))
	if payload.has(KEY_INSTANT_JINXED):
		_instant = true
		_instant_auto = true
		_instant_jinxed = (payload[KEY_INSTANT_JINXED] as Array).duplicate()


func _exit_tree() -> void:
	SaveScenes.unregister(&"pastry_time", self)


func _ready() -> void:
	_keep_pivot_centred(_cauldron)
	_keep_pivot_centred(_title_cauldron)
	_tracker = StirTracker.new(settings.stir_min_radius, settings.stir_max_turns_per_sec)
	GameMenu.add_scene_action(abandon_text, abandon)
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _stop_stirring())
	_fire_pad.finger_pressed.connect(func(_at: Vector2) -> void: press())
	_stir_pad.finger_pressed.connect(func(_at: Vector2) -> void: _tracker.reset())
	_stir_pad.finger_released.connect(func() -> void: _tracker.reset())
	_pads.hidden_by_owner = true
	_hum.stream = settings.hum_sound
	_hiss.stream = settings.hiss_sound
	_press_sound.stream = settings.press_sound
	_plan = GameState.pending_shift
	# A quit mid-shift means it never happened: Continue lands in the bakery, nothing consumed, no autosave here.
	SaveScenes.register(self, &"pastry_time", func() -> Dictionary: return {}, &"bakery")
	if _plan == null or _plan.is_empty():
		_plan = ShiftPlan.of(fallback_recipe, fallback_count)
	_pop.modulate.a = 0.0
	_result_label.modulate.a = 0.0
	_show_slot(0)
	var auto: bool = auto_finish_status != CauldronBake.Status.RUNNING
	if instant_mode or _instant or auto:
		_instant = true
		_title.hide()
		_title_cauldron.animated = false
		if not _instant_auto and auto:
			_instant_auto = true
			for i: int in _plan.slots.size():
				_instant_jinxed.append(auto_finish_status == CauldronBake.Status.JINXED)
		if _instant_auto:
			finish_instantly.call_deferred(_instant_jinxed)
		return
	_run_intro()


## The cauldron does not centre its own pivot: bounces and swings turn around its middle.
func _keep_pivot_centred(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	control.resized.connect(func() -> void: control.pivot_offset = control.size * 0.5)


#region Test API
func get_phase() -> Phase:
	return _phase


func get_plan() -> ShiftPlan:
	return _plan


func is_instant() -> bool:
	return _instant


## The slot being baked now.
func current_index() -> int:
	return _index


func get_bake_state() -> BakeState:
	return _bake_state


## The outcomes resolved so far, one per slot in slot order (true = jinxed).
func get_outcomes() -> Array[bool]:
	return _outcomes.duplicate()


func get_heat() -> float:
	return _bake.heat


func get_stir() -> float:
	return _bake.stir


func get_charge() -> float:
	return _bake.charge


func get_jinx() -> float:
	return _bake.jinx


## The ladle is standing where the player's stirring put it.
func ladle_angle() -> float:
	return _cauldron.ladle_angle()


## Ends the shift at once with [param jinxed], one bool per slot (missing ones are baked), builds the result and routes
## to the results screen. Works headless with no audio.
func finish_instantly(jinxed: Array = []) -> void:
	if _phase == Phase.DONE:
		return
	_outcomes.clear()
	for value: Variant in jinxed:
		_outcomes.append(bool(value))
	_finish()


## Skips the title and the intro and starts the bakes now (screenshots and manual testing).
func skip_to_bakes() -> void:
	if _title_tween != null:
		_title_tween.kill()
	_title.hide()
	_title_cauldron.animated = false
	_stage.modulate.a = 1.0
	StoryDirector.cancel()
	_start_bakes()


## One heat press. True when it was used (any press during the bakes is used; it heats only a live bake).
func press() -> bool:
	if _phase != Phase.BAKES:
		return false
	if _bake_state == BakeState.BAKING:
		_cauldron.pulse(settings.press_flare)
		if _press_sound.stream != null:
			_press_sound.volume_db = settings.press_db
			_press_sound.pitch_scale = randf_range(settings.press_pitch_min, settings.press_pitch_max)
			_press_sound.play()
		_advance(0.0, 1, 0.0)
	return true


## Stirs the live bake by [param turns] turns, as if the pointer had circled the pot.
func stir_turns(turns: float) -> void:
	if _phase == Phase.BAKES and _bake_state == BakeState.BAKING:
		_advance(0.0, 0, turns)


## Moves the live bake on by [param delta] seconds.
func step_bake(delta: float) -> void:
	if _phase == Phase.BAKES and _bake_state == BakeState.BAKING:
		_advance(delta, 0, 0.0)


## Pins both gauges of the current bake at these levels and stops the clock: only [method step_bake] moves the ring
## and the jinx from now on (screenshots).
func hold_levels(heat: float, stir: float) -> void:
	if _phase != Phase.BAKES or _bake_state == BakeState.RESULT:
		return
	_bake_state = BakeState.BAKING
	_held = true
	_bake.pin_levels(heat, stir)
	_update_meters()
#endregion


#region Flow
func _set_phase(phase: Phase) -> void:
	_phase = phase
	# The pads are there only while there is something to bake.
	_pads.hidden_by_owner = phase != Phase.BAKES
	if phase != Phase.BAKES:
		_stop_stirring()
		_stop_loops()
	phase_changed.emit(phase)


func _run_intro() -> void:
	_set_phase(Phase.INTRO)
	await _play_title()
	if not is_inside_tree() or _phase != Phase.INTRO:
		return
	_set_phase(Phase.DIALOGUE)
	while DialogueManager.is_playing():
		await DialogueManager.timeline_finished
	# Obi's intro (a touch variant on touch screens) is a story beat, once per save.
	await StoryDirector.fire(StoryTriggers.PASTRY_TIME_STARTED, {StoryTriggers.TOUCH: InputMode.is_touch()})
	if not is_inside_tree() or _phase != Phase.DIALOGUE:
		return
	_start_bakes()


## Big, bouncy, glowing "Pastry Time!" with a hot, stirring cauldron. Returns when it has gone.
func _play_title() -> void:
	_title.modulate.a = 0.0
	_title.show()
	_stage.modulate.a = 0.0
	# Let the title row lay out before measuring it.
	await get_tree().process_frame
	if not is_inside_tree() or _phase != Phase.INTRO:
		return
	_title.pivot_offset = _title.size * 0.5
	_title.scale = Vector2(0.1, 0.1)
	var content: Rect2 = _title_label.get_rect().merge(_title_cauldron.get_rect()).grow_individual(40.0, 0.0, 30.0, 0.0)
	_title_glow.fit_around(content.size, content.position)
	_title_glow.set_look(Color(1.0, 0.75, 0.35), 1.6, 6.0)
	_title_tween = create_tween()
	_title_tween.tween_property(_title, "modulate:a", 1.0, 0.18)
	_title_tween.parallel().tween_property(_title, "scale", Vector2.ONE, 0.6) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var bounce: float = title_hold_sec / 4.0
	for i: int in 2:
		_title_tween.tween_property(_title, "scale", Vector2(1.08, 0.94), bounce).set_trans(Tween.TRANS_SINE)
		_title_tween.parallel().tween_property(_title_cauldron, "rotation", deg_to_rad(12.0), bounce)
		_title_tween.tween_property(_title, "scale", Vector2(0.97, 1.05), bounce).set_trans(Tween.TRANS_BACK)
		_title_tween.parallel().tween_property(_title_cauldron, "rotation", deg_to_rad(-12.0), bounce)
	_title_tween.tween_property(_title, "scale", Vector2(1.6, 1.6), 0.25).set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	_title_tween.parallel().tween_property(_title, "modulate:a", 0.0, 0.25)
	_title_tween.tween_property(_stage, "modulate:a", 1.0, 0.3)
	await _title_tween.finished
	_title.hide()
	_title_cauldron.animated = false


func _start_bakes() -> void:
	if _phase == Phase.BAKES or _phase == Phase.DONE:
		return
	_set_phase(Phase.BAKES)
	if not _instant:
		_start_music()
	_outcomes.clear()
	_begin_bake(0)


func _begin_bake(index: int) -> void:
	_index = index
	_show_slot(index)
	_bake_state = BakeState.READY
	_state_time = 0.0
	_drop_index = 0


## Shows slot [param index]'s recipe, a fresh bake with its zones (both gauges at zero) and "N of M".
func _show_slot(index: int) -> void:
	var slot: PlanSlot = _plan.slots[clampi(index, 0, _plan.slots.size() - 1)]
	_bake = CauldronBake.new(settings.bake_for(slot.recipe), settings)
	_held = false
	_tracker.reset()
	_cauldron.drive_ladle(deg_to_rad(ladle_start_degrees))
	_cauldron.ring_shown = true
	_heat_gauge.set_bake(_bake.heat_range(), _bake.heat_jinx_range())
	_stir_gauge.set_bake(_bake.stir_range(), _bake.stir_jinx_range())
	_update_meters()
	_recipe_icon.set_item(slot.recipe, slot.count)
	_recipe_name.text = slot.recipe.display_name
	_progress.text = progress_format % [index + 1, _plan.slots.size()]


func _process(delta: float) -> void:
	if _phase != Phase.BAKES:
		return
	_state_time += delta
	match _bake_state:
		BakeState.READY:
			_tick_drops()
			if _state_time >= settings.drop_in_sec:
				_bake_state = BakeState.BAKING
				_state_time = 0.0
		BakeState.BAKING:
			if _held:
				return
			var turns: float = 0.0
			if _stir_pad.is_held():
				turns = _tracker.push_travel(_stir_pad.finger_position(), _stir_pad.centre(), _stir_pad.radius(),
						settings.stir_touch_circle_ratio, delta)
				_cauldron.drive_ladle(_tracker.last_angle())
			elif _stirring:
				turns = _tracker.push(_pointer_position, _pot_centre(), _stir_radius(), delta)
				_cauldron.drive_ladle(_tracker.last_angle())
			_advance(delta, 0, turns)
		BakeState.RESULT:
			var last: bool = _index >= _plan.slots.size() - 1
			var wait: float = settings.result_pop_sec + (settings.end_hold_sec if last else 0.0)
			if _state_time >= wait:
				if last:
					_finish()
				else:
					_begin_bake(_index + 1)


func _advance(delta: float, presses: int, turns: float) -> void:
	var status: CauldronBake.Status = _bake.step(delta, presses, turns)
	_update_meters()
	if status != CauldronBake.Status.RUNNING:
		_resolve(status == CauldronBake.Status.JINXED)


## The gauges, the cauldron's ring, boil and jinx, and the sounds that go with them.
func _update_meters() -> void:
	_heat_gauge.set_level(_bake.heat)
	_stir_gauge.set_level(_bake.stir)
	var live: bool = _phase == Phase.BAKES and _bake_state == BakeState.BAKING \
			and _bake.status == CauldronBake.Status.RUNNING
	var filling: bool = live and _bake.both_in_zone()
	_heat_gauge.set_trouble(live and _bake.heat_in_jinx(), _bake.jinx)
	_stir_gauge.set_trouble(live and _bake.stir_in_jinx(), _bake.jinx)
	_cauldron.charge_ring = _bake.charge
	_cauldron.ring_draining = live and not filling and _bake.charge > 0.0
	_cauldron.boil = settings.filling_boil if filling else 0.0
	_cauldron.jinx_mix = _bake.jinx
	_loop(_hum, filling, settings.hum_db, lerpf(settings.hum_pitch_min, settings.hum_pitch_max, _bake.charge))
	_loop(_hiss, live and _bake.in_jinx(), lerpf(settings.hiss_quiet_db, settings.hiss_db, _bake.jinx), 1.0)


func _loop(player: AudioStreamPlayer, on: bool, db: float, pitch: float) -> void:
	if not on or player.stream == null or _instant:
		player.stop()
		return
	player.volume_db = db
	player.pitch_scale = maxf(pitch, 0.01)
	if not player.playing:
		player.play()


func _stop_loops() -> void:
	_hum.stop()
	_hiss.stop()


func _play_result_sound(stream: AudioStream, db: float) -> void:
	if stream == null or _instant:
		return
	_result_sound.stream = stream
	_result_sound.volume_db = db
	_result_sound.play()


## Slot [member _index] ended: the pastry pops out of the cauldron.
func _resolve(jinxed: bool) -> void:
	_outcomes.append(jinxed)
	_bake_state = BakeState.RESULT
	_state_time = 0.0
	_stop_loops()
	_heat_gauge.set_trouble(false)
	_stir_gauge.set_trouble(false)
	_cauldron.boil = 0.0
	_cauldron.ring_draining = false
	if jinxed:
		_cauldron.charge_ring = 0.0
		_cauldron.jinx_mix = 1.0
		_play_result_sound(settings.jinxed_sound, settings.jinxed_db)
	else:
		_cauldron.charge_ring = 1.0
		_cauldron.jinx_mix = 0.0
		_cauldron.flash_ring()
		_cauldron.pulse(1.2)
		_play_result_sound(settings.baked_sound, settings.baked_db)
	_pop_result(_plan.slots[_index], jinxed)
	# The results screen frees this scene and its player, so the song has to be gone before the last hold ends.
	if _index >= _plan.slots.size() - 1:
		_fade_music(maxf(settings.result_pop_sec + settings.end_hold_sec - music_fade_sec, 0.0))
	bake_resolved.emit(_index, jinxed)


func _finish() -> void:
	if _phase == Phase.DONE:
		return
	_set_phase(Phase.DONE)
	while _outcomes.size() < _plan.slots.size():
		_outcomes.append(false)
	GameState.last_shift_result = ShiftResult.new(_plan, _outcomes)
	SceneRouter.goto(RESULTS_SCENE)


## Leaves without baking: nothing is consumed and the plan is dropped.
func abandon() -> void:
	if _phase == Phase.DONE:
		return
	StoryDirector.cancel()
	_set_phase(Phase.DONE)
	_music.stop()
	GameState.pending_shift = null
	SceneRouter.goto(BAKERY_SCENE)
#endregion


#region Music
## The night shift song as one plain loop: the backing and the main theme stems together, faded in from silence.
func _start_music() -> void:
	if settings.music == null:
		return
	if settings.music_melody == null:
		_music.stream = settings.music
	else:
		var stems := AudioStreamSynchronized.new()
		stems.stream_count = 2
		stems.set_sync_stream(0, settings.music)
		stems.set_sync_stream(1, settings.music_melody)
		stems.set_sync_stream_volume(0, 0.0)
		stems.set_sync_stream_volume(1, 0.0)
		_music.stream = stems
	_music.volume_linear = 0.0
	_music.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music, "volume_linear", db_to_linear(settings.music_db), settings.music_fade_in_sec)


## Fades the song to silence after [param delay] seconds.
func _fade_music(delay: float) -> void:
	if not _music.playing:
		return
	# A shift shorter than the fade in must not be pulled back up.
	if _music_tween != null:
		_music_tween.kill()
	var fade: Tween = create_tween()
	fade.tween_interval(delay)
	fade.tween_property(_music, "volume_db", -40.0, music_fade_sec)
	fade.tween_callback(_music.stop)
#endregion


#region Decoration
## The cauldron's mouth in the stage's coordinates.
func _mouth() -> Vector2:
	return _cauldron.position + Vector2(_cauldron.size.x * 0.5, _cauldron.size.y * 0.32)


## Before the gauges go live, drops each of the recipe's ingredients into the cauldron once, the last one landing at
## the end of the drop-in (decoration only: never over the gauges or a live bake).
func _tick_drops() -> void:
	var ingredients: Array[IngredientAmount] = _plan.slots[_index].recipe.ingredients
	var fall: float = minf(drop_fall_sec, settings.drop_in_sec)
	var gap: float = (settings.drop_in_sec - fall) / maxi(ingredients.size() - 1, 1)
	while _drop_index < ingredients.size() and _state_time >= gap * _drop_index:
		_drop_ingredient(ingredients[_drop_index], -1.0 if _drop_index % 2 == 0 else 1.0, fall)
		_drop_index += 1


## One ingredient falls into the cauldron from the left ([param side] -1) or the right (1) in [param fall] seconds.
func _drop_ingredient(amount: IngredientAmount, side: float, fall: float) -> void:
	if amount == null or amount.ingredient == null:
		return
	var icon: ItemIcon = ITEM_ICON.instantiate() as ItemIcon
	icon.icon_size = ItemIcon.IconSize.SMALL
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drops.add_child(icon)
	icon.set_item(amount.ingredient)
	var half: Vector2 = icon.size * 0.5
	var mouth: Vector2 = _mouth()
	var start: Vector2 = mouth + Vector2(side * _cauldron.size.x * 0.5, -_cauldron.size.y * 0.28)
	icon.position = start - half
	icon.pivot_offset = half
	var tween: Tween = icon.create_tween()
	tween.tween_property(icon, "position:x", mouth.x - half.x + side * 12.0, fall)
	tween.parallel().tween_property(icon, "position:y", mouth.y - half.y, fall) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(icon, "rotation", side * TAU * 0.5, fall)
	tween.parallel().tween_property(icon, "scale", Vector2(0.6, 0.6), fall)
	tween.tween_callback(func() -> void:
		_puffs.puff(mouth, dust_color, 6, 0.5, 40.0)
		icon.queue_free())


## The pastry jumps out of the cauldron with its count, baked or jinxed.
func _pop_result(slot: PlanSlot, jinxed: bool) -> void:
	var count: int = slot.count + maxi(BakeryModifiers.current().extra_pastries_per_slot, 0)
	_pop_icon.jinxed = jinxed
	_pop_icon.set_item(slot.recipe)
	_pop_count.text = "x%d" % count
	var mouth: Vector2 = _mouth()
	_pop.pivot_offset = _pop.size * 0.5
	_pop.position = mouth - _pop.size * 0.5
	_pop.scale = Vector2(0.3, 0.3)
	_pop.modulate.a = 1.0
	_result_label.text = jinxed_text if jinxed else baked_text
	_result_label.add_theme_color_override(&"font_color", jinxed_color if jinxed else baked_color)
	_result_label.pivot_offset = _result_label.size * 0.5
	_result_label.modulate.a = 1.0
	_result_label.scale = Vector2(1.5, 1.5)
	if _pop_tween != null:
		_pop_tween.kill()
	var hold: float = maxf(settings.result_pop_sec - 0.45, 0.1)
	_pop_tween = create_tween()
	_pop_tween.tween_property(_pop, "position:y", mouth.y - _pop.size.y * 0.5 - _cauldron.size.y * 0.36, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.parallel().tween_property(_pop, "scale", Vector2(1.15, 1.15), 0.3).set_trans(Tween.TRANS_BACK)
	_pop_tween.parallel().tween_property(_result_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK)
	_pop_tween.tween_property(_pop, "scale", Vector2.ONE, 0.15)
	_pop_tween.tween_interval(hold)
	_pop_tween.tween_property(_pop, "modulate:a", 0.0, 0.2)
	_pop_tween.parallel().tween_property(_result_label, "modulate:a", 0.0, 0.2)
	var above: Vector2 = mouth - Vector2(0.0, _cauldron.size.y * 0.35)
	if jinxed:
		_puffs.puff(mouth, smoke_color, 34, 1.6, 90.0)
		_puffs.puff(above, smoke_color, 16, 2.0, 60.0)
		_wobble_cauldron()
	else:
		_fireworks.burst_scale = 0.8
		_fireworks.spawn(above, baked_color)
		_puffs.puff(mouth, Color(baked_color, 0.6), 20, 1.3, 120.0)
		_bounce_cauldron(1.15)


func _bounce_cauldron(amount: float) -> void:
	if _cauldron_tween != null:
		_cauldron_tween.kill()
	_cauldron.scale = Vector2(amount, amount)
	_cauldron_tween = create_tween()
	_cauldron_tween.tween_property(_cauldron, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)


func _wobble_cauldron() -> void:
	if _cauldron_tween != null:
		_cauldron_tween.kill()
	_cauldron_tween = create_tween()
	_cauldron_tween.tween_property(_cauldron, "rotation", deg_to_rad(6.0), 0.05)
	_cauldron_tween.tween_property(_cauldron, "rotation", deg_to_rad(-6.0), 0.08)
	_cauldron_tween.tween_property(_cauldron, "rotation", 0.0, 0.05)
#endregion


#region Input
## The pot's centre on the screen.
func _pot_centre() -> Vector2:
	return _stage.get_global_transform() * (_cauldron.position + _cauldron.size * stir_centre_ratio)


## The radius of the stir area: half the cauldron's width.
func _stir_radius() -> float:
	return _cauldron.size.x * 0.5


func _stop_stirring() -> void:
	_stirring = false
	_tracker.reset()


## A pause or a lost window would swallow the button's release.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _tracker != null:
			_stop_stirring()
	elif what == NOTIFICATION_EXIT_TREE:
		_stop_loops()


## The left button on the cauldron starts stirring; it goes on wherever the pointer goes until the button is released.
## Read before the controls, which would otherwise take it (the scene's full-screen root does). Never in touch mode, and
## never the mouse events made up from a touch: fingers work the pads only.
func _input(event: InputEvent) -> void:
	if InputMode.is_touch() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_pointer_position = motion.position
		return
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	_pointer_position = button.position
	if not button.pressed:
		_stop_stirring()
	elif _phase == Phase.BAKES and not GameMenu.is_over_corner_button(button.position) \
			and _pointer_position.distance_to(_pot_centre()) <= _stir_radius():
		_tracker.reset()
		_stirring = true
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pastry_press") and not event.is_echo():
		if press():
			get_viewport().set_input_as_handled()
#endregion
