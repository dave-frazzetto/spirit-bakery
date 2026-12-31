extends GutTest
## A bakery saved before a rename loads whole, under the new names (RenamedIds, SaveReader, GameStateCodec). On the real
## data: every renamed id is put in each place of the save where its kind is stored.


func after_each() -> void:
	GameState.start_new_game()


## The renamed ids whose new name is in [param living]: old id -> new id.
func _renamed(living: Array[StringName]) -> Dictionary[StringName, StringName]:
	var out: Dictionary[StringName, StringName] = {}
	for old: StringName in RenamedIds.CURRENT:
		if RenamedIds.CURRENT[old] in living:
			out[old] = RenamedIds.CURRENT[old]
	return out


func _ids(items: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for item: Resource in items:
		out.append(item.get("id"))
	return out


func _entry(item: StringName, drink: bool) -> Dictionary:
	var entry := ShopCustomer.new()
	entry.kind = ShopCustomer.Kind.GUEST
	entry.recipe_id = item
	entry.drink = drink
	entry.taken_id = &"" if drink else item
	return entry.to_dict()


func _load(saved: Dictionary) -> void:
	GameState.start_new_game()
	assert_eq(GameState.from_dict(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "", "the old save loads")


func test_pantry_goods_and_log_keep_their_content() -> void:
	var ingredients: Dictionary[StringName, StringName] = _renamed(_ids(DayCycle.book().ingredients))
	var recipes: Dictionary[StringName, StringName] = _renamed(_ids(DayCycle.book().recipes))
	var drinks: Dictionary[StringName, StringName] = _renamed(_ids(DayCycle.drink_menu().drinks))
	GameState.start_new_game()
	var saved: Dictionary = GameState.to_dict()
	var pantry: Dictionary = {}
	for old: StringName in ingredients:
		pantry[String(old)] = 3
	var goods: Dictionary = {}
	var seen: Dictionary = {}
	var entries: Array = []
	for old: StringName in recipes:
		goods[String(old)] = 2
		seen[String(old)] = true
		entries.append(_entry(old, false))
	for old: StringName in drinks:
		entries.append(_entry(old, true))
	var compost: Dictionary = pantry.merged(goods)
	saved.merge({"ingredients": pantry, "discovered_ingredients": pantry.keys(), "recipes_seen": seen, "crafted_goods": goods,
			"jinxed_goods": goods, "compost": compost, "shop_log": entries}, true)
	var summary: Dictionary = DaySummary.new().to_dict()
	summary.merge({"leftovers": goods, "garden_gained": pantry, "garden_used": compost, "customers": entries}, true)
	saved["last_day_summary"] = summary
	_load(saved)
	for id: StringName in ingredients.values():
		assert_eq(GameState.get_ingredient_count(id), 3, "%s in the pantry" % id)
		assert_eq(GameState.get_compost_count(id), 3, "%s in the compost" % id)
		assert_true(GameState.is_ingredient_discovered(id), "%s is discovered" % id)
		assert_eq(GameState.last_day_summary.garden_gained.get(id, 0), 3)
	for id: StringName in recipes.values():
		assert_eq(GameState.get_crafted_count(id), 2, "%s on the shelf" % id)
		assert_eq(GameState.get_jinxed_count(id), 2)
		assert_true(GameState.recipes_seen.get(id, false), "%s was looked at" % id)
		assert_eq(GameState.last_day_summary.leftovers.get(id, 0), 2)
	var sold: Array = GameState.shop_log.map(func(entry: ShopCustomer) -> StringName: return entry.recipe_id)
	assert_eq(sold, recipes.values() + drinks.values())


func test_upgrades_and_stars_stay_bought() -> void:
	var upgrades: Dictionary[StringName, StringName] = _renamed(_ids(BakeryModifiers.catalog().upgrades))
	GameState.start_new_game()
	var saved: Dictionary = GameState.to_dict()
	saved["bakery_upgrades"] = upgrades.keys()
	var stars: Dictionary = {}
	var bought: Dictionary = {}
	for familiar: FamiliarData in FamiliarModifiers.roster().familiars:
		if familiar == null or familiar.star_chart == null:
			continue
		var ranks: Dictionary = {}
		for old: StringName in _renamed(_ids(familiar.star_chart.stars)):
			ranks[String(old)] = 1
		stars[String(familiar.id)] = ranks
		bought[String(familiar.id)] = ranks.size()
	saved["familiar_stars"] = stars
	saved["familiar_stars_bought"] = bought
	_load(saved)
	for id: StringName in upgrades.values():
		var upgrade: BakeryUpgrade = BakeryModifiers.catalog().find(id)
		assert_eq(id in GameState.bakery_upgrades, upgrade.is_active(), "%s is still owned" % id)
	for familiar_id: String in stars:
		var ranks: Dictionary[StringName, int] = GameState.get_star_ranks(StringName(familiar_id))
		assert_eq(ranks.size(), (stars[familiar_id] as Dictionary).size(), "every star stays lit")
		for old: String in stars[familiar_id]:
			assert_eq(ranks.get(RenamedIds.current(StringName(old)), 0), 1, "%s stays lit" % old)


func test_an_old_and_a_new_entry_of_one_id_add_up() -> void:
	var old: StringName = RenamedIds.CURRENT.keys()[0]
	var id: StringName = RenamedIds.CURRENT[old]
	var r := SaveReader.new({"counts": {String(old): 2, String(id): 3}})
	assert_eq(r.counts("counts", {id: true}), {id: 5} as Dictionary[StringName, int])
	assert_eq(r.error, "")
