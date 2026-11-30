class_name SequenceColumn
extends CombatDropZone
## The far-left sequence column (SDD 7.8): a scrollable vertical stack of overlapping entry views, newest
## at the bottom. It is also a drop zone: playing a card means dropping it here. Under the hint it names the
## combinations its (played-back) entries still form.

const ENTRY_SCENE: PackedScene = preload("res://features/combat/scenes/sequence_entry_view.tscn")

@onready var _scroll: ScrollContainer = %Scroll
@onready var _stack: VBoxContainer = %Stack
@onready var _combo_label: Label = %ComboLabel

## Combinations the fight allows (the scene sets them from the engine's settings).
var allowed_combinations: Array[SequenceTracker.Combination] = SequenceTracker.ALL_COMBINATIONS.duplicate():
	set(value):
		allowed_combinations = value
		if is_node_ready():
			_refresh_combinations()

var _views: Dictionary[SequenceEntry, SequenceEntryView] = {}
var _active: SequenceEntryView


func _ready() -> void:
	super()
	_refresh_combinations()


func add_entry(entry: SequenceEntry) -> void:
	var view: SequenceEntryView = ENTRY_SCENE.instantiate()
	_stack.add_child(view)
	view.bind(entry)
	_views[entry] = view
	_refresh_combinations()
	_scroll_to_end.call_deferred()


func remove_entry(entry: SequenceEntry) -> void:
	var view: SequenceEntryView = _views.get(entry)
	if view == null:
		return
	_views.erase(entry)
	if _active == view:
		_active = null
	_stack.remove_child(view)
	view.queue_free()
	_refresh_combinations()


func clear() -> void:
	for entry: SequenceEntry in _views.keys():
		remove_entry(entry)


## The combination line shown under the hint (tests read this).
func get_combination_text() -> String:
	return _combo_label.text


func _refresh_combinations() -> void:
	var shown: Array[SequenceEntry] = []
	for entry: SequenceEntry in _views.keys():
		shown.append(entry)
	var players: int = 0
	for entry: SequenceEntry in shown:
		if not entry.is_enemy():
			players += 1
	if players == 0:
		_combo_label.text = "Any card starts a sequence"
		return
	var combos: Array[SequenceTracker.Combination] = SequenceTracker.matching(shown, allowed_combinations)
	if combos.is_empty():
		_combo_label.text = "No combination allowed: the next card breaks it"
		return
	_combo_label.text = ("Continue: " if players == 1 else "Combo: ") + SequenceTracker.combination_names(combos)


func get_entry_count() -> int:
	return _views.size()


## Lights up the entry that is resolving (null clears the highlight).
func highlight(entry: SequenceEntry) -> void:
	if _active != null and is_instance_valid(_active):
		_active.set_active(false)
	_active = _views.get(entry) if entry != null else null
	if _active != null:
		_active.set_active(true)
		_ensure_active_visible.call_deferred()


func _scroll_to_end() -> void:
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _ensure_active_visible() -> void:
	if _active != null and is_instance_valid(_active) and _scroll.is_ancestor_of(_active):
		_scroll.ensure_control_visible(_active)
