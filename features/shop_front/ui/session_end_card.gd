class_name SessionEndCard
extends Control
## The card at the end of a shop session (PRD cafe-and-popularity FR-22): one row for the tables (a table, a tick with
## the orders served, a cross with the failed ones, coins), one for the counter when guests came there (the familiar, a
## tick with the pastries he sold, a pale cross with the guests who found nothing left, coins), then every Obol and the
## popularity change; its title says why it ended. Continue reports [signal continued]. The shop front fills it from
## [method CafeSession.summary]. Presentation only.

## Continue was pressed.
signal continued

@export var natural_title: String = "The shop is closed"
@export var closed_early_title: String = "Closed early"
## The shift clock ran out.
@export var time_up_title: String = "Time's up! The shop is closed"
## A count after its mark ({n}), Obols after a coin ({n}) and the popularity line ({popularity}); the icons in front
## carry the meaning.
@export var count_line: String = "x{n}"
@export var obols_line: String = "+{n}"
@export var popularity_line: String = "Popularity {popularity}"
## Palette colours of the counts. A counter guest who found nothing left is no failure, so not red.
@export var ok_colour: String = "Green light"
@export var fail_colour: String = "Parasite red light"
@export var unsold_colour: String = "Neutral light"
@export var mark_size: float = 40.0
## Edge of the table and familiar icons in front of the rows.
@export var place_size: float = 64.0
## The table icon's colour: the room's cafe tables.
@export var table_color: Color = Color(0.9, 0.84, 0.72)

var _tables_row: HBoxContainer
var _counter_row: HBoxContainer

@onready var _title: Label = %CardTitle
@onready var _obols: Label = %ObolsLine
@onready var _popularity: Label = %PopularityLine
@onready var _continue: Button = %ContinueButton


func _ready() -> void:
	visible = false
	_continue.pressed.connect(func() -> void: continued.emit())
	_tables_row = _add_row(_title.get_index() + 1)
	_counter_row = _add_row(_title.get_index() + 2)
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
	_clear(_tables_row)
	_tables_row.add_child(_make_table())
	_add_count(_tables_row, _make_mark(true), summary.bubbles_served, ok_colour)
	_add_count(_tables_row, _make_mark(false), summary.bubbles_failed, fail_colour)
	_add_label(_tables_row, _make_coin(), obols_line.format({"n": summary.obols}))
	_clear(_counter_row)
	_counter_row.visible = summary.counter_sold + summary.counter_unsold > 0
	_counter_row.add_child(FamiliarIcon.make(place_size))
	_add_count(_counter_row, _make_mark(true), summary.counter_sold, ok_colour)
	if summary.counter_unsold > 0:
		var pale: CheckMark = _make_mark(false)
		pale.pale = true
		_add_count(_counter_row, pale, summary.counter_unsold, unsold_colour)
	_add_label(_counter_row, _make_coin(), obols_line.format({"n": summary.counter_obols}))
	_obols.text = obols_line.format({"n": summary.total_obols()})
	_popularity.text = popularity_line.format({"popularity": "%+d" % summary.popularity_change})
	visible = true
	_continue.grab_focus.call_deferred()


func _add_row(index: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 16)
	_title.get_parent().add_child(row)
	_title.get_parent().move_child(row, index)
	return row


func _clear(row: Control) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()


func _add_count(row: Control, icon: Control, n: int, colour: String) -> void:
	_add_label(row, icon, count_line.format({"n": n})).add_theme_color_override(&"font_color", PixelBatch.colour(colour))


func _add_label(row: Control, icon: Control, line: String) -> Label:
	var label := Label.new()
	label.text = line
	row.add_child(icon)
	row.add_child(label)
	return label


## The same drawing as the room's cafe tables, small.
func _make_table() -> TextureRect:
	var table := TextureRect.new()
	table.texture = ImageTexture.create_from_image(PlaceholderPainter.paint(
			Vector2i(roundi(place_size), roundi(place_size * 0.65)), table_color, false, PlaceholderPainter.Decoration.TEA))
	table.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	table.custom_minimum_size = Vector2(place_size, place_size)
	return table


## Puts [param icon] and [param label] side by side in a new centred row where the label was.
func _icon_before(label: Label, icon: Control) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	var host: Node = label.get_parent()
	var at: int = label.get_index()
	host.remove_child(label)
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


## The counter's row (hidden when no guest came to the counter).
func is_counter_shown() -> bool:
	return _counter_row.visible


## Every line shown, joined (tests): title, tables, counter, total, popularity.
func text() -> String:
	var lines: PackedStringArray = [_title.text]
	for row: HBoxContainer in [_tables_row, _counter_row]:
		if row.visible:
			var parts: PackedStringArray = []
			for child: Node in row.get_children():
				if child is Label:
					parts.append((child as Label).text)
			lines.append(" ".join(parts))
	lines.append(_obols.text)
	lines.append(_popularity.text)
	return "\n".join(lines)
