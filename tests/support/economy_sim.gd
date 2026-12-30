class_name EconomySim
extends RefCounted
## Headless economy simulation over whole days on the real maps (Trello "Balance amounts and prices of pastries",
## section 8; report `docs/balance/economy.md`). One campaign is days 1..N of one player profile:
##
## 1. Morning: purchases with the Obols of earlier days ([method buy_morning]: the next star of Obi's chart at its rising
##    price, bakery upgrades, hexes), each shop open from its spell book tab's day (BakerySettings *_tab_day).
## 2. The dungeon run: [RouteSim] on the real generated map of the run seed, the witch with the stars bought so far
##    (spent in [member DayProgress.star_buy_order]), the profile's mistakes ([member RouteSim.mistake_chance]) and its
##    share of optional fights.
## 3. What comes home ([method haul_of]): every gathering spot of a room she cleared rolled by its depth through
##    [IngredientDrops] (one kind, one unit per use), half the spots of the room she died in, the first room's recipe
##    supply ([RecipeSupply]), Substance per won enemy by fight role (the first room's guard at least the supplied
##    recipe's Substance). A recipe is known once the pantry covers one pastry of it, then
##    for good ([RecipeDiscovery]).
## 4. The bake plan: the best plan with the slots owned ([method best_plan]: the most valuable pastries the cafe is
##    expected to sell, never more than the pantry covers, one recipe per slot), checked pastry by pastry through the real
##    [BakePlanner].
## 5. Pastry Time: [BakeBot] plays the real [CauldronBake] of every filled slot's recipe with the profile's hands;
##    the slot comes out baked or jinxed, through [YieldCalculator] ([method bake_table] measures each recipe alone).
##    Leftover ingredients spoil (not Substance; not with the Fridge).
## 6. The cafe shift: the real [CafeSession] (two hands, the shift clock, popularity, jinx 70/30, drinks once the
##    Espresso Machine is owned) driven by [method play_cafe], a bot that walks between the counter, the espresso machine
##    and the chairs of the shop front. The session itself serves the counter's guests.
## 7. Sleep: unsold pastries go to the compost; popularity carries over.
##
## The dungeon part dominates the cost, so [method run_campaign] can take saved runs ([member cached_runs]) and replay
## only the bakery, for quick tuning of the bakery numbers (stars are then those of the saved run).
## Deterministic for a seed. Node-free; never touches GameState.

const NEW_SEATS_FALLBACK: int = 6
const RECIPE_BOOK_PATH := "res://data/recipe_book.tres"
const BAKERY_SETTINGS_PATH := "res://data/bakery/bakery_settings.tres"
const PASTRY_SETTINGS_PATH := "res://data/night_shift/pastry_time_settings.tres"
const CATALOG_PATH := "res://data/bakery/upgrade_catalog.tres"
const DRINK_MENU_PATH := "res://data/drinks/drink_menu.tres"
const HEX_SETTINGS_PATH := "res://data/bakery/hex_settings.tres"
const SUBSTANCE_PATH := "res://data/ingredients/substance.tres"
const SUPPLY_PLACES: int = 6

## Shop front layout (`features/shop_front/shop_front.tscn` and `world/cafe_table.tscn`), x / z in metres: where the
## witch stands at the counter, the espresso machine and the sink, and the chairs in the order the scene numbers them.
const COUNTER := Vector2(-2.35, 0.6)
const MACHINE := Vector2(0.6, -0.6)
const SINK := Vector2(1.55, -0.6)
const SEATS: Array[Vector2] = [Vector2(1.35, 1.32), Vector2(3.05, 1.32), Vector2(1.55, 4.02), Vector2(3.25, 4.02),
		Vector2(5.35, 0.12), Vector2(7.05, 0.12)]
## The witch's walking speed (WorldWitch.speed) and how much longer than a straight line a walk is (tables, counter).
const WALK_SPEED: float = 5.5
const WALK_DETOUR: float = 1.35
const CAFE_STEP: float = 0.25

## A player profile: how well they fight, bake (the [BakeBot.Skill] fields), serve and how many optional fights they
## take.
class Profile:
	extends BakeBot.Skill
	var name: String = ""
	## Share of turns played carelessly (random legal actions) instead of the greedy bot.
	var mistake_chance: float = 0.0
	## Share of planned optional fights taken.
	var optional_chance: float = 0.5
	## Seconds every cafe interaction costs on top of walking (finding the tray, aiming, the button).
	var step_overhead: float = 0.5
	## Seconds one espresso takes at the machine (the mini game).
	var brew_seconds: float = 15.0
	## Hexes the player buys at most.
	var max_hexes: int = 3

	func _init(p_name: String = "", p_mistakes: float = 0.0, p_optional: float = 0.5,
			p_overhead: float = 0.5, p_brew: float = 15.0) -> void:
		name = p_name
		mistake_chance = p_mistakes
		optional_chance = p_optional
		step_overhead = p_overhead
		brew_seconds = p_brew


## The data the sim reads; [method load_default] takes the designer files, tests pass in-memory copies.
class Data:
	extends RefCounted
	var book: RecipeBook
	var bakery: BakerySettings
	var pastry: PastryTimeSettings
	var drops: IngredientDropSettings
	var catalog: UpgradeCatalog
	var drinks: DrinkMenu
	var hex: HexSettings
	var chart: StarChartData
	var progress: DayProgress
	var substance: IngredientData
	var seats: int = NEW_SEATS_FALLBACK

	static func load_default() -> Data:
		var d := Data.new()
		d.book = load(RECIPE_BOOK_PATH) as RecipeBook
		d.bakery = load(BAKERY_SETTINGS_PATH) as BakerySettings
		d.pastry = load(PASTRY_SETTINGS_PATH) as PastryTimeSettings
		d.drops = load(IngredientDropSettings.DEFAULT_PATH) as IngredientDropSettings
		d.catalog = load(CATALOG_PATH) as UpgradeCatalog
		d.drinks = load(DRINK_MENU_PATH) as DrinkMenu
		d.hex = load(HEX_SETTINGS_PATH) as HexSettings
		d.substance = load(SUBSTANCE_PATH) as IngredientData
		d.progress = DayJump.progress()
		var roster: FamiliarRoster = load(FamiliarModifiers.ROSTER_PATH) as FamiliarRoster
		for familiar: FamiliarData in roster.familiars:
			if familiar != null and familiar.id == d.progress.familiar:
				d.chart = familiar.star_chart
		return d


## Everything a player owns between days.
class Campaign:
	extends RefCounted
	var obols: int = 0
	var popularity: int = 10
	var stars_bought: int = 0
	var hexes: int = 0
	var upgrades: Array[StringName] = []
	## Ingredient id -> units (Substance included).
	var pantry: Dictionary[StringName, int] = {}
	var discovered: Dictionary[StringName, bool] = {}
	## Recipes that have appeared in the book (GameState.recipes_seen): known for good.
	var recipes_seen: Dictionary[StringName, bool] = {}
	var lowest_obols: int = 0
	var plan_violations: int = 0


## Saved dungeon runs for [method run_campaign]: "profile|seed|day" -> the run's {nodes, fights} (JSON-safe).
static var cached_runs: Dictionary = {}
## Upgrades every campaign owns from day 1 (A/B checks of what an upgrade earns; empty in the real sim).
static var force_upgrades: Array[StringName] = []
## Off: the dungeon is skipped and [member cached_runs] must hold every run (replay); on, missing runs are played.
static var play_missing_runs: bool = true


static func profiles() -> Array[Profile]:
	var out: Array[Profile] = [
		Profile.new("struggling", 0.6, 0.25, 1.2, 24.0),
		Profile.new("okay", 0.3, 0.5, 0.7, 17.0),
		Profile.new("good", 0.0, 0.5, 0.35, 12.0),
	]
	# At the cauldron: reaction s, press jitter s, stir speed error, aim point in the zone, its spread (gauge units).
	var hands: Array = [[0.4, 0.13, 0.25, 0.55, 6.0], [0.3, 0.1, 0.2, 0.55, 5.0], [0.2, 0.05, 0.1, 0.6, 2.5]]
	for i: int in out.size():
		out[i].reaction = hands[i][0]
		out[i].press_jitter = hands[i][1]
		out[i].stir_error = hands[i][2]
		out[i].aim = hands[i][3]
		out[i].aim_spread = hands[i][4]
	return out


## Profile fields to override for a what-if (field name -> value, e.g. {"mistake_chance": 0.5}); empty in the report.
static var profile_overrides: Dictionary = {}


static func profile_named(profile_name: String) -> Profile:
	for p: Profile in profiles():
		if p.name == profile_name:
			for field: String in profile_overrides:
				p.set(field, profile_overrides[field])
			return p
	return null


#region Campaign
## Plays days 1..[param days] of [param profile] with campaign seed [param seed_value]. Returns one record per day
## (see [method play_day]).
static func run_campaign(profile: Profile, seed_value: int, days: int, data: Data = null) -> Array[Dictionary]:
	if data == null:
		data = Data.load_default()
	var c := Campaign.new()
	c.popularity = data.bakery.popularity_start
	c.upgrades = force_upgrades.duplicate()
	var records: Array[Dictionary] = []
	for day: int in range(1, days + 1):
		records.append(play_day(c, day, profile, seed_value, data))
	return records


## One day of [param c]. Returns {day, bought: Array[String], spent, stars, upgrades, hexes, run: {cleared, total,
## won, max_level, fights_won}, home: {substance, units, new: Array}, known: Array[String], plan: {slots, pastries,
## worth, by_recipe}, bake_seconds, capped_bakes, outcomes: [slots baked, slots jinxed], baked, jinxed, cafe: {guests, served, drinks, failed,
## obols, counter_sold, counter_unsold, counter_obols, end}, income, popularity, obols, composted, spoiled}.
static func play_day(c: Campaign, day: int, profile: Profile, seed_value: int, data: Data) -> Dictionary:
	var rec: Dictionary = {"day": day}
	var spent_before: int = c.obols
	rec["bought"] = buy_morning(c, day, profile, data)
	rec["spent"] = spent_before - c.obols
	rec["stars"] = c.stars_bought
	rec["upgrades"] = Array(c.upgrades).map(func(id: StringName) -> String: return String(id))
	rec["hexes"] = c.hexes
	var run_seed: int = seed_value * 1000 + day
	var run: Dictionary = dungeon_run(c, day, profile, seed_value, run_seed)
	rec["run"] = run_summary(run)
	var haul: Dictionary[StringName, int] = haul_of(run, run_seed, data)
	var new_found: Array[String] = []
	var units: int = 0
	for id: StringName in haul:
		if haul[id] <= 0:
			continue
		c.pantry[id] = c.pantry.get(id, 0) + haul[id]
		if id != data.substance.id:
			units += haul[id]
		if not c.discovered.has(id):
			c.discovered[id] = true
			new_found.append(String(id))
	rec["home"] = {"substance": haul.get(data.substance.id, 0), "units": units, "new": new_found}
	var known: Array[RecipeData] = known_recipes(c, data)
	for recipe: RecipeData in known:
		c.recipes_seen[recipe.id] = true
	rec["known"] = known.map(func(r: RecipeData) -> String: return String(r.id))
	var mods: BakeryModifiers = BakeryModifiers.from_owned(data.catalog, c.upgrades)
	var slots: int = maxi(1, data.bakery.plan_slots + mods.extra_plan_slots)
	var drinks: Array[DrinkData] = data.drinks.unlocked(c.upgrades) if data.drinks != null else [] as Array[DrinkData]
	var demand: int = expected_pastry_demand(c.popularity, not drinks.is_empty(), data.bakery, data.seats)
	var plan: ShiftPlan = best_plan(known, c.pantry, slots, demand)
	if not plan_is_legal(plan, known, c.pantry, slots):
		c.plan_violations += 1
	var by_recipe: Dictionary = {}
	for slot: PlanSlot in plan.slots:
		if slot != null and not slot.is_empty():
			by_recipe[String(slot.recipe.id)] = slot.count
	rec["plan"] = {"slots": slots, "pastries": plan.total_pastries(), "worth": plan.worth(), "by_recipe": by_recipe,
			"demand": demand}
	var outcome_counts: Array[int] = [0, 0]
	var stock: Dictionary[StringName, int] = {}
	var jinxed: Dictionary[StringName, int] = {}
	var baked: int = 0
	var jinxed_count: int = 0
	var spoiled: int = 0
	rec["cafe"] = {"guests": 0, "served": 0, "drinks": 0, "failed": 0, "obols": 0, "counter_sold": 0,
			"counter_unsold": 0, "counter_obols": 0, "end": "closed (nothing baked)"}
	var income: int = 0
	var bake_seconds: float = 0.0
	var capped: int = 0
	if not plan.is_empty():
		var outcomes: Array[bool] = []
		for i: int in plan.slots.size():
			var slot: PlanSlot = plan.slots[i]
			if slot == null or slot.is_empty():
				outcomes.append(false)
				continue
			var bake: Dictionary = BakeBot.play(data.pastry.bake_for(slot.recipe), data.pastry, profile,
					hash([seed_value, day, "bake", profile.name, i]))
			outcomes.append(bool(bake["jinxed"]))
			outcome_counts[1 if bake["jinxed"] else 0] += 1
			bake_seconds += float(bake["seconds"])
			capped += 1 if bake["capped"] else 0
		var lines: Array[YieldLine] = YieldCalculator.calculate(plan, outcomes, mods.extra_pastries_per_slot)
		var reserved: Dictionary[StringName, int] = plan.reserved_ingredients()
		for id: StringName in reserved:
			c.pantry[id] = c.pantry.get(id, 0) - reserved[id]
			if c.pantry[id] < 0:
				c.plan_violations += 1
				c.pantry[id] = 0
		for line: YieldLine in lines:
			if line.total() <= 0:
				continue
			baked += line.total()
			if line.is_jinxed():
				jinxed[line.recipe.id] = jinxed.get(line.recipe.id, 0) + line.total()
				jinxed_count += line.total()
			else:
				stock[line.recipe.id] = stock.get(line.recipe.id, 0) + line.total()
		if not mods.ingredients_never_spoil:
			spoiled = spoil(c, data)
		var cafe_seed: int = hash([seed_value, day, "cafe", profile.name])
		var session := CafeSession.new(data.bakery, data.book, c.popularity, stock, data.seats, cafe_seed, drinks, jinxed)
		var cafe: Dictionary = play_cafe(session, profile, cafe_seed)
		rec["cafe"] = cafe
		income = int(cafe["obols"])
		c.obols += income
		c.popularity = session.popularity()
		stock = session.stock()
		jinxed = session.jinxed_stock()
	var composted: int = 0
	for id: StringName in stock:
		composted += stock[id]
	for id: StringName in jinxed:
		composted += jinxed[id]
	rec["outcomes"] = outcome_counts
	rec["baked"] = baked
	rec["jinxed"] = jinxed_count
	rec["bake_seconds"] = bake_seconds
	rec["capped_bakes"] = capped
	rec["income"] = income
	rec["popularity"] = c.popularity
	rec["obols"] = c.obols
	rec["composted"] = composted
	rec["spoiled"] = spoiled
	rec["violations"] = c.plan_violations
	rec["substance_left"] = c.pantry.get(data.substance.id, 0) if data.substance != null else 0
	c.lowest_obols = mini(c.lowest_obols, c.obols)
	return rec


## Every ingredient that spoils goes to the compost (Substance does not). Returns the units lost.
static func spoil(c: Campaign, data: Data) -> int:
	var keep: Dictionary[StringName, bool] = {}
	for ingredient: IngredientData in data.book.ingredients:
		if ingredient != null and not ingredient.spoils:
			keep[ingredient.id] = true
	if data.substance != null:
		keep[data.substance.id] = true
	var lost: int = 0
	for id: StringName in c.pantry.keys():
		if not keep.has(id):
			lost += c.pantry[id]
			c.pantry[id] = 0
	return lost


## The recipes already seen or that the pantry covers one pastry of, book order (RecipeDiscovery's rule).
static func known_recipes(c: Campaign, data: Data) -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	for recipe: RecipeData in data.book.recipes:
		if recipe != null and (c.recipes_seen.has(recipe.id) or makeable(recipe, c.pantry) > 0):
			out.append(recipe)
	return out
#endregion


#region Purchases
## Morning purchases with the simple policy: of everything for sale (the next star from the Familiars tab's day, the
## upgrades from the Upgrades tab's day, the next hex from the Hexes tab's day, at most [member Profile.max_hexes]),
## the one with the lowest price x weight is wanted next; bought when affordable, else the player saves for it.
## Upgrades weigh 0.6 (they last), stars 1.0, hexes 2.0 (a good player lights stars first). Returns what was bought ("star 20", "second_oven 250").
static func buy_morning(c: Campaign, day: int, profile: Profile, data: Data) -> Array[String]:
	var bought: Array[String] = []
	for _guard: int in 30:
		var best: Dictionary = {}
		var cap: int = data.chart.star_cap() if data.chart != null else 0
		if day >= data.bakery.familiars_tab_day and c.stars_bought < cap:
			var price: int = data.chart.star_price(c.stars_bought)
			best = _better(best, {"kind": "star", "price": price, "score": price * 1.0})
		if day >= data.bakery.upgrades_tab_day:
			for upgrade: BakeryUpgrade in UpgradeShop.visible_upgrades(data.catalog, c.upgrades):
				if not c.upgrades.has(upgrade.id):
					best = _better(best, {"kind": String(upgrade.id), "price": upgrade.cost, "score": upgrade.cost * 0.6})
		if day >= data.bakery.hexes_tab_day and c.hexes < profile.max_hexes and data.hex != null:
			var hex_price: int = data.hex.price_after(c.hexes)
			best = _better(best, {"kind": "hex", "price": hex_price, "score": hex_price * 2.0})
		if best.is_empty() or c.obols < int(best["price"]):
			break
		c.obols -= int(best["price"])
		match String(best["kind"]):
			"star":
				c.stars_bought += 1
			"hex":
				c.hexes += 1
			_:
				c.upgrades.append(StringName(best["kind"]))
		bought.append("%s %d" % [best["kind"], best["price"]])
	return bought


static func _better(a: Dictionary, b: Dictionary) -> Dictionary:
	return b if a.is_empty() or float(b["score"]) < float(a["score"]) else a
#endregion


#region Dungeon
## The run of [param day]: a saved one ([member cached_runs]) or one played now with the stars bought so far.
## Returns {nodes: Array of {id, level, spots (the uses of each), supply, cleared}, fights: Array of {role, enemies, won, level},
## cleared, total, won, stars}.
static func dungeon_run(c: Campaign, day: int, profile: Profile, seed_value: int, run_seed: int) -> Dictionary:
	var key: String = "%s|%d|%d" % [profile.name, seed_value, day]
	if cached_runs.has(key):
		return cached_runs[key]
	if not play_missing_runs:
		push_error("EconomySim: no saved run %s" % key)
		return {"nodes": [], "fights": [], "cleared": 0, "total": 0, "won": false, "stars": c.stars_bought}
	var map: DungeonMapData = RouteSim.load_map(run_seed)
	var saved_stars: Variant = RouteSim.star_ranks
	var saved_mistakes: float = RouteSim.mistake_chance
	RouteSim.star_ranks = RouteSim.loadout(c.stars_bought)
	RouteSim.mistake_chance = profile.mistake_chance
	var one: Dictionary = RouteSim.play_run(map, run_seed, "rarest", profile.optional_chance)
	RouteSim.star_ranks = saved_stars
	RouteSim.mistake_chance = saved_mistakes
	var fights: Array = []
	for f: Dictionary in one["fights"]:
		fights.append({"role": f["role"], "enemies": int(f["enemies"]), "won": bool(f["won"]), "level": int(f["level"])})
	var out: Dictionary = {"nodes": one["nodes"], "fights": fights, "cleared": int(one["cleared"]),
			"total": int(one["combat_nodes_total"]), "won": bool(one["won"]), "stars": c.stars_bought}
	cached_runs[key] = out
	return out


static func run_summary(run: Dictionary) -> Dictionary:
	var max_level: int = 0
	for n: Dictionary in run["nodes"]:
		max_level = maxi(max_level, int(n["level"]))
	var won_fights: int = 0
	for f: Dictionary in run["fights"]:
		if bool(f["won"]):
			won_fights += 1
	return {"cleared": int(run["cleared"]), "total": int(run["total"]), "won": bool(run["won"]), "max_level": max_level,
			"fights_won": won_fights}


## What [param run] brings home: ingredient id -> units (Substance included). Spots of a cleared room are all gathered,
## half (rounded down) of the room she died in; the first room's recipe supply is always gathered (it stands before
## its guard).
static func haul_of(run: Dictionary, run_seed: int, data: Data) -> Dictionary[StringName, int]:
	var haul: Dictionary[StringName, int] = {}
	var cheapest: RecipeData = RecipeSupply.cheapest(data.book)
	var supply_substance: int = RecipeSupply.units_of(cheapest, data.substance)
	for n: Dictionary in run["nodes"]:
		if bool(n.get("supply", false)):
			for bundle: Array in RecipeSupply.split(cheapest, SUPPLY_PLACES, data.substance):
				for part: IngredientAmount in bundle:
					haul[part.ingredient.id] = haul.get(part.ingredient.id, 0) + part.amount
		var spots: Array = n["spots"]
		var gathered: int = spots.size()
		if not bool(n["cleared"]):
			gathered = gathered / 2
		for i: int in gathered:
			for part: IngredientAmount in IngredientDrops.roll_spot(data.drops, int(n["level"]),
					hash([run_seed, String(n["id"]), i]), int(spots[i])):
				haul[part.ingredient.id] = haul.get(part.ingredient.id, 0) + part.amount
	var substance: int = 0
	var first_guard: bool = true
	for f: Dictionary in run["fights"]:
		if not bool(f["won"]):
			continue
		var amount: int = IngredientDrops.substance_for(data.drops, role_of(String(f["role"])), int(f["enemies"]))
		if String(f["role"]) == "guard" and first_guard:
			# The first room's guard pays at least the supplied recipe's Substance (DungeonRun.substance_for).
			first_guard = false
			if int(f.get("level", 1)) <= 1:
				amount = maxi(amount, supply_substance)
		substance += amount
	if substance > 0 and data.substance != null:
		haul[data.substance.id] = haul.get(data.substance.id, 0) + substance
	return haul


static func role_of(role: String) -> int:
	match role:
		"guard":
			return RoomRules.Role.GUARD
		"miniboss":
			return RoomRules.Role.MINIBOSS
		"boss":
			return RoomRules.Role.BOSS
	return RoomRules.Role.OPTIONAL
#endregion


#region Bake plan
## Pastries guests are expected to want at [param popularity] with [param seats] chairs: one per guest; when drinks are
## on the menu only the pastry share of the guest mix at the tables, still one each at the counter.
static func expected_pastry_demand(popularity: int, has_drinks: bool, settings: BakerySettings,
		seats: int = NEW_SEATS_FALLBACK) -> int:
	var guests: int = Popularity.guests_for(popularity, settings)
	if not has_drinks:
		return guests
	var total: float = float(settings.guest_mix_pastry_only + settings.guest_mix_drink_only + settings.guest_mix_both)
	var share: float = float(settings.guest_mix_pastry_only + settings.guest_mix_both) / maxf(total, 1.0)
	var seated: int = mini(guests, seats)
	return ceili(seated * share) + guests - seated


## The best plan for [param recipes] and [param pantry] with [param slots] slots: the counts whose [param demand]
## priciest pastries are worth the most (ties: more pastries, up to demand + 2), searched exhaustively over the recipes'
## counts. One recipe per slot; never more than the pantry covers.
static func best_plan(recipes: Array[RecipeData], pantry: Dictionary[StringName, int], slots: int, demand: int) -> ShiftPlan:
	var usable: Array[RecipeData] = []
	for recipe: RecipeData in recipes:
		if recipe != null and makeable(recipe, pantry) > 0:
			usable.append(recipe)
	usable.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return a.walk_in_price > b.walk_in_price)
	var cap: int = maxi(demand, 1) + 2
	var best: Dictionary = {"score": -1.0, "counts": []}
	var counts: Array[int] = []
	counts.resize(usable.size())
	counts.fill(0)
	_search(usable, 0, pantry.duplicate(), slots, cap, demand, counts, best)
	var plan_slots: Array[PlanSlot] = []
	var chosen: Array = best["counts"]
	for i: int in chosen.size():
		if int(chosen[i]) > 0:
			plan_slots.append(PlanSlot.new(usable[i], int(chosen[i])))
	while plan_slots.size() < slots:
		plan_slots.append(PlanSlot.new())
	return ShiftPlan.new(plan_slots)


static func _search(usable: Array[RecipeData], index: int, left: Dictionary[StringName, int], slots_left: int, cap_left: int,
		demand: int, counts: Array[int], best: Dictionary) -> void:
	if index >= usable.size() or slots_left <= 0 or cap_left <= 0:
		var score: float = _plan_score(usable, counts, demand)
		if score > float(best["score"]):
			best["score"] = score
			best["counts"] = counts.duplicate()
		return
	var recipe: RecipeData = usable[index]
	var most: int = mini(makeable(recipe, left), cap_left)
	for n: int in range(most, -1, -1):
		var after: Dictionary[StringName, int] = left.duplicate()
		for part: IngredientAmount in recipe.ingredients:
			if part != null and part.ingredient != null:
				after[part.ingredient.id] = after.get(part.ingredient.id, 0) - part.amount * n
		counts[index] = n
		_search(usable, index + 1, after, slots_left - (1 if n > 0 else 0), cap_left - n, demand, counts, best)
	counts[index] = 0


## Worth of the [param demand] priciest pastries planned, plus a hair per pastry beyond (spares beyond the demand).
static func _plan_score(usable: Array[RecipeData], counts: Array[int], demand: int) -> float:
	var left: int = demand
	var score: float = 0.0
	var spare: int = 0
	for i: int in usable.size():
		var n: int = counts[i]
		var sold: int = mini(n, left)
		left -= sold
		score += float(sold * usable[i].walk_in_price)
		spare += n - sold
	return score + 0.01 * spare


## Pastries of [param recipe] [param pantry] covers.
static func makeable(recipe: RecipeData, pantry: Dictionary[StringName, int]) -> int:
	var most: int = 999
	var any: bool = false
	for part: IngredientAmount in recipe.ingredients:
		if part == null or part.ingredient == null or part.amount <= 0:
			continue
		any = true
		most = mini(most, pantry.get(part.ingredient.id, 0) / part.amount)
	return most if any else 0


## Rebuilds [param plan] pastry by pastry through the real [BakePlanner]: false when any plus is refused (a recipe not
## known, missing ingredients, too many slots).
static func plan_is_legal(plan: ShiftPlan, recipes: Array[RecipeData], pantry: Dictionary[StringName, int], slots: int) -> bool:
	var planner := BakePlanner.new(recipes, pantry, slots)
	for slot: PlanSlot in plan.slots:
		if slot == null or slot.is_empty():
			continue
		if not recipes.has(slot.recipe):
			return false
		for _i: int in slot.count:
			if not planner.add(slot.recipe):
				return false
	return planner.total_pastries() == plan.total_pastries()
#endregion


#region Pastry Time
## Every recipe of the book baked [param bakes] times by every profile. Returns rows {recipe, profile, jinx (share),
## seconds and p90 (mean and 90th percentile of the clean bakes), presses and turns (per second, clean bakes), capped
## (count)}. [member profile_overrides] apply.
static func bake_table(bakes: int, data: Data = null) -> Array[Dictionary]:
	if data == null:
		data = Data.load_default()
	var rows: Array[Dictionary] = []
	for recipe: RecipeData in data.book.recipes:
		for base: Profile in profiles():
			var profile: Profile = profile_named(base.name)
			var jinxed: int = 0
			var capped: int = 0
			var clean: Array[float] = []
			var presses: int = 0
			var turns: float = 0.0
			for i: int in bakes:
				var one: Dictionary = BakeBot.play(data.pastry.bake_for(recipe), data.pastry, profile,
						hash([String(recipe.id), profile.name, i]))
				if one["jinxed"]:
					jinxed += 1
				else:
					clean.append(float(one["seconds"]))
					presses += int(one["presses"])
					turns += float(one["turns"])
				capped += 1 if one["capped"] else 0
			clean.sort()
			var total: float = maxf(_mean(clean) * clean.size(), 0.001)
			rows.append({"recipe": String(recipe.id), "profile": profile.name, "jinx": float(jinxed) / maxi(bakes, 1),
					"seconds": _mean(clean), "p90": _quantile(clean, 0.9), "presses": presses / total,
					"turns": turns / total, "capped": capped})
	return rows
#endregion


#region Cafe
## Plays [param session] to its end with the cafe bot of [param profile]: when free, it delivers what it holds to the
## seated guest asking for it with the least patience left; with nothing held it fetches pastries for the most
## impatient open pastry bubbles (two hands: up to two at once; a jinxed one only when the plain stack is out) or brews
## the most impatient drink at the espresso machine. Walking takes distance / WALK_SPEED x WALK_DETOUR, every
## interaction [member Profile.step_overhead], a drink [member Profile.brew_seconds]. The counter runs by itself inside
## the session, no bot needed. Returns {guests, served, drinks, failed, obols (all), counter_sold, counter_unsold,
## counter_obols, end, popularity}; served, drinks and failed are the tables'.
static func play_cafe(session: CafeSession, profile: Profile, _seed_value: int) -> Dictionary:
	var pos: Vector2 = COUNTER
	var busy: float = 0.0
	var pending: Dictionary = {}
	var guard: int = 0
	while not session.is_ended() and guard < 20000:
		guard += 1
		if busy <= 0.0:
			if not pending.is_empty():
				_do(session, pending)
				pending = {}
			var next: Dictionary = _decide(session, profile, pos)
			if not next.is_empty():
				busy = float(next["seconds"])
				pos = next["to"]
				pending = next
			else:
				busy = CAFE_STEP
		session.advance(CAFE_STEP)
		busy -= CAFE_STEP
	var s: CafeSession.Summary = session.summary()
	return {"guests": session.guests_arrived(), "served": s.bubbles_served, "drinks": s.drinks_served,
			"failed": s.bubbles_failed, "obols": s.total_obols(), "counter_sold": s.counter_sold,
			"counter_unsold": s.counter_unsold, "counter_obols": s.counter_obols, "end": CafeSession.EndReason.keys()[s.end_reason].to_lower(),
			"popularity": session.popularity()}


static func _walk(from: Vector2, to: Vector2, profile: Profile) -> float:
	return from.distance_to(to) * WALK_DETOUR / WALK_SPEED + profile.step_overhead


static func _do(session: CafeSession, action: Dictionary) -> void:
	match String(action["kind"]):
		"deliver":
			session.deliver(int(action["seat"]))
		"pick":
			for item: Array in action["items"]:
				session.pick_up(item[0], bool(item[1]))
		"brew":
			session.hold_item(CafeSession.ItemKind.DRINK, action["drink"])
		"put_back":
			session.put_back()
		"pour":
			session.pour_away()


## Open bubbles of settled guests, least patience first.
static func _open_bubbles(session: CafeSession) -> Array[CafeSession.Bubble]:
	var out: Array[CafeSession.Bubble] = []
	for g: CafeSession.Guest in session.seated_guests():
		if g.state != CafeSession.GuestState.SEATED or g.walking:
			continue
		for b: CafeSession.Bubble in g.bubbles:
			if b.state == CafeSession.BubbleState.OPEN:
				out.append(b)
	out.sort_custom(func(a: CafeSession.Bubble, b: CafeSession.Bubble) -> bool: return a.patience_left < b.patience_left)
	return out


static func _decide(session: CafeSession, profile: Profile, pos: Vector2) -> Dictionary:
	var open: Array[CafeSession.Bubble] = _open_bubbles(session)
	var held: Array[CafeSession.Item] = session.held_items()
	if not held.is_empty():
		for b: CafeSession.Bubble in open:
			for item: CafeSession.Item in held:
				if session.item_matches(b, item):
					var seat: int = session.guest(b.guest_id).seat
					return {"kind": "deliver", "seat": seat, "to": SEATS[clampi(seat, 0, SEATS.size() - 1)],
							"seconds": _walk(pos, SEATS[clampi(seat, 0, SEATS.size() - 1)], profile)}
		# Nobody wants what she holds any more: a pastry back to its tray, a drink down the sink.
		var last: CafeSession.Item = held[held.size() - 1]
		if last.kind == CafeSession.ItemKind.DRINK:
			return {"kind": "pour", "to": SINK, "seconds": _walk(pos, SINK, profile)}
		return {"kind": "put_back", "to": COUNTER, "seconds": _walk(pos, COUNTER, profile)}
	var picks: Array = []
	var taken: Dictionary = {}
	for b: CafeSession.Bubble in open:
		if b.kind == CafeSession.ItemKind.DRINK:
			if picks.is_empty():
				return {"kind": "brew", "drink": b.id, "to": MACHINE,
						"seconds": _walk(pos, MACHINE, profile) + profile.brew_seconds}
			continue
		var plain: int = session.stock_of(b.id) - int(taken.get("%s|0" % b.id, 0))
		var cursed: int = session.jinxed_of(b.id) - int(taken.get("%s|1" % b.id, 0))
		var jinx: bool = plain <= 0
		if jinx and cursed <= 0:
			continue
		picks.append([b.id, jinx])
		var key: String = "%s|%d" % [b.id, 1 if jinx else 0]
		taken[key] = int(taken.get(key, 0)) + 1
		if picks.size() >= CafeSession.HANDS:
			break
	if picks.is_empty():
		return {}
	return {"kind": "pick", "items": picks, "to": COUNTER,
			"seconds": _walk(pos, COUNTER, profile) + profile.step_overhead * (picks.size() - 1)}
#endregion


#region Batch and report
## Plays [param campaigns] campaigns (seeds base_seed+1..) of every profile in [param profile_names]. Returns
## {profile: Array of campaigns (each an Array of day records)}.
static func run_batch(profile_names: Array[String], campaigns: int, days: int, base_seed: int = 0) -> Dictionary:
	var data: Data = Data.load_default()
	var out: Dictionary = {}
	for profile_name: String in profile_names:
		var profile: Profile = profile_named(profile_name)
		if profile == null:
			push_error("EconomySim: unknown profile %s" % profile_name)
			continue
		var all: Array = []
		for i: int in campaigns:
			all.append(run_campaign(profile, base_seed + i + 1, days, data))
		out[profile_name] = all
	return out


## Readable tables of [method run_batch] output (or merged outputs).
static func format(batch: Dictionary) -> String:
	var lines: PackedStringArray = []
	for profile_name: String in ["struggling", "okay", "good"]:
		if not batch.has(profile_name):
			continue
		var all: Array = batch[profile_name]
		if all.is_empty():
			continue
		lines.append("PROFILE %s (%d campaigns)" % [profile_name, all.size()])
		lines.append("  day | income mean (p25 / med / p75) | cleared | substance | units | known | baked | sold (drinks) | failed | pop | spent | stars | owned at end of day")
		var days: int = (all[0] as Array).size()
		for d: int in days:
			var incomes: Array[float] = []
			var sums: Dictionary = {}
			var known_hist: Dictionary = {}
			var upgrades_hist: Dictionary = {}
			for campaign: Array in all:
				var r: Dictionary = campaign[d]
				incomes.append(float(r["income"]))
				_sum(sums, "cleared", float(r["run"]["cleared"]))
				_sum(sums, "total", float(r["run"]["total"]))
				_sum(sums, "won", 1.0 if bool(r["run"]["won"]) else 0.0)
				_sum(sums, "substance", float(r["home"]["substance"]))
				_sum(sums, "units", float(r["home"]["units"]))
				_sum(sums, "known", float((r["known"] as Array).size()))
				_sum(sums, "baked", float(r["baked"]))
				_sum(sums, "served", float(r["cafe"]["served"]))
				_sum(sums, "drinks", float(r["cafe"]["drinks"]))
				_sum(sums, "failed", float(r["cafe"]["failed"]))
				_sum(sums, "counter_sold", float(r["cafe"]["counter_sold"]))
				_sum(sums, "counter_obols", float(r["cafe"]["counter_obols"]))
				_sum(sums, "pop", float(r["popularity"]))
				_sum(sums, "spent", float(r["spent"]))
				_sum(sums, "stars", float(r["stars"]))
				_sum(sums, "hexes", float(r["hexes"]))
				_sum(sums, "obols", float(r["obols"]))
				_sum(sums, "max_level", float(r["run"]["max_level"]))
				_sum(sums, "spoiled", float(r["spoiled"]))
				_sum(sums, "composted", float(r["composted"]))
				_sum(sums, "jinxed", float(r["jinxed"]))
				_sum(sums, "slots_baked", float(r["outcomes"][0]))
				_sum(sums, "slots_jinxed", float(r["outcomes"][1]))
				_sum(sums, "bake_seconds", float(r.get("bake_seconds", 0.0)))
				_sum(sums, "capped", float(r.get("capped_bakes", 0)))
				_sum(sums, "plan_worth", float(r["plan"]["worth"]))
				_sum(sums, "bought", float((r["bought"] as Array).size()))
				_sum(sums, "slots", float(r["plan"]["slots"]))
				_sum(sums, "substance_left", float(r.get("substance_left", 0)))
				for id: String in r["known"]:
					known_hist[id] = int(known_hist.get(id, 0)) + 1
				for id: String in r["upgrades"]:
					upgrades_hist[id] = int(upgrades_hist.get(id, 0)) + 1
			var n: float = float(all.size())
			incomes.sort()
			lines.append("  %3d | %5.1f (%3.0f / %3.0f / %3.0f) | %.1f/%.0f | %5.1f | %5.1f | %.1f | %5.1f | %5.1f (%.1f) | %4.1f | %3.0f | %5.1f | %4.1f | hexes %.1f, obols %.0f, boss %.0f%%, deepest level %.1f" % [
					d + 1, _mean(incomes), _quantile(incomes, 0.25), _quantile(incomes, 0.5), _quantile(incomes, 0.75),
					sums["cleared"] / n, sums["total"] / n, sums["substance"] / n, sums["units"] / n, sums["known"] / n,
					sums["baked"] / n, sums["served"] / n, sums["drinks"] / n, sums["failed"] / n, sums["pop"] / n,
					sums["spent"] / n, sums["stars"] / n, sums["hexes"] / n, sums["obols"] / n, 100.0 * sums["won"] / n,
					sums["max_level"] / n])
			var known_parts: PackedStringArray = []
			for id: String in known_hist:
				known_parts.append("%s %.0f%%" % [id, 100.0 * int(known_hist[id]) / n])
			var up_parts: PackedStringArray = []
			for id: String in upgrades_hist:
				up_parts.append("%s %.0f%%" % [id, 100.0 * int(upgrades_hist[id]) / n])
			lines.append("        recipes known: %s | upgrades owned: %s" % [", ".join(known_parts), ", ".join(up_parts) if not up_parts.is_empty() else "-"])
			lines.append("        things bought this morning %.2f | plan worth %.1f | jinxed %.1f | composted pastries %.1f | ingredients spoiled %.1f | Substance kept %.1f" % [
					sums["bought"] / n, sums["plan_worth"] / n, sums["jinxed"] / n, sums["composted"] / n, sums["spoiled"] / n,
					sums["substance_left"] / n])
			lines.append("        counter: %.1f pastries sold for %.1f Obols (inside the income; 'sold' above is the tables)" % [
					sums["counter_sold"] / n, sums["counter_obols"] / n])
			lines.append("        bakes: %.1f%% of slots jinxed, %.1f s per shift, %d cut off at %.0f s" % [
					100.0 * sums["slots_jinxed"] / maxf(1.0, sums["slots_baked"] + sums["slots_jinxed"]),
					sums["bake_seconds"] / n, int(sums["capped"]), BakeBot.CAP_SECONDS])
		var first: Array = all[0]
		lines.append("  sample campaign (seed 1):")
		for r: Dictionary in first:
			lines.append("    day %d: bought %s | run %d/%d nodes, deepest L%d | home %d substance + %d units %s | plan %s (worth %d, demand %d) | slots baked / jinxed %s | cafe %d guests, %d served (%d drinks), %d failed, %d sold at the counter, %d Obols, %s | pop %d, obols %d" % [
					int(r["day"]), str(r["bought"]), int(r["run"]["cleared"]), int(r["run"]["total"]), int(r["run"]["max_level"]),
					int(r["home"]["substance"]), int(r["home"]["units"]), str(r["home"]["new"]), str(r["plan"]["by_recipe"]),
					int(r["plan"]["worth"]), int(r["plan"]["demand"]), str(r["outcomes"]), int(r["cafe"]["guests"]),
					int(r["cafe"]["served"]), int(r["cafe"]["drinks"]), int(r["cafe"]["failed"]),
					int(r["cafe"]["counter_sold"]), int(r["cafe"]["obols"]),
					str(r["cafe"]["end"]), int(r["popularity"]), int(r["obols"])])
	return "\n".join(lines)


static func _sum(d: Dictionary, key: String, v: float) -> void:
	d[key] = float(d.get(key, 0.0)) + v


static func _mean(values: Array[float]) -> float:
	var total: float = 0.0
	for v: float in values:
		total += v
	return total / maxf(1.0, values.size())


static func _quantile(sorted_values: Array[float], q: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	return sorted_values[clampi(floori(q * (sorted_values.size() - 1) + 0.5), 0, sorted_values.size() - 1)]
#endregion
