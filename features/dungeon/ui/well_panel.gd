class_name WellPanel
extends Control
## The sacrificial well's choice: "Feed N bones" and "Leave". Shows only the price, never the effect. Presents
## only; it reports the press upward and the host runs [WellRules].

signal feed_pressed
signal leave_pressed

@export var feed_text: String = "Feed %d bones"
@export var leave_text: String = "Leave"

@onready var _feed_button: Button = %FeedButton
@onready var _leave_button: Button = %LeaveButton


func _ready() -> void:
	_feed_button.pressed.connect(func() -> void: feed_pressed.emit())
	_leave_button.pressed.connect(func() -> void: leave_pressed.emit())
	_leave_button.text = leave_text
	visible = false


## Shows the choice for [param price] bones; [param can_afford] false greys Feed out.
func open(price: int, can_afford: bool) -> void:
	_feed_button.text = feed_text % price
	_feed_button.disabled = not can_afford
	visible = true


func close() -> void:
	visible = false


func is_feed_enabled() -> bool:
	return not _feed_button.disabled


## Presses Feed (tests); nothing when greyed out.
func feed() -> void:
	if visible and not _feed_button.disabled:
		feed_pressed.emit()


## Presses Leave (tests).
func leave() -> void:
	if visible:
		leave_pressed.emit()
