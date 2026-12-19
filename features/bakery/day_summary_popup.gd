class_name DaySummaryPopup
extends BakeryPanel
## The wake-up summary (PRD bakery-day-loop FR-3): yesterday's guests served (cafe), leftovers sent to the compost, the Obols earned and the popularity change (PRD
## cafe-and-popularity FR-4, FR-5); with the Open Garden upgrade also the garden's morning harvest. View only; the
## kitchen shows it on waking and decides what closing it means.

## Recipe names.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
@export var title_format: String = "Good morning! Yesterday at the shop (day %d)"
## Shown when the shop never opened.
@export var never_opened_text: String = "The shop never opened yesterday."
@export var good_color: Color = Color(0.75, 1.0, 0.7)
@export var bad_color: Color = Color(1.0, 0.62, 0.55)
@export var plain_color: Color = Color(1.0, 0.93, 0.8)
## Short captions in front of the icon rows.
@export var compost_caption: String = "Compost:"
@export var garden_caption: String = "Garden:"
@export var popularity_caption: String = "Popularity"
## Edge of the check / cross marks.
@export var mark_size: float = 40.0

var summary: DaySummary = null

var _popularity_text: String = ""
var _garden_text: String = ""
var _obols_text: String = ""

@onready var _title: Label = %Title
@onready var _closed_note: Label = %ClosedNote
@onready var _guests_row: HFlowContainer = %GuestsRow
@onready var _bought_row: HFlowContainer = %BoughtRow
@onready var _leftovers_row: HFlowContainer = %LeftoversRow
@onready var _popularity_row: HFlowContainer = %PopularityRow
@onready var _garden_row: HFlowContainer = %GardenRow
@onready var _obols_label: Label = %ObolsLabel


## Shows [param day_summary] and opens the popup.
func show_summary(day_summary: DaySummary) -> void:
	summary = day_summary
	open()


## The popularity change as "+N" / "-N" (tests).
func popularity_text() -> String:
	return _popularity_text


## What the garden grew as "Name xN" parts, empty when the garden row is hidden (tests).
func garden_text() -> String:
	return _garden_text if _garden_row.visible else ""


func obols_text() -> String:
	return _obols_text


func _refresh() -> void:
	if not is_node_ready() or summary == null:
		return
	_title.text = title_format % summary.day
	_closed_note.text = never_opened_text
	_closed_note.visible = not summary.shop_opened
	var bought: Dictionary[StringName, int] = {}
	for event: ShopCustomer in summary.customers:
		if event.kind == ShopCustomer.Kind.GUEST and event.success:
			bought[event.recipe_id] = bought.get(event.recipe_id, 0) + 1
	# Guests: a tick with the served count, a cross with the failed count.
	_clear(_guests_row)
	_guests_row.visible = summary.shop_opened
	if summary.shop_opened:
		_add_mark(_guests_row, true, summary.guests_served())
		_add_mark(_guests_row, false, summary.guests_failed())
		if summary.happy_bonus_obols() > 0:
			_add_coin(_guests_row, "+%d" % summary.happy_bonus_obols(), good_color)
	_fill_icons(_bought_row, bought)
	_fill_icons(_leftovers_row, summary.leftovers)
	if _leftovers_row.visible:
		_leftovers_row.add_child(_text_label(compost_caption, plain_color))
		_leftovers_row.move_child(_leftovers_row.get_child(-1), 0)
	_obols_text = "+%d" % summary.obols_earned
	_obols_label.text = _obols_text
	var change: int = summary.popularity_change()
	_popularity_text = ("+%d" % change) if change >= 0 else str(change)
	_clear(_popularity_row)
	_add_text(_popularity_row, "%s %s  (%d, %s)" % [popularity_caption, _popularity_text, summary.popularity_after,
			Popularity.tier_name(Popularity.tier_for(summary.popularity_after))],
			good_color if change > 0 else (bad_color if change < 0 else plain_color))
	_refresh_garden_row()


## The garden row, shown only when there is something to tell: the ingredients that grew as icons with counts.
func _refresh_garden_row() -> void:
	_garden_row.visible = not summary.garden_gained.is_empty()
	var parts: Array[String] = []
	for id: StringName in summary.garden_gained:
		parts.append("%s x%d" % [_ingredient_name(id), summary.garden_gained[id]])
	_garden_text = ", ".join(parts)
	_clear(_garden_row)
	if _garden_row.visible:
		_garden_row.add_child(_text_label(garden_caption, plain_color))
	for id: StringName in summary.garden_gained:
		_add_item(_garden_row, _ingredient(id), summary.garden_gained[id])


## Shows each id's item (pastry or drink) with its count; hides the row when empty.
func _fill_icons(row: HFlowContainer, counts: Dictionary[StringName, int]) -> void:
	_clear(row)
	row.visible = not counts.is_empty()
	for id: StringName in counts:
		_add_item(row, _recipe_or_drink(id), counts[id])


func _clear(row: Control) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()


func _add_item(row: Control, item: Resource, amount: int) -> void:
	if item == null:
		return
	var icon: ItemIcon = preload("res://core/ui/item_icon.tscn").instantiate()
	icon.icon_size = ItemIcon.IconSize.MEDIUM
	icon.set_item(item, amount)
	row.add_child(icon)


func _add_mark(row: Control, ok: bool, amount: int) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	var mark := CheckMark.new()
	mark.ok = ok
	mark.custom_minimum_size = Vector2(mark_size, mark_size)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(mark)
	box.add_child(_text_label("x%d" % amount, good_color if ok else bad_color))
	row.add_child(box)


func _add_coin(row: Control, text: String, color: Color) -> void:
	var box := HBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	var coin := CoinIcon.new()
	coin.custom_minimum_size = Vector2(mark_size, mark_size)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(coin)
	box.add_child(_text_label(text, color))
	row.add_child(box)


func _add_text(row: Control, text: String, color: Color) -> void:
	row.add_child(_text_label(text, color))


func _text_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = TextStyle.label_type(TextStyle.Role.BUTTON)
	label.add_theme_color_override(&"font_color", color)
	return label


func _ingredient(id: StringName) -> IngredientData:
	for ingredient: IngredientData in book.ingredients:
		if ingredient.id == id:
			return ingredient
	return null


func _ingredient_name(id: StringName) -> String:
	var ingredient: IngredientData = _ingredient(id)
	return ingredient.display_name if ingredient != null else String(id).capitalize()


## A recipe, or a drink (cafe guests' drink bubbles share the bought list).
func _recipe_or_drink(id: StringName) -> Resource:
	for recipe: RecipeData in book.recipes:
		if recipe.id == id:
			return recipe
	return DayCycle.drink_menu().find(id)
