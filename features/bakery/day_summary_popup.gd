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
## Popularity line: {delta} the change with its sign, {value} the popularity now, {tier} its tier word.
@export var popularity_format: String = "Popularity: {delta} (now {value}, {tier})"
## Cafe line when the shop opened but no guest sat (no chairs, or nothing guests could order).
@export var no_cafe_walk_ins_text: String = "No cafe guests came."
## Garden line: what grew, compost used.
@export var garden_format: String = "The garden grew: %s (from %d compost)"
@export var good_color: Color = Color(0.75, 1.0, 0.7)
@export var bad_color: Color = Color(1.0, 0.62, 0.55)
@export var plain_color: Color = Color(1.0, 0.93, 0.8)

var summary: DaySummary = null

@onready var _title: Label = %Title
@onready var _closed_note: Label = %ClosedNote
@onready var _walk_ins_label: Label = %WalkInsLabel
@onready var _leftovers_label: Label = %LeftoversLabel
@onready var _obols_label: Label = %ObolsLabel
@onready var _popularity_label: Label = %PopularityLabel
@onready var _garden_label: Label = %GardenLabel


## Shows [param day_summary] and opens the popup.
func show_summary(day_summary: DaySummary) -> void:
	summary = day_summary
	open()


func popularity_text() -> String:
	return _popularity_label.text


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
	var guests: int = 0
	var bought: Dictionary[StringName, int] = {}
	for event: ShopCustomer in summary.customers:
		if event.kind == ShopCustomer.Kind.GUEST:
			guests += 1
			if event.success:
				bought[event.recipe_id] = bought.get(event.recipe_id, 0) + 1
	if summary.shop_opened and guests == 0:
		_walk_ins_label.text = no_cafe_walk_ins_text
	elif summary.shop_opened:
		_walk_ins_label.text = "Cafe guests: %d served, %d failed%s%s" % [summary.guests_served(),
				summary.guests_failed(), (" (bought %s)" % _list_text(bought)) if not bought.is_empty() else "",
				(", happy customers bonus +%d Obols" % summary.happy_bonus_obols()) \
						if summary.happy_bonus_obols() > 0 else ""]
	else:
		_walk_ins_label.text = "No guests: the shop never opened."
	_leftovers_label.text = ("Sent to the compost: %s" % _list_text(summary.leftovers)) \
			if not summary.leftovers.is_empty() else "Nothing left over for the compost."
	_obols_label.text = "+%d Obols" % summary.obols_earned
	var change: int = summary.popularity_change()
	_popularity_label.text = popularity_format.format({"delta": ("+%d" % change) if change >= 0 else str(change),
			"value": summary.popularity_after,
			"tier": Popularity.tier_name(Popularity.tier_for(summary.popularity_after))})
	_popularity_label.add_theme_color_override(&"font_color",
			good_color if change > 0 else (bad_color if change < 0 else plain_color))
	_refresh_garden_line()


## The garden line, shown only when there is something to tell.
func _refresh_garden_line() -> void:
	_garden_label.visible = not summary.garden_gained.is_empty()
	var used: int = 0
	for id: StringName in summary.garden_used:
		used += summary.garden_used[id]
	var parts: Array[String] = []
	for id: StringName in summary.garden_gained:
		parts.append("%s x%d" % [_ingredient_name(id), summary.garden_gained[id]])
	_garden_label.text = garden_format % [", ".join(parts), used]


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


## A recipe's name, or a drink's (cafe guests' drink bubbles share the bought list).
func _recipe_name(id: StringName) -> String:
	for recipe: RecipeData in book.recipes:
		if recipe.id == id:
			return recipe.display_name
	var drink: DrinkData = DayCycle.drink_menu().find(id)
	if drink != null:
		return drink.display_name
	return String(id).capitalize()
