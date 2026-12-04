class_name DungeonHud
extends Control
## The exploring HUD of a dungeon run: health, deck button, substance, bones and gathered
## counts, the two-press abandon button and the controls hint. Presents only; it
## reports the buttons upward and the host decides.
## Touch mode ([InputMode]) adds on-screen controls that press the same Input Map actions as the keys: a stick
## (left half; it appears under the thumb), Map, Bag, and a big interact button that shows only while there is
## something to gather or use ([method set_interaction]).

## The Deck button was pressed.
signal deck_requested
## The abandon button was pressed twice (first press only arms it).
signal abandon_confirmed

@export_multiline var controls_hint: String = "WASD / arrows: move    E: gather / use    M: map    I: inventory"
## The hint in touch mode (the buttons name themselves).
@export_multiline var touch_controls_hint: String = "Left thumb: move"
## The keyboard hint in walk-only mode ([method set_walk_only]).
@export_multiline var walk_only_hint: String = "WASD / arrows: move"

@onready var _health_label: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _deck_button: Button = %DeckButton
@onready var _abandon_button: Button = %AbandonButton
@onready var _substance_label: Label = %SubstanceLabel
@onready var _bones_label: Label = %BonesLabel
@onready var _bone_icon: Control = %BoneIcon
@onready var _gathered_label: Label = %GatheredLabel
@onready var _hint_label: Label = %HintLabel
@onready var _room_label: Label = %RoomLabel
@onready var _touch_controls: TouchOnly = %TouchControls
@onready var _stick: Control = %Stick
@onready var _interact_button: Button = %InteractButton
@onready var _top_bar: Control = $TopBar
@onready var _map_bag_row: Control = $TouchControls/Buttons/Row

var _abandon_armed: bool = false
## Bones already in the run but still flying to the counter (not shown yet).
var _bones_in_flight: int = 0
var _bones: int = 0
var _bump_tween: Tween
var _walk_only: bool = false


func _ready() -> void:
	_deck_button.pressed.connect(func() -> void: deck_requested.emit())
	_abandon_button.pressed.connect(press_abandon)
	_interact_button.visible = false
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh_hint())
	_refresh_hint()


func _refresh_hint() -> void:
	if InputMode.is_touch():
		_hint_label.text = touch_controls_hint
	else:
		_hint_label.text = walk_only_hint if _walk_only else controls_hint


## Walk-only mode (the prologue): only moving is shown (the stick and the hint); the top bar (health, deck,
## abandon) and the Map and Bag buttons are hidden.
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


## Shows [param run]'s health, deck size, substance and gathered ingredients.
func show_run(run: RunState) -> void:
	if run == null:
		return
	_health_label.text = "Health %d / %d" % [run.health, run.max_health]
	_health_bar.max_value = run.max_health
	_health_bar.value = run.health
	_deck_button.text = "Deck (%d)" % run.deck.size()
	_substance_label.text = "Substance %d" % run.substance_gained
	_bones = run.bones
	_show_bones()
	var gathered: int = 0
	for id: StringName in run.gained:
		gathered += run.gained[id]
	_gathered_label.text = "Gathered %d" % gathered
	var node: MapNodeData = run.get_current_node()
	_room_label.text = "" if node == null else "Depth %d: %s" % [node.level, node.get_kind_label().capitalize()]


#region Bone counter
## Screen position the flying bones aim at (the bone icon of the counter).
func get_bones_target() -> Vector2:
	return _bone_icon.get_global_rect().get_center()


## Holds back [param amount] bones from the counter until they land ([method land_bones]).
func hold_bones(amount: int) -> void:
	_bones_in_flight += maxi(amount, 0)
	_show_bones()


## One flying bone arrived: count [param amount] up and bump the counter.
func land_bones(amount: int) -> void:
	_bones_in_flight = maxi(_bones_in_flight - amount, 0)
	_show_bones()
	if _bump_tween != null and _bump_tween.is_valid():
		_bump_tween.kill()
	_bones_label.pivot_offset = _bones_label.size * 0.5
	_bone_icon.pivot_offset = _bone_icon.size * 0.5
	_bones_label.scale = Vector2.ONE * 1.3
	_bone_icon.scale = Vector2.ONE * 1.4
	_bones_label.modulate = Color(1.0, 0.95, 0.5)
	_bump_tween = create_tween().set_parallel(true)
	_bump_tween.tween_property(_bones_label, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bump_tween.tween_property(_bone_icon, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bump_tween.tween_property(_bones_label, ^"modulate", Color.WHITE, 0.25)


## The number the counter shows now.
func get_shown_bones() -> int:
	return _bones - _bones_in_flight


func _show_bones() -> void:
	_bones_label.text = "Bones %d" % get_shown_bones()
#endregion


## First press arms the button ("Really leave?"), the second emits [signal abandon_confirmed].
func press_abandon() -> void:
	if not _abandon_armed:
		_abandon_armed = true
		_abandon_button.text = "Really leave?"
		return
	disarm_abandon()
	abandon_confirmed.emit()


func disarm_abandon() -> void:
	_abandon_armed = false
	_abandon_button.text = "Abandon run"


func is_abandon_armed() -> bool:
	return _abandon_armed
