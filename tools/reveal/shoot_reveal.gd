extends Node
## Screenshot tool for the level-up reveal (windowed, NOT headless): plays the real [LevelReveal] over a dungeon room
## with an offer of the given rarities and saves a PNG at each moment. Exits by itself.
##   $GODOT --always-on-top --path . res://tools/reveal/shoot_reveal.tscn -- <out_dir> <rarities> <seconds,seconds,...>
## rarities: one letter per card, c / u / r (for example "cur"); seconds count from the start of the reveal.
## Words as moments: "open" waits until the cards can be picked, "pick" then takes the last card and shows it leaving.

const REVEAL: PackedScene = preload("res://features/dungeon/ui/level_reveal.tscn")
const ROOM_WORLD: PackedScene = preload("res://features/dungeon/world/room_world.tscn")
const TIME_LIMIT := 90.0
const LETTERS: Dictionary[String, int] = {"c": CardData.Rarity.COMMON, "u": CardData.Rarity.UNCOMMON, "r": CardData.Rarity.RARE}


func _ready() -> void:
	get_tree().create_timer(TIME_LIMIT).timeout.connect(func() -> void: get_tree().quit(3))
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("usage: -- <out_dir> <rarities> <seconds,seconds,...>")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	add_child(ROOM_WORLD.instantiate())
	var layer := CanvasLayer.new()
	add_child(layer)
	var reveal: LevelReveal = REVEAL.instantiate()
	layer.add_child(reveal)
	await get_tree().create_timer(0.5).timeout
	var clock: Array[float] = [0.0]
	get_tree().process_frame.connect(func() -> void: clock[0] += get_process_delta_time())
	reveal.play(LevelRevealPlan.sorted(_offer(args[1])), 1)
	for moment: String in args[2].split(","):
		if moment == "open":
			while not reveal.get_picker().is_open():
				await get_tree().process_frame
			await get_tree().create_timer(0.5).timeout
		elif moment == "pick":
			reveal.get_picker().choose(args[1].length() - 1)
			reveal.close()
			await get_tree().create_timer(reveal.settings.leave_seconds * 1.1).timeout
		else:
			while clock[0] < float(moment):
				await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path: String = "%s/%s_%s.png" % [args[0], args[1], moment]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved %s at %.2f s" % [path, clock[0]])
	get_tree().quit(0)


## One different shipped card per letter (no token, hexed or hidden card).
func _offer(letters: String) -> Array[CardData]:
	var offer: Array[CardData] = []
	var cards: Array[CardData] = CardLibrary.load_cards("res://data/cards")
	for letter: String in letters:
		for card: CardData in cards:
			if card.rarity == LETTERS[letter] and card.in_reward_pool and not card.hidden and not offer.has(card):
				offer.append(card)
				break
	return offer
