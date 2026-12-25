extends SceneTree
## Economy sim report (Trello "Balance amounts and prices of pastries" section 8, docs/balance/economy.md): whole
## campaigns of day 1..N per player profile, see [EconomySim].
##   godot --headless --path . -s tests/support/run_economy_sim.gd -- <campaigns=10> [seed_offset=0] [days=8]
##       [profiles=struggling,okay,good] [runs_out=<file>: save the dungeon runs played] [runs_in=<file>,<file>...:
##       replay saved runs, no fight is played; stars are then those of the saved runs] [force=<upgrade id,...>: owned
##       from day 1, to see what an upgrade earns] [set=<profile field>:<value>,...: a what-if, e.g. set=mistake_chance:0.5]
##   godot --headless --path . -s tests/support/run_economy_sim.gd -- merge <file> <file> ...
##   godot --headless --path . -s tests/support/run_economy_sim.gd -- bakes [n=2000] [set=...]   # [BakeBot] alone: jinx
##       rate, seconds (mean, 90th percentile) and the hands' speed of a clean bake per recipe and profile
## Each process prints the tables and one "JSON " line with every day record; merge mode adds the saved outputs of
## parallel processes up. Parallel recipe (one process per profile and seed range; the dungeon runs dominate):
##   for p in struggling okay good; do for o in 0 8; do
##     $GODOT --headless --path . -s tests/support/run_economy_sim.gd -- 8 $o profiles=$p runs_out=/tmp/runs_${p}_$o.json > /tmp/eco_${p}_$o.txt &
##   done; done; wait
##   $GODOT --headless --path . -s tests/support/run_economy_sim.gd -- merge /tmp/eco_*.txt
## Quick bakery retune on the same runs (seconds): the same command with runs_in=/tmp/runs_<p>_<o>.json.
## EconomySim is loaded at runtime on purpose (a -s script is compiled before the autoloads exist).

const SIM_PATH := "res://tests/support/economy_sim.gd"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var sim: GDScript = load(SIM_PATH)
	if args.size() > 0 and args[0] == "merge":
		var merged: Dictionary = {}
		for path: String in args.slice(1):
			var text: String = FileAccess.get_file_as_string(path)
			for line: String in text.split("\n"):
				if line.begins_with("JSON "):
					var part: Dictionary = JSON.parse_string(line.substr(5))
					for profile: String in part:
						var list: Array = merged.get(profile, [])
						list.append_array(part[profile])
						merged[profile] = list
		print(sim.call("format", merged))
		quit()
		return
	if args.size() > 0 and args[0] == "bakes":
		var bakes: int = 2000
		for a: String in args.slice(1):
			if a.begins_with("set="):
				sim.set("profile_overrides", _overrides(a.trim_prefix("set=")))
			elif a.is_valid_int():
				bakes = int(a)
			else:
				push_error("run_economy_sim: ignored argument %s" % a)
		print("recipe | profile | jinxed | s per clean bake | p90 s | presses per s | turns per s | cut off")
		for row: Dictionary in sim.call("bake_table", bakes):
			print("%s | %s | %.1f%% | %.1f | %.1f | %.2f | %.2f | %d" % [row["recipe"], row["profile"], 100.0 * row["jinx"],
					row["seconds"], row["p90"], row["presses"], row["turns"], row["capped"]])
		quit()
		return
	var campaigns: int = 10
	var offset: int = 0
	var days: int = 8
	var profiles: Array[String] = ["struggling", "okay", "good"]
	var runs_out: String = ""
	var positional: int = 0
	for a: String in args:
		if a.contains("="):
			var kv: PackedStringArray = a.split("=", true, 1)
			match kv[0]:
				"days":
					days = int(kv[1])
				"profiles":
					profiles.assign(kv[1].split(",", false))
				"force":
					var ids: Array[StringName] = []
					for id: String in kv[1].split(",", false):
						ids.append(StringName(id))
					sim.set("force_upgrades", ids)
				"runs_out":
					runs_out = kv[1]
				"set":
					# set=mistake_chance:0.5,optional_chance:0.25 overrides profile fields (a what-if).
					sim.set("profile_overrides", _overrides(kv[1]))
				"runs_in":
					var cache: Dictionary = {}
					for path: String in kv[1].split(",", false):
						var loaded: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
						if loaded is Dictionary:
							cache.merge(loaded, true)
						else:
							push_error("run_economy_sim: cannot read %s" % path)
					sim.set("cached_runs", cache)
					sim.set("play_missing_runs", false)
				_:
					push_error("run_economy_sim: ignored argument %s" % a)
		elif a.is_valid_int():
			if positional == 0:
				campaigns = int(a)
			else:
				offset = int(a)
			positional += 1
		else:
			push_error("run_economy_sim: ignored argument %s" % a)
	var started: int = Time.get_ticks_msec()
	var batch: Dictionary = sim.call("run_batch", profiles, campaigns, days, offset)
	print(sim.call("format", batch))
	print("JSON " + JSON.stringify(batch))
	if runs_out != "":
		var f: FileAccess = FileAccess.open(runs_out, FileAccess.WRITE)
		f.store_string(JSON.stringify(sim.get("cached_runs")))
		f.close()
	print("economy sim done in %d ms" % (Time.get_ticks_msec() - started))
	quit()


static func _overrides(text: String) -> Dictionary:
	var out: Dictionary = {}
	for part: String in text.split(",", false):
		var fv: PackedStringArray = part.split(":")
		out[fv[0]] = float(fv[1])
	return out
