class_name ManaPool
extends CombatDropZone
## The player's mana pool (PRD `static-mana-pool`), bottom right: one orb per point of mana, filled for mana
## still available, plus "current / per turn". It is also the drop zone for sacrificing a hand card: while a
## card hovers over it the orbs it would add show in the preview colour. Displays only what the scene tells it
## (values from the event playback). Under Oni's rules it also holds the health sacrifice button
## ([method show_health_sacrifice]).

## The health sacrifice button was pressed.
signal health_sacrifice_pressed()

@export var orb_color: Color = Color(0.45, 0.75, 1.0)
## Colour of the orbs a sacrifice would add (hover preview).
@export var gain_color: Color = Color(0.5, 1.0, 0.6)
@export var count_color: Color = Color(0.7, 0.88, 1.0)
## Side of one orb, pixels.
@export_range(8, 80) var orb_size: int = 30

@onready var _orbs: HFlowContainer = %Orbs
@onready var _count_label: Label = %CountLabel

var _mana: int = 0
var _per_turn: int = 0
var _health_gain: int = 0
var _gain: int = 0
@onready var _health_button: Button = %HealthButton


func _ready() -> void:
	super()
	_count_label.add_theme_color_override(&"font_color", count_color)
	_health_button.pressed.connect(func() -> void: health_sacrifice_pressed.emit())
	# The orbs it would add, while the pointer is over the button.
	_health_button.mouse_entered.connect(func() -> void:
		if not _health_button.disabled:
			show_gain(_health_gain))
	_health_button.mouse_exited.connect(func() -> void: show_gain(0))
	_rebuild()


## Shows [param mana] available out of [param per_turn] (the pool size the turn starts with).
func show_mana(mana: int, per_turn: int) -> void:
	_mana = mana
	_per_turn = per_turn
	_rebuild()


## Shows the health sacrifice button with the price of the next use, the mana ([param gain]) and the [param fear] it
## gives; [param usable] while it can be pressed now.
func show_health_sacrifice(price: int, gain: int, fear: int, usable: bool) -> void:
	_health_gain = gain
	if not _health_button.visible:
		_health_button.visible = true
		# No card can be dropped here under these rules, so there is no hint: the button takes its room.
		_hint_label.visible = false
		_rebuild()
	_health_button.disabled = not usable
	_health_button.text = "Pay %d HP: +%d" % [price, gain]
	_health_button.tooltip_text = ("Pay %d health for %d mana%s. The price rises with each use this turn. Never below 1 HP. "
			+ "Not a hit: ignores block and Shield.") % [price, gain, " and %d Fear" % fear if fear > 0 else ""]
	tooltip_text = "Mana: refills each turn; unspent mana is lost."
	if not usable and _gain > 0:
		show_gain(0)


func get_health_button() -> Button:
	return _health_button


## Previews [param amount] mana coming in (a sacrifice hovering); 0 clears it.
func show_gain(amount: int) -> void:
	_gain = amount
	_rebuild()


func clear_hint() -> void:
	super()
	_gain = 0
	if is_node_ready():
		_rebuild()


## The mana the pool shows (tests).
func get_shown_mana() -> int:
	return _mana


## "2 / 3" (tests).
func get_count_text() -> String:
	return _count_label.text


func _rebuild() -> void:
	# The orb count follows the numbers (mana can exceed the pool through sacrifices), so orbs are built here.
	var total: int = maxi(_per_turn, _mana + _gain)
	while _orbs.get_child_count() > total:
		var extra: Node = _orbs.get_child(_orbs.get_child_count() - 1)
		_orbs.remove_child(extra)
		extra.queue_free()
	while _orbs.get_child_count() < total:
		var orb := CombatIcon.new()
		orb.shape = CombatIcon.Shape.ORB
		orb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_orbs.add_child(orb)
	var side: int = _orb_side(total)
	for i: int in total:
		var orb: CombatIcon = _orbs.get_child(i) as CombatIcon
		orb.custom_minimum_size = Vector2(side, side)
		orb.filled = i < _mana + _gain
		orb.color = gain_color if i >= _mana and i < _mana + _gain else orb_color
	_count_label.text = "%d / %d" % [_mana, _per_turn] if _gain == 0 else "%d + %d" % [_mana, _gain]


## Side of an orb when [param total] show. With the health button there is no room for a second row, so the orbs shrink
## to stay in one.
func _orb_side(total: int) -> int:
	if not _health_button.visible or total <= 0:
		return orb_size
	var gap: int = _orbs.get_theme_constant(&"h_separation")
	var room: float = custom_minimum_size.x - get_theme_stylebox(&"panel").get_minimum_size().x
	return mini(orb_size, floori((room - gap * (total - 1)) / total))
