class_name SessionEndCard
extends Control
## The card at the end of a cafe session (PRD cafe-and-popularity FR-22): guests served and failed, Obols earned, the popularity change and, when earned, the happy customers bonus line. Continue
## reports [signal continued]. The shop front fills it from [method CafeSession.summary]. Presentation only.

## Continue was pressed.
signal continued

## Title when the hourglass ran out.
@export var time_up_title: String = "Closing time!"
## Title when nothing was left to serve.
@export var sold_out_title: String = "Sold out"
@export var closed_early_title: String = "Closed early"
## Lines use {failed}, {served}, {obols}, {popularity}, {bonus_obols} and {bonus_popularity}.
@export var guests_line: String = "Guests served: {served}    failed: {failed}"
@export var obols_line: String = "Obols earned: {obols}"
@export var popularity_line: String = "Popularity: {popularity}"
@export var happy_line: String = "Happy customers! +{bonus_obols} Obols, +{bonus_popularity} popularity"
@export var happy_color: Color = Color(1.0, 0.86, 0.35)

@onready var _title: Label = %CardTitle
@onready var _guests: Label = %GuestsLine
@onready var _obols: Label = %ObolsLine
@onready var _popularity: Label = %PopularityLine
@onready var _happy: Label = %HappyLine
@onready var _continue: Button = %ContinueButton


func _ready() -> void:
	visible = false
	_happy.add_theme_color_override(&"font_color", happy_color)
	_continue.pressed.connect(func() -> void: continued.emit())


## Shows [param summary].
func show_summary(summary: CafeSession.Summary) -> void:
	match summary.end_reason:
		CafeSession.EndReason.CLOSED:
			_title.text = closed_early_title
		CafeSession.EndReason.SOLD_OUT:
			_title.text = sold_out_title
		_:
			_title.text = time_up_title
	var values: Dictionary = {
		"obols": summary.total_obols(),
		"popularity": ("%+d" % summary.popularity_change),
		"bonus_obols": summary.bonus_obols, "bonus_popularity": summary.bonus_popularity,
	}
	_guests.text = guests_line.format(values.merged({"served": summary.bubbles_served,
			"failed": summary.bubbles_failed}))
	_obols.text = obols_line.format(values)
	_popularity.text = popularity_line.format(values)
	_happy.text = happy_line.format(values)
	_happy.visible = summary.happy
	visible = true
	_continue.grab_focus.call_deferred()


func hide_card() -> void:
	visible = false


## Every line shown, joined (tests).
func text() -> String:
	var lines: PackedStringArray = [_title.text]
	for label: Label in [_guests, _obols, _popularity, _happy]:
		if label.visible:
			lines.append(label.text)
	return "\n".join(lines)


func is_happy_shown() -> bool:
	return visible and _happy.visible
