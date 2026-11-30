class_name DungeonMap
extends Control
## The dungeon node map (SDD 8). Owns the flow of one run: it starts or resumes a
## [RunState], sends the player into combat and perk scenes through the router
## and handles what comes back (combat result, rewards, run end).
##
## All progress lives in the RunState, because the router frees this scene on
## every switch and the run travels in the payload under
## [constant SceneRouter.KEY_RUN].

const MAP_NODE_VIEW: PackedScene = preload("res://features/dungeon/ui/map_node_view.tscn")

## The hand-made map to play: a [DungeonLayout] scene. Designers edit
## `data/dungeon/abyss_map.tscn` in the 2D editor.
@export var layout: PackedScene
## Ready-made map data (for example from a procedural generator). When set it is
## used instead of [member layout].
@export var map_data: DungeonMapData
## Scene to go to when a run ends.
@export var bakery_scene_id: StringName = &"bakery"
## Dialogue timeline played when the witch loses a fight.
@export var defeat_timeline: StringName = &"obi_defeat"

@onready var _lines: MapLines = %Lines
@onready var _nodes_root: Control = %NodesRoot
@onready var _health_label: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _deck_button: Button = %DeckButton
@onready var _abandon_button: Button = %AbandonButton
@onready var _hint_label: Label = %HintLabel
@onready var _deck_overlay: Control = %DeckOverlay
@onready var _deck_picker: DeckPicker = %DeckPicker
@onready var _deck_close_button: Button = %DeckCloseButton
@onready var _reward_picker: RewardPicker = %RewardPicker
@onready var _summary_overlay: Control = %SummaryOverlay
@onready var _summary_label: Label = %SummaryLabel
@onready var _return_button: Button = %ReturnButton

var run: RunState
var _payload: Dictionary = {}
var _views: Dictionary[StringName, MapNodeView] = {}
## True while a scene switch, dialogue or overlay blocks map input.
var _busy: bool = false
var _abandon_armed: bool = false


func receive_payload(payload: Dictionary) -> void:
	_payload = payload
	run = payload.get(SceneRouter.KEY_RUN) as RunState


func _ready() -> void:
	if map_data == null:
		map_data = DungeonLayout.build(layout)
	if map_data == null:
		push_error("DungeonMap: set 'layout' (a DungeonLayout scene) or 'map_data'; falling back to an empty map")
		map_data = DungeonMapData.new()
	if run == null:
		run = RunState.start(map_data, GameState.deck, GameState.max_health)
		EventBus.run_started.emit()
	elif run.map == null:
		run.map = map_data
	_build_nodes()
	_deck_button.pressed.connect(_toggle_deck_overlay.bind(true))
	_deck_close_button.pressed.connect(_toggle_deck_overlay.bind(false))
	_abandon_button.pressed.connect(_on_abandon_pressed)
	_return_button.pressed.connect(func() -> void: SceneRouter.goto(bakery_scene_id))
	_reward_picker.card_chosen.connect(_on_reward_chosen)
	_reward_picker.skipped.connect(_on_reward_skipped)
	_refresh()
	var result: CombatResult = _payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	if result == null and not run.ended:
		# Back from a combat node with no result (aborted fight): count it as lost.
		var current: MapNodeData = run.get_current_node()
		if current != null and current.is_combat() and run.has_visited(current.id):
			result = CombatResult.new()
	if result != null:
		_on_combat_finished(result)


#region Map drawing
func _build_nodes() -> void:
	for node: MapNodeData in run.map.nodes:
		var view: MapNodeView = MAP_NODE_VIEW.instantiate()
		_nodes_root.add_child(view)
		view.setup(node)
		view.chosen.connect(choose_node)
		_views[node.id] = view


func _refresh() -> void:
	var available: Array[MapNodeData] = run.get_available_nodes()
	for id: StringName in _views:
		var state: MapNodeView.State = MapNodeView.State.LOCKED
		if id == run.current_node_id:
			state = MapNodeView.State.CURRENT
		elif run.has_visited(id):
			state = MapNodeView.State.VISITED
		elif not _busy and _is_in(available, id):
			state = MapNodeView.State.AVAILABLE
		_views[id].set_state(state)
	_lines.set_segments(_build_segments(available))
	_health_label.text = "Health %d / %d" % [run.health, run.max_health]
	_health_bar.max_value = run.max_health
	_health_bar.value = run.health
	_deck_button.text = "Deck (%d)" % run.deck.size()
	_hint_label.text = _hint_text()


func _build_segments(available: Array[MapNodeData]) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	for node: MapNodeData in run.map.nodes:
		for target: MapNodeData in run.map.get_next_nodes(node.id):
			var style: MapLines.Style = MapLines.Style.IDLE
			if run.has_visited(node.id) and run.has_visited(target.id):
				style = MapLines.Style.TRAVELLED
			elif node.id == run.current_node_id and _is_in(available, target.id):
				style = MapLines.Style.REACHABLE
			segments.append({"from": node.map_position, "to": target.map_position, "style": style})
	return segments


func _is_in(nodes: Array[MapNodeData], id: StringName) -> bool:
	for node: MapNodeData in nodes:
		if node.id == id:
			return true
	return false


func _hint_text() -> String:
	if run.ended:
		return "The run is over."
	if run.current_node_id == &"":
		return "Choose where to start. You can only move forward."
	return "Choose your next stop. You can only move forward."
#endregion


#region Moving through the map
## Enters node [param id] if it is reachable and sends the player to its scene.
## Returns false when the click is ignored (wrong node, busy, run over).
func choose_node(id: StringName) -> bool:
	if _busy or run.ended or not run.enter_node(id):
		return false
	_busy = true
	var node: MapNodeData = run.get_current_node()
	var return_payload: Dictionary = {SceneRouter.KEY_RUN: run}
	if node.is_combat():
		var request := CombatRequest.new()
		request.encounter = node.encounter
		request.deck = run.deck.duplicate()
		request.health = run.health
		request.max_health = run.max_health
		# Seeded from the run, so a seeded run replays the same fights.
		request.rng_seed = run.rng.randi()
		SceneRouter.goto(&"combat", {
			SceneRouter.KEY_COMBAT_REQUEST: request,
			SceneRouter.KEY_RETURN_SCENE: &"dungeon_map",
			SceneRouter.KEY_RETURN_PAYLOAD: return_payload,
		})
	else:
		SceneRouter.goto(node.get_perk_scene_id(), {
			SceneRouter.KEY_RUN: run,
			SceneRouter.KEY_RETURN_SCENE: &"dungeon_map",
			SceneRouter.KEY_RETURN_PAYLOAD: return_payload,
		})
	return true


func _on_combat_finished(result: CombatResult) -> void:
	_busy = true
	_refresh()
	var node: MapNodeData = run.get_current_node()
	# A "win" at 0 health is a double knock-out: treat it as a loss.
	if not result.won or result.health <= 0:
		await DialogueManager.play(defeat_timeline)
		if not is_inside_tree():
			return
		_end_run(false)
		SceneRouter.goto(bakery_scene_id)
		return
	run.set_health_from_combat(result.health)
	if node != null:
		GameState.add_ingredient_amounts(node.drops)
		run.record_drops(GameState.amounts_to_bundle(node.drops))
	_refresh()
	var generator := RewardGenerator.new(run.map.reward_pool)
	var offer: Array[CardData] = generator.generate(run.rng)
	if offer.is_empty():
		_after_reward()
	else:
		_reward_picker.show_offer(offer)


func _on_reward_chosen(card: CardData) -> void:
	run.add_card(card)
	_after_reward()


func _on_reward_skipped() -> void:
	_after_reward()


func _after_reward() -> void:
	_refresh()
	var node: MapNodeData = run.get_current_node()
	if node != null and node.is_final:
		_end_run(true)
		_refresh()
		_show_summary()
		return
	_busy = false
	_refresh()


func _end_run(did_win: bool) -> void:
	if run.finish(did_win):
		EventBus.run_ended.emit(did_win)


func _show_summary() -> void:
	var lines: PackedStringArray = ["Run complete!", "", "Ingredients brought home:"]
	for id: StringName in run.gained:
		lines.append("  %s x%d" % [String(id).capitalize().replace("_", " "), run.gained[id]])
	_summary_label.text = "\n".join(lines)
	_summary_overlay.show()
#endregion


#region Overlays and abandoning
func _toggle_deck_overlay(show_it: bool) -> void:
	if show_it and _busy:
		return
	if show_it:
		_deck_picker.set_cards(run.deck)
	_deck_overlay.visible = show_it


## First press arms the button, the second press ends the run (no Obi line).
func _on_abandon_pressed() -> void:
	if _busy or run.ended:
		return
	if not _abandon_armed:
		_abandon_armed = true
		_abandon_button.text = "Really leave?"
		return
	_busy = true
	_end_run(false)
	SceneRouter.goto(bakery_scene_id)
#endregion
