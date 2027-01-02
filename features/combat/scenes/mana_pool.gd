class_name ManaPool
extends LiquidBall
## The player's mana pool (PRD `static-mana-pool`), bottom right: a blue ball parted in one part per mana, with the number in
## it. More mana than a turn gives fills it in more parts and turns the number gold. It is also the drop zone for sacrificing a
## hand card: while one is held a line over the ball says so, and over it the mana it would add shows in light blue. Displays
## only what the scene tells it (values from the event playback). Under Oni's rules the health sacrifice button stands over
## it ([method show_health_sacrifice]).

## The health sacrifice button was pressed.
signal health_sacrifice_pressed()

@export var number_color: Color = Color8(255, 255, 255)
## The number with more mana than the turn gives, and while it shows a gain.
@export var over_color: Color = Color8(255, 210, 63)

## Shown over the ball while a card is held but not over it ("" = nothing).
var idle_hint: String = ""

@onready var _hint_label: Label = %HintLabel
@onready var _health_button: Button = %HealthButton

var _mana: int = 0
var _per_turn: int = 0
var _health_gain: int = 0
var _gain: int = 0
var _hint: String = ""
var _card_held: bool = false


func _ready() -> void:
	_hint_label.add_theme_stylebox_override(&"normal", get_theme_stylebox(&"panel", &"PanelBadge"))
	_health_button.pressed.connect(func() -> void: health_sacrifice_pressed.emit())
	# The mana it would add, while the pointer is over the button.
	_health_button.mouse_entered.connect(func() -> void:
		if not _health_button.disabled:
			show_gain(_health_gain))
	_health_button.mouse_exited.connect(func() -> void: show_gain(0))
	_refresh_hint(Color.WHITE)
	_refresh(false)


## Shows [param mana] available out of [param per_turn] (the pool size the turn starts with).
func show_mana(mana: int, per_turn: int, animate: bool = false) -> void:
	_mana = mana
	_per_turn = per_turn
	_refresh(animate)


## Shows the health sacrifice button with the price of the next use, the mana ([param gain]) and the [param fear] it
## gives; [param usable] while it can be pressed now.
func show_health_sacrifice(price: int, gain: int, fear: int, usable: bool) -> void:
	_health_gain = gain
	_health_button.visible = true
	_health_button.disabled = not usable
	_health_button.text = "Pay %d HP: +%d" % [price, gain]
	_health_button.tooltip_text = ("Pay %d health for %d mana%s. The price rises with each use this turn. Never below 1 HP. "
			+ "Not a hit: ignores block and Shield.") % [price, gain, " and %d Fear" % fear if fear > 0 else ""]
	if not usable and _gain > 0:
		show_gain(0)
	_refresh(false)


func get_health_button() -> Button:
	return _health_button


## Previews [param amount] mana coming in (a sacrifice hovering); 0 clears it.
func show_gain(amount: int) -> void:
	if amount != _gain:
		_gain = amount
		_refresh(false)


## A card is over the ball: [param text] says what dropping it does.
func set_hint(text: String, color: Color) -> void:
	_hint = text
	_refresh_hint(color)


func clear_hint() -> void:
	_hint = ""
	_refresh_hint(Color.WHITE)
	show_gain(0)


## What dropping the card that is over the ball does ("" when none is).
func get_hint() -> String:
	return _hint


## While a hand card is held the ball says that it can be dropped here ([member idle_hint]).
func set_card_held(held: bool) -> void:
	_card_held = held
	if _hint.is_empty():
		_refresh_hint(Color.WHITE)


## The mana the pool shows (tests).
func get_shown_mana() -> int:
	return _mana


## The number in the ball: "2", or "2 + 1" while a gain is previewed (tests).
func get_count_text() -> String:
	return _number.text


func _refresh_hint(color: Color) -> void:
	var text: String = _hint if not _hint.is_empty() else idle_hint if _card_held else ""
	_hint_label.text = text
	_hint_label.add_theme_color_override(&"font_color", color)
	_hint_label.visible = not text.is_empty() and not _health_button.visible


func _refresh(animate: bool) -> void:
	var total: int = maxi(1, maxi(_per_turn, _mana + _gain))
	_number.text = str(_mana) if _gain == 0 else "%d + %d" % [_mana, _gain]
	_number.add_theme_color_override(&"font_color", over_color if _gain > 0 or _mana > _per_turn else number_color)
	_set_parts(total)
	_set_extra(&"mana_light" if _gain > 0 else &"", float(_mana + _gain) / total if _gain > 0 else 0.0)
	_set_level(float(_mana) / total, animate)
	var tip: String = "Mana: %d. Refills to %d each turn; unspent mana is lost." % [_mana, _per_turn]
	if not _health_button.visible and not idle_hint.is_empty():
		tip += "\nDrop a card here to sacrifice it for mana."
	tooltip_text = tip
