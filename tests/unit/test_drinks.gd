extends GutTest
## Drinks (PRD cafe-and-popularity FR-28): DrinkMenu unlocking by owned upgrades (in-memory fixtures) and the
## invariants of the shipped data/drinks (loads, unique ids, required upgrades exist, prices above 0; no values pinned).

const MENU_PATH := "res://data/drinks/drink_menu.tres"
const CATALOG_PATH := "res://data/bakery/upgrade_catalog.tres"


func after_each() -> void:
	DayCycle.reset_overrides()


func _drink(id: StringName, requires: StringName) -> DrinkData:
	var d := DrinkData.new()
	d.id = id
	d.requires_upgrade = requires
	d.price = 1
	return d


func test_menu_unlocks_drinks_by_owned_upgrade() -> void:
	var free := _drink(&"water", &"")
	var espresso := _drink(&"espresso", &"machine")
	var cappuccino := _drink(&"cappuccino", &"steamer")
	var menu := DrinkMenu.new()
	menu.drinks = [free, espresso, cappuccino] as Array[DrinkData]
	assert_eq(menu.unlocked([] as Array[StringName]), [free] as Array[DrinkData], "no upgrade: only free drinks")
	assert_eq(menu.unlocked([&"machine"] as Array[StringName]), [free, espresso] as Array[DrinkData])
	assert_eq(menu.unlocked([&"steamer", &"machine"] as Array[StringName]), [free, espresso, cappuccino] as Array[DrinkData],
			"menu order kept")


func test_day_cycle_reads_the_unlocked_drinks_from_game_state() -> void:
	var espresso := _drink(&"espresso", &"machine")
	var menu := DrinkMenu.new()
	menu.drinks = [espresso] as Array[DrinkData]
	DayCycle.drink_menu_override = menu
	var owned: Array[StringName] = GameState.bakery_upgrades.duplicate()
	GameState.bakery_upgrades.clear()
	assert_true(DayCycle.unlocked_drinks().is_empty())
	GameState.bakery_upgrades.append(&"machine")
	assert_eq(DayCycle.unlocked_drinks(), [espresso] as Array[DrinkData])
	GameState.bakery_upgrades = owned


func test_shipped_drinks_are_well_formed() -> void:
	var menu: DrinkMenu = load(MENU_PATH) as DrinkMenu
	var catalog: UpgradeCatalog = load(CATALOG_PATH) as UpgradeCatalog
	assert_not_null(menu, "the drink menu loads")
	assert_not_null(catalog)
	if menu == null or catalog == null:
		return
	assert_false(menu.drinks.is_empty(), "there is something to brew")
	var ids: Dictionary[StringName, bool] = {}
	for drink: DrinkData in menu.drinks:
		assert_not_null(drink, "no empty slot in the menu")
		if drink == null:
			continue
		assert_ne(drink.id, &"", "a drink has an id")
		assert_false(ids.has(drink.id), "unique drink %s" % drink.id)
		ids[drink.id] = true
		assert_gt(drink.price, 0, "%s has a price" % drink.id)
		assert_true(drink.shots >= 1 and drink.shots <= EspressoBrew.MAX_SHOTS, "%s: shots the grinder can make" % drink.id)
		assert_ne(drink.display_name.strip_edges(), "", "%s has a name" % drink.id)
		if drink.requires_upgrade != &"":
			assert_not_null(catalog.find(drink.requires_upgrade),
					"%s requires %s, which the upgrade catalog sells" % [drink.id, drink.requires_upgrade])
	for file: String in DirAccess.get_files_at("res://data/drinks"):
		if file.ends_with(".tres") and file != MENU_PATH.get_file():
			var drink: DrinkData = load("res://data/drinks/" + file) as DrinkData
			assert_not_null(drink, "%s is a DrinkData" % file)
			if drink != null:
				assert_true(ids.has(drink.id), "%s is listed in the menu" % file)


func test_some_espresso_drink_is_brewable_once_its_machine_is_owned() -> void:
	var menu: DrinkMenu = load(MENU_PATH) as DrinkMenu
	var catalog: UpgradeCatalog = load(CATALOG_PATH) as UpgradeCatalog
	var machines: Array[StringName] = []
	for upgrade: BakeryUpgrade in catalog.upgrades:
		if upgrade != null and upgrade.unlocks_espresso_machine:
			machines.append(upgrade.id)
	assert_false(machines.is_empty(), "an upgrade brings the espresso machine")
	var without_milk: int = 0
	for drink: DrinkData in menu.unlocked(machines):
		if not drink.needs_milk:
			without_milk += 1
	assert_gt(without_milk, 0, "the machine alone brews some drink")


func test_milk_drinks_need_the_upgrade_that_brings_the_milk_steamer() -> void:
	var menu: DrinkMenu = load(MENU_PATH) as DrinkMenu
	var catalog: UpgradeCatalog = load(CATALOG_PATH) as UpgradeCatalog
	for drink: DrinkData in menu.drinks:
		if drink == null or not drink.needs_milk:
			continue
		var upgrade: BakeryUpgrade = catalog.find(drink.requires_upgrade)
		assert_true(upgrade != null and upgrade.unlocks_milk_steamer,
				"%s needs milk, so its upgrade brings the milk steamer (else it is never brewable)" % drink.id)


func test_the_milk_steamer_flag_is_summed_from_owned_upgrades() -> void:
	var steamer := BakeryUpgrade.new()
	steamer.id = &"steamer"
	steamer.unlocks_milk_steamer = true
	var catalog := UpgradeCatalog.new()
	catalog.upgrades = [steamer] as Array[BakeryUpgrade]
	assert_false(BakeryModifiers.from_owned(catalog, [] as Array[StringName]).milk_steamer)
	assert_true(BakeryModifiers.from_owned(catalog, [&"steamer"] as Array[StringName]).milk_steamer)
