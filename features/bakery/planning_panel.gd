class_name PlanningPanel
extends BakeryPanel
## The cauldron's spell book: the night shift planning screen (Night Shift SDD 11, 11.8b, 16.1, 16.3), drawn as an
## open grimoire (PRD spell-book-planning): the left page lists the recipes as spells (paged when they overflow), the
## right page is "Tonight's incantation" with the plan box, the night slots as runes, the reserved ingredients, the
## orders hint and the Brew button (the old Pastry Time button: same node, same confirm popup flow).
## Colours, fonts and sizes live in the theme grimoire/grimoire_theme.tres and in the exports below.
## All plan changes (double click, drag in, X, drag out) go through one
## [ShiftPlanner], built from a snapshot of GameState.ingredients on [method open].
## Nothing in GameState changes until Pastry Time, which stores the plan in
## GameState.pending_shift and routes to the pastry time scene.
##
## Highlightable areas are registered by stable names (AREA_*) so a separate
## component (the onboarding tour) can find them through [method highlight_rect].

## Emitted when the open animation has finished.
signal appeared()
## Emitted right before routing to the pastry time scene.
signal shift_started(plan: ShiftPlan)

## Scene id of the rhythm scene (registered in SceneRouter by the pastry time feature).
const PASTRY_TIME_SCENE := &"pastry_time"
const ROW_SCENE: PackedScene = preload("res://features/bakery/recipe_row.tscn")
const LINE_SCENE: PackedScene = preload("res://features/bakery/plan_line.tscn")
## Stable names of the highlightable areas.
const AREA_RECIPE_LIST := &"recipe_list"
const AREA_PLAN := &"plan_area"
const AREA_PASTRY_TIME := &"pastry_time_button"

## Designer-ordered list of recipes to show.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Night configuration (total slots).
@export var night_config: NightConfig = preload("res://data/night_shift/night_config.tres")
## Seconds the open animation takes (fade and grow).
@export_range(0.0, 1.0, 0.01) var appear_time: float = 0.22
## Scale the panel grows from when it opens.
@export_range(0.5, 1.0, 0.01) var appear_from_scale: float = 0.94
## Plan hint (PRD bakery-day-loop FR-6): orders the plan fills, today's orders.
@export var orders_hint_format: String = "This incantation fills %d of today's %d orders"
@export var orders_hint_all_color: Color = Color(0.16, 0.42, 0.12)
@export var orders_hint_some_color: Color = Color(0.62, 0.3, 0.04)
## Reserved ingredients line; %s is the list ("Flour 2, Sugar 1").
@export var reserved_format: String = "Set aside: %s"
@export var reserved_empty_text: String = "Set aside: nothing yet"
## Plan box text while the plan is empty; and once today's baking is done (read-only book).
@export var empty_plan_text: String = "Drop spells here to weave them into tonight's baking"
@export var locked_plan_text: String = "The cauldron is cold: no more spells until tomorrow"

@export_group("Pages")
## Spells shown on the left page at once; more turn the page.
@export_range(1, 12) var recipes_per_page: int = 4
## Seconds a page turn takes (0: no animation).
@export_range(0.0, 2.0, 0.01) var page_turn_time: float = 0.32
## Page counter; %d is the page, %d the pages.
@export var page_label_format: String = "page %d of %d"
## Tint of the turning sheet at the end of its turn.
@export var page_turn_shade: Color = Color(0.78, 0.7, 0.58)
@export_group("")

## One row per recipe, in book order.
var rows: Array[RecipeRow] = []

var _planner: ShiftPlanner = null
var _locked: bool = false
var _pantry_empty: bool = true
var _areas: Dictionary[StringName, Control] = {}
var _appear_tween: Tween = null
var _turn_tween: Tween = null
var _page: int = 0
## Ingredient id -> display name, from the book's recipes (for the reserved line).
var _ingredient_names: Dictionary[StringName, String] = {}

@onready var _window: Control = %Window
@onready var _rows_box: VBoxContainer = %RecipeRows
@onready var _plan_box: PlanDropBox = %PlanBox
@onready var _lines_box: VBoxContainer = %PlanLines
@onready var _empty_hint: Label = %EmptyPlanHint
@onready var _runes: SlotRunes = %SlotRunes
@onready var _reserved_label: Label = %ReservedLabel
@onready var _spoil_note: Label = %SpoilNote
@onready var _recipe_page: Control = %RecipeSection
@onready var _subtitle: Label = %Subtitle
@onready var _page_nav: Control = %PageNav
@onready var _page_label: Label = %PageLabel
@onready var _prev_page: Button = %PrevPageButton
@onready var _next_page: Button = %NextPageButton
@onready var _turn_sheet: Control = %TurnSheet
@onready var _pastry_button: Button = %PastryTimeButton
@onready var _lock_note: Label = %LockNote
@onready var _orders_hint: Label = %OrdersHint
@onready var _confirm: Control = %ConfirmPopup
@onready var _confirm_back: Button = %ConfirmBackButton
@onready var _confirm_start: Button = %ConfirmStartButton


func _ready() -> void:
	_planner = _new_planner({})
	for recipe: RecipeData in book.recipes:
		var row: RecipeRow = ROW_SCENE.instantiate() as RecipeRow
		row.set_recipe(recipe)
		row.add_requested.connect(add_recipe)
		_rows_box.add_child(row)
		rows.append(row)
		for part: IngredientAmount in recipe.ingredients:
			if part != null and part.ingredient != null:
				_ingredient_names[part.ingredient.id] = part.ingredient.display_name
	_prev_page.pressed.connect(turn_page.bind(-1))
	_next_page.pressed.connect(turn_page.bind(1))
	_turn_sheet.hide()
	_show_page()
	_plan_box.recipe_dropped.connect(add_recipe)
	_pastry_button.pressed.connect(press_pastry_time)
	_confirm_back.pressed.connect(confirm_back)
	_confirm_start.pressed.connect(confirm_start)
	_window.resized.connect(func() -> void: _window.pivot_offset = _window.size * 0.5)
	_confirm.hide()
	_areas[AREA_RECIPE_LIST] = %RecipeSection
	_areas[AREA_PLAN] = %PlanArea
	_areas[AREA_PASTRY_TIME] = _pastry_button
	super._ready()


## Opens the screen with an empty plan over a fresh snapshot of the pantry.
func open() -> void:
	_locked = GameState.shift_locked
	_pantry_empty = true
	for id: StringName in GameState.ingredients:
		if GameState.ingredients[id] > 0:
			_pantry_empty = false
	_planner = _new_planner(GameState.ingredients)
	_confirm.hide()
	_page = 0
	_show_page()
	super.open()
	_play_appear()


## Closing discards the plan; nothing is consumed (SDD 11.5).
func close() -> void:
	_confirm.hide()
	_planner.clear()
	super.close()


#region Test-facing API (also used by the tour, read only)
## The planner behind the screen (read it; change the plan through the methods below).
func planner() -> ShiftPlanner:
	return _planner


## Adds one batch of [param recipe] (the path double click and drag share). False when it does not fit.
func add_recipe(recipe: RecipeData) -> bool:
	if _locked or recipe == null:
		return false
	return _planner.add(recipe)


## Removes batch [param index] (the path X and drag-out share).
func remove_batch(index: int) -> void:
	if not _locked:
		_planner.remove_at(index)


## Same as clicking Pastry Time: starts the shift, or shows the confirm popup when
## more could still be added (SDD 16.3). Does nothing while disabled.
func press_pastry_time() -> void:
	if _pastry_button.disabled:
		return
	if _planner.could_add_more():
		_confirm.show()
		_confirm_back.grab_focus()
	else:
		start_shift()


## The popup's "back to planning" button: the plan stays as it was.
func confirm_back() -> void:
	_confirm.hide()


## The popup's "start anyway" button.
func confirm_start() -> void:
	_confirm.hide()
	start_shift()


func is_confirm_open() -> bool:
	return _confirm.visible


## Stores the plan (ingredients still in the pantry) and routes to pastry time.
func start_shift() -> void:
	if _locked or _planner.is_empty():
		return
	var plan: ShiftPlan = _planner.plan()
	GameState.pending_shift = plan
	shift_started.emit(plan)
	SceneRouter.goto(PASTRY_TIME_SCENE)


func is_locked() -> bool:
	return _locked


## True when the pantry snapshot taken on open had no ingredient at all (SDD 16.1).
func is_pantry_empty() -> bool:
	return _pantry_empty


## True when at least one recipe could be added right now.
func has_addable_recipe() -> bool:
	return not _locked and _planner.could_add_more()


## Pastries of [param recipe_id] ordered today (all orders summed).
func ordered_today(recipe_id: StringName) -> int:
	var total: int = 0
	for order: CustomerOrder in GameState.current_orders:
		if order.recipe_id() == recipe_id:
			total += order.quantity
	return total


## How many of today's orders the current plan would fill (PRD bakery-day-loop FR-6): pastries already in stock
## plus each planned batch at its base yield and the bakery upgrades' extra pastries (the grade's bonus pastries come
## on top), by the shop's order rule.
func plan_fills_orders() -> int:
	var stock: Dictionary[StringName, int] = {}
	for id: StringName in GameState.crafted_goods:
		stock[id] = GameState.crafted_goods[id]
	var extra: int = maxi(BakeryModifiers.current().extra_yield_per_batch, 0)
	for recipe: RecipeData in _planner.batches():
		stock[recipe.id] = stock.get(recipe.id, 0) + recipe.base_yield + extra
	return DayCycle.orders_filled_by(stock)


func orders_hint_text() -> String:
	return _orders_hint.text if _orders_hint.visible else ""


func get_row(recipe_id: StringName) -> RecipeRow:
	for row: RecipeRow in rows:
		if row.recipe.id == recipe_id:
			return row
	return null


func plan_lines() -> Array[PlanLine]:
	var lines: Array[PlanLine] = []
	for child: Node in _lines_box.get_children():
		if child is PlanLine:
			lines.append(child as PlanLine)
	return lines


func is_pastry_time_enabled() -> bool:
	return not _pastry_button.disabled


## Pages of spells on the left page.
func page_count() -> int:
	return maxi(1, ceili(float(rows.size()) / float(maxi(recipes_per_page, 1))))


## The left page shown (0-based).
func current_page() -> int:
	return _page


## Turns the spell pages by [param step] (+1 next, -1 previous), clamped; plays the page turn.
func turn_page(step: int) -> void:
	var target: int = clampi(_page + step, 0, page_count() - 1)
	if target == _page:
		return
	_page = target
	_show_page()
	_play_page_turn(step)


## Names of the areas a tour can highlight.
func area_names() -> Array[StringName]:
	var names: Array[StringName] = []
	names.assign(_areas.keys())
	return names


## Screen rectangle of the area called [param area_name] (empty when unknown).
func highlight_rect(area_name: StringName) -> Rect2:
	var area: Control = _areas.get(area_name) as Control
	if area == null:
		return Rect2()
	return area.get_global_rect()
#endregion


## Drops of a plan line anywhere outside the plan box land here: remove it.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get(&"kind") == PlanLine.DRAG_KIND


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	remove_batch(int((data as Dictionary).get(&"index", -1)))


func _refresh() -> void:
	if not is_node_ready() or _planner == null:
		return
	for row: RecipeRow in rows:
		row.refresh(_planner, _locked)
		row.set_ordered(ordered_today(row.recipe.id))
	for child: Node in _lines_box.get_children():
		_lines_box.remove_child(child)
		child.queue_free()
	var batches: Array[RecipeData] = _planner.batches()
	for i: int in batches.size():
		var line: PlanLine = LINE_SCENE.instantiate() as PlanLine
		line.setup(batches[i], i, _planner.total_slots())
		line.remove_requested.connect(remove_batch)
		_lines_box.add_child(line)
	_empty_hint.visible = batches.is_empty()
	_empty_hint.text = locked_plan_text if _locked else empty_plan_text
	_spoil_note.visible = not _locked
	_subtitle.visible = not _locked
	_runes.set_slots(_planner.used_slots(), _planner.total_slots())
	_reserved_label.visible = not _locked
	_reserved_label.text = _reserved_text()
	_pastry_button.disabled = _locked or _planner.is_empty()
	_lock_note.visible = _locked
	var orders: int = GameState.current_orders.size()
	_orders_hint.visible = not _locked and orders > 0
	if _orders_hint.visible:
		var filled: int = plan_fills_orders()
		_orders_hint.text = orders_hint_format % [filled, orders]
		_orders_hint.add_theme_color_override(&"font_color",
				orders_hint_all_color if filled == orders else orders_hint_some_color)


## "Set aside: Flour 2, Sugar 1" for the plan's reserved ingredients, in book order.
func _reserved_text() -> String:
	var reserved: Dictionary[StringName, int] = _planner.reserved_ingredients()
	var parts: PackedStringArray = []
	for id: StringName in _ingredient_names:
		if reserved.get(id, 0) > 0:
			parts.append("%s %d" % [_ingredient_names[id], reserved[id]])
	for id: StringName in reserved:
		if not _ingredient_names.has(id) and reserved[id] > 0:
			parts.append("%s %d" % [id, reserved[id]])
	return reserved_empty_text if parts.is_empty() else reserved_format % ", ".join(parts)


## Shows the rows of the current page and the page arrows (only when the spells overflow one page).
func _show_page() -> void:
	var per_page: int = maxi(recipes_per_page, 1)
	_page = clampi(_page, 0, page_count() - 1)
	for i: int in rows.size():
		rows[i].visible = floori(float(i) / float(per_page)) == _page
	_page_nav.visible = page_count() > 1
	_page_label.text = page_label_format % [_page + 1, page_count()]
	_prev_page.disabled = _page == 0
	_next_page.disabled = _page >= page_count() - 1


## A blank sheet over the spell page folds away toward the spine (next) or the outer edge (previous).
func _play_page_turn(step: int) -> void:
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	if page_turn_time <= 0.0 or not is_visible_in_tree():
		_turn_sheet.hide()
		return
	_turn_sheet.global_position = _recipe_page.global_position
	_turn_sheet.size = _recipe_page.size
	_turn_sheet.pivot_offset = Vector2(_recipe_page.size.x if step > 0 else 0.0, _recipe_page.size.y * 0.5)
	_turn_sheet.scale = Vector2.ONE
	_turn_sheet.modulate = Color.WHITE
	_turn_sheet.show()
	_turn_tween = create_tween().set_parallel(true)
	_turn_tween.tween_property(_turn_sheet, "scale:x", 0.0, page_turn_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_turn_tween.tween_property(_turn_sheet, "modulate", page_turn_shade, page_turn_time)
	_turn_tween.chain().tween_callback(_turn_sheet.hide)


func _new_planner(inventory: Dictionary) -> ShiftPlanner:
	if _planner != null and _planner.changed.is_connected(_refresh):
		_planner.changed.disconnect(_refresh)
	var fresh := ShiftPlanner.new(book.recipes, inventory, night_config.total_slots)
	fresh.changed.connect(_refresh)
	return fresh


func _play_appear() -> void:
	if _appear_tween != null and _appear_tween.is_valid():
		_appear_tween.kill()
	if appear_time <= 0.0:
		_window.modulate.a = 1.0
		_window.scale = Vector2.ONE
		appeared.emit.call_deferred()
		return
	_window.modulate.a = 0.0
	_window.scale = Vector2.ONE * appear_from_scale
	_appear_tween = create_tween().set_parallel(true)
	_appear_tween.tween_property(_window, "modulate:a", 1.0, appear_time)
	_appear_tween.tween_property(_window, "scale", Vector2.ONE, appear_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_appear_tween.chain().tween_callback(appeared.emit)
