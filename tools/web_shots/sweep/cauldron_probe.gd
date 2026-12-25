extends Node
## Sweep probe (docs/balance/sweep.md): the dungeon cauldron with a first card picked (same-colour cards greyed,
## the reason on hover / long press), then a deck with no valid pair.
##   node tools/web_shots/run.mjs <out> tools/web_shots/sweep/cauldron_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node


func _open(ids: Array) -> Node:
	var deck: Array[CardData] = []
	for id: String in ids:
		deck.append(load("res://data/cards/%s.tres" % id) as CardData)
	var run := RunState.start(null, deck, 40, 1)
	var layer := CanvasLayer.new()
	add_child(layer)
	var scene: Control = (load("res://features/dungeon/perks/cauldron.tscn") as PackedScene).instantiate()
	scene.call(&"setup_run", run)
	layer.add_child(scene)
	return layer


func run() -> void:
	var layer: Node = _open(["moonlight_beam", "moonlight_beam", "pillow_punch", "pillow_punch", "pillow_punch",
			"dreamcatcher", "dreamcatcher", "dreamcatcher", "daydreaming", "daydreaming"])
	await get_tree().create_timer(1.0).timeout
	var cauldron: Node = layer.get_child(0)
	cauldron.call(&"pick_card", 2)
	await get_tree().create_timer(0.5).timeout
	# Hover a greyed Pillow Punch to show the reason.
	var views: Array = cauldron.find_children("*", "CardView", true, false)
	for v: Node in views:
		var view := v as CardView
		if view.dimmed and view.card != null and view.card.resource_path.ends_with("pillow_punch.tres"):
			if InputMode.is_touch():
				view.touch_long_pressed(view.get_global_rect().get_center())
			else:
				get_viewport().warp_mouse(view.get_global_rect().get_center())
				var motion := InputEventMouseMotion.new()
				motion.position = view.get_global_rect().get_center()
				Input.parse_input_event(motion)
			break
	await get_tree().create_timer(1.6).timeout
	await host.shot("greyed")
	layer.queue_free()
	InputMode.hide_tooltip()
	var other: Node = _open(["pillow_punch", "pillow_punch", "pillow_punch", "pillow_punch"])
	await get_tree().create_timer(1.0).timeout
	await host.shot("no_pair")
	other.queue_free()
