extends GutTest
## RunSave / RunState.to_dict / CardRefs / SaveReader: a dungeon run through JSON and back, and the strict refusals.
## Cards are real files found by scanning data/cards (a card needs a resource path to be saved); the map is built in
## memory here and handed to the decoder, so nothing about the shipped map is pinned.

var _map: DungeonMapData
var _settings: MapGenerationSettings
var _cards: Array[CardData] = []

const MAP_SEED := 4242


func before_each() -> void:
	_settings = MapKit.settings()
	_map = _make_map()
	_cards = _real_cards(3)
	assert_eq(_cards.size(), 3, "needs three cards in data/cards")


func _node(id: StringName, kind: MapNodeData.Kind, next: Array[StringName]) -> MapNodeData:
	var node := MapNodeData.new()
	node.id = id
	node.kind = kind
	node.next = next
	return node


## A small chain: two fights (the second with a well), an altar, a shop, the final fight.
func _make_map() -> DungeonMapData:
	var map := DungeonMapData.new()
	var well := _node(&"c2", MapNodeData.Kind.MINIBOSS, [&"altar"] as Array[StringName])
	well.recipe = MapKit.recipe(true, true)
	var final := _node(&"c3", MapNodeData.Kind.SHOP, [] as Array[StringName])
	final.is_final = true
	map.nodes = [
		_node(&"c1", MapNodeData.Kind.MINIBOSS, [&"c2"] as Array[StringName]), well,
		_node(&"altar", MapNodeData.Kind.ALTAR, [&"shop"] as Array[StringName]),
		_node(&"shop", MapNodeData.Kind.SHOP, [&"c3"] as Array[StringName]), final,
	] as Array[MapNodeData]
	map.compute_levels()
	return map


func _decode(data: Dictionary) -> Dictionary:
	return RunSave.decode(data, _settings, _map)


func _real_cards(count: int) -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in DirAccess.get_files_at("res://data/cards"):
		if file.ends_with(".tres") and out.size() < count:
			var card: CardData = load("res://data/cards/%s" % file) as CardData
			if CardMerger.can_merge_card(card) and card.is_active():
				out.append(card)
	return out


func _first_node(predicate: Callable) -> MapNodeData:
	for node: MapNodeData in _map.nodes:
		if predicate.call(node):
			return node
	return null


## A run two nodes into the first route, with something in every field.
func _run() -> RunState:
	var run := RunState.start(_map, _cards, 30, 99, null)
	var path: Array = _map.enumerate_paths()[0]
	for i: int in mini(2, path.size()):
		run.enter_node((path[i] as MapNodeData).id)
	run.health = 17
	run.add_bones(12)
	run.spend_bones(5)
	run.levels_offered = 1
	run.rarity_pity.uncommon = 2
	run.rarity_pity.rare = 5
	run.shop_removals = 2
	run.rerolls_used = 2
	run.second_wind_used = true
	run.substance_gained = 3
	var ingredient: StringName = GameStateCodec.known_ingredient_ids().keys()[0]
	run.gained = {ingredient: 4} as Dictionary[StringName, int]
	var perk: MapNodeData = _first_node(func(n: MapNodeData) -> bool: return n.is_perk())
	run.mark_perk_used(perk.id)
	var well: MapNodeData = _first_node(func(n: MapNodeData) -> bool: return n.can_have_well())
	run.wells_fed = [well.id] as Array[StringName]
	var shop: MapNodeData = _first_node(func(n: MapNodeData) -> bool: return n.kind == MapNodeData.Kind.SHOP)
	run.shop_stocks = {shop.id: [_cards[1], _cards[2]]} as Dictionary[StringName, Array]
	return run


func _room() -> Dictionary:
	return {"spots": {"Spot/A": 1}, "defeated": ["EnemyA"]}


func _saved(run: RunState, offer: Array[CardData] = [], checkpoint: Dictionary = {}) -> Dictionary:
	var records: Array[StringName] = [&"once_a"]
	var data: Dictionary = RunSave.encode(run, MAP_SEED, _settings, _room(), offer, records, true, checkpoint, [], GameState.to_dict())
	return JSON.parse_string(JSON.stringify(data))


func _decode_error(mutate: Callable) -> String:
	var data: Dictionary = _saved(_run())
	mutate.call(data)
	var result: Dictionary = _decode(data)
	assert_false(result.has("run"), "a refused save yields no run")
	return result["error"]


#region Round trip
func test_run_round_trips_through_json() -> void:
	var run: RunState = _run()
	var result: Dictionary = _decode(_saved(run))
	assert_eq(result["error"], "")
	var back: RunState = result["run"]
	assert_eq(back.deck, run.deck, "same cards in the same order, shared by path")
	assert_eq(back.health, run.health)
	assert_eq(back.base_max_health, run.base_max_health)
	assert_eq(back.max_health, run.max_health)
	assert_eq(back.current_node_id, run.current_node_id)
	assert_eq(back.visited, run.visited)
	assert_eq(back.used_perks, run.used_perks)
	assert_eq(back.gained, run.gained)
	assert_eq(back.substance_gained, run.substance_gained)
	assert_eq(back.bones, run.bones)
	assert_eq(back.bones_gained, run.bones_gained)
	assert_eq(back.levels_offered, run.levels_offered)
	assert_eq([back.rarity_pity.uncommon, back.rarity_pity.rare], [2, 5], "both rarity pity counters are saved")
	assert_eq(back.wells_fed, run.wells_fed)
	assert_eq(back.shop_stocks, run.shop_stocks)
	assert_eq(back.shop_removals, run.shop_removals)
	assert_eq(back.rerolls_used, 2, "Keen Eye's rerolls spent are saved")
	assert_true(back.second_wind_used, "Second Wind spent is saved with the run")
	assert_false(back.ended)
	assert_eq(result["room"]["spots"], {"Spot/A": 1})
	assert_eq(result["room"]["defeated"], [&"EnemyA"] as Array[StringName])
	assert_true(result["announced"])
	assert_eq(result["story_records"], [&"once_a"] as Array[StringName])
	assert_eq(result["fight"], {})
	assert_eq(result["map_seed"], MAP_SEED)


func test_rng_continues_exactly_after_a_json_round_trip() -> void:
	var run: RunState = _run()
	for i: int in 7:
		run.rng.randi()
	var data: Dictionary = _saved(run)
	var back: RunState = _decode(data)["run"]
	for i: int in 10:
		assert_eq(back.rng.randi(), run.rng.randi(), "draw %d" % i)


func test_next_reward_offer_is_the_same_after_restore() -> void:
	var run: RunState = _run()
	var pool: RewardPool = DungeonTestSupport.make_pool(6, 4, 3)
	run.rng.randi()
	var back: RunState = _decode(_saved(run))["run"]
	var original: Array[CardData] = RewardGenerator.new(pool).generate_offer(3, run.rng)
	var restored: Array[CardData] = RewardGenerator.new(pool).generate_offer(3, back.rng)
	assert_eq(restored.size(), original.size())
	for i: int in original.size():
		assert_eq(restored[i].display_name, original[i].display_name)


func test_decode_does_not_mutate_or_alias_its_input() -> void:
	var data: Dictionary = _saved(_run())
	var before: Dictionary = data.duplicate(true)
	var result: Dictionary = _decode(data)
	assert_eq(data, before)
	(result["raw_run"] as Dictionary)["bones"] = 12345
	(result["raw_room"] as Dictionary)["defeated"] = []
	assert_eq(data, before, "raw blocks are copies")


func test_a_pending_offer_comes_back_in_order() -> void:
	var offer: Array[CardData] = [_cards[2], _cards[0], _cards[1]]
	var result: Dictionary = _decode(_saved(_run(), offer))
	assert_eq(result["error"], "")
	assert_eq(result["offer"], offer)
#endregion


#region Merged cards
func test_merged_card_round_trips_as_its_recipe() -> void:
	var merged: CardData = CardMerger.merge(_cards[0], _cards[1])
	var again: CardData = CardMerger.merge(merged, _cards[2])
	for card: CardData in [merged, again]:
		var ref: Variant = CardRefs.encode(card)
		assert_true(ref is Dictionary)
		var back: CardData = CardRefs.decode(JSON.parse_string(JSON.stringify(ref)))
		assert_not_null(back)
		assert_eq(back.display_name, card.display_name)
		assert_eq(back.cost, card.cost)
		assert_eq(back.rarity, card.rarity)
		assert_eq(back.effects.size(), card.effects.size())
		assert_eq(back.merged_from.size(), 2)


func test_merged_card_keeps_effects_cost_and_rejects_broken_recipes() -> void:
	var merged: CardData = CardMerger.merge(_cards[0], _cards[1])
	var ref: Dictionary = CardRefs.encode(merged)
	assert_eq(ref.keys(), ["first", "second"])
	var back: CardData = CardRefs.decode(JSON.parse_string(JSON.stringify(ref)))
	assert_eq(back.cost, merged.cost)
	assert_eq(back.effects.size(), merged.effects.size())
	assert_lte(back.effects.filter(func(fx: CardEffect) -> bool: return fx is SpendMoonlightEffect).size(), 1, "one spend gate at most")
	assert_null(CardRefs.decode({"effect": ref["first"], "cost": ref["second"]}), "the old recipe shape is refused")
	assert_null(CardRefs.decode({"first": ref["first"], "second": "res://nope.tres"}))
	assert_null(CardRefs.decode({"first": ref["first"]}))


func test_merged_card_in_a_saved_deck() -> void:
	var run: RunState = _run()
	run.add_card(CardMerger.merge(run.deck[0], run.deck[1]))
	var back: RunState = _decode(_saved(run))["run"]
	assert_eq(back.deck.size(), run.deck.size())
	assert_eq(back.deck.back().display_name, run.deck.back().display_name)


func test_a_card_without_path_or_recipe_cannot_be_saved() -> void:
	var run: RunState = _run()
	run.add_card(DungeonTestSupport.make_card("Loose"))
	assert_eq(run.to_dict(), {})
	var records: Array[StringName] = []
	assert_eq(RunSave.encode(run, MAP_SEED, _settings, _room(), [], records, true), {})
	assert_null(CardRefs.encode(null))


func test_merged_from_is_not_copied_by_duplicate() -> void:
	var merged: CardData = CardMerger.merge(_cards[0], _cards[1])
	assert_eq(merged.merged_from, [_cards[0], _cards[1]] as Array[CardData])
	assert_true((merged.duplicate(true) as CardData).merged_from.is_empty())


func test_a_spored_copy_is_saved_as_its_source() -> void:
	var spored: CardData = _cards[0].with_spore(_cards[1])
	assert_eq(CardRefs.encode(spored), _cards[0].resource_path)


func test_card_ref_nesting_and_size_are_capped() -> void:
	var ref: Variant = _cards[0].resource_path
	for i: int in CardRefs.MAX_DEPTH + 2:
		ref = {"first": ref, "second": _cards[1].resource_path}
	assert_null(CardRefs.decode(ref), "too deep")
	var wide: Variant = _cards[0].resource_path
	for i: int in 6:
		wide = {"first": wide, "second": wide.duplicate(true) if wide is Dictionary else wide}
	assert_null(CardRefs.decode(wide), "too many refs")
	assert_null(CardRefs.decode({"first": _cards[0].resource_path}), "recipe needs both halves")
	assert_null(CardRefs.decode("user://x.tres"), "only res:// paths")
#endregion


#region Checkpoint
func test_checkpoint_replaces_the_live_run_room_and_offer() -> void:
	var run: RunState = _run()
	var at_start: Dictionary = RunSave.checkpoint(run, {"spots": {}, "defeated": []}, &"EnemyA", 321)
	run.add_bones(40)
	run.health = 3
	var live_room: Dictionary = {"spots": {}, "defeated": ["EnemyA"]}
	var records: Array[StringName] = []
	var offer: Array[CardData] = [_cards[0]]
	var data: Dictionary = JSON.parse_string(JSON.stringify(
			RunSave.encode(run, MAP_SEED, _settings, live_room, offer, records, true, at_start, [], GameState.to_dict())))
	var result: Dictionary = _decode(data)
	assert_eq(result["error"], "")
	assert_eq((result["run"] as RunState).health, 17, "run as at fight start")
	assert_eq((result["run"] as RunState).bones, 7)
	assert_eq(result["room"]["defeated"], [] as Array[StringName], "the enemy is not defeated yet")
	assert_eq(result["fight"], {"enemy": &"EnemyA", "seed": 321})
	assert_true((result["offer"] as Array).is_empty())


func test_fight_with_an_offer_is_refused() -> void:
	var error: String = _decode_error(func(d: Dictionary) -> void:
		d["fight"] = {"enemy": "EnemyA", "seed": 5}
		d["offer"] = [_cards[0].resource_path])
	assert_ne(error, "")


func test_fight_must_name_an_enemy_and_a_32_bit_seed() -> void:
	for bad: Variant in [{"enemy": "", "seed": 1}, {"enemy": "A", "seed": -1}, {"enemy": "A", "seed": 4294967296},
			{"enemy": "A"}, {"seed": 1}, "x"]:
		assert_ne(_decode_error(func(d: Dictionary) -> void: d["fight"] = bad), "", str(bad))
#endregion


#region Strict refusals
func test_missing_or_mistyped_keys_are_refused() -> void:
	for key: String in ["map_seed", "map_settings", "run", "room", "announced", "offer", "fight", "story_records"]:
		if key == "fight":
			continue  # null is a valid fight, absent is read as none
		assert_ne(_decode_error(func(d: Dictionary) -> void: d.erase(key)), "", "missing %s" % key)
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["announced"] = "yes"), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["room"] = []), "")
	for key: String in ["rng", "deck", "health", "base_max_health", "current_node", "visited", "used_perks", "gained",
			"substance_gained", "bones", "bones_gained", "levels_offered", "wells_fed", "shop_stocks", "shop_removals"]:
		assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"].erase(key)), "", "missing run.%s" % key)


func test_unknown_ids_are_refused() -> void:
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["current_node"] = "nope"), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["visited"] = ["nope"]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["used_perks"] = ["nope"]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["wells_fed"] = ["nope"]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["shop_stocks"] = {"nope": []}), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["gained"] = {"no_such_ingredient": 1}), "")


func test_ids_of_the_wrong_kind_of_node_are_refused() -> void:
	var plain: MapNodeData = _first_node(func(n: MapNodeData) -> bool: return n.kind == MapNodeData.Kind.MINIBOSS and not n.can_have_well())
	var perk: MapNodeData = _first_node(func(n: MapNodeData) -> bool: return n.is_perk())
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["used_perks"] = [String(plain.id)]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["wells_fed"] = [String(plain.id)]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["shop_stocks"] = {String(perk.id): []}), "")


func test_visited_must_be_a_forward_chain_ending_at_the_current_node() -> void:
	var path: Array = _map.enumerate_paths()[0]
	var first: String = String((path[0] as MapNodeData).id)
	var third: String = String((path[2] as MapNodeData).id)
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["visited"] = [third, first]), "", "backwards")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["visited"] = [first, third]), "", "a gap")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["visited"] = []), "", "empty")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["visited"] = [first]), "", "not ending at current")


func test_bad_cards_are_refused() -> void:
	var gone: String = "res://data/cards/does_not_exist.tres"
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["deck"] = [gone]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["deck"] = ["res://project.godot"]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["deck"] = [5]), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["deck"] = []), "empty deck")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["offer"] = [gone]), "")


func test_bad_numbers_are_refused() -> void:
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["health"] = 0), "", "a lost run is never saved")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["bones"] = -1), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["bones"] = 1.5), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["base_max_health"] = 0), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["gained"] = {"x": -1}), "")


func test_a_bad_map_seed_is_refused() -> void:
	for bad: Variant in ["x", -1, 1.5, null]:
		assert_ne(_decode_error(func(d: Dictionary) -> void: d["map_seed"] = bad), "", str(bad))


func test_a_run_is_dropped_when_the_map_settings_changed() -> void:
	var data: Dictionary = _saved(_run())
	_settings.max_shops_per_route += 1
	var result: Dictionary = _decode(data)
	assert_true(String(result["error"]).contains("map settings changed"), "%s" % result["error"])
	assert_false(result.has("run"))


func test_the_map_is_rebuilt_from_the_saved_seed_when_none_is_handed_in() -> void:
	var built: MapBuilder.Built = MapBuilder.build(_settings, MAP_SEED)
	var run: RunState = RunState.start(built.map, _cards, 30, 7)
	run.enter_node(built.map.get_start_nodes()[0].id)
	var data: Dictionary = JSON.parse_string(JSON.stringify(RunSave.encode(run, MAP_SEED, _settings, _room(), [], [], true, {}, [], GameState.to_dict())))
	var result: Dictionary = RunSave.decode(data, _settings)
	assert_eq(result["error"], "")
	assert_eq(MapKit.signature(result["map"]), MapKit.signature(built.map), "the same seed gives the same map")


func test_owed_ingredient_reveals_round_trip_and_are_optional() -> void:
	var built: MapBuilder.Built = MapBuilder.build(_settings, MAP_SEED)
	var run: RunState = RunState.start(built.map, _cards, 30, 7)
	run.enter_node(built.map.get_start_nodes()[0].id)
	var owed: Array[StringName] = [&"a", &"b"]
	var data: Dictionary = JSON.parse_string(JSON.stringify(
			RunSave.encode(run, MAP_SEED, _settings, _room(), [], [], true, {}, owed, GameState.to_dict())))
	assert_eq(RunSave.decode(data, _settings)["pending_discoveries"], owed)
	data.erase("pending_discoveries")
	var result: Dictionary = RunSave.decode(data, _settings)
	assert_eq(result["error"], "", "an older run save without the key still resumes")
	assert_eq(result["pending_discoveries"], [] as Array[StringName])


func test_a_run_saved_with_renamed_ingredients_keeps_them() -> void:
	var known: Dictionary = GameStateCodec.known_ingredient_ids()
	var old_gains: Dictionary = {}
	var gains: Dictionary[StringName, int] = {}
	for old: StringName in RenamedIds.CURRENT:
		if known.has(RenamedIds.CURRENT[old]):
			old_gains[String(old)] = 2
			gains[RenamedIds.CURRENT[old]] = 2
	var data: Dictionary = _saved(_run())
	data["run"]["gained"] = old_gains
	data["pending_discoveries"] = old_gains.keys()
	var result: Dictionary = _decode(data)
	assert_eq(result["error"], "")
	assert_eq((result["run"] as RunState).gained, gains)
	assert_eq(result["pending_discoveries"], gains.keys() as Array[StringName])


func test_rng_must_be_numeric_strings() -> void:
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["rng"]["seed"] = 5), "", "a number, not a string")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["rng"]["state"] = "abc"), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["rng"]["state"] = "1.5"), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["rng"]["state"] = "99999999999999999999"), "overflow")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["run"]["rng"].erase("seed")), "")


func test_validate_resume_returns_the_reason() -> void:
	assert_ne(RunSave.validate_resume({}), "")
#endregion


#region Lenient
func test_unknown_room_entries_and_story_keys_are_kept_not_refused() -> void:
	var data: Dictionary = _saved(_run())
	data["room"] = {"spots": {"Moved/Bush": 2}, "defeated": ["GoneEnemy"]}
	data["story_records"] = ["unknown_key", "another"]
	data["room"]["extra"] = 1
	var result: Dictionary = _decode(data)
	assert_eq(result["error"], "")
	assert_eq(result["story_records"], [&"unknown_key", &"another"] as Array[StringName])


func test_the_taken_hidden_ingredient_is_an_optional_part_of_the_room() -> void:
	var data: Dictionary = _saved(_run())
	assert_eq(_decode(data)["room"]["hidden_taken"], false, "an older save: still there")
	data["room"]["hidden_taken"] = true
	assert_eq(_decode(data)["room"]["hidden_taken"], true)
	data["room"]["hidden_taken"] = "x"
	assert_eq(_decode(data)["error"], "", "never a reason to refuse the run")
	assert_eq(_decode(data)["room"]["hidden_taken"], false)


func test_a_run_saved_before_the_rarity_pity_loads_with_none() -> void:
	var data: Dictionary = _saved(_run())
	data["run"].erase("uncommon_pity")
	data["run"].erase("rare_pity")
	var result: Dictionary = _decode(data)
	assert_eq(result["error"], "")
	var back: RunState = result["run"]
	assert_eq([back.rarity_pity.uncommon, back.rarity_pity.rare], [0, 0])


func test_levels_offered_above_the_current_level_is_accepted() -> void:
	var data: Dictionary = _saved(_run())
	data["run"]["levels_offered"] = 9999
	var result: Dictionary = _decode(data)
	assert_eq(result["error"], "")
	assert_eq((result["run"] as RunState).levels_offered, 9999)
	assert_eq((result["run"] as RunState).pending_level_offers(DungeonSettings.new()), 0)


func test_max_health_follows_the_stars_lit_now_and_health_is_clamped() -> void:
	var data: Dictionary = _saved(_run())
	data["run"]["health"] = 100000
	var back: RunState = _decode(data)["run"]
	assert_eq(back.health, back.max_health)
	var mods := FamiliarModifiers.new()
	mods.max_health_bonus = 5
	var with_mods: RunState = RunState.from_dict(data["run"], _map, mods)
	assert_eq(with_mods.max_health, with_mods.base_max_health + 5)
#endregion


#region SaveReader
func test_integer_accepts_whole_floats_only() -> void:
	var r := SaveReader.new({"a": 3.0, "b": 1.5, "c": -2, "d": 1.0e300, "e": "3"})
	assert_eq(r.integer("a", 0), 3)
	assert_eq(r.error, "")
	r.integer("b", 0)
	assert_ne(r.error, "")
	for key: String in ["c", "d", "e"]:
		var fresh := SaveReader.new({"a": 3.0, "b": 1.5, "c": -2, "d": 1.0e300, "e": "3"})
		fresh.integer(key, 0)
		assert_ne(fresh.error, "", key)


func test_big_int_round_trips_64_bit_values_through_json() -> void:
	for value: int in [-9223372036854775808, 9223372036854775807, -5384470921648157638, 0, 42]:
		var parsed: Dictionary = JSON.parse_string(JSON.stringify({"k": str(value)}))
		var r := SaveReader.new(parsed)
		assert_eq(r.big_int("k"), value)
		assert_eq(r.error, "")
#endregion


#region SaveScenes and StoryFacts
class FakeScene extends RefCounted:
	var payload: Dictionary = {}

	func state() -> Dictionary:
		return payload


func test_provider_can_redirect_continue() -> void:
	var scene := FakeScene.new()
	scene.payload = {SaveScenes.KEY_CONTINUE_AS: &"bakery"}
	SaveScenes.register(scene, &"dungeon", scene.state)
	assert_eq(SaveScenes.snapshot(), {"id": "bakery", "data": {}})
	SaveScenes.clear()


func test_a_redirect_can_bring_its_own_data() -> void:
	var scene := FakeScene.new()
	scene.payload = {SaveScenes.KEY_CONTINUE_AS: &"bring_home", SaveScenes.KEY_CONTINUE_DATA: {"a": 1}}
	SaveScenes.register(scene, &"dungeon", scene.state)
	assert_eq(SaveScenes.snapshot(), {"id": "bring_home", "data": {"a": 1}})
	SaveScenes.clear()


func test_the_state_before_the_run_is_saved_with_it_and_checked() -> void:
	var before: Dictionary = _saved(_run())["before"]
	assert_eq(_decode(_saved(_run()))["before"], before)
	assert_eq(GameStateCodec.problem_of(before), "", "it is a whole saved state")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d.erase("before")), "")
	assert_ne(_decode_error(func(d: Dictionary) -> void: d["before"].erase("obols")), "")


func test_scenes_without_a_validator_always_validate() -> void:
	assert_eq(SaveScenes.validate_resume(&"bakery", {"anything": 1}), "")
	assert_eq(SaveScenes.validate_resume(&"not_a_scene", {}), "")


func test_dungeon_validator_is_reached_through_the_registry() -> void:
	assert_ne(SaveScenes.validate_resume(&"dungeon", {}), "")


func test_story_run_records_round_trip() -> void:
	var facts := StoryFacts.new()
	facts.add_run_record(&"a")
	facts.add_run_record(&"b")
	var keys: Array[StringName] = facts.run_records()
	var other := StoryFacts.new()
	other.add_run_record(&"stale")
	other.set_run_records(keys)
	assert_true(other.has_run_record(&"a"))
	assert_true(other.has_run_record(&"b"))
	assert_false(other.has_run_record(&"stale"))
#endregion
