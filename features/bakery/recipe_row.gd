class_name RecipeRow
extends PanelContainer
## One recipe in the planning panel's list (Night Shift SDD 11.2), drawn as a spell in the grimoire (PRD
## spell-book-planning FR-3): illustration, name as the spell title, each ingredient in ink as "left/need" (left =
## after the plan's reservations), base yield, the slot cost as a mini night clock (matching the rune clock).
## Double click or drag it to the plan box to add a batch. The row only reports; the panel asks the planner.
## Greyed out with a tooltip when the planner says the recipe cannot be added.
## Touch mode ([InputMode]): a tap adds a batch (no double tap needed), a long press shows the tooltip.

## Emitted on a double click (touch mode: a tap).
signal add_requested(recipe: RecipeData)
## Emitted when the player looks at the row (pointer over it, a touch, a drag): the panel clears its "new" mark.
signal looked_at(recipe: RecipeData)

## Drag payload kind for a recipe dragged from the list.
const DRAG_KIND := &"recipe"
## Block reason used when the shift is locked (already baked tonight).
const BLOCK_LOCKED := &"locked"
const ITEM_ICON_SCENE: PackedScene = preload("res://core/ui/item_icon.tscn")

## Ink colour of an ingredient there is enough of.
@export var have_color: Color = Color(0.18, 0.36, 0.14)
## Ink colour of an ingredient that is short.
@export var missing_color: Color = Color(0.68, 0.1, 0.06)
## Ingredient badge: first %d is what is left after tonight's plan, second the amount one batch needs.
@export var ingredient_badge_format: String = "%d/%d"
## Ingredient tooltip line: have, need.
@export var ingredient_tip_format: String = "have %d, need %d"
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
## The addable tooltip in touch mode.
@export var touch_addable_tooltip: String = "Tap, or drag it onto tonight's incantation, to add a batch"

var recipe: RecipeData
## Ingredient id -> its icon (the "left/need" badge, red when the plan leaves too little).
var ingredient_icons: Dictionary[StringName, ItemIcon] = {}
## Why the recipe cannot be added (ShiftPlanner.BLOCK_* or [constant BLOCK_LOCKED]).
var block_reason: StringName = ShiftPlanner.BLOCK_NONE
var _gesture: TouchGesture

@onready var _icon: ItemIcon = %Icon
@onready var _ingredients_box: HFlowContainer = %Ingredients
@onready var _clock: NightClock = %MiniClock
@onready var _new_mark: Control = %NewMark


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_set_hover.bind(true))
	mouse_entered.connect(_emit_looked_at)
	mouse_exited.connect(_set_hover.bind(false))
	_build()


## Shows [param new_recipe]; can be called before or after the row is in the tree.
func set_recipe(new_recipe: RecipeData) -> void:
	recipe = new_recipe
	if is_node_ready():
		_build()


## Shows or hides the "new" mark of a recipe that just appeared in the book (PRD ingredient-discovery).
func set_new(on: bool) -> void:
	_new_mark.visible = on


func is_new() -> bool:
	return _new_mark.visible


func is_blocked() -> bool:
	return block_reason != ShiftPlanner.BLOCK_NONE


## Re-reads [param planner] (read only): counts, colours, grey-out and tooltip.
## [param locked] greys the row whatever the planner says (shift already baked).
func refresh(planner: ShiftPlanner, locked: bool = false) -> void:
	if recipe == null or not is_node_ready() or planner == null:
		return
	_clock.set_slots(recipe.slot_cost, planner.total_slots())
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for id: StringName in ingredient_icons:
		var left: int = planner.remaining_ingredient(id)
		var needed: int = need.get(id, 0)
		var icon: ItemIcon = ingredient_icons[id]
		icon.set_badge_text(ingredient_badge_format % [left, needed], ingredient_tip_format % [left, needed])
		icon.badge().add_theme_color_override(&"font_color", Color.WHITE if left >= needed else missing_color)
		icon.modulate = Color.WHITE if left >= needed else Color(1, 0.75, 0.75)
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
	ingredient_icons.clear()
	if recipe == null:
		return
	_icon.set_item(recipe, recipe.base_yield)
	_clock.set_slots(recipe.slot_cost, _clock.total_slots)
	_clock.tooltip_text = cost_one_text if recipe.slot_cost == 1 else cost_many_format % recipe.slot_cost
	for part: IngredientAmount in recipe.ingredients:
		if part == null or part.ingredient == null or ingredient_icons.has(part.ingredient.id):
			continue
		var icon: ItemIcon = ITEM_ICON_SCENE.instantiate() as ItemIcon
		icon.icon_size = ItemIcon.IconSize.MEDIUM
		_ingredients_box.add_child(icon)
		icon.set_item(part.ingredient, GameState.amounts_to_bundle(recipe.ingredients).get(part.ingredient.id, part.amount))
		ingredient_icons[part.ingredient.id] = icon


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
		_emit_looked_at()
		return
	var kind: TouchGesture.Kind = _gesture.release(click.position, now)
	if (kind == TouchGesture.Kind.TAP or kind == TouchGesture.Kind.DOUBLE_TAP) and not InputMode.gesture_consumed():
		accept_event()
		add_requested.emit(recipe)


func _emit_looked_at() -> void:
	if recipe != null and is_new():
		looked_at.emit(recipe)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if recipe == null or is_blocked():
		return null
	set_drag_preview(_make_preview())
	return {&"kind": DRAG_KIND, &"recipe": recipe}


## Highlights the entry under the pointer (only an addable one).
func _set_hover(hovered: bool) -> void:
	theme_type_variation = hover_variation if hovered and not is_blocked() else normal_variation


func _make_preview() -> Control:
	var preview: ItemIcon = ITEM_ICON_SCENE.instantiate() as ItemIcon
	preview.icon_size = ItemIcon.IconSize.MEDIUM
	preview.set_item(recipe)
	preview.modulate.a = 0.85
	return preview
