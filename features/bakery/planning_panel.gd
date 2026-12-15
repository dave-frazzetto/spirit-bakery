class_name PlanningPanel
extends BakeryPanel
## The cauldron's spell book (PRD spell-book-planning, ADR bakery-book-overlay-with-sections-and-a-stage): one
## full-screen overlay opened from the cauldron, hot or cold. On the left a single tall grimoire page that pages
## through the whole book; on the right a stage drawn "in the world" for the section shown. Three bookmark ribbons
## jump to a section, the arrows page through every section in turn (each move plays the page turn), and the book
## always opens on the first recipe page.
##
## - Recipes: the recipe rows as spells (paged); the stage is the cauldron inside the ring of night-slot runes with
##   "Tonight's incantation" under it (plan lines, reserved ingredients, orders hint, Brew and its confirm popup).
##   Night Shift SDD 11, 11.8b, 16.1, 16.3. All plan changes (click, drag in, X, drag out) go through one
##   [ShiftPlanner], built from a snapshot of GameState.ingredients on [method open]. Nothing in GameState changes
##   until Brew, which stores the plan in GameState.pending_shift and routes to the pastry time scene. Cold cauldron
##   (GameState.shift_locked): read only, the cauldron drawn cold, Brew disabled.
## - Upgrades ([UpgradesBook] on the page, [UpgradesStage] on the stage): buy bakery upgrades with Obols.
## - Familiars ([FamiliarsBook], [FamiliarStage]): the familiar medallions and the selected one's stars or altar.
## - Hexes ([HexesBook], [HexesStage]; PRD hexed-cards): hex one copy of a deck card for good with Obols, a confirm
##   popup first. Open while the cauldron is cold too: only the Recipes section is read only then.
##
## Colours, fonts and sizes live in the theme grimoire/grimoire_theme.tres and in the exports below.
## Highlightable areas are registered by stable names (AREA_*) so a separate component (the onboarding tour) can
## find them through [method highlight_rect].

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
## The book's sections, in page order.
const SECTION_RECIPES := 0
const SECTION_UPGRADES := 1
const SECTION_FAMILIARS := 2
const SECTION_HEXES := 3
const SECTION_COUNT := 4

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
@export var orders_hint_all_color: Color = Color(0.62, 0.95, 0.5)
@export var orders_hint_some_color: Color = Color(1.0, 0.72, 0.32)
## Reserved ingredients line; %s is the list ("Flour 2, Sugar 1").
@export var reserved_format: String = "Set aside: %s"
@export var reserved_empty_text: String = "Set aside: nothing yet"
## Plan box text while the plan is empty; and once today's baking is done (read-only book).
@export var empty_plan_text: String = "Drop spells here or into the cauldron to weave them into tonight's baking"
@export var locked_plan_text: String = "The cauldron is cold: no more spells until tomorrow"
## Size of the cauldron inside the rune ring, as a fraction of the ring's box (the ring grows with the free room).
@export_range(0.2, 0.9, 0.01) var cauldron_fraction: float = 0.56
## Count under the rune ring; %d used, %d total.
@export var slots_format: String = "Night slots %d/%d"

@export_group("Sections")
## Page title of each section (Recipes, Upgrades, Familiars).
@export var section_titles: PackedStringArray = ["Book of Hearth Spells", "Renovations", "Familiars", "Hexes"]
## Short section names, for the page label.
@export var section_names: PackedStringArray = ["Recipes", "Upgrades", "Familiars", "Hexes"]
## Page label; %s is the section name, %d the page in the section, %d the section's pages.
@export var page_label_format: String = "%s %d/%d"
## Width of the ribbon of the section shown, and of the others.
@export_range(80.0, 400.0, 1.0) var active_tab_width: float = 172.0
@export_range(80.0, 400.0, 1.0) var inactive_tab_width: float = 150.0
## Tint of the ribbons of the sections not shown.
@export var inactive_tab_tint: Color = Color(0.78, 0.74, 0.7)
@export_group("")

@export_group("Pages")
## Spells shown on the page at once; more turn the page.
@export_range(1, 12) var recipes_per_page: int = 4
## Seconds a page turn takes (0: no animation).
@export_range(0.0, 2.0, 0.01) var page_turn_time: float = 0.32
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
var _section: int = SECTION_RECIPES
## Page shown inside the current section (0-based).
var _section_page: int = 0
## Ingredient id -> display name, from the book's recipes (for the reserved line).
var _ingredient_names: Dictionary[StringName, String] = {}
var _tab_ribbons: Array[Control] = []
var _tab_buttons: Array[Button] = []

@onready var _window: Control = %Window
@onready var _book_page: Control = %BookPage
@onready var _page_title: Label = %PageTitle
@onready var _rows_box: VBoxContainer = %RecipeRows
@onready var _recipe_section: Control = %RecipeSection
@onready var _subtitle: Label = %Subtitle
@onready var _upgrades_book: UpgradesBook = %UpgradesBook
@onready var _familiars_book: FamiliarsBook = %FamiliarsBook
@onready var _hexes_book: HexesBook = %HexesBook
@onready var _hexes_stage: HexesStage = %HexesStage
@onready var _hex_confirm: Control = %HexConfirmPopup
@onready var _hex_confirm_message: Label = %HexConfirmMessage
@onready var _hex_confirm_back: Button = %HexConfirmBackButton
@onready var _hex_confirm_yes: Button = %HexConfirmYesButton
@onready var _page_label: Label = %PageLabel
@onready var _prev_page: Button = %PrevPageButton
@onready var _next_page: Button = %NextPageButton
@onready var _turn_sheet: Control = %TurnSheet
@onready var _backdrop: StageBackdrop = %StageBackdrop
@onready var _recipe_stage: Control = %RecipeStage
@onready var _upgrades_stage: Control = %UpgradesStage
@onready var _familiar_stage: FamiliarStage = %FamiliarStage
@onready var _cauldron: Cauldron = %StageCauldron
@onready var _cauldron_drop: PlanDropBox = %CauldronDrop
@onready var _plan_box: PlanDropBox = %PlanBox
@onready var _lines_box: GridContainer = %PlanLines
@onready var _empty_hint: Label = %EmptyPlanHint
@onready var _runes: SlotRunes = %SlotRunes
@onready var _slots_label: Label = %SlotsLabel
@onready var _reserved_label: Label = %ReservedLabel
@onready var _spoil_note: Label = %SpoilNote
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
	_tab_ribbons.assign([%RecipesTab, %UpgradesTab, %FamiliarsTab, %HexesTab])
	_tab_buttons.assign([%RecipesTabButton, %UpgradesTabButton, %FamiliarsTabButton, %HexesTabButton])
	_prev_page.pressed.connect(turn_page.bind(-1))
	_next_page.pressed.connect(turn_page.bind(1))
	for i: int in _tab_buttons.size():
		_tab_buttons[i].pressed.connect(open_section.bind(i))
	_upgrades_book.pages_changed.connect(_on_section_pages_changed)
	# An upgrade bought in the book can change what the plan fills (extra pastries per batch).
	EventBus.bakery_upgrades_changed.connect(_refresh)
	_familiars_book.familiar_selected.connect(_familiar_stage.show_familiar)
	_familiar_stage.show_familiar(_familiars_book.selected())
	_hexes_book.copy_selected.connect(_hexes_stage.show_copy)
	_hexes_stage.hex_requested.connect(_on_hex_requested)
	_hex_confirm_back.pressed.connect(_hex_confirm.hide)
	_hex_confirm_yes.pressed.connect(confirm_hex)
	_hex_confirm.hide()
	_turn_sheet.hide()
	_plan_box.recipe_dropped.connect(add_recipe)
	_cauldron_drop.recipe_dropped.connect(add_recipe)
	_runes.resized.connect(_fit_cauldron)
	_pastry_button.pressed.connect(press_pastry_time)
	_confirm_back.pressed.connect(confirm_back)
	_confirm_start.pressed.connect(confirm_start)
	_window.resized.connect(func() -> void: _window.pivot_offset = _window.size * 0.5)
	_confirm.hide()
	_areas[AREA_RECIPE_LIST] = _recipe_section
	_areas[AREA_PLAN] = %PlanArea
	_areas[AREA_PASTRY_TIME] = _pastry_button
	_show_section()
	super._ready()


## Opens the book on the first recipe page, with an empty plan over a fresh snapshot of the pantry.
func open() -> void:
	_locked = GameState.shift_locked
	_pantry_empty = true
	for id: StringName in GameState.ingredients:
		if GameState.ingredients[id] > 0:
			_pantry_empty = false
	_planner = _new_planner(GameState.ingredients)
	_confirm.hide()
	_cauldron.set_hot(not _locked)
	_upgrades_book.reset()
	_familiars_book.select_default()
	_hex_confirm.hide()
	_hexes_book.reset()
	_section = SECTION_RECIPES
	_section_page = 0
	_show_section()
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


## Same as clicking Brew: starts the shift, or shows the confirm popup when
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


## Pages of the whole book (every section).
func page_count() -> int:
	var total: int = 0
	for section: int in SECTION_COUNT:
		total += section_page_count(section)
	return total


## The page shown, counted through the whole book (0-based).
func current_page() -> int:
	var index: int = _section_page
	for section: int in _section:
		index += section_page_count(section)
	return index


## Pages of [param section] (SECTION_*).
func section_page_count(section: int) -> int:
	match section:
		SECTION_RECIPES:
			return maxi(1, ceili(float(rows.size()) / float(maxi(recipes_per_page, 1))))
		SECTION_UPGRADES:
			return _upgrades_book.page_count()
		_:
			return 1


## The section shown (SECTION_*).
func current_section() -> int:
	return _section


## Turns the pages by [param step] (+1 next, -1 previous) through the whole book, crossing sections; clamped at the
## covers. Plays the page turn.
func turn_page(step: int) -> void:
	var target: int = clampi(current_page() + step, 0, page_count() - 1)
	if target == current_page():
		return
	var section: int = 0
	var page: int = target
	while section < SECTION_COUNT - 1 and page >= section_page_count(section):
		page -= section_page_count(section)
		section += 1
	_go_to(section, page)


## Jumps to the first page of [param section] (a bookmark ribbon). Plays the page turn.
func open_section(section: int) -> void:
	section = clampi(section, 0, SECTION_COUNT - 1)
	if section == _section and _section_page == 0:
		return
	_go_to(section, 0)


## The upgrades pages (read by checks and screenshots).
func upgrades_book() -> UpgradesBook:
	return _upgrades_book


## The familiars page (read by checks and screenshots).
func familiars_book() -> FamiliarsBook:
	return _familiars_book


## The familiars stage (read by checks and screenshots).
func familiar_stage() -> FamiliarStage:
	return _familiar_stage


## The Hexes page and stage (read by checks and screenshots).
func hexes_book() -> HexesBook:
	return _hexes_book


func hexes_stage() -> HexesStage:
	return _hexes_stage


func is_hex_confirm_open() -> bool:
	return _hex_confirm.visible


## The popup's "Hex it": spends the Obols and swaps the picked copy for its hexed version, saves, flares the cauldron.
## False when the copy can no longer be hexed.
func confirm_hex() -> bool:
	_hex_confirm.hide()
	var index: int = _hexes_book.selected_index()
	var name_text: String = GameState.deck[index].display_name if index >= 0 and index < GameState.deck.size() else ""
	if not CardHexes.hex_copy(index):
		return false
	SaveGame.save_now(&"hex")
	_hexes_stage.show_copy(index)
	_hexes_stage.set_done_text("%s is hexed!" % name_text)
	_hexes_stage.play_flare()
	return true


## The cauldron drawn on the recipes stage (read by checks and screenshots).
func stage_cauldron() -> Cauldron:
	return _cauldron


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


## Esc closes the "bake more?" popup, else the book.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel") or DialogueManager.is_playing():
		return
	get_viewport().set_input_as_handled()
	if _hex_confirm.visible:
		_hex_confirm.hide()
	elif is_confirm_open():
		confirm_back()
	else:
		close()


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
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.remove_requested.connect(remove_batch)
		_lines_box.add_child(line)
	_lines_box.visible = not batches.is_empty()
	_empty_hint.visible = batches.is_empty()
	_empty_hint.text = locked_plan_text if _locked else empty_plan_text
	_spoil_note.visible = not _locked
	_subtitle.visible = not _locked
	_runes.set_slots(_planner.used_slots(), _planner.total_slots())
	_slots_label.text = slots_format % [_planner.used_slots(), _planner.total_slots()]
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


## Shows [param page] of [param section] with the page turn (forward when it lies later in the book).
func _go_to(section: int, page: int) -> void:
	var before: int = current_page()
	var arriving: bool = section != _section
	_section = section
	_section_page = page
	if arriving and section == SECTION_FAMILIARS:
		_familiars_book.select_default()
	_show_section()
	_play_page_turn(1 if current_page() >= before else -1)


## Shows the current section's page and stage, the ribbons and the page arrows.
func _show_section() -> void:
	_section_page = clampi(_section_page, 0, section_page_count(_section) - 1)
	_recipe_section.visible = _section == SECTION_RECIPES
	_upgrades_book.visible = _section == SECTION_UPGRADES
	_familiars_book.visible = _section == SECTION_FAMILIARS
	_recipe_stage.visible = _section == SECTION_RECIPES
	_upgrades_stage.visible = _section == SECTION_UPGRADES
	_familiar_stage.visible = _section == SECTION_FAMILIARS
	_hexes_book.visible = _section == SECTION_HEXES
	_hexes_stage.visible = _section == SECTION_HEXES
	_backdrop.set_mood(StageBackdrop.Mood.NIGHT if _section == SECTION_FAMILIARS or _section == SECTION_HEXES else StageBackdrop.Mood.WARM)
	if _section < section_titles.size():
		_page_title.text = section_titles[_section]
	var per_page: int = maxi(recipes_per_page, 1)
	var recipe_page: int = _section_page if _section == SECTION_RECIPES else 0
	for i: int in rows.size():
		rows[i].visible = floori(float(i) / float(per_page)) == recipe_page
	if _section == SECTION_UPGRADES:
		_upgrades_book.set_page(_section_page)
	for i: int in _tab_ribbons.size():
		var active: bool = i == _section
		_tab_ribbons[i].custom_minimum_size.x = active_tab_width if active else inactive_tab_width
		_tab_ribbons[i].modulate = Color.WHITE if active else inactive_tab_tint
	_update_nav()


func _update_nav() -> void:
	var section_name: String = section_names[_section] if _section < section_names.size() else ""
	_page_label.text = page_label_format % [section_name, _section_page + 1, section_page_count(_section)]
	_prev_page.disabled = current_page() == 0
	_next_page.disabled = current_page() >= page_count() - 1


## The cauldron keeps inside the rune ring, whose size follows the room left on the stage.
func _fit_cauldron() -> void:
	var box: Vector2 = _runes.size
	var side: float = floorf(minf(box.x, box.y) * cauldron_fraction)
	_cauldron.size = Vector2(side, side)
	_cauldron.position = (box - _cauldron.size) * 0.5


## A purchase changed the number of upgrade pages: keep the page shown valid.
func _on_section_pages_changed() -> void:
	if _section == SECTION_UPGRADES:
		_section_page = mini(_section_page, section_page_count(_section) - 1)
		_upgrades_book.set_page(_section_page)
	_update_nav()


## A blank sheet over the book page folds away toward the spine (next) or the outer edge (previous).
func _play_page_turn(step: int) -> void:
	if _turn_tween != null and _turn_tween.is_valid():
		_turn_tween.kill()
	if page_turn_time <= 0.0 or not is_visible_in_tree():
		_turn_sheet.hide()
		return
	_turn_sheet.global_position = _book_page.global_position
	_turn_sheet.size = _book_page.size
	_turn_sheet.pivot_offset = Vector2(_book_page.size.x if step > 0 else 0.0, _book_page.size.y * 0.5)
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


## The Hex button: asks for confirmation first (a hex is permanent).
func _on_hex_requested(deck_index: int, price: int) -> void:
	if deck_index < 0 or deck_index >= GameState.deck.size():
		return
	_hex_confirm_message.text = "Hex %s for %d Obols? This is permanent." % [GameState.deck[deck_index].display_name, price]
	_hex_confirm.show()
	_hex_confirm_back.grab_focus()
