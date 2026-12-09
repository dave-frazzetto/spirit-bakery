class_name RecipeRow
extends PanelContainer
## One recipe in the planning panel's list (Night Shift SDD 11.2), drawn as a spell in the grimoire (PRD
## spell-book-planning FR-3): illustration, name as the spell title, each ingredient in ink as "left/need" (left =
## after the plan's reservations), base yield, the slot cost as a mini night clock (matching the rune clock) and the "ordered: N" bookmark ribbon.
## Next to the name 1 to 3 coin pips show the recipe's cost tier; when it is above today's popularity tier a muted
## note says cafe guests won't order it yet (PRD cafe-and-popularity FR-8).
## Double click or drag it to the plan box to add a batch. The row only reports; the panel asks the planner.
## Greyed out with a tooltip when the planner says the recipe cannot be added.
## Touch mode ([InputMode]): a tap adds a batch (no double tap needed), a long press shows the tooltip.

## Emitted on a double click (touch mode: a tap).
signal add_requested(recipe: RecipeData)

## Drag payload kind for a recipe dragged from the list.
const DRAG_KIND := &"recipe"
## Block reason used when the shift is locked (already baked tonight).
const BLOCK_LOCKED := &"locked"

## Ink colour of an ingredient there is enough of.
@export var have_color: Color = Color(0.18, 0.36, 0.14)
## Ink colour of an ingredient that is short.
@export var missing_color: Color = Color(0.68, 0.1, 0.06)
## Font size of the ingredient lines.
@export_range(8, 64) var ingredient_font_size: int = 20
## Theme type variation of the entry, and of the entry under the pointer (an addable one).
@export var normal_variation: StringName = &"GrimoireSpell"
@export var hover_variation: StringName = &"GrimoireSpellHover"
## Yield line; %d is the base yield.
@export var yield_format: String = "yields %d pastries"
## Slot-cost caption under the mini clock: one slot, several (%d).
@export var cost_one_text: String = "1 night slot"
@export var cost_many_format: String = "%d night slots"
## Alpha of a row that cannot be added.
@export_range(0.1, 1.0) var blocked_alpha: float = 0.42
@export var slots_tooltip: String = "Not enough night slots"
@export var ingredients_tooltip: String = "Missing ingredients"
@export var locked_tooltip: String = "Today's baking is done"
@export var addable_tooltip: String = "Double click, or drag it onto tonight's incantation, to add a batch"
## Text of the badge for a recipe ordered today; %d is the pastries ordered.
@export var ordered_format: String = "ordered: %d"
## Note under a recipe above today's popularity tier; {tier} is the recipe's cost tier word.
@export var tier_note_format: String = "Cafe guests won't order this until popularity is {tier}."
## Tooltip of the coin pips; {tier} is the recipe's cost tier word.
@export var cost_tier_tooltip: String = "Cost tier: {tier}"
## Colours of a coin pip of the tier.
@export var pip_color: Color = Color(0.98, 0.8, 0.3)
@export var pip_rim_color: Color = Color(0.62, 0.42, 0.12)
## Colour of a coin pip that is not part of the tier.
@export var empty_pip_color: Color = Color(0.82, 0.74, 0.6, 0.55)
## Rim colour of a coin pip that is not part of the tier.
@export var empty_pip_rim_color: Color = Color(0.6, 0.5, 0.38, 0.55)
## The addable tooltip in touch mode.
@export var touch_addable_tooltip: String = "Tap, or drag it onto tonight's incantation, to add a batch"

var recipe: RecipeData
## Ingredient id -> the label showing "left/need" for it.
var ingredient_labels: Dictionary[StringName, Label] = {}
## Why the recipe cannot be added (ShiftPlanner.BLOCK_* or [constant BLOCK_LOCKED]).
var block_reason: StringName = ShiftPlanner.BLOCK_NONE
var _gesture: TouchGesture

@onready var _icon: ArtView = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _ordered_ribbon: Control = %OrderedRibbon
@onready var _ordered_badge: Label = %OrderedBadge
@onready var _ingredients_box: HFlowContainer = %Ingredients
@onready var _yield_label: Label = %YieldLabel
@onready var _clock: NightClock = %MiniClock
@onready var _cost_label: Label = %CostLabel
@onready var _cost_pips: HBoxContainer = %CostPips
@onready var _tier_note: Label = %TierNote


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	_build()


## Shows [param new_recipe]; can be called before or after the row is in the tree.
func set_recipe(new_recipe: RecipeData) -> void:
	recipe = new_recipe
	if is_node_ready():
		_build()


## Shows the "ordered: N" badge (PRD bakery-day-loop FR-6) for [param pastries] ordered today; 0 hides it.
func set_ordered(pastries: int) -> void:
	_ordered_badge.text = ordered_format % pastries
	_ordered_ribbon.visible = pastries > 0


## The popularity tier note, or "" when hidden.
func tier_note_text() -> String:
	return _tier_note.text if _tier_note.visible else ""


## The badge text, or "" when hidden (read by tests).
func ordered_text() -> String:
	return _ordered_badge.text if _ordered_ribbon.visible else ""


func is_blocked() -> bool:
	return block_reason != ShiftPlanner.BLOCK_NONE


## Re-reads [param planner] (read only): counts, colours, grey-out and tooltip.
## [param locked] greys the row whatever the planner says (shift already baked).
func refresh(planner: ShiftPlanner, locked: bool = false) -> void:
	if recipe == null or not is_node_ready() or planner == null:
		return
	_clock.set_slots(recipe.slot_cost, planner.total_slots())
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for id: StringName in ingredient_labels:
		var left: int = planner.remaining_ingredient(id)
		var label: Label = ingredient_labels[id]
		label.text = "%s %d/%d" % [_ingredient_name(id), left, need.get(id, 0)]
		label.add_theme_color_override(&"font_color", have_color if left >= need.get(id, 0) else missing_color)
	_refresh_tier_note()
	block_reason = BLOCK_LOCKED if locked else planner.block_reason(recipe)
	modulate.a = blocked_alpha if is_blocked() else 1.0
	match block_reason:
		ShiftPlanner.BLOCK_SLOTS:
			tooltip_text = slots_tooltip
		ShiftPlanner.BLOCK_INGREDIENTS:
			tooltip_text = ingredients_tooltip
		BLOCK_LOCKED:
			tooltip_text = locked_tooltip
		_:
			tooltip_text = touch_addable_tooltip if InputMode.is_touch() else addable_tooltip
	mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if is_blocked() else Control.CURSOR_POINTING_HAND
	if is_blocked():
		_set_hover(false)


func _build() -> void:
	for child: Node in _ingredients_box.get_children():
		child.queue_free()
	ingredient_labels.clear()
	if recipe == null:
		return
	_icon.color = recipe.placeholder_color
	_icon.texture = recipe.icon
	_icon.label_text = ""
	_name_label.text = recipe.display_name
	_yield_label.text = yield_format % recipe.base_yield
	_clock.set_slots(recipe.slot_cost, _clock.total_slots)
	_cost_label.text = cost_one_text if recipe.slot_cost == 1 else cost_many_format % recipe.slot_cost
	_build_cost_pips()
	_refresh_tier_note()
	for part: IngredientAmount in recipe.ingredients:
		if part == null or part.ingredient == null or ingredient_labels.has(part.ingredient.id):
			continue
		var label := Label.new()
		label.theme_type_variation = &"GrimoireInk"
		label.add_theme_font_size_override(&"font_size", ingredient_font_size)
		_ingredients_box.add_child(label)
		ingredient_labels[part.ingredient.id] = label


## One filled coin pip per cost tier step (low 1, mid 2, high 3), the rest faded.
func _build_cost_pips() -> void:
	var filled: int = Popularity.recipe_tier(recipe) + 1
	var pips: Array[Node] = _cost_pips.get_children()
	for i: int in pips.size():
		var pip: CoinIcon = pips[i] as CoinIcon
		if pip == null:
			continue
		pip.coin_color = pip_color if i < filled else empty_pip_color
		pip.rim_color = pip_rim_color if i < filled else empty_pip_rim_color
	_cost_pips.tooltip_text = cost_tier_tooltip.format({"tier": Popularity.tier_name(Popularity.recipe_tier(recipe))})


## Shows the note when the recipe's cost tier is above today's popularity tier.
func _refresh_tier_note() -> void:
	var recipe_tier: Popularity.Tier = Popularity.recipe_tier(recipe)
	_tier_note.visible = recipe_tier > Popularity.tier()
	_tier_note.text = tier_note_format.format({"tier": Popularity.tier_name(recipe_tier)})


func _ingredient_name(id: StringName) -> String:
	for part: IngredientAmount in recipe.ingredients:
		if part != null and part.ingredient != null and part.ingredient.id == id:
			return part.ingredient.display_name
	return String(id)


func _on_gui_input(event: InputEvent) -> void:
	if InputMode.is_touch():
		_on_touch_input(event)
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.double_click and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		add_requested.emit(recipe)


## Touch mode: a tap (a release where the finger went down, no long press) adds a batch.
func _on_touch_input(event: InputEvent) -> void:
	if _gesture == null:
		_gesture = TouchGesture.from_settings(InputMode.settings)
	var now: float = Time.get_ticks_msec() / 1000.0
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null:
		_gesture.move(motion.position, now)
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if click.pressed:
		_gesture.press(click.position, now)
		return
	var kind: TouchGesture.Kind = _gesture.release(click.position, now)
	if (kind == TouchGesture.Kind.TAP or kind == TouchGesture.Kind.DOUBLE_TAP) and not InputMode.gesture_consumed():
		accept_event()
		add_requested.emit(recipe)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if recipe == null or is_blocked():
		return null
	set_drag_preview(_make_preview())
	return {&"kind": DRAG_KIND, &"recipe": recipe}


## Highlights the entry under the pointer (only an addable one).
func _set_hover(hovered: bool) -> void:
	theme_type_variation = hover_variation if hovered and not is_blocked() else normal_variation


func _make_preview() -> Control:
	var preview := PanelContainer.new()
	preview.add_theme_stylebox_override(&"panel", get_theme_stylebox(&"panel", &"GrimoireBatch"))
	var label := Label.new()
	label.text = "  %s  " % recipe.display_name
	label.add_theme_font_override(&"font", get_theme_font(&"font", &"GrimoireSpellName"))
	label.add_theme_color_override(&"font_color", get_theme_color(&"font_color", &"GrimoireSpellName"))
	label.add_theme_font_size_override(&"font_size", 26)
	preview.add_child(label)
	preview.modulate.a = 0.85
	return preview
