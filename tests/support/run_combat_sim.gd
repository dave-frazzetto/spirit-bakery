extends SceneTree
## Balance report. Run:
##   godot --headless --path . -s tests/support/run_combat_sim.gd -- <mode> <policy> <count> [seed_offset] [planner_property=value ...]
## mode: cards (reward ranking, [seed_offset] = pool index), fight (starter deck vs abyss_trio at 40 HP) or run (3 fights with carried health, rewards, campfire on
## half the runs); policy: strong, greedy or random. Run several processes in parallel with different seed
## offsets for big samples (the STRONG bot searches, about 1 s per fight).

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "fight"
	var policy_name: String = args[1] if args.size() > 1 else "strong"
	var count: int = int(args[2]) if args.size() > 2 else 30
	var offset: int = int(args[3]) if args.size() > 3 else 0
	for extra: String in args.slice(4):
		var kv: PackedStringArray = extra.split("=")
		CombatPlanner.overrides[kv[0]] = float(kv[1]) if kv[1].contains(".") else int(kv[1])
	var policy: CombatBot.Policy = CombatBot.Policy.STRONG
	if policy_name == "greedy":
		policy = CombatBot.Policy.GREEDY
	elif policy_name == "random":
		policy = CombatBot.Policy.RANDOM
	var started: int = Time.get_ticks_msec()
	if mode == "cards":
		# Reward ranking: starter deck + one reward card at 24 health (see CombatRunSim.REWARD_RANK).
		# Here [offset] picks ONE card index of the pool (so cards can be measured in parallel processes).
		var pool: RewardPool = load("res://data/dungeon/reward_pool.tres") as RewardPool
		var enc2: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
		var deck2: Array[CardData] = CombatSim.load_starter_deck()
		deck2.append(pool.cards[offset])
		var cr: Dictionary = CombatSim.run(deck2, enc2, policy, count, null, 0, 24)
		print(CombatSim.format("CARD %s" % pool.cards[offset].display_name, cr))
	elif mode == "run":
		var rr: Dictionary = CombatRunSim.run(policy, count, 2, null, offset)
		print(CombatRunSim.format("RUN %s" % policy_name.to_upper(), rr))
		print("JSON " + JSON.stringify({"n": count, "wins": int(round(rr["win_rate"] * count)), "reached": rr["reached"], "health": rr["final_health_avg"]}))
	else:
		var deck: Array[CardData] = CombatSim.load_starter_deck()
		var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
		var fr: Dictionary = CombatSim.run(deck, enc, policy, count, null, offset)
		print(CombatSim.format("FIGHT %s" % policy_name.to_upper(), fr))
		print("JSON " + JSON.stringify({"n": count, "wins": int(round(fr["win_rate"] * count)), "hist": fr["turn_histogram"], "health": fr["avg_health_won"]}))
	print("sim done in %d ms" % (Time.get_ticks_msec() - started))
	quit()
