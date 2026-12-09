class_name TicketRail
extends Control
## The espresso machine's ticket rail (PRD cafe-and-popularity FR-23): when several guests' drink bubbles are open,
## it lists their tickets oldest first, one [TraySlot] each (the drink's icon and name, the guest under it). A click
## or a tap on a ticket reports [signal ticket_picked] with its index; Close, Esc or the interact key report
## [signal closed]. The shop front fills it and opens the mini game on the picked ticket. Presentation only.

## The ticket at [param index] (in the order given to [method open]) was picked.
signal ticket_picked(index: int)
## The rail was closed without picking.
signal closed

## The slot prefab (shared with the counter tray).
@export var slot_scene: PackedScene

@onready var _slots: HFlowContainer = %Slots
@onready var _close: Button = %CloseButton


func _ready() -> void:
	visible = false
	_close.pressed.connect(func() -> void: closed.emit())


## Opens with [param entries], oldest first: one Dictionary per ticket with texture, color, name and detail.
func open(entries: Array[Dictionary]) -> void:
	for child: Node in _slots.get_children():
		_slots.remove_child(child)
		child.queue_free()
	for i: int in entries.size():
		var entry: Dictionary = entries[i]
		var slot := slot_scene.instantiate() as TraySlot
		_slots.add_child(slot)
		slot.setup(&"", entry.get("texture", null), entry.get("color", Color.WHITE), entry.get("name", ""), 0)
		slot.set_detail(entry.get("detail", ""))
		slot.pressed.connect(func() -> void: ticket_picked.emit(i))
	visible = true
	_focus_first.call_deferred()


## Focuses the oldest ticket (keyboard and gamepad), once the rail is still up next frame.
func _focus_first() -> void:
	if not visible or not is_inside_tree():
		return
	var shown: Array[TraySlot] = slots()
	var first: Control = shown[0] if not shown.is_empty() else _close
	if first.is_inside_tree():
		first.grab_focus()


func close() -> void:
	visible = false


## The tickets shown, oldest first (tests and screenshots).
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
