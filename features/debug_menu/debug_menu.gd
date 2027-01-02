extends Control
## Debug menu (main menu > Debug; PRD bakery-day-loop FR-11, ADR debug-menu-in-the-main-menu). One tab per area,
## each button changes [GameState] directly or calls the shared [DayCycle] rules, so testers reach any state in a few
## clicks and features stay free of debug code. A new area adds a tab to the .tscn and its handlers here.
## The status line under the title shows day, Obols, deck size and pantry total after every action.
## Back (or Esc) returns where the menu was opened from: the main menu when routed from it, or, when the GameMenu
## shows it as an overlay over a paused scene ([constant KEY_OVERLAY]), the game menu with that scene exactly as it was
## (it emits [signal back_requested] and the GameMenu closes it).

## Emitted by Back (or Esc) when shown as an overlay: the host closes it.
signal back_requested()

## Payload key: true when the menu is an overlay over a paused scene, not a routed scene.
const KEY_OVERLAY := &"overlay"
## Cards of a level-up offer whose rarity the Dungeon tab can force.
const FORCED_SLOTS := 3
## The Dungeon tab's "New run at" buttons: the biome's name and a map level it has.
const START_AT: Array[Array] = [["Forest", 2], ["Caves", 4], ["Sunlit depths", 6], ["Boss room", 7]]
## Set once the first level-up reveal of a save was watched; from then on taps skip its ritual.
const LEVEL_REVEAL_FLAG := &"level_reveal_seen"

## Folder whose CardData .tres files the Cards tab offers.
@export_dir var cards_dir: String = "res://data/cards"
## Recipe book read for the pantry fill and the pastries.
@export var recipe_book: RecipeBook = preload("res://data/recipe_book.tres")
## Pantry fill: how many of every ingredient of the recipe book.
@export_range(1, 99) var pantry_fill_amount: int = 5
## Pastries of every recipe "Add pastries" puts in today's stock.
@export_range(1, 99) var pastries_per_recipe: int = 3
## Obols added by the two Obols buttons.
@export var small_obols: int = 100
@export var large_obols: int = 1000
## Bones the Dungeon tab's "+N bones" adds to the live run.
@export_range(1, 999) var debug_bones: int = 10
## Story flags set by "Start fresh game at bakery" so the prologue and the intro count as seen.
@export var fresh_game_flags: Array[StringName] = [&"intro_seen"]
## Story flags set by "End game at bakery" on top of [member fresh_game_flags] and of every save-scoped once-only
## story beat flag of data/story (all onboarding counts as seen). Flags no story beat records, such as Obi's tour.
@export var end_game_flags: Array[StringName] = [&"night_shift_tour_seen", &"espresso_tour_seen",
		&"milk_tour_seen", StoryFacts.FIRST_PASTRY_STORY_FLAG, LEVEL_REVEAL_FLAG, MoonlightOnboarding.FLAG,
		ShopOnboarding.OPEN_FLAG, ShopOnboarding.SERVE_FLAG, ShopOnboarding.COUNTER_FLAG,
		ShopOnboarding.SLEEP_FLAG]
## Highest day the "Jump to day" control offers.
@export_range(1, 60) var max_jump_day: int = 10
## Obols the end game starts with.
@export var end_game_obols: int = 9999
## Popularity moved by the -/+ buttons of the Bakery tab.
@export_range(1, 100) var popularity_step: int = 10
## Familiar whose star chart the Familiars tab toggles.
@export var stars_familiar: StringName = &"obi"
## Every button, number field and text field is at least this high: room for a thumb on a phone.
@export_range(64, 160, 4) var control_height: int = 80
## How far a finger moves, in view pixels, before a tap becomes a scroll.
@export_range(0, 100) var scroll_deadzone: int = 24

@onready var _status_label: Label = %StatusLabel
@onready var _action_label: Label = %ActionLabel
@onready var _add_100_button: Button = %Add100ObolsButton
@onready var _add_1000_button: Button = %Add1000ObolsButton
@onready var _fill_pantry_button: Button = %FillPantryButton
@onready var _add_pastries_button: Button = %AddPastriesButton
@onready var _reopen_shop_button: Button = %ReopenShopButton
@onready var _sleep_button: Button = %SleepNowButton
@onready var _clear_compost_button: Button = %ClearCompostButton
## One CheckButton per catalog upgrade (FR-16), built in code from the catalog.
@onready var _upgrade_toggles: VBoxContainer = %UpgradeToggles
@onready var _popularity_slider: HSlider = %PopularitySlider
@onready var _popularity_minus_button: Button = %PopularityMinusButton
@onready var _popularity_plus_button: Button = %PopularityPlusButton
@onready var _popularity_value_label: Label = %PopularityValueLabel
@onready var _max_hp_spin: SpinBox = %MaxHpSpin
@onready var _set_max_hp_button: Button = %SetMaxHpButton
@onready var _unlock_door_button: Button = %UnlockDoorButton
@onready var _dungeon_box: VBoxContainer = %DungeonBox
@onready var _bakery_col: VBoxContainer = %UpgradesCol
@onready var _combat_box: VBoxContainer = %CombatBox
@onready var _deck_label: Label = %DeckLabel
@onready var _all_cards_list: ItemList = %AllCardsList
@onready var _deck_list: ItemList = %DeckList
@onready var _add_card_button: Button = %AddCardButton
@onready var _remove_card_button: Button = %RemoveCardButton
@onready var _reset_deck_button: Button = %ResetDeckButton
@onready var _hex_card_button: Button = %HexCardButton
@onready var _combat_test_button: Button = %CombatTestButton
## One rank SpinBox per star of the familiar's chart that can be lit (root and revealed constellations).
@onready var _star_toggles: VBoxContainer = %StarToggles
@onready var _grant_star_button: Button = %GrantStarButton
@onready var _reset_stars_button: Button = %ResetStarsButton
@onready var _fresh_game_button: Button = %FreshGameButton
@onready var _end_game_button: Button = %EndGameButton
@onready var _go_to_bakery_button: Button = %GoToBakeryButton
@onready var _skip_to_room_button: Button = %SkipToRoomButton
@onready var _delete_save_button: Button = %DeleteSaveButton
@onready var _back_button: Button = %BackButton

## The "Current HP" controls of the Dungeon tab (the live run) and of the Combat tab (the live fight).
var _run_hp: HpControl
var _fight_hp: HpControl
var _win_fight_button: Button
var _remove_enemies_button: Button
var _all_cards: Array[CardData] = []
var _is_overlay: bool = false
var _delete_save_armed: bool = false
## Upgrade id -> its toggle.
var _upgrade_buttons: Dictionary[StringName, CheckButton] = {}
## Star id -> its rank SpinBox (Familiars tab).
var _star_spins: Dictionary[StringName, SpinBox] = {}


func receive_payload(payload: Dictionary) -> void:
	_is_overlay = payload.get(KEY_OVERLAY, false)


func _ready() -> void:
	_all_cards = load_cards(cards_dir)
	_all_cards.sort_custom(func(a: CardData, b: CardData) -> bool: return a.display_name < b.display_name)
	for card: CardData in _all_cards:
		_all_cards_list.add_item(_card_line(card))
	_add_100_button.text = "+%d Obols" % small_obols
	_add_1000_button.text = "+%d Obols" % large_obols
	_fill_pantry_button.text = "Fill pantry (%d of every ingredient)" % pantry_fill_amount
	_add_100_button.pressed.connect(func() -> void: add_obols(small_obols))
	_add_1000_button.pressed.connect(func() -> void: add_obols(large_obols))
	_fill_pantry_button.pressed.connect(fill_pantry)
	_add_pastries_button.pressed.connect(add_pastries)
	_reopen_shop_button.pressed.connect(reopen_shop)
	_sleep_button.pressed.connect(sleep_now)
	_clear_compost_button.pressed.connect(clear_compost)
	var settings: BakerySettings = DayCycle.bakery_settings()
	_popularity_slider.min_value = settings.popularity_min
	_popularity_slider.max_value = settings.popularity_max
	_popularity_minus_button.text = "-%d" % popularity_step
	_popularity_plus_button.text = "+%d" % popularity_step
	_popularity_slider.value_changed.connect(func(value: float) -> void: set_popularity(roundi(value)))
	_popularity_minus_button.pressed.connect(func() -> void: change_popularity(-popularity_step))
	_popularity_plus_button.pressed.connect(func() -> void: change_popularity(popularity_step))
	_set_max_hp_button.pressed.connect(func() -> void: set_max_health(int(_max_hp_spin.value)))
	_unlock_door_button.pressed.connect(unlock_door)
	_run_hp = HpControl.new(_dungeon_box, _make_row("Current HP (exploring)"), "No run is active",
			func(value: int) -> void: set_run_health(value))
	_build_bone_buttons()
	_build_room_seed_controls()
	_build_reveal_controls()
	_fight_hp = HpControl.new(_combat_box, _make_row("Current HP (live fight)"), "No fight is running",
			func(value: int) -> void: set_fight_health(value))
	_win_fight_button = Button.new()
	_win_fight_button.text = "Win current fight"
	_win_fight_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_win_fight_button.pressed.connect(win_fight)
	_combat_box.add_child(_win_fight_button)
	for list: ItemList in [_all_cards_list, _deck_list]:
		list.gui_input.connect(_drag_list.bind(list))
	_add_card_button.pressed.connect(_on_add_card_pressed)
	_all_cards_list.item_activated.connect(func(_index: int) -> void: _on_add_card_pressed())
	_remove_card_button.pressed.connect(_on_remove_card_pressed)
	_deck_list.item_activated.connect(func(_index: int) -> void: _on_remove_card_pressed())
	_reset_deck_button.pressed.connect(reset_deck)
	_hex_card_button.pressed.connect(_on_hex_card_pressed)
	_combat_test_button.pressed.connect(func() -> void: SceneRouter.goto(&"combat_test"))
	_fresh_game_button.pressed.connect(start_fresh_game_at_bakery)
	_build_day_jump_controls()
	_end_game_button.pressed.connect(start_end_game_at_bakery)
	_go_to_bakery_button.pressed.connect(func() -> void: SceneRouter.goto(&"bakery"))
	_skip_to_room_button.pressed.connect(start_at_first_generated_room)
	_delete_save_button.pressed.connect(_on_delete_save_pressed)
	_delete_save_button.focus_exited.connect(_disarm_delete_save)
	_back_button.pressed.connect(go_back)
	_build_upgrade_toggles()
	EventBus.bakery_upgrades_changed.connect(_refresh)
	_build_star_toggles()
	_reset_stars_button.pressed.connect(reset_stars)
	_grant_star_button.pressed.connect(grant_star)
	EventBus.familiar_stars_changed.connect(func(_familiar_id: StringName) -> void: _refresh())
	_max_hp_spin.value = GameState.max_health
	_action_label.text = ""
	_fit_for_thumbs(self)
	_refresh()


## Makes every control below [param node], built in the scene or in code, [member control_height] high, and lets a finger that
## starts on a button scroll its tab.
func _fit_for_thumbs(node: Node) -> void:
	var scroll := node as ScrollContainer
	if scroll != null:
		scroll.scroll_deadzone = scroll_deadzone
	elif node is BaseButton or node is SpinBox or node is LineEdit:
		var control := node as Control
		control.custom_minimum_size.y = maxf(control.custom_minimum_size.y, control_height)
		if not node is SpinBox:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
	for child: Node in node.get_children():
		_fit_for_thumbs(child)


## A row of controls that goes on below when the screen is too narrow, with its name in front.
static func _make_row(title: String = "") -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override(&"h_separation", 16)
	row.add_theme_constant_override(&"v_separation", 12)
	if not title.is_empty():
		var label := Label.new()
		label.text = title
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)
	return row


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


#region Bakery
func add_obols(amount: int) -> void:
	GameState.add_obols(amount)
	_done("+%d Obols" % amount)


## Adds [member pantry_fill_amount] of every ingredient of the recipe book to the pantry.
func fill_pantry() -> void:
	var bundle: Dictionary[StringName, int] = {}
	for ingredient: IngredientData in recipe_book.ingredients:
		if ingredient != null and ingredient.id != &"":
			bundle[ingredient.id] = pantry_fill_amount
	# Quietly: no first-time reveals queue up (e.g. over a paused dungeon run), every recipe shows at once.
	RecipeDiscovery.discover_all_quietly(recipe_book.recipes)
	GameState.add_ingredients(bundle)
	_done("Pantry filled: %d of %d ingredients" % [pantry_fill_amount, bundle.size()])


## Adds [member pastries_per_recipe] of every recipe to today's pastries.
func add_pastries() -> void:
	var added: int = 0
	for recipe: RecipeData in recipe_book.recipes:
		if recipe != null and recipe.id != &"":
			GameState.add_crafted_good(recipe.id, pastries_per_recipe)
			added += pastries_per_recipe
	_done("Added %d pastries" % added)


## Lets today's shop session be held again (PRD cafe-and-popularity FR-11).
## The witch opens it at the shop sign on the next visit.
func reopen_shop() -> void:
	DayCycle.reopen_shop()
	_done("Shop reopened: popularity %d" % GameState.popularity)


## Goes to sleep without leaving the menu: the summary waits in GameState for the kitchen.
func sleep_now() -> void:
	var summary: DaySummary = DayCycle.sleep()
	_done("Slept: day %d ended, %d Obols earned. Now day %d" % [summary.day, summary.obols_earned, GameState.day])


## Debug: owns the upgrade [param id] for free (requirements ignored) or removes it (no refund).
func set_upgrade_owned(id: StringName, owned: bool) -> void:
	var upgrade: BakeryUpgrade = BakeryModifiers.catalog().find(id)
	var label: String = upgrade.display_name if upgrade != null else String(id)
	if owned:
		UpgradeShop.grant(id)
	else:
		UpgradeShop.remove(id)
	_done("%s %s" % [label, "owned" if owned else "removed"])


func _build_upgrade_toggles() -> void:
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade == null:
			continue
		var toggle := CheckButton.new()
		toggle.text = "%s  (%d)%s" % [upgrade.display_name, upgrade.cost, "" if upgrade.is_active() else "  (inactive)"]
		toggle.toggled.connect(func(on: bool) -> void: set_upgrade_owned(upgrade.id, on))
		_upgrade_toggles.add_child(toggle)
		_upgrade_buttons[upgrade.id] = toggle


## Sets the shop's popularity (through Popularity: clamped, the HUD follows).
func set_popularity(value: int) -> void:
	if value == GameState.popularity:
		return
	Popularity.set_value(value)
	_done("Popularity set to %d" % GameState.popularity)


## Moves the shop's popularity by [param delta] (through Popularity).
func change_popularity(delta: int) -> void:
	var applied: int = Popularity.change(delta)
	_done("Popularity %+d: now %d" % [applied, GameState.popularity])


func clear_compost() -> void:
	GameState.compost = {}
	EventBus.compost_changed.emit()
	_done("Compost cleared")
#endregion


#region Dungeon
func set_max_health(value: int) -> void:
	var run_control: LiveRunControl = LiveSession.run
	if run_control != null:
		# A run is live: only the run's base changes (GameState.max_health, the next runs' base, is left alone);
		# its max becomes base + the stars' bonus, current HP moves by the same delta.
		run_control.set_base_max_health(maxi(value, 1))
		_done("Run base max HP set to %d (the live run: %d / %d)" % [maxi(value, 1), run_control.get_health(),
				run_control.get_max_health()])
		return
	GameState.max_health = maxi(value, 1)
	_done("Max HP set to %d" % GameState.max_health)


## The Dungeon tab's "+N bones" and "+1 level" for the live run (their level-up offers open when play resumes).
func _build_bone_buttons() -> void:
	var row: HFlowContainer = _make_row()
	var bones_button := Button.new()
	bones_button.text = "+%d bones (live run)" % debug_bones
	bones_button.pressed.connect(func() -> void: add_run_bones(debug_bones))
	var level_button := Button.new()
	level_button.text = "+1 Obi level (live run)"
	level_button.pressed.connect(add_run_level)
	row.add_child(bones_button)
	row.add_child(level_button)
	_dungeon_box.add_child(row)
	_build_start_at_buttons()


## The Dungeon tab's "New run at" buttons: a new run straight into a room of each biome.
func _build_start_at_buttons() -> void:
	var row: HFlowContainer = _make_row("New run at")
	_dungeon_box.add_child(row)
	for target: Array in START_AT:
		var level: int = target[1]
		var button := Button.new()
		button.name = "StartAtLevel%d" % level
		button.text = "%s (%d)" % [target[0], level]
		button.tooltip_text = "New game with the intro skipped, straight into a dungeon run in a room of level %d" % level
		button.pressed.connect(start_at_level.bind(level))
		row.add_child(button)
		button.owner = self
		button.unique_name_in_owner = true


## The Dungeon tab's stitched-room controls: the seed of the room on screen and a rebuild from a seed (empty = the
## node's own).
func _build_room_seed_controls() -> void:
	var row: HFlowContainer = _make_row("Room seed (stitched room)")
	var field := LineEdit.new()
	field.placeholder_text = "seed (empty: the node's own)"
	field.custom_minimum_size = Vector2(420, 0)
	var show := Button.new()
	show.text = "Show seed"
	show.pressed.connect(func() -> void: field.text = room_seed_text())
	var rebuild := Button.new()
	rebuild.text = "Rebuild room"
	rebuild.pressed.connect(func() -> void: rebuild_room(field.text))
	row.add_child(field)
	row.add_child(show)
	row.add_child(rebuild)
	_remove_enemies_button = Button.new()
	_remove_enemies_button.text = "Remove all enemies from this room"
	_remove_enemies_button.pressed.connect(remove_room_enemies)
	row.add_child(_remove_enemies_button)
	_dungeon_box.add_child(row)
	var map_row: HFlowContainer = _make_row("Map seed (the dungeon map of this run)")
	var map_field := LineEdit.new()
	map_field.editable = false
	map_field.custom_minimum_size = Vector2(320, 0)
	var map_show := Button.new()
	map_show.text = "Show map seed"
	map_show.pressed.connect(func() -> void: map_field.text = map_seed_text())
	map_row.add_child(map_field)
	map_row.add_child(map_show)
	_dungeon_box.add_child(map_row)


## The seed the live run's map was generated from, as text ("not generated" for a map handed in, "no run" without a run).
func map_seed_text() -> String:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null:
		return "no run"
	var seed_value: int = run_control.get_map_seed()
	return "not generated" if seed_value < 0 else str(seed_value)


## The live room's seed as text ("hand-made" when it is not a stitched room, "no run" without a run).
func room_seed_text() -> String:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null:
		return "no run"
	var seed_value: int = run_control.get_room_seed()
	return "hand-made" if seed_value < 0 else str(seed_value)


## Rebuilds the live stitched room from [param seed_text] (empty: the node's own seed).
func rebuild_room(seed_text: String) -> void:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null:
		_done("No run is active")
		return
	var seed_value: int = int(seed_text) if seed_text.strip_edges().is_valid_int() else -1
	if run_control.rebuild_room(seed_value):
		_done("Room rebuilt (seed %s)" % room_seed_text())
	else:
		_done("The room cannot be rebuilt now (explore a stitched room)")


## Removes every enemy of the room the witch is in (no fights, no rewards); its doors open.
func remove_room_enemies() -> void:
	var run_control: LiveRunControl = LiveSession.run
	var gone: int = run_control.remove_room_enemies() if run_control != null else -1
	if gone < 0:
		_done("No room to clear right now (explore a dungeon room)")
	elif gone == 0:
		_done("This room has no enemies left")
	else:
		_done("Enemy groups removed: %d (no rewards)" % gone)


## Adds [param amount] bones (and Obi's EXP) to the live run; levels reached give their offers on resume.
func add_run_bones(amount: int) -> void:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null:
		_done("No run is active")
		return
	run_control.add_bones(amount)
	_done("+%d bones: %d bones, Obi level %d (offers open when you resume)" % [amount, run_control.get_bones(),
			run_control.get_level()])


## Adds the bones the live run needs for Obi's next level.
func add_run_level() -> void:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null:
		_done("No run is active")
		return
	run_control.add_level()
	_done("Obi level %d, %d bones (the offer opens when you resume)" % [run_control.get_level(), run_control.get_bones()])


## The Dungeon tab's level-up reveal: "Reset level reveal" and one rarity picker per card of the live run's offers.
func _build_reveal_controls() -> void:
	var reset := Button.new()
	reset.text = "Reset level reveal (the next one cannot be skipped)"
	reset.pressed.connect(reset_level_reveal)
	reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_dungeon_box.add_child(reset)
	var reset_moon := Button.new()
	reset_moon.text = "Reset Moonlight onboarding (hidden meter, forced first offer, reveal)"
	reset_moon.pressed.connect(reset_moonlight_onboarding)
	reset_moon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_dungeon_box.add_child(reset_moon)
	var row: HFlowContainer = _make_row("Force rarities (live run)")
	var forced: Array[int] = []
	if LiveSession.run != null:
		forced = LiveSession.run.get_forced_rarities()
	var pickers: Array[OptionButton] = []
	for slot: int in FORCED_SLOTS:
		var picker := OptionButton.new()
		picker.add_item("Random", 0)
		for rarity: CardData.Rarity in [CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON, CardData.Rarity.RARE]:
			picker.add_item(String(CardData.Rarity.find_key(rarity)).capitalize(), rarity + 1)
		picker.select(picker.get_item_index(forced[slot] + 1 if slot < forced.size() else 0))
		picker.disabled = LiveSession.run == null
		pickers.append(picker)
		row.add_child(picker)
	for picker: OptionButton in pickers:
		picker.item_selected.connect(func(_index: int) -> void:
			var rarities: Array[int] = []
			for each: OptionButton in pickers:
				rarities.append(each.get_selected_id() - 1)
			force_rarities(rarities))
	_dungeon_box.add_child(row)


func reset_level_reveal() -> void:
	GameState.set_flag(LEVEL_REVEAL_FLAG, false)
	_done("The next level-up reveal plays in full, as the first one of a save")


func reset_moonlight_onboarding() -> void:
	MoonlightOnboarding.reset()
	_done("The Moonlight meter is hidden again until its reveal plays, and the first offer of a run is fixed")


## The live run's next level-up offers get these rarities (-1 = rolled), until changed or the run ends.
func force_rarities(rarities: Array[int]) -> void:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null:
		_done("No run is active")
		return
	run_control.set_forced_rarities(rarities)
	var names: Array = rarities.map(func(rarity: int) -> String:
		return "random" if rarity < 0 else String(CardData.Rarity.find_key(rarity)).to_lower())
	_done("Next level-up offers: %s" % ", ".join(names))


## Sets the live run's current HP (Dungeon tab, while exploring). 0 ends the run like a lost fight when play resumes.
func set_run_health(value: int) -> void:
	var run_control: LiveRunControl = LiveSession.run
	if run_control == null or not run_control.can_set_health():
		_done("No run to edit right now")
		return
	run_control.set_health(value)
	_done("Run HP set to %d / %d%s" % [run_control.get_health(), run_control.get_max_health(),
			" (the run is lost when you resume)" if run_control.get_health() <= 0 else ""])


## Sets the witch's HP in the live fight at once (Combat tab). 0 kills her: the fight is lost when play resumes.
func set_fight_health(value: int) -> void:
	var fight: LiveFightControl = LiveSession.active_fight()
	if fight == null:
		_done("No fight is running")
		return
	var max_hp: int = fight.get_max_health()
	fight.set_health(value)
	_done("Fight HP set to %d / %d%s" % [clampi(value, 0, max_hp), max_hp,
			" (the fight is lost when you resume)" if value <= 0 else ""])


## Wins the live fight (Combat tab): the victory and its rewards play when play resumes.
func win_fight() -> void:
	var fight: LiveFightControl = LiveSession.active_fight()
	if fight == null:
		_done("No fight is running")
		return
	fight.win()
	_done("Fight won (it ends when you resume)")


func unlock_door() -> void:
	GameState.door_used_today = false
	_done("Door unlocked for today")
#endregion


#region Cards
## Every non-token, non-hexed, non-hidden CardData in [param dir], inactive cards included (listed as "(inactive)" so they
## can be tried; other files are skipped).
static func load_cards(dir: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tres"):
			continue
		var res: Resource = load(dir.path_join(file))
		if res is CardData and not (res as CardData).token and not (res as CardData).hexed and not (res as CardData).hidden:
			out.append(res as CardData)
	return out


## The deck the Cards tab shows and edits: the live run's deck during an expedition, else [member GameState.deck].
func edited_deck() -> Array[CardData]:
	return LiveSession.run.get_deck() if LiveSession.run != null else GameState.deck


func _set_edited_deck(cards: Array[CardData]) -> void:
	if LiveSession.run != null:
		LiveSession.run.set_deck(cards)
	else:
		GameState.set_deck(cards)


func _deck_name() -> String:
	return "expedition deck" if LiveSession.run != null else "deck"


func add_card(card: CardData) -> void:
	var cards: Array[CardData] = edited_deck().duplicate()
	cards.append(card)
	_set_edited_deck(cards)
	_done("Added %s to the %s" % [card.display_name, _deck_name()])


func remove_card_at(index: int) -> void:
	var cards: Array[CardData] = edited_deck().duplicate()
	if index < 0 or index >= cards.size():
		return
	var removed: CardData = cards.pop_at(index)
	_set_edited_deck(cards)
	_done("Removed %s from the %s" % [removed.display_name, _deck_name()])


## Hexes the deck copy at [param index], or unhexes it when it is hexed, for free (PRD hexed-cards). The expedition's
## deck during a run.
func toggle_hex_at(index: int) -> void:
	var cards: Array[CardData] = edited_deck().duplicate()
	if index < 0 or index >= cards.size():
		return
	var replacement: CardData = CardHexes.flipped(cards[index])
	if replacement == null:
		_done("%s has no hexed version" % cards[index].display_name)
		return
	var was_hexed: bool = cards[index].hexed
	cards[index] = replacement
	_set_edited_deck(cards)
	_done("%s %s" % [replacement.display_name, "unhexed" if was_hexed else "hexed"])


## Resets the deck (the expedition's during a run) to the starting deck of data/new_game.tres.
func reset_deck() -> void:
	var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
	_set_edited_deck(config.get_starting_cards() if config != null else [] as Array[CardData])
	_done("%s reset to the starting deck" % _deck_name().capitalize())


## An [ItemList] scrolls by wheel and bar only: this lets a finger drag its lines.
func _drag_list(event: InputEvent, list: ItemList) -> void:
	var drag := event as InputEventScreenDrag
	if drag != null:
		list.get_v_scroll_bar().value -= drag.relative.y


func _on_add_card_pressed() -> void:
	var selected: PackedInt32Array = _all_cards_list.get_selected_items()
	if selected.is_empty():
		_done("Select a card to add")
		return
	add_card(_all_cards[selected[0]])
	_all_cards_list.select(selected[0])


func _on_hex_card_pressed() -> void:
	var selected: PackedInt32Array = _deck_list.get_selected_items()
	if selected.is_empty():
		_done("Select a deck card to hex or unhex")
		return
	toggle_hex_at(selected[0])
	if _deck_list.item_count > 0:
		_deck_list.select(mini(selected[0], _deck_list.item_count - 1))


func _on_remove_card_pressed() -> void:
	var selected: PackedInt32Array = _deck_list.get_selected_items()
	if selected.is_empty():
		_done("Select a deck card to remove")
		return
	remove_card_at(selected[0])
	if _deck_list.item_count > 0:
		_deck_list.select(mini(selected[0], _deck_list.item_count - 1))
#endregion


#region Familiars
## Debug: sets the rank of the star [param id] of [member stars_familiar] for free (0 puts it out, requirements
## ignored; stars are bought as needed so none is spent that was not bought).
func set_star_rank(id: StringName, rank: int) -> void:
	var chart: StarChartData = StarChart.chart_of(stars_familiar)
	var star: StarData = chart.find_star(id) if chart != null else null
	var label: String = star.display_name if star != null else String(id)
	StarChart.set_rank(stars_familiar, id, rank)
	_refresh_familiar_run()
	_done("%s rank %d" % [label, StarChart.rank(stars_familiar, id)])


## Debug: one more star bought for [member stars_familiar], free.
func grant_star() -> void:
	StarChart.grant_star(stars_familiar)
	_done("+1 star (%d bought)" % StarChart.bought(stars_familiar))


## Debug: forgets every star bought and spent of [member stars_familiar] (no refund).
func reset_stars() -> void:
	StarChart.reset(stars_familiar)
	_refresh_familiar_run()
	_done("%s's stars reset" % String(stars_familiar).capitalize())


## The live run reads the new stars from its next fight on (max HP follows at once).
func _refresh_familiar_run() -> void:
	if LiveSession.run != null:
		LiveSession.run.refresh_familiar_modifiers()


func _build_star_toggles() -> void:
	var chart: StarChartData = StarChart.chart_of(stars_familiar)
	if chart == null:
		return
	for star: StarData in chart.revealed_stars():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var name_label := Label.new()
		var effect: String = star.effect_text()
		name_label.text = "%s%s" % [star.display_name, ("  (per rank: " + effect + ")") if not effect.is_empty() else ""]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(name_label)
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = star.max_rank
		spin.step = 1
		spin.value_changed.connect(func(value: float) -> void: set_star_rank(star.id, int(value)))
		row.add_child(spin)
		_star_toggles.add_child(row)
		_star_spins[star.id] = spin


#endregion


## Resets GameState, marks the prologue and intro as seen and lands in the kitchen on day 1.
func start_fresh_game_at_bakery() -> void:
	GameState.start_new_game()
	for flag: StringName in fresh_game_flags:
		GameState.set_flag(flag)
	SaveGame.replace_with_current(&"debug_fresh")
	SceneRouter.goto(&"bakery")


## Bakery tab row: a day SpinBox and "Jump to day" ([method jump_to_day]).
func _build_day_jump_controls() -> void:
	var row: HFlowContainer = _make_row("New game on day")
	var spin := SpinBox.new()
	spin.min_value = 1
	spin.max_value = max_jump_day
	spin.value = 6
	var jump := Button.new()
	jump.text = "Jump to day"
	jump.tooltip_text = "A new game on that morning with the stars, Obols, popularity and upgrades of data/balance/day_progress.tres"
	jump.pressed.connect(func() -> void: jump_to_day(int(spin.value)))
	row.add_child(spin)
	row.add_child(jump)
	var header := Label.new()
	header.text = "Jump to day (balance schedule)"
	_bakery_col.add_child(header)
	_bakery_col.add_child(row)


## A new game on the morning of day [param day] as a good player is assumed to reach it (see [DayJump]): that day's
## stars, Obols, popularity and upgrades, onboarding seen from day 2; then the kitchen.
func jump_to_day(day: int) -> void:
	DayJump.apply(day, DayJump.progress(), fresh_game_flags, end_game_story_flags())
	SaveGame.replace_with_current(&"debug_jump_day")
	SceneRouter.goto(&"bakery")


## Debug "skip to the first room": a new game with the prologue and intro seen, then straight into a dungeon run that
## starts past the edge of the abyss (no edge fight) in the first stitched room.
func start_at_first_generated_room() -> void:
	_start_skipped_run(&"debug_skip_to_room", {SceneRouter.KEY_SKIP_TO_GENERATED: true})


## Debug "New run at": the same, in a room of map level [param level] (the last level: the boss's room).
func start_at_level(level: int) -> void:
	_start_skipped_run(&"debug_start_at", {SceneRouter.KEY_SKIP_TO_LEVEL: level})


func _start_skipped_run(reason: StringName, payload: Dictionary) -> void:
	GameState.start_new_game()
	for flag: StringName in fresh_game_flags:
		GameState.set_flag(flag)
	SaveGame.replace_with_current(reason)
	SceneRouter.goto(&"dungeon", payload)


## Buys every star up to the cap for free and spends them one rank at a time round the chart (every star gets a rank
## before any gets a second), so every branch is lit and the ranks that are left deepen it from the root outwards.
func fill_stars() -> void:
	var chart: StarChartData = StarChart.chart_of(stars_familiar)
	if chart == null:
		return
	GameState.set_stars_bought(stars_familiar, maxi(StarChart.bought(stars_familiar), chart.star_cap()))
	var spent_one: bool = true
	while spent_one:
		spent_one = false
		for star: StarData in chart.revealed_stars():
			if StarChart.spend(stars_familiar, star.id):
				spent_one = true


## Debug "end game": a new game with every onboarding skipped (prologue, intro, Obi's tours and nudges: every
## save-scoped once-only story beat counts as played), every active upgrade owned, the stars of
## [member stars_familiar] bought up to the cap and spent down its chart, popularity at its maximum, [member end_game_obols] Obols and a full pantry (every ingredient discovered, every recipe
## shown); then the
## kitchen on day 1. The deck stays the starting deck (the Cards tab adds more).
func start_end_game_at_bakery() -> void:
	GameState.start_new_game()
	for flag: StringName in end_game_story_flags():
		GameState.set_flag(flag)
	for upgrade: BakeryUpgrade in BakeryModifiers.catalog().upgrades:
		if upgrade != null and upgrade.is_active():
			UpgradeShop.grant(upgrade.id)
	BookTabs.reveal_all_quietly()
	fill_stars()
	Popularity.set_value(DayCycle.bakery_settings().popularity_max)
	GameState.add_obols(end_game_obols - GameState.obols)
	fill_pantry()
	SaveGame.replace_with_current(&"debug_end_game")
	SceneRouter.goto(&"bakery")


## Every story flag the end game sets: [member fresh_game_flags], [member end_game_flags] and the flag of every
## save-scoped once-only beat of data/story (beats once per context value are left out: their flag has a suffix).
func end_game_story_flags() -> Array[StringName]:
	var flags: Array[StringName] = []
	flags.append_array(fresh_game_flags)
	flags.append_array(end_game_flags)
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			var flag: StringName = beat.get_once_flag()
			if not flags.has(flag):
				flags.append(flag)
	return flags


func go_back() -> void:
	if _is_overlay:
		back_requested.emit()
	else:
		SceneRouter.goto(&"main_menu")


## Two presses: the first arms the button, the second deletes the save file (the running game is untouched).
func _on_delete_save_pressed() -> void:
	if not _delete_save_armed:
		_delete_save_armed = true
		_delete_save_button.text = "Really delete the save?"
		return
	SaveGame.delete_save()
	_disarm_delete_save()
	_done("Save deleted")


func _disarm_delete_save() -> void:
	_delete_save_armed = false
	_delete_save_button.text = "Delete save"


func _done(message: String) -> void:
	_action_label.text = message
	_refresh()


func _refresh() -> void:
	var pantry: int = 0
	for id: StringName in GameState.ingredients:
		pantry += GameState.ingredients[id]
	var pastries: int = 0
	for id: StringName in GameState.crafted_goods:
		pastries += GameState.crafted_goods[id]
	var run_control: LiveRunControl = LiveSession.run
	var deck: Array[CardData] = edited_deck()
	var deck_text: String = "Deck %d cards" % GameState.deck.size()
	if run_control != null and deck != GameState.deck:
		deck_text = "Deck %d cards (expedition %d)" % [GameState.deck.size(), deck.size()]
	var popularity_line: String = str(GameState.popularity)
	_status_label.text = "Day %d   |   %d Obols   |   Popularity %s   |   %s   |   Pantry %d   |   Pastries %d   |   Max HP %d   |   Door %s   |   Stars %d/%d bought (%d spent)" % [
		GameState.day, GameState.obols, popularity_line, deck_text, pantry, pastries, GameState.max_health,
		"used today" if GameState.door_used_today else "open", StarChart.bought(stars_familiar),
		StarChart.cap(stars_familiar), StarChart.spent(stars_familiar)]
	_deck_list.clear()
	_deck_label.text = "Current expedition deck" if run_control != null else "Current deck"
	for card: CardData in deck:
		_deck_list.add_item(_card_line(card))
	_run_hp.refresh(run_control != null and run_control.can_set_health(),
			run_control.get_health() if run_control != null else 0,
			run_control.get_max_health() if run_control != null else 0)
	var fight: LiveFightControl = LiveSession.active_fight()
	_fight_hp.refresh(fight != null, fight.get_health() if fight != null else 0,
			fight.get_max_health() if fight != null else 0)
	_win_fight_button.disabled = fight == null
	_remove_enemies_button.disabled = run_control == null or not run_control.can_set_health()
	_max_hp_spin.value = run_control.get_base_max_health() if run_control != null else GameState.max_health
	_delete_save_button.disabled = not SaveGame.has_save_file()
	_popularity_slider.set_value_no_signal(GameState.popularity)
	_popularity_value_label.text = popularity_line
	for id: StringName in _upgrade_buttons:
		_upgrade_buttons[id].set_pressed_no_signal(GameState.bakery_upgrades.has(id))
	for id: StringName in _star_spins:
		_star_spins[id].set_value_no_signal(StarChart.rank(stars_familiar, id))


func _card_line(card: CardData) -> String:
	return "%s%s%s  (cost %d)" % [card.display_name, " [hexed]" if card.hexed else "",
			"" if card.is_active() else " (inactive)", card.cost]


## One "Current HP" control in the row it is given: a SpinBox 0..max with "Full heal" and "Set to 1". [member apply] gets the new value;
## [method refresh] shows the live health, or [member idle_text] and disabled buttons when there is nothing to edit.
class HpControl:
	extends RefCounted

	var apply: Callable
	var idle_text: String
	var spin: SpinBox
	var full_button: Button
	var one_button: Button
	var note: Label
	var _max: int = 1

	func _init(parent: Container, row: Container, p_idle_text: String, p_apply: Callable) -> void:
		apply = p_apply
		idle_text = p_idle_text
		parent.add_child(row)
		spin = SpinBox.new()
		spin.custom_minimum_size = Vector2(180, 0)
		spin.min_value = 0
		spin.max_value = 999
		spin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(spin)
		var set_button := Button.new()
		set_button.text = "Set HP"
		set_button.custom_minimum_size = Vector2(180, 0)
		set_button.pressed.connect(func() -> void: apply.call(int(spin.value)))
		row.add_child(set_button)
		full_button = Button.new()
		full_button.text = "Full heal"
		full_button.custom_minimum_size = Vector2(180, 0)
		full_button.pressed.connect(func() -> void: apply.call(_max))
		row.add_child(full_button)
		one_button = Button.new()
		one_button.text = "Set to 1"
		one_button.custom_minimum_size = Vector2(180, 0)
		one_button.pressed.connect(func() -> void: apply.call(1))
		row.add_child(one_button)
		note = Label.new()
		note.text = idle_text
		parent.add_child(note)
		set_button.set_meta(&"hp_set_button", true)
		spin.set_meta(&"hp_set_button", set_button)

	func refresh(enabled: bool, health: int, max_health: int) -> void:
		_max = maxi(max_health, 1)
		spin.max_value = _max
		spin.editable = enabled
		(spin.get_meta(&"hp_set_button") as Button).disabled = not enabled
		full_button.disabled = not enabled
		one_button.disabled = not enabled
		if enabled:
			spin.set_value_no_signal(health)
			note.text = "HP %d / %d" % [health, max_health]
		else:
			note.text = idle_text
