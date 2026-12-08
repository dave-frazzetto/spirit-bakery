class_name DaySummaryPopup
extends BakeryPanel
## The wake-up summary (PRD bakery-day-loop FR-3): yesterday's orders filled and failed (customer and what was
## missing), walk-ins served, leftovers sent to the compost and the Obols earned; with bakery upgrades also the
## drinks sold and the garden's morning harvest. View only; the kitchen shows it
## on waking and decides what closing it means.

## Recipe names.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
@export var title_format: String = "Good morning! Yesterday at the shop (day %d)"
@export var never_opened_text: String = "The shop never opened yesterday: no baking, so every order failed."
@export var line_font_size: int = 26
## Drinks line: walk-ins with a drink, Obols.
@export var drinks_format: String = "Drinks sold: %d, +%d Obols"
## Garden line: what grew, compost used.
@export var garden_format: String = "The garden grew: %s (from %d compost)"
@export var good_color: Color = Color(0.75, 1.0, 0.7)
@export var bad_color: Color = Color(1.0, 0.62, 0.55)
@export var plain_color: Color = Color(1.0, 0.93, 0.8)

var summary: DaySummary = null

@onready var _title: Label = %Title
@onready var _closed_note: Label = %ClosedNote
@onready var _orders_header: Label = %OrdersHeader
@onready var _order_lines: VBoxContainer = %OrderLines
@onready var _walk_ins_label: Label = %WalkInsLabel
@onready var _leftovers_label: Label = %LeftoversLabel
@onready var _obols_label: Label = %ObolsLabel
@onready var _drinks_label: Label = %DrinksLabel
@onready var _garden_label: Label = %GardenLabel


## Shows [param day_summary] and opens the popup.
func show_summary(day_summary: DaySummary) -> void:
	summary = day_summary
	open()


## The order lines' texts, in order (read by tests).
func order_line_texts() -> Array[String]:
	var out: Array[String] = []
	for line: Node in _order_lines.get_children():
		if line.is_queued_for_deletion():
			continue
		out.append((line.get_child(1) as Label).text)
	return out


func drinks_text() -> String:
	return _drinks_label.text if _drinks_label.visible else ""


func garden_text() -> String:
	return _garden_label.text if _garden_label.visible else ""


func obols_text() -> String:
	return _obols_label.text


func _refresh() -> void:
	if not is_node_ready() or summary == null:
		return
	_title.text = title_format % summary.day
	_closed_note.text = never_opened_text
	_closed_note.visible = not summary.shop_opened
	for child: Node in _order_lines.get_children():
		_order_lines.remove_child(child)
		child.queue_free()
	_orders_header.text = "Orders: %d filled, %d failed" % [summary.orders_filled(), summary.orders_failed()]
	var walk_ins: int = 0
	var bought: Dictionary[StringName, int] = {}
	for event: ShopCustomer in summary.customers:
		if event.kind == ShopCustomer.Kind.ORDER:
			_order_lines.add_child(_order_line(event))
		else:
			walk_ins += 1
			if event.success:
				bought[event.recipe_id] = bought.get(event.recipe_id, 0) + 1
	if summary.shop_opened:
		_walk_ins_label.text = "Walk-ins served: %d of %d%s" % [summary.walk_ins_served(), walk_ins,
				(" (bought %s)" % _list_text(bought)) if not bought.is_empty() else ""]
	else:
		_walk_ins_label.text = "No walk-ins: the door stayed shut."
	_leftovers_label.text = ("Sent to the compost: %s" % _list_text(summary.leftovers)) \
			if not summary.leftovers.is_empty() else "Nothing left over for the compost."
	_obols_label.text = "+%d Obols" % summary.obols_earned
	_refresh_upgrade_lines()


## Drinks and garden lines, shown only when there is something to tell.
func _refresh_upgrade_lines() -> void:
	var drinks: int = 0
	for event: ShopCustomer in summary.customers:
		if event.drink_obols > 0:
			drinks += 1
	_drinks_label.visible = summary.drink_obols() > 0
	_drinks_label.text = drinks_format % [drinks, summary.drink_obols()]
	_garden_label.visible = not summary.garden_gained.is_empty()
	var used: int = 0
	for id: StringName in summary.garden_used:
		used += summary.garden_used[id]
	var parts: Array[String] = []
	for id: StringName in summary.garden_gained:
		parts.append("%s x%d" % [_ingredient_name(id), summary.garden_gained[id]])
	_garden_label.text = garden_format % [", ".join(parts), used]


func _order_line(event: ShopCustomer) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 12)
	var mark := CheckMark.new()
	mark.custom_minimum_size = Vector2(28, 28)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.ok = event.success
	line.add_child(mark)
	var label := Label.new()
	var wanted: String = "%s x%d" % [_recipe_name(event.recipe_id), event.quantity]
	if event.success:
		label.text = "%s collected %s: +%d Obols" % [event.customer_name, wanted, event.obols]
	else:
		label.text = "%s wanted %s: %d short" % [event.customer_name, wanted, event.missing]
	label.add_theme_font_size_override(&"font_size", line_font_size)
	label.add_theme_color_override(&"font_color", good_color if event.success else bad_color)
	line.add_child(label)
	return line


## "Plain Bun x2, Dream Cake x1" for recipe id -> count.
func _list_text(counts: Dictionary[StringName, int]) -> String:
	var parts: Array[String] = []
	for id: StringName in counts:
		parts.append("%s x%d" % [_recipe_name(id), counts[id]])
	return ", ".join(parts)


func _ingredient_name(id: StringName) -> String:
	for ingredient: IngredientData in book.ingredients:
		if ingredient.id == id:
			return ingredient.display_name
	return String(id).capitalize()


func _recipe_name(id: StringName) -> String:
	for recipe: RecipeData in book.recipes:
		if recipe.id == id:
			return recipe.display_name
	return String(id).capitalize()
