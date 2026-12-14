class_name UpgradeEntry
extends PanelContainer
## One bakery upgrade on the spell book's Upgrades pages (PRD bakery-day-loop FR-13): placeholder icon, name,
## description, the cost with a coin and a Buy button. Buy is disabled when the Obols are short or a requirement is
## missing, its tooltip saying why (touch mode: a long press on the entry shows it). Presentation only: Buy emits
## [signal buy_requested]; the page buys through UpgradeShop.

signal buy_requested(id: StringName)

@export var buy_text: String = "Buy"
## Why Buy is disabled; %d is the Obols still missing.
@export var short_format: String = "You need %d more Obols"
## Why Buy is disabled; %s lists the missing upgrades.
@export var requires_format: String = "Needs %s first"

var upgrade: BakeryUpgrade
var _owned: Array[StringName] = []
var _obols: int = 0

@onready var _icon: ArtView = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _description: Label = %Description
@onready var _cost_label: Label = %CostLabel
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(func() -> void: buy_requested.emit(upgrade.id))
	_build()


## Shows [param p_upgrade]; [param owned] and [param obols] decide whether Buy is enabled.
func setup(p_upgrade: BakeryUpgrade, owned: Array[StringName], obols: int) -> void:
	upgrade = p_upgrade
	_owned = owned
	_obols = obols
	if is_node_ready():
		_build()


func buy_button() -> Button:
	return _buy_button


## Why Buy is disabled ("" when it can be bought).
func block_reason() -> String:
	if upgrade == null:
		return ""
	var missing: PackedStringArray = []
	for id: StringName in upgrade.requires:
		if not _owned.has(id):
			var need: BakeryUpgrade = BakeryModifiers.catalog().find(id)
			missing.append(need.display_name if need != null else String(id))
	if not missing.is_empty():
		return requires_format % ", ".join(missing)
	var short: int = upgrade.cost - _obols
	return short_format % short if short > 0 else ""


## Touch mode: a long press anywhere on the entry explains a disabled Buy.
func touch_long_pressed(at: Vector2) -> bool:
	var reason: String = block_reason()
	if reason.is_empty():
		return false
	InputMode.show_tooltip(reason, at, self)
	return true


func _build() -> void:
	if upgrade == null:
		return
	_icon.texture = upgrade.icon
	_icon.color = upgrade.placeholder_color
	_icon.label_text = upgrade.display_name.left(1)
	_name_label.text = upgrade.display_name
	_description.text = upgrade.description
	_cost_label.text = str(upgrade.cost)
	_buy_button.text = buy_text
	var reason: String = block_reason()
	_buy_button.disabled = not reason.is_empty()
	_buy_button.tooltip_text = reason
	_buy_button.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if _buy_button.disabled else Control.CURSOR_POINTING_HAND
