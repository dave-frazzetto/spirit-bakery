class_name DungeonHud
extends Control
## The exploring HUD of a dungeon run: health, deck button, substance and gathered
## counts, the two-press abandon button and the controls hint. Presents only; it
## reports the buttons upward and the host decides.

## The Deck button was pressed.
signal deck_requested
## The abandon button was pressed twice (first press only arms it).
signal abandon_confirmed

@export_multiline var controls_hint: String = "WASD / arrows: move    E: gather / use    M: map    I: inventory"

@onready var _health_label: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _deck_button: Button = %DeckButton
@onready var _abandon_button: Button = %AbandonButton
@onready var _substance_label: Label = %SubstanceLabel
@onready var _gathered_label: Label = %GatheredLabel
@onready var _hint_label: Label = %HintLabel
@onready var _room_label: Label = %RoomLabel

var _abandon_armed: bool = false


func _ready() -> void:
	_deck_button.pressed.connect(func() -> void: deck_requested.emit())
	_abandon_button.pressed.connect(press_abandon)
	_hint_label.text = controls_hint


## Shows [param run]'s health, deck size, substance and gathered ingredients.
func show_run(run: RunState) -> void:
	if run == null:
		return
	_health_label.text = "Health %d / %d" % [run.health, run.max_health]
	_health_bar.max_value = run.max_health
	_health_bar.value = run.health
	_deck_button.text = "Deck (%d)" % run.deck.size()
	_substance_label.text = "Substance %d" % run.substance_gained
	var gathered: int = 0
	for id: StringName in run.gained:
		gathered += run.gained[id]
	_gathered_label.text = "Gathered %d" % gathered
	var node: MapNodeData = run.get_current_node()
	_room_label.text = "" if node == null else "Depth %d: %s" % [node.level, node.get_kind_label().capitalize()]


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
