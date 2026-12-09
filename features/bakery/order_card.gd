class_name OrderCard
extends PanelContainer
## One spirit's order on the orders board (PRD bakery-day-loop FR-5): portrait, name, recipe x quantity, reward,
## the batches / slots it needs and an ingredient check (have vs need against the pantry, a cross with the missing
## count). Once the shop is open the check gives way to the order's status at the shop.

## Text of the "wants" line: quantity, recipe name.
@export var wants_format: String = "wants %d x %s"
@export var ingredient_font_size: int = 22
@export var check_size: Vector2 = Vector2(24, 24)
@export var have_color: Color = Color(0.82, 1.0, 0.8)
@export var missing_color: Color = Color(1.0, 0.55, 0.5)
@export var good_status_color: Color = Color(0.6, 1.0, 0.55)
@export var bad_status_color: Color = Color(1.0, 0.6, 0.5)

var order: CustomerOrder
## Ingredient id -> its check line text (read by tests).
var check_texts: Dictionary[StringName, String] = {}
## Ingredient id -> true when the pantry has enough.
var check_ok: Dictionary[StringName, bool] = {}

var _pantry: Dictionary = {}
var _event: ShopCustomer = null
var _played: bool = false

@onready var _portrait: ArtView = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _wants_label: Label = %WantsLabel
@onready var _slots_label: Label = %SlotsLabel
@onready var _checks: HFlowContainer = %Checks
@onready var _checks_back: Control = %ChecksBack
@onready var _reward_label: Label = %RewardLabel
@onready var _status_label: Label = %StatusLabel


func _ready() -> void:
	_build()


## Shows [param new_order]. [param pantry]: ingredient id -> count (the have side). [param event]: this order's
## shop log entry once collected, or how it would go on today's stock once the shop is open (null before);
## [param played]: true when it was collected (its spirit came, or Go to sleep filled it).
func setup(new_order: CustomerOrder, pantry: Dictionary, event: ShopCustomer = null, played: bool = false) -> void:
	order = new_order
	_pantry = pantry
	_event = event
	_played = played
	if is_node_ready():
		_build()



## True when the pantry has every ingredient the order needs.
func ingredients_ready() -> bool:
	for id: StringName in check_ok:
		if not check_ok[id]:
			return false
	return true


func _build() -> void:
	for child: Node in _checks.get_children():
		_checks.remove_child(child)
		child.queue_free()
	check_texts.clear()
	check_ok.clear()
	if order == null:
		return
	var recipe_name: String = order.recipe.display_name if order.recipe != null else "?"
	_portrait.color = order.customer_color
	_portrait.label_text = order.customer_name.left(1)
	_name_label.text = order.customer_name
	_wants_label.text = wants_format % [order.quantity, recipe_name]
	var batches: int = order.batches_needed()
	_slots_label.text = "%d batch%s, %d night slot%s" % [batches, "" if batches == 1 else "es",
			order.slots_needed(), "" if order.slots_needed() == 1 else "s"]
	_reward_label.text = str(order.reward)
	var needs: Dictionary[StringName, int] = order.ingredients_needed()
	for id: StringName in needs:
		var have: int = int(_pantry.get(id, 0))
		var ok: bool = have >= needs[id]
		var text: String = "%s %d/%d" % [_ingredient_name(id), have, needs[id]]
		if not ok:
			text += " (%d short)" % (needs[id] - have)
		check_texts[id] = text
		check_ok[id] = ok
		_checks.add_child(_make_check(text, ok))
	_checks_back.visible = _event == null and not check_texts.is_empty()
	_status_label.visible = _event != null
	if _event != null:
		if _event.success:
			_status_label.text = "Collected" if _played else "Ready at the shop"
		else:
			_status_label.text = "Failed: %d %s short" % [_event.missing, recipe_name] if _played \
					else "%d %s short" % [_event.missing, recipe_name]
		_status_label.add_theme_color_override(&"font_color",
				good_status_color if _event.success else bad_status_color)


func _make_check(text: String, ok: bool) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := CheckMark.new()
	mark.custom_minimum_size = check_size
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.ok = ok
	box.add_child(mark)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", ingredient_font_size)
	label.add_theme_color_override(&"font_color", have_color if ok else missing_color)
	box.add_child(label)
	return box


func _ingredient_name(id: StringName) -> String:
	if order.recipe != null:
		for part: IngredientAmount in order.recipe.ingredients:
			if part != null and part.ingredient != null and part.ingredient.id == id:
				return part.ingredient.display_name
	return String(id).capitalize()
