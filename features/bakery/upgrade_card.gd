class_name UpgradeCard
extends PanelContainer
## One bakery upgrade in the renovation ledger (PRD bakery-day-loop FR-13): placeholder icon, name, description,
## cost with a coin, and a Buy button (disabled when the Obols are short, its tooltip saying how many) or an
## "Owned" stamp. Presentation only: Buy emits [signal buy_requested]; the panel buys through UpgradeShop.

signal buy_requested(id: StringName)

@export var buy_text: String = "Buy"
@export var owned_text: String = "Owned"
## Tooltip of a disabled Buy button; %d is the Obols still missing.
@export var short_format: String = "You need %d more Obols"
@export var owned_tint: Color = Color(0.85, 1.0, 0.85)

var upgrade: BakeryUpgrade
var _owned: bool = false
var _obols: int = 0

@onready var _icon: ArtView = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _description: Label = %Description
@onready var _cost_row: Control = %CostRow
@onready var _cost_label: Label = %CostLabel
@onready var _buy_button: Button = %BuyButton
@onready var _owned_label: Label = %OwnedLabel


func _ready() -> void:
	_buy_button.pressed.connect(func() -> void: buy_requested.emit(upgrade.id))
	_build()


## Shows [param p_upgrade]: [param owned] when bought, [param obols] decides whether Buy is enabled.
func setup(p_upgrade: BakeryUpgrade, owned: bool, obols: int) -> void:
	upgrade = p_upgrade
	_owned = owned
	_obols = obols
	if is_node_ready():
		_build()


func is_owned() -> bool:
	return _owned


func buy_button() -> Button:
	return _buy_button


func _build() -> void:
	if upgrade == null:
		return
	_icon.texture = upgrade.icon
	_icon.color = upgrade.placeholder_color
	_icon.label_text = upgrade.display_name.left(1)
	_name_label.text = upgrade.display_name
	_description.text = upgrade.description
	_cost_label.text = str(upgrade.cost)
	_cost_row.visible = not _owned
	_buy_button.visible = not _owned
	_owned_label.visible = _owned
	_owned_label.text = owned_text
	_buy_button.text = buy_text
	var short: int = upgrade.cost - _obols
	_buy_button.disabled = short > 0
	_buy_button.tooltip_text = short_format % short if short > 0 else ""
	_buy_button.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if short > 0 else Control.CURSOR_POINTING_HAND
	self_modulate = owned_tint if _owned else Color.WHITE
