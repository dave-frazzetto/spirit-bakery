class_name SessionEndCard
extends Control
## The card at the end of a shop session (PRD cafe-and-popularity FR-22): orders collected and failed, guests
## served and failed, Obols earned, the popularity change and, when earned, the happy customers bonus line. Continue
## reports [signal continued]. The shop front fills it from [method CafeSession.summary]. Presentation only.

## Continue was pressed.
signal continued

@export var natural_title: String = "The shop is closed"
@export var closed_early_title: String = "Closed early"
## Lines use {filled}, {failed}, {served}, {obols}, {popularity}, {bonus_obols} and {bonus_popularity}.
@export var orders_line: String = "Orders collected: {filled}    failed: {failed}"
@export var guests_line: String = "Guests served: {served}    failed: {failed}"
@export var obols_line: String = "Obols earned: {obols}"
@export var popularity_line: String = "Popularity: {popularity}"
@export var happy_line: String = "Happy customers! +{bonus_obols} Obols, +{bonus_popularity} popularity"
@export var happy_color: Color = Color(1.0, 0.86, 0.35)

@onready var _title: Label = %CardTitle
@onready var _orders: Label = %OrdersLine
@onready var _guests: Label = %GuestsLine
@onready var _obols: Label = %ObolsLine
@onready var _popularity: Label = %PopularityLine
@onready var _happy: Label = %HappyLine
@onready var _continue: Button = %ContinueButton


func _ready() -> void:
	visible = false
	_happy.add_theme_color_override(&"font_color", happy_color)
	_continue.pressed.connect(func() -> void: continued.emit())


## Shows [param summary]; [param with_guests] adds the guests line (the cafe is owned).
func show_summary(summary: CafeSession.Summary, with_guests: bool) -> void:
	_title.text = closed_early_title if summary.end_reason == CafeSession.EndReason.CLOSED else natural_title
	var values: Dictionary = {
		"filled": summary.orders_filled, "obols": summary.total_obols(),
		"popularity": ("%+d" % summary.popularity_change),
		"bonus_obols": summary.bonus_obols, "bonus_popularity": summary.bonus_popularity,
	}
	_orders.text = orders_line.format(values.merged({"failed": summary.orders_failed}))
	_guests.text = guests_line.format(values.merged({"served": summary.bubbles_served,
			"failed": summary.bubbles_failed}))
	_guests.visible = with_guests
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
	for label: Label in [_orders, _guests, _obols, _popularity, _happy]:
		if label.visible:
			lines.append(label.text)
	return "\n".join(lines)


func is_happy_shown() -> bool:
	return visible and _happy.visible
