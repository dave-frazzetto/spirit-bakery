extends GutTest
## Bakery upgrades (PRD bakery-day-loop FR-12, FR-14, FR-16): BakeryModifiers sums, UpgradeShop visibility and
## buying, and data invariants of the catalog. In-memory catalog injected through BakeryModifiers.catalog_override.

var _catalog: UpgradeCatalog


func _upgrade(id: StringName, cost: int, requires: Array[StringName] = []) -> BakeryUpgrade:
	var u := BakeryUpgrade.new()
	u.id = id
	u.cost = cost
	u.requires = requires
	return u


func before_each() -> void:
	var cafe := _upgrade(&"cafe", 10)
	var coffee := _upgrade(&"coffee", 20, [&"cafe"] as Array[StringName])
	var fancy := _upgrade(&"fancy", 30, [&"coffee"] as Array[StringName])
	fancy.extra_plan_slots = 2
	var mixer := _upgrade(&"mixer", 5)
	mixer.extra_plan_slots = 1
	var fridge := _upgrade(&"fridge", 50)
	fridge.ingredients_never_spoil = true
	var garden := _upgrade(&"garden", 40)
	garden.unlocks_garden = true
	_catalog = UpgradeCatalog.new()
	_catalog.upgrades = [cafe, coffee, fancy, mixer, fridge, garden] as Array[BakeryUpgrade]
	BakeryModifiers.catalog_override = _catalog
	GameState.start_new_game()


func after_each() -> void:
	BakeryModifiers.reset_overrides()
	GameState.start_new_game()


func test_no_upgrades_means_no_modifiers() -> void:
	var mods: BakeryModifiers = BakeryModifiers.from_owned(_catalog, [] as Array[StringName])
	assert_eq(mods.extra_plan_slots, 0)
	assert_eq(mods.extra_pastries_per_slot, 0)
	assert_false(mods.ingredients_never_spoil)
	assert_false(mods.garden)


func test_modifiers_sum_owned_effects_and_ignore_unknown_or_duplicate_ids() -> void:
	var owned: Array[StringName] = [&"cafe", &"coffee", &"fancy", &"fridge", &"garden", &"nope", &"cafe", &"fancy"]
	var mods: BakeryModifiers = BakeryModifiers.from_owned(_catalog, owned)
	assert_eq(mods.extra_plan_slots, 2, "fancy counted once, mixer not owned")
	assert_true(mods.ingredients_never_spoil)
	assert_true(mods.garden)


func test_current_reads_game_state() -> void:
	GameState.bakery_upgrades.append(&"mixer")
	assert_eq(BakeryModifiers.current().extra_plan_slots, 1)


func test_plan_slots_are_the_settings_base_plus_owned_extra_slots() -> void:
	var settings := BakerySettings.new()
	settings.plan_slots = 3
	DayCycle.bakery_settings_override = settings
	assert_eq(DayCycle.plan_slots(), 3)
	GameState.bakery_upgrades.append(&"mixer")
	assert_eq(DayCycle.plan_slots(), 4, "an extra-slot upgrade adds one")
	DayCycle.reset_overrides()


func test_upgrades_with_missing_requirements_are_hidden() -> void:
	var ids := func(list: Array[BakeryUpgrade]) -> Array[StringName]:
		var out: Array[StringName] = []
		for u: BakeryUpgrade in list:
			out.append(u.id)
		return out
	assert_eq(ids.call(UpgradeShop.visible_upgrades(_catalog, [] as Array[StringName])),
			[&"cafe", &"mixer", &"fridge", &"garden"] as Array[StringName])
	assert_eq(ids.call(UpgradeShop.visible_upgrades(_catalog, [&"cafe"] as Array[StringName])),
			[&"cafe", &"coffee", &"mixer", &"fridge", &"garden"] as Array[StringName], "owned ones stay visible")


func test_an_inactive_upgrade_is_hidden_and_not_for_sale_but_works_when_granted() -> void:
	var mixer: BakeryUpgrade = _catalog.find(&"mixer")
	mixer.active = false
	assert_false(UpgradeShop.visible_upgrades(_catalog, [] as Array[StringName]).has(mixer), "hidden from the shop")
	assert_false(UpgradeShop.can_buy(mixer, [] as Array[StringName], 999), "not for sale")
	assert_true(UpgradeShop.grant(&"mixer"), "the debug menu can still grant it")
	assert_eq(BakeryModifiers.current().extra_plan_slots, mixer.extra_plan_slots, "and its effect applies")


func test_can_buy_needs_obols_requirements_and_not_owned() -> void:
	var coffee: BakeryUpgrade = _catalog.find(&"coffee")
	assert_false(UpgradeShop.can_buy(coffee, [] as Array[StringName], 999), "requirement missing")
	assert_false(UpgradeShop.can_buy(coffee, [&"cafe"] as Array[StringName], coffee.cost - 1), "too poor")
	assert_true(UpgradeShop.can_buy(coffee, [&"cafe"] as Array[StringName], coffee.cost))
	assert_false(UpgradeShop.can_buy(coffee, [&"cafe", &"coffee"] as Array[StringName], 999), "already owned")


func test_buy_spends_obols_owns_and_signals() -> void:
	var cafe: BakeryUpgrade = _catalog.find(&"cafe")
	GameState.add_obols(cafe.cost + 4)
	watch_signals(EventBus)
	assert_true(UpgradeShop.buy(&"cafe"))
	assert_eq(GameState.obols, 4)
	assert_true(GameState.bakery_upgrades.has(&"cafe"))
	assert_signal_emitted(EventBus, "bakery_upgrades_changed")
	assert_false(UpgradeShop.buy(&"cafe"), "bought once")
	assert_eq(GameState.obols, 4)
	assert_false(UpgradeShop.buy(&"fridge"), "unaffordable")
	assert_false(GameState.bakery_upgrades.has(&"fridge"))
	assert_false(UpgradeShop.buy(&"nope"), "unknown id")


func test_debug_grant_and_remove() -> void:
	assert_true(UpgradeShop.grant(&"fancy"), "free, requirements ignored")
	assert_eq(GameState.obols, 0)
	assert_true(GameState.bakery_upgrades.has(&"fancy"))
	assert_false(UpgradeShop.grant(&"fancy"))
	watch_signals(EventBus)
	assert_true(UpgradeShop.remove(&"fancy"))
	assert_false(GameState.bakery_upgrades.has(&"fancy"))
	assert_signal_emitted(EventBus, "bakery_upgrades_changed")
	assert_false(UpgradeShop.remove(&"fancy"))


func test_new_game_clears_upgrades() -> void:
	UpgradeShop.grant(&"cafe")
	GameState.start_new_game()
	assert_true(GameState.bakery_upgrades.is_empty())


func test_catalog_data_invariants() -> void:
	BakeryModifiers.reset_overrides()
	var catalog: UpgradeCatalog = BakeryModifiers.catalog()
	assert_false(catalog.upgrades.is_empty(), "catalog has upgrades")
	var ids: Dictionary[StringName, bool] = {}
	for u: BakeryUpgrade in catalog.upgrades:
		assert_not_null(u)
		assert_ne(u.id, &"", "upgrade has an id")
		assert_false(ids.has(u.id), "unique id %s" % u.id)
		ids[u.id] = true
		assert_true(u.cost >= 0)
	var active: int = 0
	for u: BakeryUpgrade in catalog.upgrades:
		for req: StringName in u.requires:
			assert_true(ids.has(req), "%s requires a known upgrade %s" % [u.id, req])
			assert_ne(req, u.id)
		if u.is_active():
			active += 1
	assert_gt(active, 0, "something is on sale")
	# Every active upgrade becomes visible once everything is owned (no requirement cycles hide one forever).
	var all_owned: Array[StringName] = []
	all_owned.assign(ids.keys())
	assert_eq(UpgradeShop.visible_upgrades(catalog, all_owned).size(), active)
	var reachable: Array[StringName] = []
	var grew := true
	while grew:
		grew = false
		for u: BakeryUpgrade in UpgradeShop.visible_upgrades(catalog, reachable):
			if not reachable.has(u.id):
				reachable.append(u.id)
				grew = true
	assert_eq(reachable.size(), active, "every active upgrade can be reached by buying its requirements")
