extends Node
## Screenshot probe for the card look (tools/web_shots, runs invisibly in a web build): lays out a gallery of real cards
## (every kind and its symbol, every rarity, hexed, spored, selected, dimmed, a cauldron Legendary), holds the pointer over the
## second card near its top left to show the glare, and saves a shot at rest and one a few seconds later (the foil drifts).
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/cards/card_gallery_probe.gd <png prefix> 1920x1080

## Card ids from data/cards, in gallery order (colour and rarity spread).
const IDS: Array[String] = ["pillow_punch", "dreamcatcher", "weighted_blanket", "payback_pillow", "alarm_clock",
		"spiritual_instinct", "eclipse", "full_moon", "pillow_shove", "bristle_up"]
## One card of every kind ([enum CardKindPalette.Role]) is added from data/cards, then an Oni card and the Spore (the older face).
const CARDS_DIR := "res://data/cards/"

var host: Node


func run() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var background := ColorRect.new()
	background.color = Color(0.09, 0.07, 0.12)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(background)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.position = Vector2(24, 24)
	grid.add_theme_constant_override(&"h_separation", 18)
	grid.add_theme_constant_override(&"v_separation", 18)
	layer.add_child(grid)
	var views: Array[CardView] = []
	for card: CardData in _cards():
		var view: CardView = (load("res://core/ui/card_view.tscn") as PackedScene).instantiate()
		view.show_keyword_tooltip = false
		view.card = card
		grid.add_child(view)
		views.append(view)
	views[12].selected = true
	views[13].dimmed = true
	# A spender that cannot be paid now.
	views[7].spend_preview = 0
	views[1].simulate_hover(true)
	views[1].simulate_pointer(Vector2(0.2, 0.15))
	await get_tree().create_timer(1.0).timeout
	await host.shot("rest")
	await get_tree().create_timer(3.0).timeout
	await host.shot("later")
	# The sizes cards are shown at: the pixels must stay even.
	for view: CardView in views:
		view.queue_free()
	grid.queue_free()
	var x: float = 24.0
	for zoom: float in [0.42, 0.85, 1.0, 1.15, 1.25, 1.8]:
		var view: CardView = (load("res://core/ui/card_view.tscn") as PackedScene).instantiate()
		view.show_keyword_tooltip = false
		view.card = load("res://data/cards/full_moon.tres") as CardData
		view.scale = Vector2.ONE * zoom
		view.position = Vector2(x, 60)
		layer.add_child(view)
		x += 252.0 * zoom + 24.0
	# The older face, still worn by Oni cards and the Spore.
	x = 24.0
	for path: String in ["res://data/cards/oni/scratch.tres", "res://data/cards/oni/cold_fingers.tres", "res://data/cards/spore.tres"]:
		var old: CardView = (load("res://core/ui/card_view.tscn") as PackedScene).instantiate()
		old.show_keyword_tooltip = false
		old.card = load(path) as CardData
		old.position = Vector2(x, 700)
		layer.add_child(old)
		x += 276.0
	await get_tree().create_timer(0.5).timeout
	await host.shot("sizes")


## The gallery's cards: the ids above, then a hexed card, a spored copy, a selected and a dimmed card, a Legendary.
func _cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	for id: String in IDS:
		cards.append(load("res://data/cards/%s.tres" % id) as CardData)
	cards.append(load("res://data/cards/hexed/pillow_punch_hexed.tres") as CardData)
	cards.append((load("res://data/cards/pillow_punch.tres") as CardData).with_spore(load("res://data/cards/spore.tres") as CardData))
	cards.append(load("res://data/cards/lullaby.tres") as CardData)
	cards.append(load("res://data/cards/cuddle_up.tres") as CardData)
	cards.append(CardMerger.merge(load("res://data/cards/pillow_punch.tres") as CardData, load("res://data/cards/dreamcatcher.tres") as CardData))
	var seen: Dictionary[int, bool] = {}
	for file: String in ResourceLoader.list_directory(CARDS_DIR):
		if not file.ends_with(".tres"):
			continue
		var card := load(CARDS_DIR + file) as CardData
		var key: int = CardKindPalette.role_of(card) if card.school == CardData.School.DREAMS else -card.school - 1
		if not seen.has(key):
			seen[key] = true
			cards.append(card)
	return cards
