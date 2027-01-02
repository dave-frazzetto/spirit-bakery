class_name ConfirmPanel
extends Control
## "Are you sure?" over a dimmed screen, for what cannot be undone: a line that says what is lost, "Actually..." (calm,
## goes back; Esc does the same and it has the focus) and "Yes" (the warning button). Hidden until [method ask].
## The keyboard focus stays on its two buttons (their focus neighbours in the scene), never on what is behind.

signal confirmed()
signal declined()

@onready var _note: Label = %Note
@onready var _calm_button: Button = %CalmButton
@onready var _yes_button: Button = %YesButton


func _ready() -> void:
	hide()
	_calm_button.pressed.connect(decline)
	_yes_button.pressed.connect(confirm)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		decline()
		get_viewport().set_input_as_handled()


func ask(note: String) -> void:
	_note.text = note
	show()
	_calm_button.grab_focus()


func note_text() -> String:
	return _note.text


func confirm() -> void:
	if visible:
		hide()
		confirmed.emit()


func decline() -> void:
	if visible:
		hide()
		declined.emit()
