class_name SessionEndCard
extends Control
## The card at the end of a shop session (PRD cafe-and-popularity FR-22): guests
## served and failed, Obols earned and the popularity change; its title says why it ended. Continue
## reports [signal continued]. The shop front fills it from [method CafeSession.summary]. Presentation only.

## Continue was pressed.
signal continued

@export var natural_title: String = "The shop is closed"
@export var closed_early_title: String = "Closed early"
## The shift clock ran out.
@export var time_up_title: String = "Time's up! The shop is closed"
## Lines use {failed}, {served}, {obols} and {popularity}; the icons in front
## (tick, cross, coin) carry the meaning.
@export var guests_line: String = "x{served}"
@export var failed_line: String = "x{failed}"
@export var obols_line: String = "+{obols}"
@export var popularity_line: String = "Popularity {popularity}"
@export var ok_color: Color = Color(0.75, 1.0, 0.7)
@export var fail_color: Color = Color(1.0, 0.62, 0.55)
@export var mark_size: float = 40.0

var _failed: Label

@onready var _title: Label = %CardTitle
@onready var _guests: Label = %GuestsLine
@onready var _obols: Label = %ObolsLine
@onready var _popularity: Label = %PopularityLine
@onready var _continue: Button = %ContinueButton


func _ready() -> void:
	visible = false
	_continue.pressed.connect(func() -> void: continued.emit())
	_failed = Label.new()
	_failed.add_theme_color_override(&"font_color", fail_color)
	_guests.add_theme_color_override(&"font_color", ok_color)
	var host: Node = _guests.get_parent()
	var at: int = _guests.get_index()
	_icon_before(_guests, _make_mark(true))
	_icon_before(_failed, _make_mark(false), host, at + 1)
	_icon_before(_obols, _make_coin())


## Shows [param summary].
func show_summary(summary: CafeSession.Summary) -> void:
	match summary.end_reason:
		CafeSession.EndReason.CLOSED:
			_title.text = closed_early_title
		CafeSession.EndReason.TIME_UP:
			_title.text = time_up_title
		_:
			_title.text = natural_title
	var values: Dictionary = {
		"obols": summary.total_obols(),
		"popularity": ("%+d" % summary.popularity_change),
	}
	var counts: Dictionary = values.merged({"served": summary.bubbles_served, "failed": summary.bubbles_failed})
	_guests.text = guests_line.format(counts)
	_failed.text = failed_line.format(counts)
	_obols.text = obols_line.format(values)
	_popularity.text = popularity_line.format(values)
	visible = true
	_continue.grab_focus.call_deferred()


## Puts [param icon] and [param label] side by side in a new centred row where the label was.
func _icon_before(label: Label, icon: Control, parent: Node = null, index: int = -1) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 10)
	var host: Node = label.get_parent() if parent == null else parent
	var at: int = label.get_index() if index < 0 else index
	if label.get_parent() != null:
		label.get_parent().remove_child(label)
	host.add_child(row)
	host.move_child(row, at)
	row.add_child(icon)
	row.add_child(label)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func _make_mark(ok: bool) -> CheckMark:
	var mark := CheckMark.new()
	mark.ok = ok
	mark.custom_minimum_size = Vector2(mark_size, mark_size)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return mark


func _make_coin() -> CoinIcon:
	var coin := CoinIcon.new()
	coin.custom_minimum_size = Vector2(mark_size, mark_size)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return coin


func hide_card() -> void:
	visible = false


## Every line shown, joined (tests).
func text() -> String:
	var lines: PackedStringArray = [_title.text]
	for label: Label in [_guests, _obols, _popularity]:
		if label.visible:
			lines.append(label.text)
	return "\n".join(lines)

