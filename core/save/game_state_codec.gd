class_name GameStateCodec
extends RefCounted
## Turns the GameState autoload into plain JSON-safe data and back (ADR
## strict-save-format-versioning-a-mismatch-or-a-missing-resource-discards-the-save). Node-free: the state is a
## parameter, so GameState stays thin.
##
## [method decode] is two-phase: everything is validated and built into locals first; GameState is written only when
## nothing failed, so a failed load never leaves it half written. Ids are Strings in the file (also dictionary keys),
## ints come back as floats from JSON so every number goes through int().

const INGREDIENT_DIR := "res://data/ingredients"


## The flat state dictionary (the value of "state" in the save file).
static func encode(state: Node) -> Dictionary:
	var deck_paths: Array[String] = []
	for card: CardData in state.deck:
		if card == null or card.resource_path.is_empty():
			push_warning("GameStateCodec: a deck card without a resource path is not saved")
			continue
		deck_paths.append(card.resource_path)
	var log_entries: Array[Dictionary] = []
	for entry: ShopCustomer in state.shop_log:
		if entry != null:
			log_entries.append(entry.to_dict())
	var stars: Dictionary = {}
	for familiar_id: StringName in state.familiar_stars:
		stars[String(familiar_id)] = _counts_out(state.familiar_stars[familiar_id])
	var upgrades: Array[String] = []
	for id: StringName in state.bakery_upgrades:
		upgrades.append(String(id))
	var flags: Dictionary = {}
	for flag: StringName in state.story_flags:
		flags[String(flag)] = state.story_flags[flag]
	var discovered: Array[String] = []
	for id: StringName in state.discovered_ingredients:
		discovered.append(String(id))
	var seen: Dictionary = {}
	for id: StringName in state.recipes_seen:
		seen[String(id)] = state.recipes_seen[id]
	return {
		"day": state.day,
		"obols": state.obols,
		"popularity": state.popularity,
		"max_health": state.max_health,
		"carry_home_kinds": state.carry_home_kinds,
		"world_seed": state.world_seed,
		"ingredients": _counts_out(state.ingredients),
		"discovered_ingredients": discovered,
		"recipes_seen": seen,
		"crafted_goods": _counts_out(state.crafted_goods),
		"jinxed_goods": _counts_out(state.jinxed_goods),
		"compost": _counts_out(state.compost),
		"deck": deck_paths,
		"familiars": _counts_out(state.familiars),
		"familiar_stars": stars,
		"familiar_stars_bought": _counts_out(state.familiar_stars_bought),
		"bakery_upgrades": upgrades,
		"story_flags": flags,
		"book_last_reveal_day": state.book_last_reveal_day,
		"shift_locked": state.shift_locked,
		"door_used_today": state.door_used_today,
		"shop_open": state.shop_open,
		"shop_session_done_today": state.shop_session_done_today,
		"shop_log": log_entries,
		"last_day_summary": state.last_day_summary.to_dict() if state.last_day_summary != null else null,
	}


## Validates [param data] and, only when it is whole, writes it into [param state]. Returns "" on success, else why
## the save cannot be used (state untouched). With a null [param state] it only checks ([method problem_of]).
static func decode(data: Dictionary, state: Node) -> String:
	var r := SaveReader.new(data)
	var day: int = r.integer("day", 1)
	var obols: int = r.integer("obols", 0)
	var book_reveal_day: int = r.integer("book_last_reveal_day", 0)
	var popularity: int = Popularity.clamp_value(r.integer("popularity", -1000000))
	var max_health: int = r.integer("max_health", 1)
	var carry_home_kinds: int = r.integer("carry_home_kinds", 0)
	var world_seed: int = r.integer("world_seed", -2147483648)
	var shift_locked: bool = r.boolean("shift_locked")
	var door_used: bool = r.boolean("door_used_today")
	var shop_open: bool = r.boolean("shop_open")
	var session_done: bool = r.boolean("shop_session_done_today")
	if not r.error.is_empty():
		return r.error

	var recipe_ids: Dictionary = _recipe_ids()
	var ingredient_ids: Dictionary = known_ingredient_ids()
	var ingredients: Dictionary[StringName, int] = r.counts("ingredients", ingredient_ids)
	var crafted: Dictionary[StringName, int] = r.counts("crafted_goods", recipe_ids)
	# Jinxed pastries (no version bump): a save written before them has no key and loads with none.
	var jinxed: Dictionary[StringName, int] = {}
	if data.has("jinxed_goods"):
		jinxed = r.counts("jinxed_goods", recipe_ids)
	var all_ids: Dictionary = ingredient_ids.duplicate()
	all_ids.merge(recipe_ids)
	var compost: Dictionary[StringName, int] = r.counts("compost", all_ids)
	# Ingredient discovery (no version bump): a save written before it has neither key and loads with every ingredient
	# discovered and every recipe already looked at. Unknown ids are dropped quietly (data removed since).
	var discovered: Array[StringName] = []
	var seen: Dictionary[StringName, bool] = {}
	if data.has("discovered_ingredients"):
		for saved_id: StringName in r.ids("discovered_ingredients"):
			var id: StringName = RenamedIds.current(saved_id)
			if ingredient_ids.has(id) and not discovered.has(id):
				discovered.append(id)
	else:
		for id: Variant in ingredient_ids:
			discovered.append(StringName(id))
	if data.has("recipes_seen"):
		var raw_seen: Dictionary[StringName, bool] = r.flags("recipes_seen")
		for saved_id: StringName in raw_seen:
			var id: StringName = RenamedIds.current(saved_id)
			if recipe_ids.has(id):
				seen[id] = raw_seen[saved_id]
	else:
		for id: Variant in recipe_ids:
			seen[StringName(id)] = true
	var familiars: Dictionary[StringName, int] = r.counts("familiars", _familiar_ids())
	var flags: Dictionary[StringName, bool] = r.flags("story_flags")
	var deck: Array[CardData] = r.deck("deck")
	var upgrades: Array[StringName] = r.upgrades("bakery_upgrades")
	var stars: Dictionary[StringName, Dictionary] = r.stars("familiar_stars")
	var stars_bought: Dictionary[StringName, int] = r.counts("familiar_stars_bought", _familiar_ids())
	for familiar_id: StringName in stars:
		var spent: int = 0
		for rank: int in stars[familiar_id].values():
			spent += rank
		if spent > stars_bought.get(familiar_id, 0):
			r.fail("familiar_stars: more stars spent than bought for %s" % familiar_id)
	# A chart that shrank lowers its cap: stars bought past it (and not spent) are forgotten, no refund.
	for familiar_id: StringName in stars_bought:
		var chart: StarChartData = StarChart.chart_of(familiar_id)
		if chart == null:
			continue
		var spent_now: int = 0
		for rank: int in (stars.get(familiar_id, {}) as Dictionary).values():
			spent_now += int(rank)
		stars_bought[familiar_id] = mini(stars_bought[familiar_id], maxi(chart.star_cap(), spent_now))
	var log_entries: Array[ShopCustomer] = r.shop_log("shop_log", recipe_ids)
	var summary: DaySummary = null
	if r.error.is_empty():
		var raw_summary: Variant = data.get("last_day_summary", "missing")
		if raw_summary is Dictionary:
			summary = DaySummary.from_dict(raw_summary)
			if summary == null:
				r.error = "last_day_summary is malformed"
		elif raw_summary != null:
			r.error = "last_day_summary is missing"
	if not r.error.is_empty():
		return r.error

	if state == null:
		return ""

	# Phase 2: nothing failed, write everything.
	var familiars_before: Array[StringName] = []
	familiars_before.assign(state.familiar_stars.keys())
	for id: StringName in state.familiar_stars_bought:
		if not familiars_before.has(id):
			familiars_before.append(id)
	var popularity_before: int = state.popularity
	state.day = day
	state.obols = obols
	state.popularity = popularity
	state.max_health = max_health
	state.carry_home_kinds = carry_home_kinds
	state.world_seed = world_seed
	state.ingredients = ingredients
	state.discovered_ingredients = discovered
	state.recipes_seen = seen
	state.crafted_goods = crafted
	state.jinxed_goods = jinxed
	state.compost = compost
	state.deck = deck
	state.familiars = familiars
	state.familiar_stars = stars
	state.familiar_stars_bought = stars_bought
	state.bakery_upgrades = upgrades
	state.story_flags = flags
	state.book_last_reveal_day = book_reveal_day
	state.shop_log = log_entries
	state.last_day_summary = summary
	state.shift_locked = shift_locked
	state.door_used_today = door_used
	state.shop_open = shop_open
	state.shop_session_done_today = session_done
	state.pending_shift = null
	state.last_shift_result = null
	if popularity != popularity_before:
		EventBus.popularity_changed.emit(popularity, popularity - popularity_before)
	EventBus.ingredients_changed.emit()
	EventBus.crafted_goods_changed.emit()
	EventBus.compost_changed.emit()
	EventBus.deck_changed.emit()
	EventBus.bakery_upgrades_changed.emit()
	var touched: Dictionary = {}
	for id: StringName in familiars_before:
		touched[id] = true
	for id: StringName in stars:
		touched[id] = true
	for id: StringName in stars_bought:
		touched[id] = true
	for id: StringName in touched:
		EventBus.familiar_stars_changed.emit(id)
	return ""


## Why [param data] cannot be loaded, or "" when it can; nothing is written (the run save holds such a state too).
static func problem_of(data: Dictionary) -> String:
	return decode(data, null)


static func _counts_out(counts: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id: Variant in counts:
		out[String(id)] = counts[id]
	return out


## Recipe ids of the recipe book (id -> true).
static func _recipe_ids() -> Dictionary:
	var out: Dictionary = {}
	for recipe: RecipeData in DayCycle.book().recipes:
		if recipe != null:
			out[recipe.id] = true
	return out


## Ingredient ids of the recipe book plus every IngredientData in data/ingredients (id -> true).
static func known_ingredient_ids() -> Dictionary:
	var out: Dictionary = {}
	for ingredient: IngredientData in DayCycle.book().ingredients:
		if ingredient != null:
			out[ingredient.id] = true
	for file: String in DirAccess.get_files_at(INGREDIENT_DIR):
		var name: String = file.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var ingredient: IngredientData = load("%s/%s" % [INGREDIENT_DIR, name]) as IngredientData
		if ingredient != null:
			out[ingredient.id] = true
	return out


static func _familiar_ids() -> Dictionary:
	var out: Dictionary = {}
	for familiar: FamiliarData in FamiliarModifiers.roster().familiars:
		if familiar != null:
			out[familiar.id] = true
	return out
