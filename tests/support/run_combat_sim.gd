extends SceneTree
## Balance report. Run:
##   godot --headless --path . -s tests/support/run_combat_sim.gd -- <mode> <policy> <count> [seed_offset] [key=value ...]
## policy: strong, greedy or random. Run several processes in parallel with different seed offsets for big
## samples (the STRONG bot searches, about 1 s per fight). Modes:
##   fight     one encounter. Keys: enc=<data/encounters id> (default abyss_trio), deck=<spec> (default starter),
##             hp=<n> (default 40). Deck spec: starter | starter+card_id+card_id... | school:<lullaby|sleepwalk|lucid>:<n>
##             (starter + the n best-ranked cards of that school). Prints win rate, HP lost when won, turn
##             histogram, max single-turn damage and a JSON line.
##   dreamrun  whole runs on the real map (data/dungeon/abyss_map.tscn), default path n1 guard > n2 guard >
##             campfire > n4b guard > shop (skipped) > boss. Keys: pick=focus:<school>|best|first (default best),
##             optional=<0..1> (chance of one optional fight before each non-final guard, default 0),
##             guard=<index> (default random guard per node), path=<node,node,...>. Prints per-node numbers and a
##             JSON line with raw sums (mergeable across processes).
##   run       the old 3-fight run (abyss_trio, campfire on half the runs).
##   cards     reward ranking: starter + pool card [seed_offset] vs abyss_trio at 24 HP.
## Any other key=value is a CombatPlanner property override (w_kill=3.0).

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "fight"
	var policy_name: String = args[1] if args.size() > 1 else "strong"
	var count: int = int(args[2]) if args.size() > 2 else 30
	var offset: int = int(args[3]) if args.size() > 3 else 0
	var opts: Dictionary[String, String] = {}
	var sim_keys: Array[String] = ["enc", "deck", "hp", "pick", "optional", "guard", "path"]
	for extra: String in args.slice(4):
		var kv: PackedStringArray = extra.split("=", true, 1)
		if kv.size() < 2:
			push_error("run_combat_sim: ignored argument %s (want key=value)" % extra)
			continue
		if sim_keys.has(kv[0]):
			opts[kv[0]] = kv[1]
		else:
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
	elif mode == "dreamrun":
		var pick: String = opts.get("pick", "best")
		var chance: float = float(opts.get("optional", "0"))
		var guard: int = int(opts.get("guard", "-1"))
		var path: PackedStringArray = CombatRunSim.DREAM_PATH
		if opts.has("path"):
			path = opts["path"].split(",")
		var dr: Dictionary = CombatRunSim.dream_run(policy, count, pick, chance, offset, path, guard)
		print(CombatRunSim.format_dream("DREAMRUN %s pick=%s optional=%.2f seeds=%d.." % [policy_name.to_upper(), pick, chance, offset + 1], dr))
		var json: Dictionary = dr.duplicate()
		json["policy"] = policy_name
		json["pick"] = pick
		json["optional"] = chance
		json["offset"] = offset
		print("JSON " + JSON.stringify(json))
	else:
		var enc_id: String = opts.get("enc", "abyss_trio")
		var deck_spec: String = opts.get("deck", "starter")
		var hp: int = int(opts.get("hp", "40"))
		var deck: Array[CardData] = CombatSim.parse_deck(deck_spec)
		var enc: EncounterData = CombatSim.load_encounter(enc_id)
		if enc == null:
			quit(1)
			return
		var fr: Dictionary = CombatSim.run(deck, enc, policy, count, null, offset, hp)
		print(CombatSim.format_fight("FIGHT %s enc=%s hp=%d seeds=%d..%d deck=[%s]" % [policy_name.to_upper(), enc_id, hp, offset + 1, offset + count, CombatSim.deck_summary(deck)], fr))
		print("JSON " + JSON.stringify({"mode": "fight", "policy": policy_name, "enc": enc_id, "deck": deck_spec, "hp": hp, "offset": offset,
			"n": count, "wins": fr["wins"], "hist": fr["turn_histogram"], "health": fr["avg_health_won"], "hp_lost": fr["avg_hp_lost_won"],
			"avg_turns": fr["avg_turns"], "avg_turns_won": fr["avg_turns_won"], "max_turn_dmg": fr["max_turn_damage"],
			"avg_max_turn_dmg": fr["avg_max_turn_damage"], "stuck": fr["stuck"]}))
	print("sim done in %d ms" % (Time.get_ticks_msec() - started))
	quit()
