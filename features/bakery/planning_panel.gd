class_name PlanningPanel
extends BakeryPanel
## The working table's planning screen (Night Shift SDD 11, 11.8b, 16.1, 16.3):
## recipe list, shift plan box, big night clock and the Pastry Time button.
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
@export var orders_hint_format: String = "This plan fills %d of today's %d orders"
@export var orders_hint_all_color: Color = Color(0.6, 1.0, 0.55)
@export var orders_hint_some_color: Color = Color(1.0, 0.85, 0.5)

## One row per recipe, in book order.
var rows: Array[RecipeRow] = []

var _planner: ShiftPlanner = null
var _locked: bool = false
var _pantry_empty: bool = true
var _areas: Dictionary[StringName, Control] = {}
var _appear_tween: Tween = null

@onready var _window: Control = %Window
@onready var _rows_box: VBoxContainer = %RecipeRows
@onready var _plan_box: PlanDropBox = %PlanBox
@onready var _lines_box: VBoxContainer = %PlanLines
@onready var _empty_hint: Label = %EmptyPlanHint
@onready var _clock: NightClock = %BigClock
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
	_clock.set_slots(_planner.used_slots(), _planner.total_slots())
	_pastry_button.disabled = _locked or _planner.is_empty()
	_lock_note.visible = _locked
	var orders: int = GameState.current_orders.size()
	_orders_hint.visible = not _locked and orders > 0
	if _orders_hint.visible:
		var filled: int = plan_fills_orders()
		_orders_hint.text = orders_hint_format % [filled, orders]
		_orders_hint.add_theme_color_override(&"font_color",
				orders_hint_all_color if filled == orders else orders_hint_some_color)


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
