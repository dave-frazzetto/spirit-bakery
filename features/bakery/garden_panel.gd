class_name GardenPanel
extends BakeryPanel
## The kitchen garden behind the back door (Open Garden upgrade, PRD bakery-day-loop FR-15): view only. Explains
## the morning harvest from [GardenConfig] ([method Garden.config]), what it grows, the compost in the bin now and
## how many ingredients that makes tomorrow morning.

const ITEM_ICON := preload("res://core/ui/item_icon.tscn")

@export var rule_format: String = "%d compost = 1, max %d a day"
@export var compost_format: String = "Compost: %d"
@export var tomorrow_format: String = "Tomorrow: +%d"
@export var nothing_text: String = "Tomorrow: +0"

@onready var _rule_label: Label = %RuleLabel
@onready var _grows_row: HBoxContainer = %GrowsRow
@onready var _compost_label: Label = %CompostLabel
@onready var _tomorrow_label: Label = %TomorrowLabel


func _ready() -> void:
	EventBus.compost_changed.connect(_on_data_changed)
	super._ready()


func rule_text() -> String:
	return _rule_label.text


func _refresh() -> void:
	if not is_node_ready():
		return
	var config: GardenConfig = Garden.config()
	var per: int = maxi(config.compost_per_ingredient, 1)
	_rule_label.text = rule_format % [per, config.max_ingredients_per_day]
	for child: Node in _grows_row.get_children():
		_grows_row.remove_child(child)
		child.queue_free()
	for ingredient: IngredientData in config.ingredients:
		if ingredient != null:
			var icon: ItemIcon = ITEM_ICON.instantiate()
			icon.icon_size = ItemIcon.IconSize.MEDIUM
			_grows_row.add_child(icon)
			icon.set_item(ingredient)
	var compost: int = 0
	for id: StringName in GameState.compost:
		compost += maxi(GameState.compost[id], 0)
	_compost_label.text = compost_format % compost
	# Unsold pastries join the compost at bedtime, before the garden grows.
	var stock: Dictionary[StringName, int] = GameState.crafted_goods.duplicate()
	for id: StringName in stock:
		compost += maxi(stock[id], 0)
	@warning_ignore("integer_division")
	var tomorrow: int = mini(compost / per, maxi(config.max_ingredients_per_day, 0))
	_tomorrow_label.text = tomorrow_format % tomorrow if tomorrow > 0 else nothing_text
