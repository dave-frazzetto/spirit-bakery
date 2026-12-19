extends Node
## Screenshot probe for the card look (tools/web_shots, runs invisibly in a web build): lays out a gallery of real cards
## (every body colour, every rarity, hexed, spored, selected, dimmed, a cauldron Legendary), holds the pointer over the
## second card near its top left to show the glare, and saves a shot at rest and one a few seconds later (the foil drifts).
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/cards/card_gallery_probe.gd <png prefix> 1920x1080

## Card ids from data/cards, in gallery order (colour and rarity spread).
const IDS: Array[String] = ["pillow_punch", "dreamcatcher", "moonlight_beam", "snow_angel", "alarm_clock",
		"spiritual_instinct", "eclipse", "full_moon", "comet_shower", "jealous_spark"]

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
	views[views.size() - 3].selected = true
	views[views.size() - 2].dimmed = true
	views[1].simulate_hover(true)
	views[1].simulate_pointer(Vector2(0.2, 0.15))
	await get_tree().create_timer(1.0).timeout
	await host.shot("rest")
	await get_tree().create_timer(3.0).timeout
	await host.shot("later")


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
