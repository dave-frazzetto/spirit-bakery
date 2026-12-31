extends SceneTree
## Route sim report (SDD 6, FR-34): full runs on a generated dungeon map per run seed with the greedy bot.
##   godot --headless --path . -s tests/support/run_route_sim.gd -- <runs=200> [seed_offset=0] [pick=both|rarest|random|wanted] [optional=<0..1>, default 0]
##       [day=<N>: Obi's stars assumed for day N's run, data/balance/day_progress.tres] [stars=<id:rank,...|none>; default Obi's Heart only]
##       [wanted=<card id,...>, best first: pick=wanted takes these when offered, else the rarest]
##   godot --headless --path . -s tests/support/run_route_sim.gd -- merge <file> <file> ...
## pick=both (default) runs the rarest-pick pass, then the random-pick pass on the same seeds (same routes). Each
## pass prints a report and one "JSON " line of raw sums, which merge mode adds up (saved outputs of parallel
## processes, grouped by pick + optional). Parallel recipe for big samples (processes, no threads):
##   for o in 0 50 100 150; do $GODOT --headless --path . -s tests/support/run_route_sim.gd -- 50 $o > /tmp/route_$o.txt & done; wait
##   $GODOT --headless --path . -s tests/support/run_route_sim.gd -- merge /tmp/route_*.txt
## RouteSim is loaded at runtime on purpose: a -s script is compiled before the autoloads exist, so naming RouteSim
## here would fail to compile ("Identifier not found: GameState").

const SIM_PATH := "res://tests/support/route_sim.gd"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var sim: GDScript = load(SIM_PATH)
	if args.size() > 0 and args[0] == "merge":
		_merge(sim, args.slice(1))
		quit()
		return
	var runs: int = 200
	var offset: int = 0
	var pick: String = "both"
	var optional: float = 0.0
	var positional: int = 0
	for a: String in args:
		if a.contains("="):
			var kv: PackedStringArray = a.split("=", true, 1)
			match kv[0]:
				"pick":
					pick = kv[1]
				"wanted":
					(load("res://tests/support/combat_run_sim.gd") as GDScript).set("wanted_cards", kv[1].split(",", false))
				"optional":
					optional = float(kv[1])
				"day":
					sim.set("star_ranks", sim.call("loadout_for_day", int(kv[1])))
				"stars":
					sim.set("star_ranks", _parse_stars(kv[1]))
				_:
					push_error("run_route_sim: ignored argument %s" % a)
		elif a.is_valid_int():
			if positional == 0:
				runs = int(a)
			elif positional == 1:
				offset = int(a)
			else:
				push_error("run_route_sim: ignored argument %s" % a)
			positional += 1
		else:
			push_error("run_route_sim: ignored argument %s" % a)
	if not ["both", "rarest", "random", "wanted"].has(pick):
		push_error("run_route_sim: unknown pick %s, using both" % pick)
		pick = "both"
	var started: int = Time.get_ticks_msec()
	var results: Array[Dictionary] = []
	for p: String in (["rarest", "random"] if pick == "both" else [pick]):
		var r: Dictionary = sim.call("run_batch", runs, p, optional, offset)
		results.append(r)
		var label: String = "ROUTE GREEDY pick=%s optional=%.2f seeds=%d..%d stars=%s" % [p, optional, offset + 1, offset + runs, str(sim.get("star_ranks")) if sim.get("star_ranks") != null else "heart"]
		var text: String = sim.call("format", label, r)
		print(text)
	_print_side_by_side(sim, results)
	for r: Dictionary in results:
		var j: Dictionary = r.duplicate()
		j["offset"] = offset
		print("JSON " + JSON.stringify(j))
	print("route sim done in %d ms" % (Time.get_ticks_msec() - started))
	quit()


## "obi_heart:1,warm_wick:2" -> {&"obi_heart": 1, &"warm_wick": 2}; "none" -> {} (no star, sacrifice locked).
func _parse_stars(text: String) -> Dictionary:
	var ranks: Dictionary = {}
	if text == "none":
		return ranks
	for part: String in text.split(",", false):
		var kv: PackedStringArray = part.split(":")
		ranks[StringName(kv[0])] = int(kv[1]) if kv.size() > 1 else 1
	return ranks


func _merge(sim: GDScript, files: PackedStringArray) -> void:
	var groups: Dictionary = {}
	for path: String in files:
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			push_error("run_route_sim: cannot open %s" % path)
			continue
		for line: String in f.get_as_text().split("\n"):
			if not line.begins_with("JSON "):
				continue
			var parsed: Variant = JSON.parse_string(line.substr(5))
			if not parsed is Dictionary:
				continue
			var d: Dictionary = parsed
			var key: String = "%s|%s" % [str(d.get("pick", "")), str(d.get("optional", 0.0))]
			groups[key] = d if not groups.has(key) else sim.call("merge", groups[key], d)
	var keys: Array = groups.keys()
	keys.sort()
	var results: Array[Dictionary] = []
	for k: String in keys:
		var r: Dictionary = groups[k]
		r.erase("base_seed")
		r.erase("offset")
		results.append(r)
		var text: String = sim.call("format", "ROUTE GREEDY MERGED", r)
		print(text)
	_print_side_by_side(sim, results)
	for r: Dictionary in results:
		print("JSON " + JSON.stringify(r))


func _print_side_by_side(sim: GDScript, results: Array[Dictionary]) -> void:
	var parts: PackedStringArray = []
	for r: Dictionary in results:
		var s: Dictionary = sim.call("summary", r)
		parts.append("%s median %.1f%% mean %.1f%% win %.1f%%" % [str(r.get("pick", "")), 100.0 * float(s["median_share"]), 100.0 * float(s["mean_share"]), 100.0 * float(s["win_rate"])])
	print(" | ".join(parts))
