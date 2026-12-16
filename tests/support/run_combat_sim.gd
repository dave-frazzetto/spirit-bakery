extends SceneTree
## Balance report. Run:
##   godot --headless --path . -s tests/support/run_combat_sim.gd -- <mode> <policy> <count> [seed_offset] [key=value ...]
## policy: strong, greedy or random. Run several processes in parallel with different seed offsets for big
## samples (the STRONG bot searches, about 1 s per fight). Modes:
##   fight     one encounter. Keys: enc=<data/encounters id> (default mite_pair), deck=<spec> (default starter),
##             hp=<n> (default 40). Deck spec: starter | starter+card_id+card_id... (data/cards ids).
##             Prints win rate, HP lost when won, turn
##             histogram, max single-turn damage and a JSON line.
##   dreamrun  whole runs on the real map (data/dungeon/abyss_map.tscn), default path n1 guard > n2 guard >
##             campfire > n4b guard > shop (skipped) > boss. Keys: pick=rarest|random|first (default rarest: the highest rarity offered),
##             optional=<0..1> (chance of one optional fight before each non-final guard, default 0),
##             guard=<index> (default random guard per node), path=<node,node,...>. Prints per-node numbers and a
##             JSON line with raw sums (mergeable across processes).
##   run       the old 3-fight run (mite_pair, campfire on half the runs).
##   cards     per-card gain report (no ranking table is kept): starter + [copies] of reward-pool card number [seed_offset] (-1 = the starter alone, the
##             baseline) against each encounter of enc=<id,id,...> (default mite_pair,sac_and_mite,husk_wisp_beetle,brood_queen)
##             at hp=<n> (default 40). Score = average witch health left over all fights (a loss counts 0), averaged
##             over the encounters; the gain over the baseline is the card's value. Keys:
##             enc, hp, copies (default 2). Seeds 1..count for every card, so cards are compared on the same fights.
##   merge     merge <file> <file> ...: sums the JSON lines of parallel fight or dreamrun processes (saved outputs)
##             and prints one combined report per configuration.
## Any other key=value is a CombatPlanner property override (w_kill=3.0).
## CombatRunSim is loaded at runtime on purpose: a -s script is compiled before the autoloads exist, and
## CombatRunSim depends on RunState / FamiliarModifiers, which name GameState ("Identifier not found: GameState").

const RUN_SIM_PATH := "res://tests/support/combat_run_sim.gd"

var _run_sim: GDScript


func _initialize() -> void:
	_run_sim = load(RUN_SIM_PATH)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "fight"
	if mode == "merge":
		_merge(args.slice(1))
		quit()
		return
	var policy_name: String = args[1] if args.size() > 1 else "strong"
	var count: int = int(args[2]) if args.size() > 2 else 30
	var offset: int = int(args[3]) if args.size() > 3 else 0
	var opts: Dictionary[String, String] = {}
	var sim_keys: Array[String] = ["enc", "deck", "hp", "pick", "optional", "guard", "path", "copies"]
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
		# Per-card gain report. [offset] picks ONE card index of the pool (-1 = baseline) so
		# cards can be measured in parallel processes.
		var pool: RewardPool = load("res://data/dungeon/reward_pool.tres") as RewardPool
		var pool_cards: Array[CardData] = pool.available_cards()
		var card_deck: Array[CardData] = CombatSim.load_starter_deck()
		var card_name: String = "BASELINE starter"
		if offset >= 0:
			card_name = pool_cards[offset].display_name
			for c: int in int(opts.get("copies", "2")):
				card_deck.append(pool_cards[offset])
		var card_hp: int = int(opts.get("hp", "40"))
		var parts: PackedStringArray = []
		var score: float = 0.0
		var enc_ids: PackedStringArray = opts.get("enc", "mite_pair,sac_and_mite,husk_wisp_beetle,brood_queen").split(",")
		for enc_id: String in enc_ids:
			var card_enc: EncounterData = CombatSim.load_encounter(enc_id)
			var cr: Dictionary = CombatSim.run(card_deck, card_enc, policy, count, null, 0, card_hp)
			var left: float = float(cr["avg_health_won"]) * int(cr["wins"]) / count
			score += left / enc_ids.size()
			parts.append("%s win %d/%d left %.1f turns %.2f" % [enc_id, cr["wins"], count, left, cr["avg_turns_won"]])
		print("CARD %-22s score %.2f  [%s]" % [card_name, score, "; ".join(parts)])
		print("JSON " + JSON.stringify({"mode": "cards", "card": card_name, "index": offset, "score": score, "policy": policy_name}))
	elif mode == "run":
		var rr: Dictionary = _run_sim.call("run", policy, count, 2, null, offset)
		print(_run_sim.call("format", "RUN %s" % policy_name.to_upper(), rr))
		print("JSON " + JSON.stringify({"n": count, "wins": int(round(rr["win_rate"] * count)), "reached": rr["reached"], "health": rr["final_health_avg"]}))
	elif mode == "dreamrun":
		var pick: String = opts.get("pick", "rarest")
		var chance: float = float(opts.get("optional", "0"))
		var guard: int = int(opts.get("guard", "-1"))
		var path: PackedStringArray = _run_sim.get_script_constant_map()["DREAM_PATH"]
		if opts.has("path"):
			path = opts["path"].split(",")
		var dr: Dictionary = _run_sim.call("dream_run", policy, count, pick, chance, offset, path, guard)
		print(_run_sim.call("format_dream", "DREAMRUN %s pick=%s optional=%.2f seeds=%d.." % [policy_name.to_upper(), pick, chance, offset + 1], dr))
		var json: Dictionary = dr.duplicate()
		json["policy"] = policy_name
		json["pick"] = pick
		json["optional"] = chance
		json["offset"] = offset
		print("JSON " + JSON.stringify(json))
	else:
		var enc_id: String = opts.get("enc", "mite_pair")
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
			"avg_max_turn_dmg": fr["avg_max_turn_damage"], "stuck": fr["stuck"], "flow": fr["flow"]}))
	print("sim done in %d ms" % (Time.get_ticks_msec() - started))
	quit()


## Reads the "JSON " lines of saved sim outputs and prints one merged report per configuration
## (fight: policy+enc+deck+hp; dreamrun: policy+pick+optional).
func _merge(files: PackedStringArray) -> void:
	var groups: Dictionary = {}
	var order: PackedStringArray = []
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		for line: String in text.split("\n"):
			if not line.begins_with("JSON "):
				continue
			var d: Variant = JSON.parse_string(line.substr(5))
			if not d is Dictionary:
				continue
			var r: Dictionary = d
			var key: String
			if r.has("stages"):
				key = "DREAMRUN %s pick=%s optional=%.2f" % [r["policy"], r["pick"], float(r["optional"])]
			elif r.get("mode", "") == "fight":
				key = "FIGHT %s enc=%s deck=%s hp=%d" % [r["policy"], r["enc"], r["deck"], int(r["hp"])]
			else:
				continue
			if not groups.has(key):
				groups[key] = r
				order.append(key)
			elif r.has("stages"):
				groups[key] = _merge_dream(groups[key], r)
			else:
				groups[key] = _merge_fight(groups[key], r)
	for key: String in order:
		var m: Dictionary = groups[key]
		if m.has("stages"):
			print(_run_sim.call("format_dream", "MERGED " + key, m))
		else:
			var n: int = int(m["n"])
			var wins: int = int(m["wins"])
			print("MERGED %s\n  win_rate=%.1f%% (%d/%d)  avg_hp_lost_when_won=%.1f  avg_turns=%.2f (won %.2f)\n  turn_hist(won)=%s  max_turn_damage=%d (avg of per-fight max %.1f)  stuck=%d" % [
				key, 100.0 * wins / maxi(1, n), wins, n, float(m["hp_lost"]), float(m["avg_turns"]), float(m["avg_turns_won"]),
				str(m["hist"]), int(m["max_turn_dmg"]), float(m["avg_max_turn_dmg"]), int(m["stuck"])])
			print("  " + CombatSim.format_flow(m.get("flow", {})))
		print("JSON " + JSON.stringify(m))


static func _merge_fight(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate(true)
	var na: int = int(a["n"])
	var nb: int = int(b["n"])
	var wa: int = int(a["wins"])
	var wb: int = int(b["wins"])
	out["n"] = na + nb
	out["wins"] = wa + wb
	var w: int = maxi(1, wa + wb)
	out["hp_lost"] = (float(a["hp_lost"]) * wa + float(b["hp_lost"]) * wb) / w
	out["health"] = (float(a["health"]) * wa + float(b["health"]) * wb) / w
	out["avg_turns_won"] = (float(a["avg_turns_won"]) * wa + float(b["avg_turns_won"]) * wb) / w
	out["avg_turns"] = (float(a["avg_turns"]) * na + float(b["avg_turns"]) * nb) / maxi(1, na + nb)
	out["avg_max_turn_dmg"] = (float(a["avg_max_turn_dmg"]) * na + float(b["avg_max_turn_dmg"]) * nb) / maxi(1, na + nb)
	out["max_turn_dmg"] = maxi(int(a["max_turn_dmg"]), int(b["max_turn_dmg"]))
	out["stuck"] = int(a["stuck"]) + int(b["stuck"])
	out["hist"] = _sum_dicts(a["hist"], b["hist"])
	out["flow"] = _sum_dicts(a.get("flow", {}), b.get("flow", {}))
	out["offset"] = "merged"
	return out


static func _merge_dream(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate(true)
	for k: String in ["runs", "wins", "final_health_sum", "stuck"]:
		out[k] = int(a[k]) + int(b[k])
	out["win_rate"] = float(out["wins"]) / maxi(1, int(out["runs"]))
	out["reached"] = _sum_dicts(a["reached"], b["reached"])
	out["died_at"] = _sum_dicts(a["died_at"], b["died_at"])
	var cards: Dictionary = out["card_runs"]
	for name: String in b["card_runs"]:
		var x: Array = cards.get(name, [0, 0])
		var y: Array = b["card_runs"][name]
		cards[name] = [int(x[0]) + int(y[0]), int(x[1]) + int(y[1])]
	var stages: Dictionary = out["stages"]
	var stage_order: Array = out["stage_order"]
	for label: String in b["stage_order"]:
		var sb: Dictionary = b["stages"][label]
		if not stages.has(label):
			stages[label] = sb.duplicate(true)
			stage_order.append(label)
			continue
		var sa: Dictionary = stages[label]
		for k: String in ["fights", "wins", "hp_lost", "turns", "turn_damage_sum"]:
			sa[k] = int(sa[k]) + int(sb[k])
		sa["max_turn_damage"] = maxi(int(sa["max_turn_damage"]), int(sb["max_turn_damage"]))
		var encs: Dictionary = sa["encounters"]
		for enc_id: String in sb["encounters"]:
			var x: Array = encs.get(enc_id, [0, 0, 0])
			var y: Array = sb["encounters"][enc_id]
			encs[enc_id] = [int(x[0]) + int(y[0]), int(x[1]) + int(y[1]), int(x[2]) + int(y[2])]
	var decks: Array = out["sample_decks"]
	for d: Variant in b["sample_decks"]:
		if decks.size() < 6:
			decks.append(d)
	out["offset"] = "merged"
	return out


static func _sum_dicts(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate()
	for k: Variant in b:
		out[k] = int(out.get(k, 0)) + int(b[k])
	return out
