class_name RecipeRow
extends PanelContainer
## One recipe on the spell book's left page (PRD bake-plan-slots FR-2), drawn as a spell: the pastry icon, its name,
## each ingredient icon with what ONE pastry takes ("xN", red when the pantry left after the plan is short), the price
## of one pastry in Obols and how many more the pantry covers now. Greyed out when not even one more can be planned.
## Double click it, or drag it onto the right page or a slot, to plan one pastry. Hovering it (touch: pressing it)
## reports [signal hovered] so the pantry strip lights its ingredients. The row only reports; the panel asks the
## planner. Touch mode ([InputMode]): a tap plans one pastry, a long press shows the tooltip.

## Emitted on a double click (touch mode: a tap).
signal add_requested(recipe: RecipeData)
## Emitted when the player looks at the row (pointer over it, a touch, a drag): the panel clears its "new" mark.
signal looked_at(recipe: RecipeData)
## Emitted when the pointer enters (true) or leaves (false) the row; touch: on press and release.
signal hovered(recipe: RecipeData, on: bool)

## Drag payload kind for a recipe dragged from the list.
const DRAG_KIND := &"recipe"
## Block reason used when the shift is locked (already baked today).
const BLOCK_LOCKED := &"locked"
const ITEM_ICON_SCENE: PackedScene = preload("res://core/ui/item_icon.tscn")

## Palette colour of the count of an ingredient that is short.
@export var missing_colour: String = "Parasite red light"
## Ingredient tooltip line: have (after the plan), one pastry needs.
@export var ingredient_tip_format: String = "have %d, one pastry needs %d"
## Theme type variation of the entry, and of the entry under the pointer (an addable one).
@export var normal_variation: StringName = &"PanelPageRow"
@export var hover_variation: StringName = &"PanelPageRowSelected"
## How many more the pantry covers; %d is the count.
@export var makeable_format: String = "can make %d"
## Alpha of a row that cannot be added.
@export_range(0.1, 1.0) var blocked_alpha: float = 0.42
@export var slots_tooltip: String = "Every recipe slot is taken"
@export var ingredients_tooltip: String = "Missing ingredients"
@export var locked_tooltip: String = "Today's baking is done"
@export var addable_tooltip: String = "Double click, or drag it into the plan, to bake one more"
## The addable tooltip in touch mode.
@export var touch_addable_tooltip: String = "Tap, or drag it into the plan, to bake one more"

var recipe: RecipeData
## Ingredient id -> its icon ("xN" per pastry, red when the plan leaves too little).
var ingredient_icons: Dictionary[StringName, ItemIcon] = {}
## Why the recipe cannot be added (BakePlanner.BLOCK_* or [constant BLOCK_LOCKED]).
var block_reason: StringName = BakePlanner.BLOCK_NONE
## Pastries the pantry left after the plan covers (shown as "can make N").
var makeable: int = 0
## How much of the row is there while the page makes room for a recipe: 0 is not drawn and takes no pointer, 1 is plain.
## Kept apart from the grey-out, so a plan change in the middle never brings the row back.
var presence: float = 1.0:
	set(value):
		presence = value
		mouse_filter = Control.MOUSE_FILTER_PASS if presence >= 1.0 else Control.MOUSE_FILTER_IGNORE
		_apply_alpha()
var _gesture: TouchGesture

@onready var _icon: ItemIcon = %Icon
@onready var _name: Label = %Name
@onready var _ingredients_box: HFlowContainer = %Ingredients
@onready var _price: Label = %PriceLabel
@onready var _makeable: Label = %Makeable
@onready var _new_mark: Control = %NewMark


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(_on_pointer.bind(true))
	mouse_exited.connect(_on_pointer.bind(false))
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
	return block_reason != BakePlanner.BLOCK_NONE


## Re-reads [param planner] (read only): counts, colours, grey-out and tooltip.
## [param locked] greys the row whatever the planner says (shift already baked).
func refresh(planner: BakePlanner, locked: bool = false) -> void:
	if recipe == null or not is_node_ready() or planner == null:
		return
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for id: StringName in ingredient_icons:
		var left: int = planner.remaining_ingredient(id)
		var needed: int = need.get(id, 0)
		var icon: ItemIcon = ingredient_icons[id]
		icon.set_badge_text("x%d" % needed, ingredient_tip_format % [maxi(left, 0), needed])
		icon.badge().add_theme_color_override(&"font_color", Color.WHITE if left >= needed else PixelBatch.colour(missing_colour))
		icon.modulate = Color.WHITE if left >= needed else Color(1, 0.7, 0.7)
	makeable = planner.makeable(recipe)
	_makeable.text = makeable_format % makeable
	block_reason = BLOCK_LOCKED if locked else planner.block_reason(recipe)
	_apply_alpha()
	match block_reason:
		BakePlanner.BLOCK_SLOTS:
			tooltip_text = slots_tooltip
		BakePlanner.BLOCK_INGREDIENTS:
			tooltip_text = ingredients_tooltip
		BLOCK_LOCKED:
			tooltip_text = locked_tooltip
		_:
			tooltip_text = touch_addable_tooltip if InputMode.is_touch() else addable_tooltip
	mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if is_blocked() else Control.CURSOR_POINTING_HAND
	if is_blocked():
		_set_hover(false)


func _apply_alpha() -> void:
	modulate.a = (blocked_alpha if is_blocked() else 1.0) * presence


func _build() -> void:
	for child: Node in _ingredients_box.get_children():
		child.queue_free()
	ingredient_icons.clear()
	if recipe == null:
		return
	_icon.set_item(recipe)
	_name.text = recipe.display_name
	_price.text = str(recipe.walk_in_price)
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for part: IngredientAmount in recipe.ingredients:
		if part == null or part.ingredient == null or ingredient_icons.has(part.ingredient.id):
			continue
		var icon: ItemIcon = ITEM_ICON_SCENE.instantiate() as ItemIcon
		icon.icon_size = ItemIcon.IconSize.SMALL
		_ingredients_box.add_child(icon)
		icon.set_item(part.ingredient, need.get(part.ingredient.id, part.amount))
		ingredient_icons[part.ingredient.id] = icon


func _on_gui_input(event: InputEvent) -> void:
	if InputMode.is_touch():
		_on_touch_input(event)
		return
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.double_click and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		add_requested.emit(recipe)


## Touch mode: a press lights the strip, a tap (a release where the finger went down, no long press) plans one pastry.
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
		hovered.emit(recipe, true)
		return
	hovered.emit(recipe, false)
	var kind: TouchGesture.Kind = _gesture.release(click.position, now)
	if (kind == TouchGesture.Kind.TAP or kind == TouchGesture.Kind.DOUBLE_TAP) and not InputMode.gesture_consumed():
		accept_event()
		add_requested.emit(recipe)


func _on_pointer(inside: bool) -> void:
	_set_hover(inside)
	if inside:
		_emit_looked_at()
	if recipe != null and not InputMode.is_touch():
		hovered.emit(recipe, inside)


func _emit_looked_at() -> void:
	if recipe != null and is_new():
		looked_at.emit(recipe)


## A touch press that became a drag never releases on the row: clear its pantry highlight when the drag ends.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and recipe != null and InputMode.is_touch():
		hovered.emit(recipe, false)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if recipe == null or is_blocked():
		return null
	set_drag_preview(_make_preview())
	return {&"kind": DRAG_KIND, &"recipe": recipe}


## Highlights the entry under the pointer (only an addable one).
func _set_hover(on: bool) -> void:
	theme_type_variation = hover_variation if on and not is_blocked() else normal_variation


func _make_preview() -> Control:
	var preview: ItemIcon = ITEM_ICON_SCENE.instantiate() as ItemIcon
	preview.icon_size = ItemIcon.IconSize.MEDIUM
	preview.set_item(recipe)
	preview.modulate.a = 0.85
	return preview
