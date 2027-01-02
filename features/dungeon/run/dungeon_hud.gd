class_name DungeonHud
extends Control
## The exploring HUD of a dungeon run, in the pixel-art UI set. Bottom left the meters: Obi's purple EXP bar (an ankh and "Lv N",
## filling toward the next level, [ObiLevel]) on top of the red health bar (a heart and "cur / max"). Bottom right the bone
## counter (the run's spendable bones, [member RunState.bones]) and the bag button (the units of every ingredient owned,
## [method GameState.total_ingredient_count]; it opens the inventory). Top right the Deck button, left of the game menu's
## [PauseButton] (abandoning is an action of that menu). The top left corner stays empty: it is kept for quests.
## The corners hide while a dialogue plays ([signal EventBus.dialogue_started]): its box covers them.
## Presents only; it reports the buttons upward and the host decides. Bones fly to [method get_bones_target] (the ankh)
## after a won fight and fill the EXP bar and the bone counter as they land (a level reached opens the crystal ball at
## once, [LevelReveal]). The well's blood drops fill the health bar the same way ([method hold_health] /
## [method land_health]); ingredients flown into the bag can be held back the same way ([method get_bag_target],
## [method hold_ingredients] / [method land_ingredients]).
## Touch mode ([InputMode]) adds on-screen controls that press the same Input Map actions as the keys: a stick
## (left half; it appears under the thumb, also over the meters, which take no touches), Map, and a big interact button
## above the bag that shows only while there is something to gather or use ([method set_interaction]).

## The Deck button was pressed.
signal deck_requested
## The bag button was pressed.
signal inventory_requested

@export_multiline var controls_hint: String = "WASD / arrows: move    E: gather / use    M: map    I: inventory"
## The hint in touch mode (the buttons name themselves).
@export_multiline var touch_controls_hint: String = "Left thumb: move"
## The keyboard hint in walk-only mode ([method set_walk_only]).
@export_multiline var walk_only_hint: String = "WASD / arrows: move"

@onready var _health_label: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _exp_bar: ProgressBar = %ExpBar
@onready var _level_label: Label = %LevelLabel
@onready var _ankh: Control = %AnkhIcon
@onready var _deck_button: Button = %DeckButton
@onready var _bag_button: Button = %BagButton
@onready var _bag_icon: Control = %BagIcon
@onready var _ingredients_label: Label = %IngredientsLabel
@onready var _bone_counter: Control = %BoneCounter
@onready var _bones_label: Label = %BonesLabel
@onready var _hint_label: Label = %HintLabel
@onready var _touch_controls: TouchOnly = %TouchControls
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton
@onready var _meters: Control = $Meters
@onready var _counters: Control = $Counters
@onready var _map_row: Control = $TouchControls/Buttons/Row

## Bones already earned in the run but still flying (not counted as landed yet).
var _bones_in_flight: int = 0
## The run's bones earned (Obi's EXP).
var _bones: int = 0
## The run's spendable bones (the counter shows them minus those still flying).
var _spendable_bones: int = 0
## Ingredient units already in [GameState] but still flying into the bag.
var _ingredients_in_flight: int = 0
## The numbers the counters showed last (-1: nothing shown yet, no bump).
var _shown_bone_count: int = -1
var _shown_ingredient_count: int = -1
var _bone_counter_tween: Tween
var _bumps_queued: bool = false
var _run_shown: bool = false
var _bag_tween: Tween
## Health already healed in the run but still flying as blood drops.
var _health_in_flight: int = 0
var _health: int = 0
var _max_health: int = 1
var _level_settings: DungeonSettings
var _bump_tween: Tween
var _health_tween: Tween
var _walk_only: bool = false
var _talking: bool = false


func _ready() -> void:
	_deck_button.pressed.connect(func() -> void: deck_requested.emit())
	_bag_button.pressed.connect(func() -> void: inventory_requested.emit())
	_interact_button.visible = false
	EventBus.ingredients_changed.connect(_refresh_ingredients)
	_refresh_ingredients()
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()
	EventBus.dialogue_started.connect(func(_timeline: StringName) -> void: _set_talking(true))
	EventBus.dialogue_finished.connect(func(_timeline: StringName) -> void: _set_talking(false))


## Presses the bag button (tests).
func press_inventory() -> void:
	_bag_button.pressed.emit()


func _refresh_hint() -> void:
	if InputMode.is_touch():
		_hint_label.text = touch_controls_hint
	else:
		_hint_label.text = walk_only_hint if _walk_only else controls_hint


## Walk-only mode (the prologue): only moving is shown (the stick and the hint); the meters, counters, bag,
## Deck and Map buttons are hidden.
func set_walk_only(walk_only: bool) -> void:
	_walk_only = walk_only
	_refresh_corners()
	_map_row.visible = not walk_only
	_refresh_hint()


func _set_talking(talking: bool) -> void:
	_talking = talking
	_refresh_corners()


func _refresh_corners() -> void:
	_meters.visible = not _walk_only and not _talking
	_counters.visible = not _walk_only and not _talking
	_deck_button.visible = not _walk_only


## True while the meters, counters and bag are on screen (tests).
func shows_run() -> bool:
	return _meters.visible and _counters.visible


## Touch mode: what the interact button does now ("gather", "use", "talk", "approach", "go home"; "" hides it).
func set_interaction(verb: String) -> void:
	_interact_button.text = verb.left(1).to_upper() + verb.substr(1)
	_interact_button.visible = not verb.is_empty()


## Touch mode: the stick and the interact button apply only while exploring (Map and the bag stay to
## close their overlays).
func set_exploring(exploring: bool) -> void:
	_stick.visible = exploring
	if not exploring:
		_interact_button.visible = false
		# A hidden stick never sees its finger lift: release its moves so the witch does not walk on afterwards.
		if InputMode.is_touch():
			for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
				Input.action_release(action)


## The touch controls (tests and screenshots).
func get_touch_controls() -> TouchOnly:
	return _touch_controls


## The settings Obi's level is computed with ([ObiLevel]); without them the EXP bar stays empty.
func set_level_settings(settings: DungeonSettings) -> void:
	_level_settings = settings


## Shows [param run]'s health, Obi's level, its spendable bones and the deck size (bones and health still flying
## are held back).
func show_run(run: RunState) -> void:
	if run == null:
		return
	_health = run.health
	_max_health = maxi(run.max_health, 1)
	_bones = run.bones_gained
	_spendable_bones = run.bones
	_deck_button.text = "Deck (%d)" % run.deck.size()
	_refresh_meters()
	if not _run_shown:
		# The first run shown is where the counter starts, not a change.
		_run_shown = true
		_shown_bone_count = get_shown_bone_count()


func _refresh_meters() -> void:
	var shown_health: int = clampi(_health - _health_in_flight, 0, _max_health)
	_health_label.text = "%d / %d" % [shown_health, _max_health]
	_health_bar.max_value = _max_health
	_health_bar.value = shown_health
	var earned: int = get_shown_bones()
	if _level_settings != null:
		_level_label.text = "Lv %d" % ObiLevel.level_for(earned, _level_settings)
		_exp_bar.value = ObiLevel.progress(earned, _level_settings)
	else:
		_level_label.text = "Lv 0"
		_exp_bar.value = 0.0
	_bones_label.text = str(get_shown_bone_count())
	_queue_counter_bumps()


## The level the EXP bar shows now (bones still flying not counted).
func get_shown_level() -> int:
	return ObiLevel.level_for(get_shown_bones(), _level_settings) if _level_settings != null else 0


## The health text inside the bar (tests, screenshots).
func get_health_text() -> String:
	return _health_label.text


## The level text inside the EXP bar.
func get_level_text() -> String:
	return _level_label.text


## The bone counter's number (tests, screenshots).
func get_bones_text() -> String:
	return _bones_label.text


## The bag's ingredient count (tests, screenshots).
func get_ingredients_text() -> String:
	return _ingredients_label.text


#region Bone landing
## Screen position the flying bones aim at: the ankh of the EXP bar.
func get_bones_target() -> Vector2:
	return _ankh.get_global_rect().get_center()


## Holds back [param amount] bones until they land ([method land_bones]).
func hold_bones(amount: int) -> void:
	_bones_in_flight += maxi(amount, 0)
	_refresh_meters()


## One flying bone arrived: count [param amount] as landed, fill the EXP bar and bump it.
func land_bones(amount: int) -> void:
	_bones_in_flight = maxi(_bones_in_flight - amount, 0)
	_refresh_meters()
	_bump_tween = _bump(_exp_bar, _bump_tween, Color(1.0, 0.9, 1.0))


## The bones that have landed so far (the run's bones earned minus those still flying).
func get_shown_bones() -> int:
	return _bones - _bones_in_flight


## The spendable bones the counter shows now (those still flying not counted).
func get_shown_bone_count() -> int:
	return maxi(_spendable_bones - _bones_in_flight, 0)
#endregion


#region Ingredient landing
## Screen position ingredients flown into the bag aim at: the bag icon.
func get_bag_target() -> Vector2:
	return _bag_icon.get_global_rect().get_center()


## Holds back [param amount] ingredient units until they land ([method land_ingredients]). Call it before adding
## them to [GameState], or the count jumps ahead of the flight.
func hold_ingredients(amount: int) -> void:
	_ingredients_in_flight += maxi(amount, 0)
	_refresh_ingredients()


## One flying ingredient arrived: [param amount] units show in the bag's count.
func land_ingredients(amount: int) -> void:
	_ingredients_in_flight = maxi(_ingredients_in_flight - amount, 0)
	_refresh_ingredients()


## The ingredient units the bag shows now (those still flying not counted).
func get_shown_ingredients() -> int:
	return maxi(GameState.total_ingredient_count() - _ingredients_in_flight, 0)


func _refresh_ingredients() -> void:
	if not is_node_ready():
		return
	_ingredients_label.text = str(get_shown_ingredients())
	_queue_counter_bumps()
#endregion


## Bumps a counter whose number changed, once the frame's updates are done (a hold followed by the matching
## [method show_run] or [GameState] change in the same frame shows no change, so no bump).
func _queue_counter_bumps() -> void:
	if _bumps_queued:
		return
	_bumps_queued = true
	_bump_changed_counters.call_deferred()


func _bump_changed_counters() -> void:
	_bumps_queued = false
	var bones: int = get_shown_bone_count()
	if _shown_bone_count >= 0 and bones != _shown_bone_count:
		_bone_counter_tween = _bump(_bone_counter, _bone_counter_tween, Color(1.0, 1.0, 0.85))
	_shown_bone_count = bones
	var ingredients: int = get_shown_ingredients()
	if _shown_ingredient_count >= 0 and ingredients != _shown_ingredient_count:
		_bag_tween = _bump(_bag_button, _bag_tween, Color(1.0, 0.92, 0.9))
	_shown_ingredient_count = ingredients


#region Health landing
## Screen position the well's blood drops aim at: the health bar.
func get_health_target() -> Vector2:
	return _health_bar.get_global_rect().get_center()


## Holds back [param amount] healed health until its drops land ([method land_health]).
func hold_health(amount: int) -> void:
	_health_in_flight += maxi(amount, 0)
	_refresh_meters()


## One drop landed: [param amount] health shows in the bar.
func land_health(amount: int) -> void:
	_health_in_flight = maxi(_health_in_flight - amount, 0)
	_refresh_meters()
	_health_tween = _bump(_health_bar, _health_tween, Color(1.0, 0.8, 0.8))


## The health the bar shows now.
func get_shown_health() -> int:
	return clampi(_health - _health_in_flight, 0, _max_health)
#endregion


func _bump(bar: Control, previous: Tween, flash: Color) -> Tween:
	if previous != null and previous.is_valid():
		previous.kill()
	bar.pivot_offset = bar.size * 0.5
	bar.scale = Vector2.ONE * 1.08
	bar.modulate = flash
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(bar, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(bar, ^"modulate", Color.WHITE, 0.25)
	return tween
