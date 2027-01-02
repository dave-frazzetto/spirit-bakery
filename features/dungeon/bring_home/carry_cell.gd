class_name CarryCell
extends PanelContainer
## One ingredient on the bring-home screen: its icon and amount as in the inventory, in a slot with a tick box. Picked: the
## chosen slot and a tick. Always kept (Substance): a tick and the words, not pressable. None gathered: faded, no slot
## and no box, as in the inventory. A click, a tap, or Space / Enter with the focus presses it; the tooltip is the name.

signal pressed()

enum Look { NONE, FREE, PICKED, BLOCKED, KEPT }

## Alpha of a kind none of which was gathered, and of one that cannot be picked because her hands are full.
@export_range(0.1, 1.0) var empty_alpha: float = 0.35
@export_range(0.1, 1.0) var blocked_alpha: float = 0.5

@onready var _icon: ItemIcon = %Icon
@onready var _tick: TextureRect = %Tick
@onready var _kept_label: Label = %KeptLabel

var look: Look = Look.NONE


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func set_item(item: Resource, amount: int) -> void:
	_icon.set_item(item, amount)
	tooltip_text = _icon.tip_text()


func amount() -> int:
	return _icon.count


func set_look(value: Look) -> void:
	look = value
	var ticked: bool = look == Look.PICKED or look == Look.KEPT
	theme_type_variation = &"PanelSlotSelected" if look == Look.PICKED else &"PanelSlot"
	self_modulate.a = 0.0 if look == Look.NONE else 1.0
	_tick.texture = get_theme_icon(&"checked" if ticked else &"unchecked", &"CheckBox")
	_tick.visible = look != Look.NONE
	_kept_label.visible = look == Look.KEPT
	modulate.a = empty_alpha if look == Look.NONE else (blocked_alpha if look == Look.BLOCKED else 1.0)
	focus_mode = Control.FOCUS_ALL if is_pressable() else Control.FOCUS_NONE


## Blocked ones stay pressable for the focus to pass over them; the press does nothing.
func is_pressable() -> bool:
	return look == Look.FREE or look == Look.PICKED or look == Look.BLOCKED


## Touch mode's hover: a long press shows the name in a bubble.
func touch_long_pressed(at: Vector2) -> bool:
	return _icon.touch_long_pressed(at)


func _draw() -> void:
	if has_focus():
		draw_style_box(get_theme_stylebox(&"focus", &"Button"), Rect2(Vector2.ZERO, size))


func _gui_input(event: InputEvent) -> void:
	if not is_pressable():
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		if not button.pressed and Rect2(Vector2.ZERO, size).has_point(button.position) and not InputMode.gesture_consumed():
			pressed.emit()
		accept_event()
	elif event.is_action_pressed(&"ui_accept") and not event.is_echo():
		pressed.emit()
		accept_event()
