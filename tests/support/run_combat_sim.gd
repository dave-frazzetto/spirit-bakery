extends SceneTree
## Balance report. Run: godot --headless --path . -s tests/support/run_combat_sim.gd -- [fights_smart] [fights_random]

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var smart: int = int(args[0]) if args.size() > 0 else 100
	var random: int = int(args[1]) if args.size() > 1 else 300
	var deck: Array[CardData] = CombatSim.load_starter_deck()
	var enc: EncounterData = load("res://data/encounters/abyss_trio.tres") as EncounterData
	var started: int = Time.get_ticks_msec()
	print(CombatSim.format("GREEDY", CombatSim.run(deck, enc, CombatBot.Policy.GREEDY, smart)))
	print(CombatSim.format("RANDOM", CombatSim.run(deck, enc, CombatBot.Policy.RANDOM, random)))
	print("sim done in %d ms" % (Time.get_ticks_msec() - started))
	quit()
