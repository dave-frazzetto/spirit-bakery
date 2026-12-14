class_name DungeonHud
extends Control
## The exploring HUD of a dungeon run: the meters (a heart left of the red health bar with "cur / max" inside it, an
## ankh left of Obi's purple EXP bar with "Lv N" inside it, filling toward the next level, [ObiLevel]), the Deck and
## Inventory buttons and the controls hint (the GameMenu's corner button sits in the bar's right slot; abandoning is
## its "Abandon run" action). Presents only; it reports the buttons upward and the host decides. Bones fly to
## [method get_bones_target] (the ankh) after a won fight and fill the EXP bar as they land; a level reached flashes
## the bar with "Level up!" ([method play_level_up]). The well's blood drops fill the health bar the same way
## ([method hold_health] / [method land_health]). The bone count is shown in the inventory.
## Touch mode ([InputMode]) adds on-screen controls that press the same Input Map actions as the keys: a stick
## (left half; it appears under the thumb), Map, Bag, and a big interact button that shows only while there is
## something to gather or use ([method set_interaction]).

## The Deck button was pressed.
signal deck_requested
## The Inventory button was pressed.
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
@onready var _level_up_label: Label = %LevelUpLabel
@onready var _ankh: Control = %AnkhIcon
@onready var _deck_button: Button = %DeckButton
@onready var _inventory_button: Button = %InventoryButton
@onready var _hint_label: Label = %HintLabel
@onready var _touch_controls: TouchOnly = %TouchControls
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton
@onready var _top_bar: Control = $TopBar
@onready var _map_bag_row: Control = $TouchControls/Buttons/Row

## Bones already earned in the run but still flying (not counted as landed yet).
var _bones_in_flight: int = 0
## The run's bones earned (Obi's EXP).
var _bones: int = 0
## Health already healed in the run but still flying as blood drops.
var _health_in_flight: int = 0
var _health: int = 0
var _max_health: int = 1
var _level_settings: DungeonSettings
var _bump_tween: Tween
var _health_tween: Tween
var _level_tween: Tween
var _walk_only: bool = false


func _ready() -> void:
	_deck_button.pressed.connect(func() -> void: deck_requested.emit())
	_inventory_button.pressed.connect(func() -> void: inventory_requested.emit())
	_interact_button.visible = false
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()


## Presses the Inventory button (tests).
func press_inventory() -> void:
	_inventory_button.pressed.emit()


func _refresh_hint() -> void:
	if InputMode.is_touch():
		_hint_label.text = touch_controls_hint
	else:
		_hint_label.text = walk_only_hint if _walk_only else controls_hint


## Walk-only mode (the prologue): only moving is shown (the stick and the hint); the top bar (health, deck,
## inventory) and the Map and Bag buttons are hidden.
func set_walk_only(walk_only: bool) -> void:
	_walk_only = walk_only
	_top_bar.visible = not walk_only
	_map_bag_row.visible = not walk_only
	_refresh_hint()


## Touch mode: what the interact button does now ("gather", "use"; "" hides it).
func set_interaction(verb: String) -> void:
	_interact_button.text = verb.capitalize()
	_interact_button.visible = not verb.is_empty()


## Touch mode: the stick and the interact button apply only while exploring (Map and Bag stay to close their
## overlays).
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


## Shows [param run]'s health, Obi's level and the deck size (bones and health still flying are held back).
func show_run(run: RunState) -> void:
	if run == null:
		return
	_health = run.health
	_max_health = maxi(run.max_health, 1)
	_bones = run.bones_gained
	_deck_button.text = "Deck (%d)" % run.deck.size()
	_refresh_meters()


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


## The level the EXP bar shows now (bones still flying not counted).
func get_shown_level() -> int:
	return ObiLevel.level_for(get_shown_bones(), _level_settings) if _level_settings != null else 0


## The health text inside the bar (tests, screenshots).
func get_health_text() -> String:
	return _health_label.text


## The level text inside the EXP bar.
func get_level_text() -> String:
	return _level_label.text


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


## A level was reached: the EXP bar flashes and "Level up!" pops under it. Awaitable (instant: no wait).
func play_level_up(instant: bool = false) -> void:
	if instant:
		return
	if _level_tween != null and _level_tween.is_valid():
		_level_tween.kill()
	_level_up_label.visible = true
	_level_up_label.modulate.a = 1.0
	_level_up_label.pivot_offset = _level_up_label.size * 0.5
	_level_up_label.scale = Vector2.ONE * 0.4
	_exp_bar.modulate = Color(2.0, 1.8, 2.2)
	_level_tween = create_tween()
	_level_tween.set_parallel(true)
	_level_tween.tween_property(_level_up_label, ^"scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_level_tween.tween_property(_exp_bar, ^"modulate", Color.WHITE, 0.6)
	_level_tween.chain().tween_interval(0.5)
	_level_tween.chain().tween_property(_level_up_label, ^"modulate:a", 0.0, 0.3)
	await _level_tween.finished
	_level_up_label.visible = false


func is_level_up_visible() -> bool:
	return _level_up_label.visible
#endregion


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
