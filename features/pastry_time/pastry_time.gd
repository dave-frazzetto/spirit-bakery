class_name PastryTimeScene
extends Control
## Pastry Time (PRD pastry-time-timing-bar, ADR pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe):
## the flashy title, Obi's intro (once per save, a story beat), then one timing bar per filled plan slot, in slot order,
## over the big cauldron: the recipe's icon and name and "2 of 3" on top, its ingredients dropping into the cauldron
## with little puffs while the pointer sweeps (decoration only), one press (space, click or tap) stops the pointer, no
## retry. The zone it lands on ([TimingBar], the recipe's own [TimingBarData]) pops the pastry out with its count: gold
## burst for Perfect, a smaller one for Good, a plain puff for normal, purple smoke for Jinxed. After
## [member PastryTimeSettings.max_sweeps] sweeps without a press the bar resolves as normal. Then the results screen.
##
## The pointer is a pure function of the bar's elapsed seconds, counted in _process: the game menu pauses the tree, so
## the pointer stops with it and simply goes on after Resume. The night shift song plays as one plain loop.
## Fast forward (button or F) resolves every bar left as normal and goes to the results. The menu lists "Abandon the
## shift" (nothing baked, nothing consumed).
##
## Test API (no audio, no timing): payload [constant KEY_INSTANT] skips the title, the intro and the bars and waits
## for [method finish_instantly]; payload [constant KEY_INSTANT_ZONES] (an Array of [enum TimingBarData.Zone], or the
## static [member auto_finish_zone] for tests that arrive through other scenes) finishes by itself.

signal phase_changed(phase: Phase)
## A bar was resolved: slot [param index] landed on [param zone].
signal bar_resolved(index: int, zone: TimingBarData.Zone)

enum Phase { INTRO, DIALOGUE, BARS, DONE }
## Where the current bar is: ingredients dropping before the pointer moves, the pointer sweeping, the result popping.
enum BarState { READY, SWEEP, RESULT }

## bool: instant mode (no title, intro, bars or audio); call [method finish_instantly].
const KEY_INSTANT := &"instant"
## Array of zones (int): instant mode that finishes by itself with these zones, one per slot (missing = normal).
const KEY_INSTANT_ZONES := &"instant_zones"
const RESULTS_SCENE := &"shift_results"
const BAKERY_SCENE := &"bakery"
const ITEM_ICON: PackedScene = preload("res://core/ui/item_icon.tscn")

## Tests that reach this scene through another scene set this to a zone so every bar of the shift lands on it and the
## shift finishes instantly; negative = normal play.
static var auto_finish_zone: int = -1

@export var settings: PastryTimeSettings = preload("res://data/night_shift/pastry_time_settings.tres")
## Plan used when the scene runs without a pending shift (F6).
@export var fallback_recipe: RecipeData = preload("res://data/recipes/plain_bun.tres")
## Pastries of [member fallback_recipe] in that plan.
@export_range(1, 99) var fallback_count: int = 3
@export var instant_mode: bool = false
@export_group("Feel")
## Seconds the title stays up after popping in.
@export_range(0.0, 5.0) var title_hold_sec: float = 0.9
## Seconds between two ingredients dropping into the cauldron.
@export_range(0.1, 3.0) var drop_every_sec: float = 0.45
## Seconds an ingredient takes to fall into the cauldron.
@export_range(0.1, 3.0) var drop_fall_sec: float = 0.55
@export_range(0.0, 3.0) var music_fade_sec: float = 0.6
## "%d of %d": this bar and the number of bars.
@export var progress_format: String = "%d of %d"
@export var perfect_text: String = "Perfect!"
@export var good_text: String = "Good!"
@export var normal_text: String = "Baked"
@export var jinxed_text: String = "Jinxed!"
@export var smoke_color: Color = Color(0.55, 0.22, 0.72, 0.85)
@export var dust_color: Color = Color(0.95, 0.92, 1.0, 0.7)
## Label of the game menu's scene action that leaves without baking.
@export var abandon_text: String = "Abandon the shift"
## Touch mode: the hint below the stage (the desktop hint is the Hint label's text in the scene).
@export var touch_hint: String = "TAP anywhere: stop the spoon    II: menu"

@onready var _music: AudioStreamPlayer = %Music
@onready var _cauldron: Cauldron = %Cauldron
@onready var _bar_view: TimingBarView = %Bar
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
@onready var _hint: Label = %Hint
@onready var _title: Control = %Title
@onready var _title_label: Label = %TitleLabel
@onready var _title_cauldron: Cauldron = %TitleCauldron
@onready var _title_glow: GlowFx = %TitleGlow
@onready var _stage: Control = %Stage
@onready var _fast_forward_button: Button = %FastForwardButton

var _phase: Phase = Phase.INTRO
var _plan: ShiftPlan
## One zone per resolved slot, in slot order.
var _zones: Array[int] = []
var _index: int = 0
var _bar: TimingBarData
var _bar_state: BarState = BarState.READY
## Seconds the pointer has swept on the current bar (only while sweeping, only while the tree runs).
var _elapsed: float = 0.0
## Seconds in the current bar state.
var _state_time: float = 0.0
var _drop_timer: float = 0.0
var _drop_index: int = 0
var _instant: bool = false
var _instant_zones: Array = []
var _instant_auto: bool = false
var _desktop_hint: String = ""
var _title_tween: Tween
var _pop_tween: Tween
var _cauldron_tween: Tween


func receive_payload(payload: Dictionary) -> void:
	_instant = bool(payload.get(KEY_INSTANT, false))
	if payload.has(KEY_INSTANT_ZONES):
		_instant = true
		_instant_auto = true
		_instant_zones = (payload[KEY_INSTANT_ZONES] as Array).duplicate()


func _exit_tree() -> void:
	SaveScenes.unregister(&"pastry_time", self)


func _ready() -> void:
	_keep_pivot_centred(_cauldron)
	_keep_pivot_centred(_title_cauldron)
	_desktop_hint = _hint.text
	_fast_forward_button.pressed.connect(fast_forward)
	GameMenu.add_scene_action(abandon_text, abandon)
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()
	_plan = GameState.pending_shift
	# A quit mid-shift means it never happened: Continue lands in the bakery, nothing consumed, no autosave here.
	SaveScenes.register(self, &"pastry_time", func() -> Dictionary: return {}, &"bakery")
	if _plan == null or _plan.is_empty():
		_plan = ShiftPlan.of(fallback_recipe, fallback_count)
	_pop.modulate.a = 0.0
	_result_label.modulate.a = 0.0
	_show_slot(0)
	if instant_mode or _instant or auto_finish_zone >= 0:
		_instant = true
		_title.hide()
		_title_cauldron.animated = false
		if not _instant_auto and auto_finish_zone >= 0:
			_instant_auto = true
			for i: int in _plan.slots.size():
				_instant_zones.append(auto_finish_zone)
		if _instant_auto:
			finish_instantly.call_deferred(_instant_zones)
		return
	_start_music()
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


## The slot whose bar runs now.
func current_index() -> int:
	return _index


func get_bar_state() -> BarState:
	return _bar_state


## The zones resolved so far, one per slot in slot order.
func get_zones() -> Array[int]:
	return _zones.duplicate()


## The pointer's position on the current bar (0..1).
func get_pointer() -> float:
	return _bar_view.pointer()


## Ends the shift at once with [param zones], one per slot (missing ones are normal), builds the result and routes to
## the results screen. Works headless with no audio.
func finish_instantly(zones: Array = []) -> void:
	if _phase == Phase.DONE:
		return
	_zones.clear()
	for zone: Variant in zones:
		_zones.append(clampi(int(zone), 0, TimingBarData.Zone.size() - 1))
	_finish()


## Skips the title and the intro and starts the bars now (screenshots and manual testing).
func skip_to_bars() -> void:
	if _title_tween != null:
		_title_tween.kill()
	_title.hide()
	_title_cauldron.animated = false
	_stage.modulate.a = 1.0
	StoryDirector.cancel()
	_start_bars()


## Puts the current bar's pointer at [param elapsed] seconds and holds it there (screenshots).
func hold_pointer_at(elapsed: float) -> void:
	_bar_state = BarState.SWEEP
	_elapsed = elapsed
	_bar_view.set_pointer(TimingBar.pointer_at(_bar, _elapsed))
	set_process(false)


## The press: stops the pointer on the current bar. True when it was used (any press during the bars is used).
func press() -> bool:
	if _phase != Phase.BARS:
		return false
	if _bar_state == BarState.SWEEP:
		_resolve(TimingBar.press(_bar, _elapsed))
	return true
#endregion


#region Flow
func _set_phase(phase: Phase) -> void:
	_phase = phase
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
	_start_bars()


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


func _start_bars() -> void:
	if _phase == Phase.BARS or _phase == Phase.DONE:
		return
	_set_phase(Phase.BARS)
	_zones.clear()
	_begin_bar(0)


func _begin_bar(index: int) -> void:
	_index = index
	_show_slot(index)
	_bar_state = BarState.READY
	_state_time = 0.0
	_elapsed = 0.0
	_drop_timer = 0.0
	_drop_index = 0


## Shows slot [param index]'s recipe, its bar (pointer at the left end) and "N of M".
func _show_slot(index: int) -> void:
	var slot: PlanSlot = _plan.slots[clampi(index, 0, _plan.slots.size() - 1)]
	_bar = settings.bar_for(slot.recipe)
	_bar_view.setup(_bar)
	_recipe_icon.set_item(slot.recipe, slot.count)
	_recipe_name.text = slot.recipe.display_name
	_progress.text = progress_format % [index + 1, _plan.slots.size()]


func _process(delta: float) -> void:
	if _phase != Phase.BARS:
		return
	_state_time += delta
	match _bar_state:
		BarState.READY:
			_tick_drops(delta)
			if _state_time >= settings.drop_in_sec:
				_bar_state = BarState.SWEEP
				_state_time = 0.0
		BarState.SWEEP:
			_tick_drops(delta)
			_elapsed += delta
			_bar_view.set_pointer(TimingBar.pointer_at(_bar, _elapsed))
			if TimingBar.timed_out(_bar, _elapsed, settings.max_sweeps):
				_resolve(TimingBarData.Zone.NORMAL)
		BarState.RESULT:
			var last: bool = _index >= _plan.slots.size() - 1
			var wait: float = settings.result_pop_sec + (settings.end_hold_sec if last else 0.0)
			if _state_time >= wait:
				if last:
					_finish()
				else:
					_begin_bar(_index + 1)


## Slot [member _index] landed on [param zone]: the pointer freezes, the pastry pops out of the cauldron.
func _resolve(zone: TimingBarData.Zone) -> void:
	_zones.append(zone)
	_bar_state = BarState.RESULT
	_state_time = 0.0
	_bar_view.mark(TimingBar.pointer_at(_bar, _elapsed), zone)
	_pop_result(_plan.slots[_index], zone)
	bar_resolved.emit(_index, zone)


func _finish() -> void:
	if _phase == Phase.DONE:
		return
	_set_phase(Phase.DONE)
	while _zones.size() < _plan.slots.size():
		_zones.append(TimingBarData.Zone.NORMAL)
	GameState.last_shift_result = ShiftResult.new(_plan, _zones)
	_fade_music()
	SceneRouter.goto(RESULTS_SCENE)


## Fast forward (button or F): every bar not yet stopped bakes as normal (no bonus; upgrades still add theirs), then
## the results. The plan is baked and consumed as usual.
func fast_forward() -> void:
	if _phase == Phase.DONE:
		return
	StoryDirector.cancel()
	if _title_tween != null:
		_title_tween.kill()
	_finish()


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
## The night shift song as one plain loop: the backing and the main theme stems together.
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
	_music.volume_db = settings.music_db
	_music.play()


func _fade_music() -> void:
	if not _music.playing:
		return
	var fade: Tween = create_tween()
	fade.tween_property(_music, "volume_db", -40.0, music_fade_sec)
	fade.tween_callback(_music.stop)
#endregion


#region Decoration
## The cauldron's mouth in the stage's coordinates.
func _mouth() -> Vector2:
	return _cauldron.position + Vector2(_cauldron.size.x * 0.5, _cauldron.size.y * 0.32)


## Drops one of the recipe's ingredients into the cauldron every drop_every_sec (decoration only: never under the bar).
func _tick_drops(delta: float) -> void:
	_drop_timer -= delta
	if _drop_timer > 0.0:
		return
	_drop_timer = drop_every_sec
	var recipe: RecipeData = _plan.slots[_index].recipe
	if recipe.ingredients.is_empty():
		return
	var amount: IngredientAmount = recipe.ingredients[_drop_index % recipe.ingredients.size()]
	var side: float = -1.0 if _drop_index % 2 == 0 else 1.0
	_drop_index += 1
	if amount == null or amount.ingredient == null:
		return
	var icon: ItemIcon = ITEM_ICON.instantiate() as ItemIcon
	icon.icon_size = ItemIcon.IconSize.SMALL
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drops.add_child(icon)
	icon.set_item(amount.ingredient)
	var half: Vector2 = icon.size * 0.5
	var mouth: Vector2 = _mouth()
	var start: Vector2 = mouth + Vector2(side * _cauldron.size.x * 0.62, -_cauldron.size.y * 0.28)
	icon.position = start - half
	icon.pivot_offset = half
	var tween: Tween = icon.create_tween()
	tween.tween_property(icon, "position:x", mouth.x - half.x + side * 12.0, drop_fall_sec)
	tween.parallel().tween_property(icon, "position:y", mouth.y - half.y, drop_fall_sec) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(icon, "rotation", side * TAU * 0.5, drop_fall_sec)
	tween.parallel().tween_property(icon, "scale", Vector2(0.6, 0.6), drop_fall_sec)
	tween.tween_callback(func() -> void:
		_puffs.puff(mouth, dust_color, 6, 0.5, 40.0)
		icon.queue_free())


## The pastry jumps out of the cauldron with its count, with the zone's effect.
func _pop_result(slot: PlanSlot, zone: TimingBarData.Zone) -> void:
	var count: int = slot.count + YieldCalculator.slot_bonus(slot.count, zone, settings) \
			+ maxi(BakeryModifiers.current().extra_pastries_per_slot, 0)
	_pop_icon.jinxed = zone == TimingBarData.Zone.JINXED
	_pop_icon.set_item(slot.recipe)
	_pop_count.text = "x%d" % count
	var mouth: Vector2 = _mouth()
	_pop.pivot_offset = _pop.size * 0.5
	_pop.position = mouth - _pop.size * 0.5
	_pop.scale = Vector2(0.3, 0.3)
	_pop.modulate.a = 1.0
	_result_label.text = _zone_text(zone)
	_result_label.add_theme_color_override(&"font_color", _bar_view.zone_color(zone).lightened(0.25))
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
	match zone:
		TimingBarData.Zone.PERFECT:
			_fireworks.burst_scale = 1.2
			_fireworks.spawn(above, _bar_view.perfect_color)
			_fireworks.spawn(above + Vector2(-90.0, 30.0), _bar_view.perfect_color)
			_fireworks.spawn(above + Vector2(90.0, 30.0), _bar_view.perfect_color)
			_bounce_cauldron(1.25)
		TimingBarData.Zone.GOOD:
			_fireworks.burst_scale = 0.8
			_fireworks.spawn(above, _bar_view.good_color)
			_bounce_cauldron(1.15)
		TimingBarData.Zone.JINXED:
			_puffs.puff(mouth, smoke_color, 34, 1.6, 90.0)
			_wobble_cauldron()
		_:
			_puffs.puff(mouth, dust_color, 16, 1.0, 50.0)
			_bounce_cauldron(1.06)


func _zone_text(zone: TimingBarData.Zone) -> String:
	match zone:
		TimingBarData.Zone.PERFECT:
			return perfect_text
		TimingBarData.Zone.GOOD:
			return good_text
		TimingBarData.Zone.JINXED:
			return jinxed_text
	return normal_text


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
func _refresh_hint() -> void:
	_hint.text = touch_hint if InputMode.is_touch() else _desktop_hint


## Touch mode: a finger anywhere is the press, except on the fast forward and menu buttons. Mouse and keyboard: a
## left click anywhere but those buttons. Read before the controls, which would otherwise take it (the scene's
## full-screen root does). Touch reads only screen touches so an emulated mouse press never fires twice.
func _input(event: InputEvent) -> void:
	var at := Vector2.INF
	var touch_event := event as InputEventScreenTouch
	var mouse_event := event as InputEventMouseButton
	if InputMode.is_touch():
		if touch_event != null and touch_event.pressed:
			at = touch_event.position
	elif mouse_event != null and mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
		at = mouse_event.position
	if at == Vector2.INF:
		return
	if _fast_forward_button.get_global_rect().has_point(at) or GameMenu.is_over_corner_button(at):
		return
	if press():
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pastry_press") and not event.is_echo():
		if press():
			get_viewport().set_input_as_handled()
#endregion
