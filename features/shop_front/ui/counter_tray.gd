class_name CounterTray
extends Control
## The counter tray of the shop front (PRD cafe-and-popularity FR-18): a small panel with one [TraySlot] per pastry
## stack on the counter (icon with its count; the name is the tooltip; jinxed pastries, PRD pastry-time-timing-bar, are
## their own slot wearing the wisp). A click or a tap on a slot reports [signal pastry_picked]; Close, Esc or the
## interact key reports [signal closed]. The shop front fills it and decides what picking means. Presentation only.

## A slot was pressed: the witch takes one [param recipe_id], from the jinxed stack when [param jinxed].
signal pastry_picked(recipe_id: StringName, jinxed: bool)
## The tray was closed without picking.
signal closed

## The slot prefab.
@export var slot_scene: PackedScene
@export var empty_text: String = "Nothing left on the counter."

@onready var _slots: HFlowContainer = %Slots
@onready var _empty: Label = %EmptyLabel
@onready var _close: Button = %CloseButton


func _ready() -> void:
	visible = false
	_close.pressed.connect(func() -> void: closed.emit())


## Opens with [param entries]: one Dictionary per stack with id, item (its [RecipeData]), count and optionally jinxed.
func open(entries: Array[Dictionary]) -> void:
	for child: Node in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for entry: Dictionary in entries:
		var slot := slot_scene.instantiate() as TraySlot
		_slots.add_child(slot)
		slot.setup(entry.id, entry.item, entry.count, entry.get("jinxed", false))
		slot.pressed.connect(func() -> void: pastry_picked.emit(slot.recipe_id, slot.jinxed))
	_empty.text = empty_text
	_empty.visible = entries.is_empty()
	visible = true
	var first: Control = _slots.get_child(0) as Control if _slots.get_child_count() > 0 else _close
	first.grab_focus.call_deferred()


func close() -> void:
	visible = false


## The slots shown, in order (tests and screenshots).
func slots() -> Array[TraySlot]:
	var out: Array[TraySlot] = []
	for child: Node in _slots.get_children():
		if child is TraySlot and not child.is_queued_for_deletion():
			out.append(child as TraySlot)
	return out


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
