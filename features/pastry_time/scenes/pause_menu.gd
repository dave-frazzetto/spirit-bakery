class_name PastryPauseMenu
extends Control
## Pause overlay of the rhythm game (Night Shift SDD 12.6b): Resume or abandon the shift. Reports up with
## signals; the rhythm scene decides what they do.

signal resume_requested()
signal abandon_requested()

@onready var _resume: Button = %Resume
@onready var _abandon: Button = %Abandon


func _ready() -> void:
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_abandon.pressed.connect(func() -> void: abandon_requested.emit())


func open() -> void:
	show()
	_resume.grab_focus()


func close() -> void:
	hide()
