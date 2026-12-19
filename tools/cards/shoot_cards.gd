extends Control
## Screenshot tool for the card look (windowed, NOT headless): lays out a gallery of real cards (every body colour,
## every rarity, hexed, spored, selected, dimmed, a cauldron Legendary) and saves a PNG at each moment. Exits by itself.
##   $GODOT --always-on-top --path . res://tools/cards/shoot_cards.tscn -- <out_dir> <seconds,seconds,...> [hover]
## With "hover" the pointer is held over card 1 near its top-left corner, to show the glare.

const CARD_VIEW: PackedScene = preload("res://core/ui/card_view.tscn")
const TIME_LIMIT := 60.0
## Card ids from data/cards, in gallery order (colour and rarity spread).
const IDS: Array[String] = ["pillow_punch", "dreamcatcher", "moonlight_beam", "snow_angel", "alarm_clock",
		"spiritual_instinct", "eclipse", "full_moon", "comet_shower"]


func _ready() -> void:
	get_tree().create_timer(TIME_LIMIT).timeout.connect(func() -> void: get_tree().quit(3))
	_run.call_deferred()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <out_dir> <seconds,seconds,...> [hover]")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(args[0])
	var background := ColorRect.new()
	background.color = Color(0.09, 0.07, 0.12)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.position = Vector2(24, 24)
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 18)
	add_child(grid)
	var views: Array[CardView] = []
	for card: CardData in _cards():
		var view: CardView = CARD_VIEW.instantiate()
		view.show_keyword_tooltip = false
		view.card = card
		grid.add_child(view)
		views.append(view)
	views[views.size() - 3].selected = true
	views[views.size() - 2].dimmed = true
	if args.size() > 2 and args[2] == "hover":
		views[1].simulate_hover(true)
		views[1].simulate_pointer(Vector2(0.2, 0.15))
	var clock: Array[float] = [0.0]
	get_tree().process_frame.connect(func() -> void: clock[0] += get_process_delta_time())
	for moment: String in args[1].split(","):
		while clock[0] < float(moment):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var path: String = "%s/cards_%s.png" % [args[0], moment]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved %s" % path)
	get_tree().quit(0)


## The gallery's cards: the ids above, then a hexed card, a spored copy, a selected and a dimmed card, a Legendary.
func _cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	for id: String in IDS:
		cards.append(load("res://data/cards/%s.tres" % id) as CardData)
	cards.append(load("res://data/cards/hexed/comet_shower_hexed.tres") as CardData)
	cards.append((load("res://data/cards/pillow_punch.tres") as CardData).with_spore(load("res://data/cards/spore.tres") as CardData))
	cards.append(load("res://data/cards/lullaby.tres") as CardData)
	cards.append(load("res://data/cards/cuddle_up.tres") as CardData)
	cards.append(CardMerger.merge(load("res://data/cards/pillow_punch.tres") as CardData, load("res://data/cards/dreamcatcher.tres") as CardData))
	return cards

