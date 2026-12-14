class_name DungeonHud
extends Control
## The exploring HUD of a dungeon run: health, the Deck and Inventory buttons and the controls hint (the GameMenu's
## corner button sits in the bar's right slot; abandoning is its "Abandon run" action). Presents only; it reports
## the buttons upward and the host decides. Bones fly to [method get_bones_target] after a won fight (the health
## area for now); their count is shown in the inventory.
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
@onready var _deck_button: Button = %DeckButton
@onready var _inventory_button: Button = %InventoryButton
@onready var _hint_label: Label = %HintLabel
@onready var _touch_controls: TouchOnly = %TouchControls
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton
@onready var _top_bar: Control = $TopBar
@onready var _map_bag_row: Control = $TouchControls/Buttons/Row

## Bones already in the run but still flying (not counted as landed yet).
var _bones_in_flight: int = 0
var _bones: int = 0
var _bump_tween: Tween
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


## Shows [param run]'s health and deck size.
func show_run(run: RunState) -> void:
	if run == null:
		return
	_health_label.text = "Health %d / %d" % [run.health, run.max_health]
	_health_bar.max_value = run.max_health
	_health_bar.value = run.health
	_deck_button.text = "Deck (%d)" % run.deck.size()
	_bones = run.bones


#region Bone landing
## Screen position the flying bones aim at (the health area until an EXP bar takes them).
func get_bones_target() -> Vector2:
	return _health_bar.get_global_rect().get_center()


## Holds back [param amount] bones until they land ([method land_bones]).
func hold_bones(amount: int) -> void:
	_bones_in_flight += maxi(amount, 0)


## One flying bone arrived: count [param amount] as landed and bump the target.
func land_bones(amount: int) -> void:
	_bones_in_flight = maxi(_bones_in_flight - amount, 0)
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	_health_bar.pivot_offset = _health_bar.size * 0.5
	_health_bar.scale = Vector2.ONE * 1.12
	_health_bar.modulate = Color(1.0, 0.95, 0.6)
	_bump_tween = create_tween().set_parallel(true)
	_bump_tween.tween_property(_health_bar, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bump_tween.tween_property(_health_bar, ^"modulate", Color.WHITE, 0.25)


## The bones that have landed so far (the run's bones minus those still flying).
func get_shown_bones() -> int:
	return _bones - _bones_in_flight
#endregion
