class_name PlanningPanel
extends BakeryPanel
## The cauldron's spell book (PRD spell-book-planning, ADR bakery-book-overlay-with-sections-and-a-stage): one
## full-screen overlay opened from the cauldron, hot or cold. On the left a single tall grimoire page that pages
## through the whole book; on the right a stage drawn "in the world" for the section shown. Three bookmark ribbons
## jump to a section, the arrows page through every section in turn (each move plays the page turn), and the book
## always opens on the first recipe page.
##
## - Recipes (PRD bake-plan-slots, ADR the-bake-plan-is-recipe-slots-with-counts): an open book of two pages. The
##   left page lists the known recipes as spells (paged): pastry icon, name, what one pastry takes, its price and how
##   many the pantry covers. The right page holds the cauldron as a faint underlay with tonight's recipe slots on top
##   (3, the Second Oven adds one: [method DayCycle.plan_slots]), each a recipe with minus, count and plus, then the
##   plan's total (pastries and their worth) and Start baking. Under the book the pantry strip shows every discovered
##   ingredient and what the plan leaves of it; hovering a recipe lights its ingredients there, the short ones red.
##   All plan changes (double click, drag in, plus, minus, drag out) go through one [BakePlanner], built from a
##   snapshot of GameState.ingredients on [method open]. Nothing in GameState changes until Start baking, which stores
##   the plan in GameState.pending_shift and routes to the pastry time scene. Cold cauldron (GameState.shift_locked):
##   read only, the cauldron drawn cold, Start baking disabled. Recipes are listed from the cheapest to the dearest, and
##   the rows around a new one slide apart before it appears ([RowSlide]). Only known recipes are on the page
##   ([RecipeDiscovery], PRD ingredient-discovery: the pantry covered one pastry of it once): a new game opens an empty
##   book, and a recipe that became known appears on the next opening, one at a time with the tab reveal's unfurl and
##   sparkles, then glows with a "new" mark until the player looks at it.
## - Upgrades ([UpgradesBook] on the page, [UpgradesStage] on the stage): buy bakery upgrades with Obols.
## - Familiars ([FamiliarsBook], [FamiliarStage]): the familiar medallions and the selected one's stars or altar.
## - Hexes ([HexesBook], [HexesStage]; PRD hexed-cards): hex one copy of a deck card for good with Obols, a confirm
##   popup first. Open while the cauldron is cold too: only the Recipes section is read only then.
##
## Colours, fonts and sizes live in the theme grimoire/grimoire_theme.tres and in the exports below.
## Highlightable areas are registered by stable names (AREA_*) so a separate component (the onboarding tour) can
## find them through [method highlight_rect].

## Emitted when the open animation has finished, and after it the appearance of every newly known recipe (so an
## onboarding listening to it never starts over them).
signal appeared()
## Emitted when a newly known recipe has appeared in the book (its appearance played, the "new" mark on).
signal recipe_revealed(recipe: RecipeData)
## Emitted right before routing to the pastry time scene.
signal shift_started(plan: ShiftPlan)

## Scene id of the Pastry Time scene (registered in SceneRouter by the pastry time feature).
const PASTRY_TIME_SCENE := &"pastry_time"
const ROW_SCENE: PackedScene = preload("res://features/bakery/recipe_row.tscn")
const ITEM_ICON_SCENE: PackedScene = preload("res://core/ui/item_icon.tscn")
const SLOT_SCENE: PackedScene = preload("res://features/bakery/plan_slot_view.tscn")
## Stable names of the highlightable areas.
const AREA_RECIPE_LIST := &"recipe_list"
const AREA_PLAN := &"plan_area"
const AREA_PASTRY_TIME := &"pastry_time_button"
## The book's sections, in page order.
## Section i is the tab [code]BookTabs.ORDER[i][/code]; a tab not revealed yet is absent (no ribbon, no pages).
const SECTION_RECIPES := 0
const SECTION_FAMILIARS := 1
const SECTION_UPGRADES := 2
const SECTION_HEXES := 3
const SECTION_COUNT := 4

## The recipes to show; the pages list them by selling price ([method RecipeBook.recipes_by_price]).
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Seconds the open animation takes (fade and grow).
@export_range(0.0, 1.0, 0.01) var appear_time: float = 0.22
## Scale the panel grows from when it opens.
@export_range(0.5, 1.0, 0.01) var appear_from_scale: float = 0.94
# Onboarding: empty_book_note (data/onboarding/catalogue.tres)
## Recipe page text while no recipe is known yet.
@export var empty_book_text: String = "No spells yet. Bring home enough ingredients for a pastry and its recipe will appear here."
## Seconds between two recipes appearing in a row.
@export_range(0.0, 2.0, 0.05) var recipe_reveal_gap: float = 0.25
## How many new recipes of one opening appear one at a time; the others then appear together, so a rich run never makes
## her wait long.
@export_range(1, 20) var recipe_reveals_one_by_one: int = 3
## The plan's total under the slots; %d pastries, %d Obols (the coin icon follows).
@export var totals_format: String = "%d pastries, worth %d"
## The same for exactly one pastry.
@export var totals_one_format: String = "%d pastry, worth %d"

@export_group("Sections")
## Page title of each section (Recipes, Familiars, Upgrades, Hexes).
@export var section_titles: PackedStringArray = ["Recipes", "Familiars", "Renovations", "Hexes"]
## Short section names, for the page label.
@export var section_names: PackedStringArray = ["Recipes", "Familiars", "Upgrades", "Hexes"]
## Page label; %s is the section name, %d the page in the section, %d the section's pages.
@export var page_label_format: String = "%s %d/%d"
## Width of the ribbon of the section shown, and of the others.
@export_range(80.0, 400.0, 1.0) var active_tab_width: float = 172.0
@export_range(80.0, 400.0, 1.0) var inactive_tab_width: float = 152.0
@export_group("")

@export_group("Pages")
## Spells shown on the page at once; more turn the page.
@export_range(1, 12) var recipes_per_page: int = 4
## Seconds a page turn takes (0: no animation).
@export_range(0.0, 2.0, 0.01) var page_turn_time: float = 0.32
## Tint of the turning sheet at the end of its turn.
@export var page_turn_shade: Color = Color(0.78, 0.7, 0.58)
@export_group("")

## One row per recipe, the cheapest first.
var rows: Array[RecipeRow] = []

var _planner: BakePlanner = null
## The recipe under the pointer (its ingredients lit in the pantry strip), or null.
var _hovered: RecipeData = null
var _locked: bool = false
var _pantry_empty: bool = true
var _areas: Dictionary[StringName, Control] = {}
var _appear_tween: Tween = null
var _turn_tween: Tween = null
var _section: int = SECTION_RECIPES
## Page shown inside the current section (0-based).
var _section_page: int = 0
var _tab_ribbons: Array[Control] = []
var _tab_buttons: Array[Button] = []
var _revealing_recipes: bool = false
## Number of the current opening's run of appearances ([method _reveal_due_recipes]): a run that awaited something and
## finds another number here is over.
var _appearance_run: int = 0
## The recipe the page is making room for: shown already, but not laid out yet. Null otherwise.
var _arriving: RecipeRow = null

@onready var _tab_reveal: TabReveal = %TabReveal
@onready var _row_slide: RowSlide = %RowSlide
@onready var _window: Control = %Window
@onready var _book_page: Control = %BookPage
@onready var _page_title: Label = %PageTitle
@onready var _rows_box: VBoxContainer = %RecipeRows
@onready var _empty_book_note: Label = %EmptyBookNote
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
@onready var _plan_area: PlanDropBox = %PlanArea
@onready var _slots_box: VBoxContainer = %PlanSlots
@onready var _totals: Control = %Totals
@onready var _totals_label: Label = %TotalsLabel
@onready var _pantry_strip: PantryStrip = %PantryStrip
@onready var _spoil_note: Label = %SpoilNote
@onready var _pastry_button: Button = %PastryTimeButton
@onready var _lock_note: Label = %LockNote


func _ready() -> void:
	_planner = _new_planner({})
	for recipe: RecipeData in book.recipes_by_price():
		var row: RecipeRow = ROW_SCENE.instantiate() as RecipeRow
		row.set_recipe(recipe)
		row.add_requested.connect(add_recipe)
		row.looked_at.connect(_on_recipe_looked_at)
		row.hovered.connect(_on_recipe_hovered)
		_rows_box.add_child(row)
		rows.append(row)
	_tab_ribbons.assign([%RecipesTab, %FamiliarsTab, %UpgradesTab, %HexesTab])
	_tab_buttons.assign([%RecipesTabButton, %FamiliarsTabButton, %UpgradesTabButton, %HexesTabButton])
	_prev_page.pressed.connect(turn_page.bind(-1))
	_next_page.pressed.connect(turn_page.bind(1))
	for i: int in _tab_buttons.size():
		_tab_buttons[i].pressed.connect(open_section.bind(i))
	_upgrades_book.pages_changed.connect(_on_section_pages_changed)
	appeared.connect(_on_appeared)
	# An upgrade bought in the book can add a recipe slot (the Second Oven).
	EventBus.bakery_upgrades_changed.connect(_on_upgrades_changed)
	_familiars_book.familiar_selected.connect(_familiar_stage.show_familiar)
	_familiar_stage.show_familiar(_familiars_book.selected())
	_hexes_book.copy_selected.connect(_hexes_stage.show_copy)
	_hexes_stage.hex_requested.connect(_on_hex_requested)
	_hex_confirm_back.pressed.connect(_hex_confirm.hide)
	_hex_confirm_yes.pressed.connect(confirm_hex)
	_hex_confirm.hide()
	_turn_sheet.hide()
	_plan_area.recipe_dropped.connect(add_recipe)
	_pastry_button.pressed.connect(press_pastry_time)
	_window.resized.connect(func() -> void: _window.pivot_offset = _window.size * 0.5)
	_areas[AREA_RECIPE_LIST] = _recipe_section
	_areas[AREA_PLAN] = _plan_area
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
	_hovered = null
	_pantry_strip.setup(_discovered_ingredients())
	_planner = _new_planner(GameState.ingredients)
	_cauldron.set_hot(not _locked)
	_upgrades_book.reset()
	_familiars_book.select_default()
	_hex_confirm.hide()
	_hexes_book.reset()
	_section = SECTION_RECIPES
	_section_page = 0
	_cancel_appearances()
	_tab_reveal.stop_all(_tab_ribbons)
	for row: RecipeRow in rows:
		row.set_new(RecipeDiscovery.is_new(row.recipe.id))
		if row.is_new():
			_tab_reveal.start_pulse(row)
	_show_section()
	_refresh_pulses()
	super.open()
	_play_appear()


## Closing discards the plan; nothing is consumed (SDD 11.5).
func close() -> void:
	_planner.clear()
	_cancel_appearances()
	_tab_reveal.stop_all(_tab_ribbons)
	super.close()


#region Test-facing API (also used by the tour, read only)
## The planner behind the screen (read it; change the plan through the methods below).
func planner() -> BakePlanner:
	return _planner


## Plans one pastry of [param recipe] (the path double click and drag share): its slot's count goes up, or it takes
## slot [param at] when empty, else the first empty one. False when it cannot be planned.
func add_recipe(recipe: RecipeData, at: int = -1) -> bool:
	if _locked or recipe == null or not RecipeDiscovery.is_known(recipe):
		return false
	_on_recipe_looked_at(recipe)
	return _planner.add(recipe, at)


## The plus of slot [param index].
func plus_slot(index: int) -> bool:
	return not _locked and _planner.plus(index)


## The minus of slot [param index] (at 1 the slot empties).
func minus_slot(index: int) -> void:
	if not _locked:
		_planner.minus(index)


## Empties slot [param index] (a slot dragged out of the plan).
func clear_slot(index: int) -> void:
	if not _locked:
		_planner.clear_slot(index)


## Same as clicking Start baking. Does nothing while disabled.
func press_pastry_time() -> void:
	if not _pastry_button.disabled:
		start_shift()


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


## True when at least one known recipe could be planned right now.
func has_addable_recipe() -> bool:
	if _locked:
		return false
	for recipe: RecipeData in _planner.recipes():
		if _planner.can_add(recipe):
			return true
	return false


func get_row(recipe_id: StringName) -> RecipeRow:
	for row: RecipeRow in rows:
		if row.recipe.id == recipe_id:
			return row
	return null


## The rows on the recipe pages: the known recipes whose appearance has played (or plays now), the cheapest
## first.
func shown_rows() -> Array[RecipeRow]:
	var out: Array[RecipeRow] = []
	for row: RecipeRow in rows:
		if RecipeDiscovery.is_shown(row.recipe):
			out.append(row)
	return out


## True while a newly known recipe appears.
func is_revealing_recipes() -> bool:
	return _revealing_recipes


## The slot views on the right page, in slot order.
func slot_views() -> Array[PlanSlotView]:
	var views: Array[PlanSlotView] = []
	for child: Node in _slots_box.get_children():
		if child is PlanSlotView and not child.is_queued_for_deletion():
			views.append(child as PlanSlotView)
	return views


## The pantry strip under the book (read by checks and screenshots).
func pantry_strip() -> PantryStrip:
	return _pantry_strip


## The text of the plan's total.
func totals_text() -> String:
	return _totals_label.text


func is_pastry_time_enabled() -> bool:
	return not _pastry_button.disabled


## True when [param section] (SECTION_*) has its ribbon and pages (its tab is revealed).
func is_section_visible(section: int) -> bool:
	return section >= 0 and section < SECTION_COUNT and BookTabs.is_visible(BookTabs.ORDER[section])


## The shown sections in book order.
func visible_sections() -> Array[int]:
	var sections: Array[int] = []
	for section: int in SECTION_COUNT:
		if is_section_visible(section):
			sections.append(section)
	return sections


## True while a tab's reveal animation plays.
func is_revealing() -> bool:
	return _tab_reveal.is_revealing()


## True when the ribbon of [param section] glows (revealed, not clicked yet).
func is_tab_pulsing(section: int) -> bool:
	return section >= 0 and section < _tab_ribbons.size() and _tab_reveal.is_pulsing(_tab_ribbons[section])


## Pages of the whole book (every shown section).
func page_count() -> int:
	var total: int = 0
	for section: int in visible_sections():
		total += section_page_count(section)
	return total


## The page shown, counted through the whole book (0-based).
func current_page() -> int:
	var index: int = _section_page
	for section: int in visible_sections():
		if section >= _section:
			break
		index += section_page_count(section)
	return index


## Pages of [param section] (SECTION_*).
func section_page_count(section: int) -> int:
	match section:
		SECTION_RECIPES:
			return maxi(1, ceili(float(shown_rows().size()) / float(maxi(recipes_per_page, 1))))
		SECTION_UPGRADES:
			return _upgrades_book.page_count()
		_:
			return 1


## The section shown (SECTION_*).
func current_section() -> int:
	return _section


## Turns the pages by [param step] (+1 next, -1 previous) through the whole book, crossing shown sections; clamped at
## the covers. Plays the page turn.
func turn_page(step: int) -> void:
	var target: int = clampi(current_page() + step, 0, page_count() - 1)
	if target == current_page():
		return
	var page: int = target
	for section: int in visible_sections():
		if page < section_page_count(section):
			_go_to(section, page)
			return
		page -= section_page_count(section)


## Jumps to the first page of [param section] (a bookmark ribbon). Plays the page turn. Does nothing for a section
## whose tab is not revealed. The first click on a revealed tab stops its glow.
func open_section(section: int) -> void:
	if not is_section_visible(section):
		return
	_mark_visited(section)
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


## Esc closes the hex popup, else the book.
func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel") or DialogueManager.is_playing():
		return
	get_viewport().set_input_as_handled()
	if _hex_confirm.visible:
		_hex_confirm.hide()
	else:
		close()


## Drops of a filled slot anywhere outside the plan area land here: empty it.
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).get(&"kind") == PlanSlotView.DRAG_KIND


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	clear_slot(int((data as Dictionary).get(&"index", -1)))


func _refresh() -> void:
	if not is_node_ready() or _planner == null:
		return
	for row: RecipeRow in rows:
		row.refresh(_planner, _locked)
	_refresh_slots()
	var pastries: int = _planner.total_pastries()
	_totals_label.text = (totals_one_format if pastries == 1 else totals_format) % [pastries, _planner.total_worth()]
	_totals.visible = not _locked
	_spoil_note.visible = not _locked
	_subtitle.visible = not _locked and not shown_rows().is_empty()
	_pastry_button.disabled = _locked or _planner.is_empty()
	_lock_note.visible = _locked
	var left: Dictionary[StringName, int] = {}
	for id: StringName in _pantry_strip.icons:
		left[id] = _planner.remaining_ingredient(id)
	_pantry_strip.set_counts(left)
	_refresh_highlight()


## One view per plan slot; rebuilt only when the number of slots changes.
func _refresh_slots() -> void:
	var views: Array[PlanSlotView] = slot_views()
	if views.size() != _planner.slot_count():
		for view: PlanSlotView in views:
			_slots_box.remove_child(view)
			view.queue_free()
		views.clear()
		for i: int in _planner.slot_count():
			var view: PlanSlotView = SLOT_SCENE.instantiate() as PlanSlotView
			view.minus_requested.connect(minus_slot)
			view.plus_requested.connect(plus_slot)
			view.recipe_dropped.connect(add_recipe)
			_slots_box.add_child(view)
			views.append(view)
	for i: int in views.size():
		views[i].setup(i, _planner.slot(i), _planner.can_plus(i), _locked)


## The pantry strip lights the hovered recipe's ingredients, the short ones red.
func _refresh_highlight() -> void:
	if _hovered == null:
		_pantry_strip.clear_highlight()
		return
	var ids: Array[StringName] = []
	ids.assign(GameState.amounts_to_bundle(_hovered.ingredients).keys())
	_pantry_strip.highlight(ids, _planner.short_ingredients(_hovered))


func _on_recipe_hovered(recipe: RecipeData, on: bool) -> void:
	if on:
		_hovered = recipe
	elif _hovered == recipe:
		_hovered = null
	_refresh_highlight()


## The discovered ingredients, in the order the game lists them (recipe book first).
func _discovered_ingredients() -> Array[IngredientData]:
	var out: Array[IngredientData] = []
	for ingredient: IngredientData in RecipeDiscovery.all_ingredients().values():
		if RecipeDiscovery.is_discovered(ingredient.id):
			out.append(ingredient)
	return out


## A bought upgrade may add a slot: the open plan grows, keeping what is planned.
func _on_upgrades_changed() -> void:
	if _planner == null or _locked or _planner.slot_count() == DayCycle.plan_slots():
		_refresh()
		return
	var old: BakePlanner = _planner
	_planner = _new_planner(GameState.ingredients)
	for i: int in old.slot_count():
		var kept: PlanSlot = old.slot(i)
		if not kept.is_empty():
			for n: int in kept.count:
				_planner.add(kept.recipe, i)
	_refresh()


## Shows [param page] of [param section] with the page turn (forward when it lies later in the book).
func _go_to(section: int, page: int) -> void:
	var before: int = current_page()
	var arriving: bool = section != _section
	_row_slide.stop()
	_arriving = null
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
	_pantry_strip.visible = _section == SECTION_RECIPES
	_upgrades_stage.visible = _section == SECTION_UPGRADES
	_familiar_stage.visible = _section == SECTION_FAMILIARS
	_hexes_book.visible = _section == SECTION_HEXES
	_hexes_stage.visible = _section == SECTION_HEXES
	_backdrop.set_mood(StageBackdrop.Mood.NIGHT if _section == SECTION_FAMILIARS or _section == SECTION_HEXES else StageBackdrop.Mood.PAPER)
	if _section < section_titles.size():
		_page_title.text = section_titles[_section]
	var per_page: int = maxi(recipes_per_page, 1)
	var recipe_page: int = _section_page if _section == SECTION_RECIPES else 0
	var shown: Array[RecipeRow] = shown_rows()
	var laid_out: Array[RecipeRow] = shown.duplicate()
	laid_out.erase(_arriving)
	for row: RecipeRow in rows:
		var index: int = laid_out.find(row)
		row.visible = index >= 0 and floori(float(index) / float(per_page)) == recipe_page
	_empty_book_note.text = empty_book_text
	_empty_book_note.visible = shown.is_empty()
	if _section == SECTION_UPGRADES:
		_upgrades_book.set_page(_section_page)
	for i: int in _tab_ribbons.size():
		var active: bool = i == _section
		_tab_ribbons[i].visible = is_section_visible(i)
		_tab_ribbons[i].custom_minimum_size.x = active_tab_width if active else inactive_tab_width
	_update_nav()


func _update_nav() -> void:
	var section_name: String = section_names[_section] if _section < section_names.size() else ""
	_page_label.text = page_label_format % [section_name, _section_page + 1, section_page_count(_section)]
	_prev_page.disabled = current_page() == 0
	_next_page.disabled = current_page() >= page_count() - 1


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


func _new_planner(inventory: Dictionary) -> BakePlanner:
	if _planner != null and _planner.changed.is_connected(_refresh):
		_planner.changed.disconnect(_refresh)
	var fresh := BakePlanner.new(RecipeDiscovery.known(book.recipes), inventory, DayCycle.plan_slots())
	fresh.changed.connect(_refresh)
	return fresh


func _play_appear() -> void:
	if _appear_tween != null and _appear_tween.is_valid():
		_appear_tween.kill()
	if appear_time <= 0.0:
		_window.modulate.a = 1.0
		_window.scale = Vector2.ONE
		_on_open_finished.call_deferred(_appearance_run)
		return
	_window.modulate.a = 0.0
	_window.scale = Vector2.ONE * appear_from_scale
	_appear_tween = create_tween().set_parallel(true)
	_appear_tween.tween_property(_window, "modulate:a", 1.0, appear_time)
	_appear_tween.tween_property(_window, "scale", Vector2.ONE, appear_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_appear_tween.chain().tween_callback(_on_open_finished.bind(_appearance_run))


## The Hex button: asks for confirmation first (a hex is permanent).
func _on_hex_requested(deck_index: int, price: int) -> void:
	if deck_index < 0 or deck_index >= GameState.deck.size():
		return
	_hex_confirm_message.text = "Hex %s for %d Obols? This is permanent." % [GameState.deck[deck_index].display_name, price]
	_hex_confirm.show()
	_hex_confirm_back.grab_focus()


## The book has opened: the newly known recipes appear one at a time, then [signal appeared]. Nothing when it was closed
## since ([param run] is over).
func _on_open_finished(run: int) -> void:
	if run == _appearance_run and await _reveal_due_recipes(run):
		appeared.emit()


# Onboarding: recipe_appearance (data/onboarding/catalogue.tres)
## Plays the appearance of every known recipe the book has not shown yet, in price order (after
## [member recipe_reveals_one_by_one] of them the rest appears together): its page opens, the rows
## around its place make room ([method _make_room]), the row unfurls with sparkles ([TabReveal]), then glows with its
## "new" mark until looked at. False when the book was closed on the way ([method _cancel_appearances]): the rest stays
## due and appears on the next opening; the one cut short is shown.
func _reveal_due_recipes(run: int) -> bool:
	var due: Array[RecipeData] = RecipeDiscovery.due(book.recipes_by_price())
	_revealing_recipes = not due.is_empty()
	for recipe: RecipeData in due.slice(0, recipe_reveals_one_by_one):
		var row: RecipeRow = get_row(recipe.id)
		RecipeDiscovery.announce(recipe.id)
		if row == null:
			continue
		row.set_new(true)
		_section = SECTION_RECIPES
		_section_page = _page_of(row)
		await _make_room(row, run)
		if run != _appearance_run:
			return false
		row.presence = 1.0
		# Not when the player turned the page meanwhile: the sparkles would play over another page.
		if row.is_visible_in_tree():
			_tab_reveal.play_reveal(row)
			await _tab_reveal.reveal_ended
			if run != _appearance_run:
				return false
		if RecipeDiscovery.is_new(recipe.id):
			_tab_reveal.start_pulse(row)
		recipe_revealed.emit(recipe)
		if recipe_reveal_gap > 0.0:
			await get_tree().create_timer(recipe_reveal_gap).timeout
			if run != _appearance_run:
				return false
	_show_together(due.slice(recipe_reveals_one_by_one))
	_revealing_recipes = false
	return true


## The rest of a long list of new recipes: all of [param recipes] are in the book at once, each with its "new" glow.
func _show_together(recipes: Array[RecipeData]) -> void:
	if recipes.is_empty():
		return
	for recipe: RecipeData in recipes:
		RecipeDiscovery.announce(recipe.id)
		var row: RecipeRow = get_row(recipe.id)
		if row != null:
			row.set_new(true)
			row.presence = 1.0
	_show_section()
	_refresh()
	for recipe: RecipeData in recipes:
		var row: RecipeRow = get_row(recipe.id)
		if row != null:
			_tab_reveal.start_pulse(row)
			recipe_revealed.emit(recipe)


## Lays the page out with [param row] in its place, still not drawn. A row that belongs between others first shows the
## page as it was; on a full page the bottom row then fades out (it is at the top of the next page from now on), and the
## rows below the place slide apart ([RowSlide]). Turning the page meanwhile skips the rest of it.
func _make_room(row: RecipeRow, run: int) -> void:
	row.presence = 0.0
	_arriving = row
	_show_section()
	_refresh()
	# A frame for the page to be laid out: the slide and the unfurl need it.
	await get_tree().process_frame
	if run != _appearance_run:
		return
	var shown: Array[RecipeRow] = shown_rows()
	var leaving: RecipeRow = null
	var pushed: Dictionary[RecipeRow, float] = {}
	for other: RecipeRow in shown.slice(shown.find(row) + 1):
		if not other.is_visible_in_tree():
			continue
		if _page_of(other) != _page_of(row):
			leaving = other
		else:
			pushed[other] = other.position.y
	var played: bool = true
	if leaving != null or not pushed.is_empty():
		_row_slide.fade_out(leaving)
		played = await _row_slide.step_ended
		if run != _appearance_run:
			return
	_arriving = null
	_show_section()
	if leaving != null:
		leaving.presence = 1.0
	if played and not pushed.is_empty():
		# Laid out right now, so the rows are never drawn a frame in their new places before they slide.
		_rows_box.notification(Container.NOTIFICATION_SORT_CHILDREN)
		_row_slide.slide_from(pushed)
		played = await _row_slide.step_ended
		if played or run != _appearance_run:
			return
	await get_tree().process_frame


## Ends the appearances at once, wherever they are: whoever awaits a step of the old run resumes and sees that its run is
## over, and every row stands plainly in its place.
func _cancel_appearances() -> void:
	_appearance_run += 1
	_revealing_recipes = false
	_arriving = null
	_row_slide.stop()
	_tab_reveal.stop_all(_row_controls())
	for row: RecipeRow in rows:
		row.presence = 1.0


## The recipe page [param row] is on (0-based), of the pages [method shown_rows] fills.
func _page_of(row: RecipeRow) -> int:
	return floori(float(shown_rows().find(row)) / float(maxi(recipes_per_page, 1)))


## The player hovered, tapped, dragged or planned [param recipe]: its "new" mark and glow go.
func _on_recipe_looked_at(recipe: RecipeData) -> void:
	if recipe == null or not RecipeDiscovery.is_new(recipe.id):
		return
	RecipeDiscovery.mark_looked_at(recipe.id)
	var row: RecipeRow = get_row(recipe.id)
	if row != null:
		row.set_new(false)
		_tab_reveal.stop_pulse(row)


func _row_controls() -> Array[Control]:
	var out: Array[Control] = []
	out.assign(rows)
	return out


## The book's appear animation ended: reveal the tab that is due, if any (the tour, when it can start, wins: each
## onboarding takes the day).
func _on_appeared() -> void:
	if not visible or DialogueManager.is_playing():
		return
	if BookTabs.tour_may_start() and has_addable_recipe():
		return  # Obi's tour starts at this opening and wins the day
	var tab: StringName = BookTabs.due_tab()
	if tab == &"":
		return
	BookTabs.mark_revealed(tab)
	var section: int = BookTabs.ORDER.find(tab)
	_show_section()
	var ribbon: Control = _tab_ribbons[section]
	# Hidden from the first frame: the ribbon needs its laid-out size before it unfurls.
	ribbon.scale.x = 0.0
	ribbon.self_modulate.a = 0.0
	await get_tree().process_frame
	if not visible:
		return
	_tab_reveal.play_reveal(ribbon)
	if await _tab_reveal.reveal_ended and BookTabs.needs_pulse(tab):
		_tab_reveal.start_pulse(ribbon)


## Revealed tabs the player never clicked glow on every opening.
func _refresh_pulses() -> void:
	for section: int in range(1, SECTION_COUNT):
		var ribbon: Control = _tab_ribbons[section]
		if BookTabs.needs_pulse(BookTabs.ORDER[section]):
			_tab_reveal.start_pulse(ribbon)
		else:
			_tab_reveal.stop_pulse(ribbon)


func _mark_visited(section: int) -> void:
	var tab: StringName = BookTabs.ORDER[section]
	if tab != BookTabs.RECIPES and not GameState.get_flag(BookTabs.visited_flag(tab)):
		BookTabs.mark_visited(tab)
		if _tab_reveal.is_pulsing(_tab_ribbons[section]):
			_tab_reveal.stop_pulse(_tab_ribbons[section])
