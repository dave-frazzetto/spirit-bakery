class_name RouteSim
extends RefCounted
## Headless full-run simulator on the real dungeon map (SDD 6 Dreams card pool, FR-34): every run walks a random
## legal route through data/dungeon/abyss_map.tscn and plays each fight on it with the greedy [CombatBot].
##
## The witch starts with the starter deck and the max health of data/new_game.tres, carried between fights, with
## Obi's Heart lit and nothing else (sacrifice unlocked, built through [FamiliarModifiers] exactly as the game does).
## Campfires heal as the campfire perk does; cauldron, altar and shop nodes are skipped (no card changes); a node's
## sacrificial well is fed (WellRules, bones for health) right before its guard or boss fight when the heal would not
## be wasted ([member use_wells]). Each won fight gives its bones (Obi's EXP, data/dungeon/dungeon_settings.tres) and every Obi level gained
## ([ObiLevel]) offers a reward from the real [RewardGenerator] at the node's depth (map level), picked by a policy
## ("rarest" or "random", see [method CombatRunSim.pick_from]).
##
## A node with a recipe plays a stitched room generated for the run seed exactly as the game builds it (fights from
## the recipe's EncounterRamp, see [method node_fights]). Other fights come from the hand-made room layouts the map
## nodes are played in, read without instantiating them (their scripts are @tool 3D nodes): a guard stands at each used exit door, the final room has the boss, optional enemies exist
## where the room places them, and the map node's guard_encounters / optional_encounters override their encounters
## (null or missing entries keep the room's), mirroring RoomWorld.load_room and _override_for.
##
## Planned optional fights are skipped below [member optional_min_health] of max health.
##
## Metric: per run, the share of combat nodes cleared along the route (a node is cleared when its guard or boss
## fight is won; the boss counts). The route (doors, optional fights taken) is planned up front from the run seed
## only, so the "rarest" and "random" passes walk the same routes and a death still has a full route to count.
##
## [method run_batch] returns raw sums that [method merge] can add up across processes; [method summary] and
## [method format] read them.

const MAP_PATH := "res://data/dungeon/abyss_map.tscn"
const CATALOG_PATH := "res://data/dungeon/room_catalog.tres"
const NEW_GAME_PATH := "res://data/new_game.tres"
const OBI_ID: StringName = &"obi"
const DUNGEON_SETTINGS_PATH := "res://data/dungeon/dungeon_settings.tres"
const WELL_SETTINGS_PATH := "res://data/dungeon/well_settings.tres"

## Off: wells are ignored (the yardstick before wells were modelled).
static var use_wells: bool = true
## A planned optional fight is skipped when the witch's health is below this share of her max (a player at low health
## walks past optional enemies). 0 takes every planned optional.
static var optional_min_health: float = 0.5

## Obi's stars in the order a player is assumed to buy them, one rank per star bought: the Heart first (it unlocks
## sacrifice), then the defense and attack branches alternately, the healing star early. [method loadout_for_day] takes a prefix of it.
const STAR_BUY_ORDER: Array[StringName] = [
	&"obi_heart", &"lantern_wick", &"might_desperation", &"lantern_glow", &"lantern_wick", &"lantern_shelter",
	&"might_desperation", &"lantern_glow", &"lantern_wick", &"might_shellbreaker", &"might_desperation",
	&"lantern_shelter", &"lantern_glow", &"might_shellbreaker", &"might_blaze", &"lantern_shelter",
	&"might_shellbreaker", &"might_blaze", &"might_blaze",
]
## Stars owned at the start of day N's run (index N - 1; past the end the last value holds). The run of a day comes
## before that day's cafe, so day 1 has nothing. A rough estimate of a good player's Obols (about 19, 41, 88, 178,
## 278 by the end of days 1-5 at star prices 10 + 5 per star, the Espresso Machine bought later); a sim assumption,
## not a rule of the game.
const STARS_BY_DAY: Array[int] = [0, 1, 2, 4, 6, 8, 9, 10]

## Star ranks of the sim's witch: star id -> rank. Null means Obi's Heart only (the FR-34 yardstick); an empty
## dictionary means no star at all (sacrifice locked). Set by the runner (`stars=` / `day=`), read by [method play_run].
static var star_ranks: Variant = null

## Room scene path -> its enemies (see [method room_enemies]).
static var _room_cache: Dictionary = {}


#region Map reading
static func load_map() -> DungeonMapData:
	return DungeonLayout.build(load(MAP_PATH) as PackedScene)


static func load_catalog() -> DungeonRoomCatalog:
	return load(CATALOG_PATH) as DungeonRoomCatalog


## The enemies a room layout places, in scene order, read from its [SceneState]: every node that sets an
## `encounter` is a WorldEnemy. Each entry: {encounter: EncounterData, role: int (RoomRules.Role, default OPTIONAL),
## door_slot: int (default -1), optional_slot: int (default -1)}. Cached per scene path.
static func room_enemies(scene: PackedScene) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if scene == null:
		return out
	var key: String = scene.resource_path
	if key != "" and _room_cache.has(key):
		out.assign(_room_cache[key])
		return out
	var state: SceneState = scene.get_state()
	for n: int in state.get_node_count():
		var entry: Dictionary = {"encounter": null, "role": int(RoomRules.Role.OPTIONAL), "door_slot": -1, "optional_slot": -1}
		var is_enemy: bool = false
		for p: int in state.get_node_property_count(n):
			var prop: StringName = state.get_node_property_name(n, p)
			match prop:
				&"encounter":
					entry["encounter"] = state.get_node_property_value(n, p) as EncounterData
					is_enemy = true
				&"role":
					entry["role"] = int(state.get_node_property_value(n, p))
				&"door_slot":
					entry["door_slot"] = int(state.get_node_property_value(n, p))
				&"optional_slot":
					entry["optional_slot"] = int(state.get_node_property_value(n, p))
		if is_enemy:
			out.append(entry)
	if key != "":
		_room_cache[key] = out.duplicate()
	return out


## The fights of a combat [param node]: {guards: Dictionary (door slot -> EncounterData; on the final node key 0
## is the boss), optionals: Array[EncounterData], well: bool}. A node with a recipe (a stitched room) is generated the
## way [RoomBuilder] does for the run seed [param run_seed] (RoomSeed.for_node, RoomGenerator, RoomPlanCheck; its fights
## come from the recipe's EncounterRamp, the node's override arrays are ignored, as in RoomWorld.load_layout); it falls
## back to the hand-made room when no attempt passes, as the game does. A hand-made room mirrors RoomWorld: guards at a
## door slot past the node's exits are removed (dead-end doors are not on any route), and a room enemy's encounter is
## replaced by the map node's entry for its slot when that entry is non-null.
static func node_fights(node: MapNodeData, catalog: DungeonRoomCatalog, run_seed: int = -1) -> Dictionary:
	var guards: Dictionary = {}
	var optionals: Array[EncounterData] = []
	if node == null or not node.has_fights() or catalog == null:
		return {"guards": guards, "optionals": optionals, "well": false}
	if node.recipe != null and run_seed >= 0:
		var stitched: Dictionary = _stitched_fights(node, run_seed)
		if not stitched.is_empty():
			return stitched
	for enemy: Dictionary in room_enemies(catalog.scene_for(node)):
		var role: int = int(enemy["role"])
		var enc: EncounterData = enemy["encounter"]
		match role:
			RoomRules.Role.GUARD:
				var slot: int = int(enemy["door_slot"])
				if slot < 0 or slot >= node.next.size():
					continue
				var guard_override: EncounterData = _entry(node.guard_encounters, slot)
				guards[slot] = guard_override if guard_override != null else enc
			RoomRules.Role.BOSS:
				var boss_override: EncounterData = _entry(node.guard_encounters, 0)
				guards[0] = boss_override if boss_override != null else enc
			_:
				var opt_override: EncounterData = _entry(node.optional_encounters, int(enemy["optional_slot"]))
				optionals.append(opt_override if opt_override != null else enc)
	return {"guards": guards, "optionals": optionals, "well": not node.well_spot.is_empty()}


## (node id, run seed) -> the stitched room's fights (see [method node_fights]); {} when every attempt failed.
static var _stitched_cache: Dictionary = {}


static func _stitched_fights(node: MapNodeData, run_seed: int) -> Dictionary:
	var key: String = "%s|%d" % [node.id, run_seed]
	if _stitched_cache.has(key):
		return _stitched_cache[key]
	var out: Dictionary = {}
	var recipe: RoomRecipe = node.recipe
	for attempt: int in recipe.max_attempts:
		var plan: RoomPlan = RoomGenerator.generate(RoomSeed.for_node(run_seed, node.id, attempt), node.level, node.next.size(), node.is_perk(), recipe)
		if plan == null or not RoomPlanCheck.validate(plan, recipe).is_empty():
			continue
		var guards: Dictionary = {}
		for door: Vector2i in plan.door_slots:
			guards[plan.door_slots[door]] = plan.guard_encounters.get(door)
		var optionals: Array[EncounterData] = []
		for slot: Vector2i in plan.optional_picks:
			optionals.append(plan.optional_picks[slot])
		out = {"guards": guards, "optionals": optionals, "well": plan.well.x >= 0}
		break
	_stitched_cache[key] = out
	return out


static func _entry(list: Array[EncounterData], index: int) -> EncounterData:
	if index < 0 or index >= list.size():
		return null
	return list[index]
#endregion


#region Witch setup
## Familiar modifiers with only Obi's root star (Obi's Heart: unlocks sacrifice) at rank 1, built the way the game builds
## them (FamiliarModifiers.from_ranks over the designer roster); no other star bonus.
static func heart_only_mods() -> FamiliarModifiers:
	var roster: FamiliarRoster = load(FamiliarModifiers.ROSTER_PATH) as FamiliarRoster
	var lit: Dictionary = {}
	if roster != null:
		for familiar: FamiliarData in roster.familiars:
			if familiar != null and familiar.id == OBI_ID and familiar.star_chart != null:
				lit[familiar.id] = {familiar.star_chart.root_star: 1}
	var mods: FamiliarModifiers = FamiliarModifiers.from_ranks(roster, lit)
	if not mods.sacrifice_unlocked:
		push_error("RouteSim: Obi's root star does not unlock sacrifice")
	return mods
#endregion


## The first [param count] stars of [constant STAR_BUY_ORDER] as star id -> rank.
static func loadout(count: int) -> Dictionary:
	var ranks: Dictionary = {}
	for i: int in mini(count, STAR_BUY_ORDER.size()):
		var id: StringName = STAR_BUY_ORDER[i]
		ranks[id] = int(ranks.get(id, 0)) + 1
	return ranks


## The assumed stars of day [param day]'s run (see [constant STARS_BY_DAY]).
static func loadout_for_day(day: int) -> Dictionary:
	var index: int = clampi(day - 1, 0, STARS_BY_DAY.size() - 1)
	return loadout(STARS_BY_DAY[index])


## Familiar modifiers for [member star_ranks] (Obi's Heart only when it is null), built through FamiliarModifiers.
static func witch_mods() -> FamiliarModifiers:
	if star_ranks == null:
		return heart_only_mods()
	var roster: FamiliarRoster = load(FamiliarModifiers.ROSTER_PATH) as FamiliarRoster
	return FamiliarModifiers.from_ranks(roster, {OBI_ID: (star_ranks as Dictionary).duplicate()})


#region One run
## Plans a route from the start: at every node a random next node, and on each combat node the exit door (the
## index of the chosen next node) and which optional fights are taken (each with [param optional_chance]). Uses
## only [param route_rng]. Returns Array of {node: MapNodeData, door: int (-1 at the end), optionals: Array[bool]}.
static func plan_route(map: DungeonMapData, catalog: DungeonRoomCatalog, route_rng: RandomNumberGenerator, optional_chance: float, run_seed: int = -1) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	var starts: Array[MapNodeData] = map.get_start_nodes()
	if starts.is_empty():
		return plan
	var node: MapNodeData = starts[route_rng.randi_range(0, starts.size() - 1)]
	var guard_safety: int = 0
	while node != null and guard_safety < 100:
		guard_safety += 1
		var door: int = -1
		if not node.next.is_empty():
			door = route_rng.randi_range(0, node.next.size() - 1)
		var takes: Array[bool] = []
		if node.has_fights():
			var fights: Dictionary = node_fights(node, catalog, run_seed)
			for _e: EncounterData in fights["optionals"]:
				takes.append(route_rng.randf() < optional_chance)
		plan.append({"node": node, "door": door, "optionals": takes})
		node = map.get_node_data(node.next[door]) if door >= 0 else null
	return plan


## Plays one run (see the class doc). [param pick]: "rarest" or "random". Returns {route (node ids of the whole
## planned route), combat_nodes_total, cleared, share, won (boss beaten), died_node, died_encounter, died_role
## ("guard" | "optional" | "boss" | ""), final_health, deck_summary, stuck_fights, fights: Array of {encounter, node,
## level, role, won, hp_start, hp_lost, turns}}.
static func play_run(map: DungeonMapData, catalog: DungeonRoomCatalog, run_seed: int, pick: String, optional_chance: float, settings: CombatSettings = null) -> Dictionary:
	var route_rng := RandomNumberGenerator.new()
	route_rng.seed = run_seed * 7919 + 1
	var reward_rng := RandomNumberGenerator.new()
	reward_rng.seed = run_seed * 104729
	var pick_rng := RandomNumberGenerator.new()
	pick_rng.seed = run_seed * 15485863
	var plan: Array[Dictionary] = plan_route(map, catalog, route_rng, optional_chance, run_seed)
	var max_health: int = (load(NEW_GAME_PATH) as NewGameConfig).max_health
	var mods: FamiliarModifiers = witch_mods()
	var run: RunState = RunState.start(map, CombatSim.load_starter_deck(), max_health, run_seed, mods)
	var heal_fraction: float = CombatRunSim.campfire_heal_fraction()
	var dungeon_settings: DungeonSettings = load(DUNGEON_SETTINGS_PATH) as DungeonSettings
	var well_settings: WellSettings = load(WELL_SETTINGS_PATH) as WellSettings
	var route: PackedStringArray = []
	var combat_total: int = 0
	for step: Dictionary in plan:
		var step_node: MapNodeData = step["node"]
		route.append(String(step_node.id))
		if step_node.has_fights():
			combat_total += 1
	var cleared: int = 0
	var alive: bool = true
	var won_run: bool = false
	var died_node: String = ""
	var died_encounter: String = ""
	var died_role: String = ""
	var stuck: int = 0
	var fight_log: Array[Dictionary] = []
	var fight_index: int = 0
	for step: Dictionary in plan:
		var node: MapNodeData = step["node"]
		if not run.enter_node(node.id):
			push_error("RouteSim: cannot enter %s" % node.id)
			break
		if node.kind == MapNodeData.Kind.CAMPFIRE:
			run.heal(RunState.heal_amount_for(run.max_health, heal_fraction))
			run.mark_perk_used(node.id)
		# Cauldron, altar and shop features are skipped; every room is fought.
		var fights: Dictionary = node_fights(node, catalog, run_seed)
		var queue: Array[Dictionary] = []
		var optionals: Array[EncounterData] = fights["optionals"]
		var takes: Array[bool] = step["optionals"]
		for i: int in optionals.size():
			if i < takes.size() and takes[i] and optionals[i] != null:
				queue.append({"enc": optionals[i], "role": "optional"})
		var guards: Dictionary = fights["guards"]
		var guard_key: int = 0 if node.is_final else int(step["door"])
		if guards.has(guard_key) and guards[guard_key] != null:
			queue.append({"enc": guards[guard_key], "role": "boss" if node.is_final else "guard"})
		var node_cleared: bool = true
		for fight: Dictionary in queue:
			if fight["role"] == "optional" and run.health < optional_min_health * run.max_health:
				continue
			fight_index += 1
			var enc: EncounterData = fight["enc"]
			if use_wells and fight["role"] != "optional" and bool(fights["well"]) and well_settings != null \
					and run.max_health - run.health >= WellRules.heal_amount(run, well_settings):
				WellRules.feed(run, node.id, well_settings)
			var f: Dictionary = _fight(run, enc, run_seed * 31 + fight_index, run_seed * 977 + fight_index, settings)
			if f["stuck"]:
				stuck += 1
			fight_log.append({
				"encounter": encounter_id(enc), "node": String(node.id), "level": node.level, "role": fight["role"],
				"won": f["won"], "hp_start": f["hp_start"], "hp_lost": f["hp_lost"], "turns": f["turns"],
			})
			if not f["won"]:
				alive = false
				node_cleared = false
				died_node = String(node.id)
				died_encounter = encounter_id(enc)
				died_role = fight["role"]
				break
			run.set_health_from_combat(int(f["health_end"]))
			run.heal_after_won_fight()
			# Cards come from Obi's level-ups (one offer per level gained), as in DungeonRun.
			run.add_bones(RunState.bones_for_encounter(enc, dungeon_settings.bones_per_enemy))
			while run.pending_level_offers(dungeon_settings) > 0:
				run.mark_level_offered()
				var offer: Array[CardData] = RewardGenerator.new(map.reward_pool, run.deck).generate_offer(node.level, reward_rng)
				if not offer.is_empty():
					run.add_card(CombatRunSim.pick_from(offer, pick, pick_rng))
		if not alive:
			break
		if node_cleared:
			cleared += 1
		if node.is_final:
			won_run = true
	return {
		"route": route, "combat_nodes_total": combat_total, "cleared": cleared,
		"share": float(cleared) / maxi(1, combat_total), "won": won_run,
		"died_node": died_node, "died_encounter": died_encounter, "died_role": died_role,
		"final_health": run.health if alive else 0, "deck_summary": CombatSim.deck_summary(run.deck),
		"stuck_fights": stuck, "fights": fight_log,
	}


## One fight built like DungeonRun._start_combat (run deck copy, health, passives) and played by the greedy bot. A
## win at 0 health counts as a loss, as in the game; a fight the bot's turn guard stopped counts as a loss too.
static func _fight(run: RunState, enc: EncounterData, rng_seed: int, bot_seed: int, settings: CombatSettings) -> Dictionary:
	var req := CombatRequest.new()
	req.encounter = enc
	req.deck = run.deck.duplicate()
	req.health = run.health
	req.max_health = run.max_health
	req.witch_passives = run.witch_passives()
	req.rng_seed = rng_seed
	var engine: CombatEngine = CombatEngine.from_request(req, settings)
	CombatBot.new(CombatBot.Policy.GREEDY, bot_seed).play_fight(engine)
	var won: bool = engine.outcome == CombatEngine.Outcome.WON and engine.witch.health > 0
	var hp_start: int = run.health
	return {
		"won": won, "stuck": not engine.is_over(), "turns": engine.turn, "hp_start": hp_start,
		"health_end": engine.witch.health if won else 0,
		"hp_lost": hp_start - engine.witch.health if won else hp_start,
	}


static func encounter_id(enc: EncounterData) -> String:
	if enc == null:
		return "?"
	return enc.resource_path.get_file().get_basename() if enc.resource_path != "" else String(enc.resource_name)
#endregion


#region Batch
## Plays [param runs] runs (seeds base_seed+1..base_seed+runs). Returns raw mergeable sums: runs, wins, shares (one
## float per run), cleared_hist (cleared count -> runs), died_at_node, died_at_encounter, routes ("a>b>..." ->
## {runs, share_sum}), encounters (id -> {level, role, fights, wins, hp_lost_won_sum, damage_all_sum,
## turns_won_sum, hp_start_sum}), stuck, final_health_won_sum, sample_decks, elapsed_ms, pick, optional, base_seed.
static func run_batch(runs: int, pick: String, optional_chance: float = 0.0, base_seed: int = 0, settings: CombatSettings = null) -> Dictionary:
	var started: int = Time.get_ticks_msec()
	var map: DungeonMapData = load_map()
	var catalog: DungeonRoomCatalog = load_catalog()
	var r: Dictionary = {
		"runs": 0, "wins": 0, "shares": [], "cleared_hist": {}, "died_at_node": {}, "died_at_encounter": {},
		"routes": {}, "encounters": {}, "stuck": 0, "final_health_won_sum": 0, "sample_decks": [],
		"elapsed_ms": 0, "pick": pick, "optional": optional_chance, "base_seed": base_seed,
	}
	for i: int in runs:
		var one: Dictionary = play_run(map, catalog, base_seed + i + 1, pick, optional_chance, settings)
		r["runs"] = int(r["runs"]) + 1
		(r["shares"] as Array).append(float(one["share"]))
		_add(r["cleared_hist"], int(one["cleared"]), 1)
		if one["won"]:
			r["wins"] = int(r["wins"]) + 1
			r["final_health_won_sum"] = int(r["final_health_won_sum"]) + int(one["final_health"])
		elif one["died_node"] != "":
			_add(r["died_at_node"], one["died_node"], 1)
			_add(r["died_at_encounter"], one["died_encounter"], 1)
		var route_key: String = ">".join(one["route"])
		var routes: Dictionary = r["routes"]
		var rt: Dictionary = routes.get(route_key, {"runs": 0, "share_sum": 0.0})
		rt["runs"] = int(rt["runs"]) + 1
		rt["share_sum"] = float(rt["share_sum"]) + float(one["share"])
		routes[route_key] = rt
		r["stuck"] = int(r["stuck"]) + int(one["stuck_fights"])
		var encounters: Dictionary = r["encounters"]
		for f: Dictionary in one["fights"]:
			var e: Dictionary = encounters.get(f["encounter"], {"level": int(f["level"]), "role": f["role"], "fights": 0, "wins": 0, "hp_lost_won_sum": 0, "damage_all_sum": 0, "turns_won_sum": 0, "hp_start_sum": 0})
			e["level"] = mini(int(e["level"]), int(f["level"]))
			e["role"] = _merge_role(e["role"], f["role"])
			e["fights"] = int(e["fights"]) + 1
			e["damage_all_sum"] = int(e["damage_all_sum"]) + int(f["hp_lost"])
			e["hp_start_sum"] = int(e.get("hp_start_sum", 0)) + int(f["hp_start"])
			if f["won"]:
				e["wins"] = int(e["wins"]) + 1
				e["hp_lost_won_sum"] = int(e["hp_lost_won_sum"]) + int(f["hp_lost"])
				e["turns_won_sum"] = int(e["turns_won_sum"]) + int(f["turns"])
			encounters[f["encounter"]] = e
		if (r["sample_decks"] as Array).size() < 3:
			(r["sample_decks"] as Array).append(("WON " if one["won"] else "LOST ") + String(one["deck_summary"]))
	r["elapsed_ms"] = Time.get_ticks_msec() - started
	return r


## Sums two [method run_batch] results (shares concatenated; per-encounter level is the minimum).
static func merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate(true)
	for key: String in ["runs", "wins", "stuck", "final_health_won_sum", "elapsed_ms"]:
		out[key] = int(a.get(key, 0)) + int(b.get(key, 0))
	var shares: Array = (out.get("shares", []) as Array).duplicate()
	shares.append_array(b.get("shares", []))
	out["shares"] = shares
	for key: String in ["cleared_hist", "died_at_node", "died_at_encounter"]:
		var d: Dictionary = out.get(key, {})
		var src: Dictionary = b.get(key, {})
		for k: Variant in src:
			_add(d, k, int(src[k]))
		out[key] = d
	var routes: Dictionary = out.get("routes", {})
	var b_routes: Dictionary = b.get("routes", {})
	for k: String in b_routes:
		var rt: Dictionary = routes.get(k, {"runs": 0, "share_sum": 0.0})
		rt["runs"] = int(rt["runs"]) + int(b_routes[k]["runs"])
		rt["share_sum"] = float(rt["share_sum"]) + float(b_routes[k]["share_sum"])
		routes[k] = rt
	out["routes"] = routes
	var encounters: Dictionary = out.get("encounters", {})
	var b_enc: Dictionary = b.get("encounters", {})
	for k: String in b_enc:
		var src: Dictionary = b_enc[k]
		if not encounters.has(k):
			encounters[k] = src.duplicate()
			continue
		var e: Dictionary = encounters[k]
		e["level"] = mini(int(e["level"]), int(src["level"]))
		e["role"] = _merge_role(e["role"], src["role"])
		for field: String in ["fights", "wins", "hp_lost_won_sum", "damage_all_sum", "turns_won_sum", "hp_start_sum"]:
			e[field] = int(e.get(field, 0)) + int(src.get(field, 0))
	out["encounters"] = encounters
	var decks: Array = (out.get("sample_decks", []) as Array).duplicate()
	for d: Variant in b.get("sample_decks", []):
		if decks.size() < 3:
			decks.append(d)
	out["sample_decks"] = decks
	return out


## {median_share (mean of the two middle values on an even count), mean_share, win_rate, p_cleared_ge_half (share
## of runs that cleared at least half their combat nodes)}.
static func summary(r: Dictionary) -> Dictionary:
	var shares: Array = (r.get("shares", []) as Array).duplicate()
	shares.sort()
	var n: int = shares.size()
	var median: float = 0.0
	var total: float = 0.0
	var half: int = 0
	for s: Variant in shares:
		total += float(s)
		if float(s) >= 0.5:
			half += 1
	if n > 0:
		median = float(shares[n / 2]) if n % 2 == 1 else (float(shares[n / 2 - 1]) + float(shares[n / 2])) * 0.5
	return {
		"median_share": median, "mean_share": total / maxi(1, n),
		"win_rate": float(r.get("wins", 0)) / maxi(1, int(r.get("runs", 0))),
		"p_cleared_ge_half": float(half) / maxi(1, n),
	}


## Human-readable report of a [method run_batch] (or merged) result.
static func format(label: String, r: Dictionary) -> String:
	var s: Dictionary = summary(r)
	var runs: int = int(r.get("runs", 0))
	var lines: PackedStringArray = []
	lines.append("%s (pick=%s optional=%.2f): runs=%d median_share=%.1f%% mean_share=%.1f%% boss_win_rate=%.1f%% cleared>=half=%.1f%% stuck=%d avg_final_health_won=%.1f elapsed=%.1fs" % [
		label, str(r.get("pick", "")), float(r.get("optional", 0.0)), runs, 100.0 * float(s["median_share"]), 100.0 * float(s["mean_share"]),
		100.0 * float(s["win_rate"]), 100.0 * float(s["p_cleared_ge_half"]), int(r.get("stuck", 0)),
		float(r.get("final_health_won_sum", 0)) / maxi(1, int(r.get("wins", 0))), float(r.get("elapsed_ms", 0)) / 1000.0])
	var hist: Dictionary = r.get("cleared_hist", {})
	var hist_keys: Array = hist.keys()
	hist_keys.sort()
	var hist_parts: PackedStringArray = []
	for k: Variant in hist_keys:
		hist_parts.append("%s:%d" % [str(k), int(hist[k])])
	lines.append("  cleared combat nodes (count:runs): " + " ".join(hist_parts))
	lines.append("  deaths per node: " + _counts_text(r.get("died_at_node", {})))
	lines.append("  deaths per encounter: " + _counts_text(r.get("died_at_encounter", {})))
	lines.append("  routes:")
	var routes: Dictionary = r.get("routes", {})
	var route_keys: Array = routes.keys()
	route_keys.sort()
	for k: String in route_keys:
		var rt: Dictionary = routes[k]
		lines.append("    %4d runs  mean share %5.1f%%  %s" % [int(rt["runs"]), 100.0 * float(rt["share_sum"]) / maxi(1, int(rt["runs"])), k])
	lines.append("  per encounter (level, role, fights, win rate, avg HP lost when won, avg damage all fights, avg turns won, avg witch HP at the start):")
	var encounters: Dictionary = r.get("encounters", {})
	var enc_keys: Array = encounters.keys()
	enc_keys.sort_custom(func(a: String, b: String) -> bool:
		var la: int = int(encounters[a]["level"])
		var lb: int = int(encounters[b]["level"])
		return la < lb if la != lb else a < b)
	for k: String in enc_keys:
		var e: Dictionary = encounters[k]
		var w: int = int(e["wins"])
		lines.append("    L%d %-24s %-9s fights=%4d win=%5.1f%% hp_lost_won=%5.1f dmg_all=%5.1f turns_won=%4.1f hp_in=%5.1f" % [
			int(e["level"]), k, str(e["role"]), int(e["fights"]), 100.0 * w / maxi(1, int(e["fights"])),
			float(e["hp_lost_won_sum"]) / maxi(1, w), float(e["damage_all_sum"]) / maxi(1, int(e["fights"])), float(e["turns_won_sum"]) / maxi(1, w),
			float(e.get("hp_start_sum", 0)) / maxi(1, int(e["fights"]))])
	for d: Variant in r.get("sample_decks", []):
		lines.append("  deck: " + str(d))
	return "\n".join(lines)


static func _counts_text(d: Dictionary) -> String:
	if d.is_empty():
		return "-"
	var keys: Array = d.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(d[a]) > int(d[b]))
	var parts: PackedStringArray = []
	for k: Variant in keys:
		parts.append("%s=%d" % [str(k), int(d[k])])
	return " ".join(parts)


static func _add(d: Dictionary, key: Variant, amount: int) -> void:
	d[key] = int(d.get(key, 0)) + amount


static func _merge_role(a: Variant, b: Variant) -> String:
	var sa: String = str(a)
	var sb: String = str(b)
	if sa == sb or sa.split("/").has(sb):
		return sa
	return sa + "/" + sb
#endregion
