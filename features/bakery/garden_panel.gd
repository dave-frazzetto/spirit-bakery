class_name GardenPanel
extends BakeryPanel
## The kitchen garden behind the back door (Open Garden upgrade, PRD bakery-day-loop FR-15): view only. Explains
## the morning harvest from [GardenConfig] ([method Garden.config]), what it grows, the compost in the bin now and
## how many ingredients that makes tomorrow morning.

@export var rule_format: String = "Every morning the garden turns %d compost into 1 ingredient, up to %d a day."
@export var grows_format: String = "It grows: %s."
@export var compost_format: String = "Compost in the bin: %d"
@export var tomorrow_format: String = "Tomorrow morning it grows %d ingredient(s)."
@export var nothing_text: String = "Not enough compost for tomorrow: leftovers and unsold pastries feed the garden."

@onready var _rule_label: Label = %RuleLabel
@onready var _grows_label: Label = %GrowsLabel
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
	var names: Array[String] = []
	for ingredient: IngredientData in config.ingredients:
		if ingredient != null:
			names.append(ingredient.display_name)
	_grows_label.text = grows_format % ", ".join(names)
	var compost: int = 0
	for id: StringName in GameState.compost:
		compost += maxi(GameState.compost[id], 0)
	_compost_label.text = compost_format % compost
	# Unsold pastries join the compost at bedtime, before the garden grows.
	var stock: Dictionary[StringName, int] = GameState.crafted_goods
	if GameState.shop_open:
		var unserved: Array[ShopCustomer] = GameState.shop_customers.slice(GameState.shop_cursor)
		stock = ShopOpening.remaining_stock(GameState.crafted_goods, unserved)
	for id: StringName in stock:
		compost += maxi(stock[id], 0)
	@warning_ignore("integer_division")
	var tomorrow: int = mini(compost / per, maxi(config.max_ingredients_per_day, 0))
	_tomorrow_label.text = tomorrow_format % tomorrow if tomorrow > 0 else nothing_text
