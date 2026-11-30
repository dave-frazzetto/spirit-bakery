class_name SequenceColumn
extends CombatDropZone
## The far-left sequence column (SDD 7.8): a scrollable vertical stack of overlapping entry views, newest
## at the bottom. It is also a drop zone: playing a card means dropping it here.

const ENTRY_SCENE: PackedScene = preload("res://features/combat/scenes/sequence_entry_view.tscn")

@onready var _scroll: ScrollContainer = %Scroll
@onready var _stack: VBoxContainer = %Stack

var _views: Dictionary[SequenceEntry, SequenceEntryView] = {}
var _active: SequenceEntryView


func add_entry(entry: SequenceEntry) -> void:
	var view: SequenceEntryView = ENTRY_SCENE.instantiate()
	_stack.add_child(view)
	view.bind(entry)
	_views[entry] = view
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


func clear() -> void:
	for entry: SequenceEntry in _views.keys():
		remove_entry(entry)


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
