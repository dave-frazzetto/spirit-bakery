class_name RouteSim
extends RefCounted
## Headless full-run simulator on the real dungeon map (SDD 6 Dreams card pool, FR-34): every run walks a random
## legal route through a generated dungeon map (one map per run seed, [MapBuilder]) and plays each fight on it with the greedy [CombatBot].
##
## The witch starts with the starter deck and the max health of data/new_game.tres, carried between fights, with
## Obi's Heart lit and nothing else (sacrifice unlocked, built through [FamiliarModifiers] exactly as the game does).
## Campfires heal as the campfire perk does; cauldron, altar and shop nodes are skipped (no card changes); a node's
## sacrificial well is fed (WellRules, bones for health) right before its guard or boss fight when the heal would not
## be wasted ([member use_wells]). Each won fight gives its bones (Obi's EXP, data/dungeon/dungeon_settings.tres) and every Obi level gained
## ([ObiLevel]) offers a reward from the real [RewardGenerator] at the node's depth (map level), picked by a policy
## ("rarest" or "random", see [method CombatRunSim.pick_from]).
##
## Fights come from the rooms the map nodes are played in: a stitched node's room is the one its run seed gives it
## (planned by [RoomPlanner], node-free); a unique room (the edge, the final room) is read from its scene without
## instantiating it (their scripts are @tool 3D nodes): a guard stands at each used exit door, the final room has the
## boss.
##
## Planned optional fights are skipped below [member optional_min_health] of max health.
##
## Metric: per run, the share of combat nodes cleared along the route (a node is cleared when its guard or boss
## fight is won; the boss counts). The route (doors, optional fights taken) is planned up front from the run seed
## only, so the "rarest" and "random" passes walk the same routes and a death still has a full route to count.
##
## [method run_batch] returns raw sums that [method merge] can add up across processes; [method summary] and
## [method format] read them.

const NEW_GAME_PATH := "res://data/new_game.tres"
const OBI_ID: StringName = &"obi"
const DUNGEON_SETTINGS_PATH := "res://data/dungeon/dungeon_settings.tres"
const WELL_SETTINGS_PATH := "res://data/dungeon/well_settings.tres"

## Off: wells are ignored (the yardstick before wells were modelled).
static var use_wells: bool = true
## A planned optional fight is skipped when the witch's health is below this share of her max (a player at low health
## walks past optional enemies). 0 takes every planned optional.
static var optional_min_health: float = 0.5
## The hard extra fight of a miniboss room is taken from this share of max health up (it pays a rare card pick).
static var miniboss_min_health: float = 0.7
## Share of the witch's turns played by the RANDOM bot instead of the greedy one (a careless player's mistakes; the
## economy sim's weaker profiles). 0: every turn greedy, the yardstick.
static var mistake_chance: float = 0.0

## The stars a good player owns day by day and the order they are bought in come from [DayProgress]
## (`data/balance/day_progress.tres`, shared with the debug menu's "Jump to day"): [method loadout_for_day].

## Star ranks of the sim's witch: star id -> rank. Null means Obi's Heart only (the FR-34 yardstick); an empty
## dictionary means no star at all (sacrifice locked). Set by the runner (`stars=` / `day=`), read by [method play_run].
static var star_ranks: Variant = null

## Room scene path -> its enemies (see [method room_enemies]).
static var _room_cache: Dictionary = {}


#region Map reading
static func load_map(run_seed: int = 1) -> DungeonMapData:
	var built: MapBuilder.Built = MapBuilder.build(load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings, run_seed)
	return built.map if built != null else null


## A node id without its letter (`n3a_campfire` -> `n3_campfire`): the same stop on every map, for the sim's tallies.
static func node_label(id: StringName) -> String:
	var m: RegExMatch = RegEx.create_from_string("^n(\\d+)[a-z]*_(.*)$").search(String(id))
	return "n%s_%s" % [m.get_string(1), m.get_string(2)] if m != null else String(id)


## The enemies a room layout places, in scene order, read from its [SceneState]: every node that sets an
## `encounter` is a WorldEnemy. Each entry: {encounter: EncounterData, role: int (RoomRules.Role, default OPTIONAL),
## door_slot: int (default -1), also_blocks: Array[int] (default empty)}. Cached per scene path.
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
		var entry: Dictionary = {"encounter": null, "role": int(RoomRules.Role.OPTIONAL), "door_slot": -1, "also_blocks": [] as Array[int]}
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
				&"also_blocks":
					var extra: Array[int] = []
					extra.assign(state.get_node_property_value(n, p))
					entry["also_blocks"] = extra
		if is_enemy:
			out.append(entry)
	if key != "":
		_room_cache[key] = out.duplicate()
	return out


## The gathering of a hand-made room, read from its [SceneState]: {spots: the uses of each gathering spot rolled by depth, supply: the
## room holds a [RecipeSupplySpots] (the first room: the cheapest recipe's ingredients, [RecipeSupply])}.
static func room_gathering(scene: PackedScene) -> Dictionary:
	var out: Dictionary = {"spots": [] as Array[int], "supply": false}
	if scene == null:
		return out
	var key: String = "gather:" + scene.resource_path
	if scene.resource_path != "" and _room_cache.has(key):
		return _room_cache[key]
	var state: SceneState = scene.get_state()
	for n: int in state.get_node_count():
		var spot: bool = false
		var rolls: bool = true
		var uses: int = 1
		var instance: PackedScene = state.get_node_instance(n)
		if instance != null and instance.resource_path.get_file().begins_with("gathering_spot"):
			spot = true
		for p: int in state.get_node_property_count(n):
			var prop: StringName = state.get_node_property_name(n, p)
			var value: Variant = state.get_node_property_value(n, p)
			if prop == &"script" and value is Script:
				var path: String = (value as Script).resource_path
				if path.get_file() == "recipe_supply_spots.gd":
					out["supply"] = true
				elif path.get_file() == "gathering_spot.gd":
					spot = true
			elif prop == &"roll_by_depth":
				rolls = bool(value)
			elif prop == &"uses":
				uses = int(value)
		if spot and rolls:
			(out["spots"] as Array[int]).append(uses)
	if scene.resource_path != "":
		_room_cache[key] = out
	return out


## The fights of [param node]: {guards: Dictionary (door slot -> EncounterData; on the final node key 0
## is the boss), optionals: Array[EncounterData] (one per optional enemy of the room), well: bool (the room has a
## sacrificial well), miniboss: EncounterData (the den's hard fight of a miniboss room, else null), spots: gathering
## spots rolled by depth, the uses of each (a well's spot not counted), supply: the room holds the first room's recipe supply}. A stitched node's fights are
## those of the room the run seed gives it ([RoomPlanner], the room the game would build); a unique room's are read
## from its scene, mirroring RoomWorld: guards at a door slot past the node's exits are removed (dead-end doors are
## not on any route).
static func node_fights(node: MapNodeData, run_seed: int) -> Dictionary:
	var guards: Dictionary = {}
	var optionals: Array[EncounterData] = []
	if node == null:
		return {"guards": guards, "optionals": optionals, "well": false, "miniboss": null, "spots": [], "supply": false}
	if node.recipe != null:
		var planned: RoomPlanner.Planned = RoomPlanner.plan(node, node.next.size(), run_seed)
		if planned == null:
			push_error("RouteSim: no stitched room for %s with run seed %d" % [node.id, run_seed])
			return {"guards": guards, "optionals": optionals, "well": false, "miniboss": null, "spots": [], "supply": false}
		for key: Vector2i in planned.plan.guard_encounters:
			guards[planned.plan.door_slots[key]] = planned.plan.guard_encounters[key]
		if planned.plan.boss_encounter != null:
			guards[0] = planned.plan.boss_encounter
		var picks: Array[Vector2i] = []
		picks.assign(planned.plan.optional_picks.keys())
		picks.sort()
		for key: Vector2i in picks:
			optionals.append(planned.plan.optional_picks[key])
		var has_well: bool = planned.plan.well.x >= 0
		var spot_keys: Array[Vector2i] = planned.plan.spot_uses.keys()
		spot_keys.sort()
		var uses: Array[int] = []
		for key: Vector2i in spot_keys:
			uses.append(planned.plan.spot_uses[key])
		return {"guards": guards, "optionals": optionals, "well": has_well,
				"miniboss": planned.plan.miniboss_encounter,
				"spots": uses, "supply": false}
	for enemy: Dictionary in room_enemies(node.room):
		var role: int = int(enemy["role"])
		var enc: EncounterData = enemy["encounter"]
		match role:
			RoomRules.Role.GUARD:
				var blocked: Array[int] = [int(enemy["door_slot"])]
				blocked.append_array(enemy["also_blocks"])
				for slot: int in blocked:
					if slot >= 0 and slot < node.next.size():
						guards[slot] = enc
			RoomRules.Role.BOSS:
				guards[0] = enc
			_:
				optionals.append(enc)
	var gather: Dictionary = room_gathering(node.room)
	return {"guards": guards, "optionals": optionals, "well": false, "miniboss": null,
			"spots": gather["spots"], "supply": bool(gather["supply"])}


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


## The first [param count] stars of the assumed buy order as star id -> rank.
static func loadout(count: int) -> Dictionary:
	return Dictionary(DayJump.progress().loadout(count))


## The assumed stars of day [param day]'s run (see [DayProgress]).
static func loadout_for_day(day: int) -> Dictionary:
	return Dictionary(DayJump.progress().loadout_for_day(day))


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
static func plan_route(map: DungeonMapData, run_seed: int, route_rng: RandomNumberGenerator, optional_chance: float) -> Array[Dictionary]:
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
		var fights: Dictionary = node_fights(node, run_seed)
		for _e: EncounterData in fights["optionals"]:
			takes.append(route_rng.randf() < optional_chance)
		plan.append({"node": node, "door": door, "optionals": takes})
		node = map.get_node_data(node.next[door]) if door >= 0 else null
	return plan


## [method IngredientDrops.fight_drops] with String keys: the log goes through JSON.
static func _drops_of(enc: EncounterData) -> Dictionary:
	var out: Dictionary = {}
	var drops: Dictionary[StringName, int] = IngredientDrops.fight_drops(enc)
	for id: StringName in drops:
		out[String(id)] = drops[id]
	return out


## Plays one run (see the class doc). [param pick]: "rarest" or "random". Returns {route (node ids of the whole
## planned route), combat_nodes_total, cleared, share, won (boss beaten), died_node, died_encounter, died_role
## ("guard" | "optional" | "boss" | ""), final_health, deck_summary, stuck_fights, fights: Array of {encounter, node,
## level, role, won, hp_start, hp_lost, turns, enemies (authored count), drops (ingredient id ->
## units a win gives)}, nodes: Array of {id, level, spots, supply,
## cleared} (every node entered, in order; see [method node_fights])}.
static func play_run(map: DungeonMapData, run_seed: int, pick: String, optional_chance: float, settings: CombatSettings = null) -> Dictionary:
	var route_rng := RandomNumberGenerator.new()
	route_rng.seed = run_seed * 7919 + 1
	var reward_rng := RandomNumberGenerator.new()
	reward_rng.seed = run_seed * 104729
	var pick_rng := RandomNumberGenerator.new()
	pick_rng.seed = run_seed * 15485863
	var plan: Array[Dictionary] = plan_route(map, run_seed, route_rng, optional_chance)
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
		combat_total += 1
	var cleared: int = 0
	var alive: bool = true
	var won_run: bool = false
	var died_node: String = ""
	var died_encounter: String = ""
	var died_role: String = ""
	var stuck: int = 0
	var fight_log: Array[Dictionary] = []
	var offer_log: Array[Dictionary] = []
	var levels_entered: Array[int] = []
	var fights_won_by_level: Dictionary = {}
	var miniboss_picks: int = 0
	var fight_index: int = 0
	var node_log: Array[Dictionary] = []
	for step: Dictionary in plan:
		var node: MapNodeData = step["node"]
		if not run.enter_node(node.id):
			push_error("RouteSim: cannot enter %s" % node.id)
			break
		levels_entered.append(node.level)
		if node.kind == MapNodeData.Kind.CAMPFIRE:
			run.heal(RunState.heal_amount_for(run.max_health, heal_fraction))
			run.mark_perk_used(node.id)
		# Cauldron, altar and shop features are skipped; every room is fought.
		var fights: Dictionary = node_fights(node, run_seed)
		var node_entry: Dictionary = {"id": String(node.id), "level": node.level, "spots": fights.get("spots", []),
				"supply": bool(fights.get("supply", false)), "cleared": false}
		node_log.append(node_entry)
		var queue: Array[Dictionary] = []
		var optionals: Array[EncounterData] = fights["optionals"]
		var takes: Array[bool] = step["optionals"]
		for i: int in optionals.size():
			if i < takes.size() and takes[i] and optionals[i] != null:
				queue.append({"enc": optionals[i], "role": "optional"})
		var den: EncounterData = fights["miniboss"]
		if den != null:
			queue.append({"enc": den, "role": "miniboss"})
		var guards: Dictionary = fights["guards"]
		var guard_key: int = 0 if node.is_final else int(step["door"])
		if guards.has(guard_key) and guards[guard_key] != null:
			queue.append({"enc": guards[guard_key], "role": "boss" if node.is_final else "guard"})
		var node_cleared: bool = true
		for fight: Dictionary in queue:
			if fight["role"] == "optional" and run.health < optional_min_health * run.max_health:
				continue
			if fight["role"] == "miniboss" and run.health < miniboss_min_health * run.max_health:
				continue
			fight_index += 1
			var enc: EncounterData = fight["enc"]
			if use_wells and (fight["role"] == "guard" or fight["role"] == "boss") and bool(fights["well"]) and well_settings != null \
					and run.max_health - run.health >= WellRules.heal_amount(run, well_settings):
				WellRules.feed(run, node.id, well_settings)
			var f: Dictionary = _fight(run, enc, run_seed * 31 + fight_index, run_seed * 977 + fight_index, settings)
			if f["stuck"]:
				stuck += 1
			fight_log.append({
				"encounter": encounter_id(enc), "node": String(node.id), "level": node.level, "role": fight["role"],
				"won": f["won"], "hp_start": f["hp_start"], "hp_lost": f["hp_lost"], "turns": f["turns"],
				"enemies": enc.enemies.size(), "drops": _drops_of(enc),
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
			fights_won_by_level[node.level] = int(fights_won_by_level.get(node.level, 0)) + 1
			# Cards come from Obi's level-ups (one offer per level gained), as in DungeonRun.
			run.add_bones(RunState.bones_for_encounter(enc, dungeon_settings.bones_per_enemy))
			while run.pending_level_offers(dungeon_settings) > 0:
				var offer: Array[CardData] = RewardGenerator.new(map.reward_pool, run.deck).generate_offer(node.level, reward_rng,
						-1, [], run.rarity_pity)
				offer_log.append({"level": node.level, "rarities": rarities_of(offer), "fights_before": fight_index,
						"uncommon_pity": run.rarity_pity.uncommon, "rare_pity": run.rarity_pity.rare})
				run.mark_level_offered(offer)
				if not offer.is_empty():
					run.add_card(CombatRunSim.pick_from(offer, pick, pick_rng))
			if fight["role"] == "miniboss":
				# The miniboss pays one pick of rare cards on top (as in DungeonRun).
				var rares: Array[int] = []
				rares.resize(map.reward_pool.offer_size)
				rares.fill(CardData.Rarity.RARE)
				var rare_offer: Array[CardData] = RewardGenerator.new(map.reward_pool, run.deck).generate_offer(node.level, reward_rng, -1, rares)
				if not rare_offer.is_empty():
					miniboss_picks += 1
					run.add_card(CombatRunSim.pick_from(rare_offer, pick, pick_rng))
		if not alive:
			break
		if node_cleared:
			cleared += 1
			node_entry["cleared"] = true
		if node.is_final:
			won_run = true
	return {
		"route": route, "combat_nodes_total": combat_total, "cleared": cleared,
		"share": float(cleared) / maxi(1, combat_total), "won": won_run,
		"died_node": died_node, "died_encounter": died_encounter, "died_role": died_role,
		"final_health": run.health if alive else 0, "deck_summary": CombatSim.deck_summary(run.deck),
		"stuck_fights": stuck, "fights": fight_log,
		"offers": offer_log, "levels_entered": levels_entered, "fights_won_by_level": fights_won_by_level,
		"miniboss_picks": miniboss_picks, "nodes": node_log,
	}


## [common, uncommon, rare] slot counts of [param offer] (Legendary never appears in offers).
static func rarities_of(offer: Array[CardData]) -> Array[int]:
	var counts: Array[int] = [0, 0, 0]
	for card: CardData in offer:
		if card != null:
			counts[clampi(int(card.rarity), 0, 2)] += 1
	return counts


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
	if mistake_chance <= 0.0:
		CombatBot.new(CombatBot.Policy.GREEDY, bot_seed).play_fight(engine)
	else:
		var greedy := CombatBot.new(CombatBot.Policy.GREEDY, bot_seed)
		var careless := CombatBot.new(CombatBot.Policy.RANDOM, bot_seed + 1)
		var roll := RandomNumberGenerator.new()
		roll.seed = bot_seed * 3 + 7
		while not engine.is_over() and engine.turn <= CombatBot.MAX_TURNS:
			(careless if roll.randf() < mistake_chance else greedy).play_turn(engine)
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
	var r: Dictionary = {
		"runs": 0, "wins": 0, "shares": [], "cleared_hist": {}, "died_at_node": {}, "died_at_encounter": {},
		"routes": {}, "encounters": {}, "stuck": 0, "final_health_won_sum": 0, "sample_decks": [],
		"elapsed_ms": 0, "pick": pick, "optional": optional_chance, "base_seed": base_seed,
		"rarity": {},
	}
	for i: int in runs:
		var map: DungeonMapData = load_map(base_seed + i + 1)
		if map == null:
			r["stuck"] = int(r["stuck"]) + 1
			continue
		var one: Dictionary = play_run(map, base_seed + i + 1, pick, optional_chance, settings)
		r["runs"] = int(r["runs"]) + 1
		(r["shares"] as Array).append(float(one["share"]))
		_add(r["cleared_hist"], int(one["cleared"]), 1)
		if one["won"]:
			r["wins"] = int(r["wins"]) + 1
			r["final_health_won_sum"] = int(r["final_health_won_sum"]) + int(one["final_health"])
		elif one["died_node"] != "":
			_add(r["died_at_node"], node_label(StringName(one["died_node"])), 1)
			_add(r["died_at_encounter"], one["died_encounter"], 1)
		var labels: PackedStringArray = []
		for id: String in one["route"]:
			labels.append(node_label(StringName(id)))
		var route_key: String = ">".join(labels)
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
		add_rarity(r["rarity"], one)
	r["elapsed_ms"] = Time.get_ticks_msec() - started
	return r


## Adds one run's offers to the batch's rarity sums (all keys are strings, so a JSON round trip merges cleanly):
## entered L<n> (runs that entered a room of map level n), offers L<n>, slots_c/u/r L<n>, offers_u L<n> (offers with an
## uncommon or better), offers_r L<n> (offers with a rare), first_u_level / first_r_level (level of the first offer
## showing it, "none"), first_u_offer / first_r_offer (1-based offer index, "none"), fights_first_r_sum and
## first_r_runs (fights played before the first rare offer), early_fights <k> (fights won in levels 1-2) ->
## {runs, first_r_level_sum, first_r_runs, rares_sum, uncommons_sum}, miniboss_picks, offers_total, runs.
static func add_rarity(sums: Dictionary, one: Dictionary) -> void:
	_add(sums, "runs", 1)
	_add(sums, "miniboss_picks", int(one.get("miniboss_picks", 0)))
	var seen: Dictionary = {}
	for level: int in one.get("levels_entered", []):
		if not seen.has(level):
			seen[level] = true
			_add(sums, "entered L%d" % level, 1)
	var first_u_level: String = "none"
	var first_r_level: String = "none"
	var first_u_offer: String = "none"
	var first_r_offer: String = "none"
	var fights_first_r: int = -1
	var rares: int = 0
	var uncommons: int = 0
	var index: int = 0
	for o: Dictionary in one.get("offers", []):
		index += 1
		var level: int = int(o["level"])
		var c: Array = o["rarities"]
		_add(sums, "offers_total", 1)
		_add(sums, "offers L%d" % level, 1)
		_add(sums, "slots_c L%d" % level, int(c[0]))
		_add(sums, "slots_u L%d" % level, int(c[1]))
		_add(sums, "slots_r L%d" % level, int(c[2]))
		rares += int(c[2])
		uncommons += int(c[1])
		if int(c[1]) + int(c[2]) > 0:
			_add(sums, "offers_u L%d" % level, 1)
			if first_u_level == "none":
				first_u_level = str(level)
				first_u_offer = str(index)
		if int(c[2]) > 0:
			_add(sums, "offers_r L%d" % level, 1)
			if first_r_level == "none":
				first_r_level = str(level)
				first_r_offer = str(index)
				fights_first_r = int(o.get("fights_before", 0))
	_add(sums, "first_u_level " + first_u_level, 1)
	_add(sums, "first_r_level " + first_r_level, 1)
	_add(sums, "first_u_offer " + first_u_offer, 1)
	_add(sums, "first_r_offer " + first_r_offer, 1)
	if fights_first_r >= 0:
		_add(sums, "first_r_runs", 1)
		_add(sums, "fights_first_r_sum", fights_first_r)
	var won: Dictionary = one.get("fights_won_by_level", {})
	var early: int = int(won.get(1, 0)) + int(won.get(2, 0))
	var bucket: String = "early_fights %d" % mini(early, 6)
	_add(sums, bucket + " runs", 1)
	_add(sums, bucket + " rares", rares)
	_add(sums, bucket + " uncommons", uncommons)
	if first_r_level != "none":
		_add(sums, bucket + " first_r_runs", 1)
		_add(sums, bucket + " first_r_level_sum", int(first_r_level))


## Readable rarity report of the sums of [method add_rarity].
static func format_rarity(sums: Dictionary) -> String:
	if sums.is_empty():
		return "  rarity: -"
	var runs: int = maxi(1, int(sums.get("runs", 0)))
	var lines: PackedStringArray = []
	lines.append("  rarity (level-up offers only; miniboss rare picks %.2f per run; %.2f offers per run):" % [
		float(sums.get("miniboss_picks", 0)) / runs, float(sums.get("offers_total", 0)) / runs])
	lines.append("    level  entered  offers/entered  uncommon%  rare%  offers with U+  offers with R")
	for level: int in range(1, 10):
		var entered: int = int(sums.get("entered L%d" % level, 0))
		if entered == 0:
			continue
		var offers: int = int(sums.get("offers L%d" % level, 0))
		var slots: int = maxi(1, int(sums.get("slots_c L%d" % level, 0)) + int(sums.get("slots_u L%d" % level, 0)) + int(sums.get("slots_r L%d" % level, 0)))
		lines.append("    L%d     %5d   %6.2f          %5.1f%%  %5.1f%%   %5.1f%%          %5.1f%%" % [level, entered,
				float(offers) / entered, 100.0 * int(sums.get("slots_u L%d" % level, 0)) / slots,
				100.0 * int(sums.get("slots_r L%d" % level, 0)) / slots,
				100.0 * int(sums.get("offers_u L%d" % level, 0)) / maxi(1, offers),
				100.0 * int(sums.get("offers_r L%d" % level, 0)) / maxi(1, offers)])
	for kind: String in ["u", "r"]:
		var parts: PackedStringArray = []
		for key: String in ["1", "2", "3", "4", "5", "6", "7", "none"]:
			var n: int = int(sums.get("first_%s_level %s" % [kind, key], 0))
			if n > 0:
				parts.append("L%s %.0f%%" % [key, 100.0 * n / runs] if key != "none" else "never %.0f%%" % (100.0 * n / runs))
		lines.append("    first %s offer at level: %s" % ["uncommon+" if kind == "u" else "rare", "  ".join(parts)])
		var offer_parts: PackedStringArray = []
		for k: int in range(1, 13):
			var n: int = int(sums.get("first_%s_offer %d" % [kind, k], 0))
			if n > 0:
				offer_parts.append("%d:%.0f%%" % [k, 100.0 * n / runs])
		lines.append("    offers until the first %s (offer index: runs): %s" % ["uncommon+" if kind == "u" else "rare", " ".join(offer_parts)])
	lines.append("    fights played before the first rare offer: %.1f (runs that saw one)" % [
		float(sums.get("fights_first_r_sum", 0)) / maxi(1, int(sums.get("first_r_runs", 0)))])
	lines.append("    by fights won in levels 1-2: runs  rares/run  uncommons/run  saw a rare  avg level of first rare")
	for k: int in range(0, 7):
		var b: String = "early_fights %d" % k
		var n: int = int(sums.get(b + " runs", 0))
		if n == 0:
			continue
		var fr: int = int(sums.get(b + " first_r_runs", 0))
		lines.append("      %d%s  %5d   %5.2f      %5.2f          %5.1f%%     %s" % [k, "+" if k == 6 else " ", n,
				float(sums.get(b + " rares", 0)) / n, float(sums.get(b + " uncommons", 0)) / n, 100.0 * fr / n,
				"%.2f" % (float(sums.get(b + " first_r_level_sum", 0)) / fr) if fr > 0 else "-"])
	return "\n".join(lines)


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
	var rarity: Dictionary = (a.get("rarity", {}) as Dictionary).duplicate()
	var b_rarity: Dictionary = b.get("rarity", {})
	for k: Variant in b_rarity:
		_add(rarity, k, int(b_rarity[k]))
	out["rarity"] = rarity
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
	lines.append(format_rarity(r.get("rarity", {})))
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
