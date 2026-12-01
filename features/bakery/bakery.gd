extends Control
## Bakery kitchen (SDD 9, Night Shift SDD 11): one 2D kitchen with clickable
## spots. The working table opens the night shift planning panel, the pantry the
## inventory, the compost bin the spoiled ingredients and the door starts a
## dungeon run. On the first visit Obi suggests going to the Abyss; with an empty
## pantry the table opens greyed out and Obi hints at the dungeon (16.1); the
## first time something can be planned, Obi's tour of the panel plays (15).

## Story flag set (once) when Obi's first-visit nudge has been shown.
const NUDGE_FLAG := &"bakery_nudge_seen"
const NUDGE_TIMELINE := &"obi_bakery_nudge"
## Obi's hint when the table opens with nothing in the pantry.
const NO_INGREDIENTS_TIMELINE := &"obi_no_ingredients"

@onready var _table: KitchenSpot = %TableButton
@onready var _inventory: KitchenSpot = %InventoryButton
@onready var _compost: KitchenSpot = %CompostButton
@onready var _door: KitchenSpot = %DoorButton
@onready var _planning_panel: PlanningPanel = %PlanningPanel
@onready var _inventory_panel: InventoryPanel = %InventoryPanel
@onready var _compost_panel: CompostPanel = %CompostPanel
@onready var _tour: OnboardingTour = %OnboardingTour
## Full-screen control that swallows mouse clicks while a dialogue overlay is up.
@onready var _blocker: Control = %InputBlocker


func _ready() -> void:
	_table.pressed.connect(open_table)
	_inventory.pressed.connect(open_inventory)
	_compost.pressed.connect(open_compost)
	_door.pressed.connect(enter_dungeon)
	_planning_panel.appeared.connect(_on_planning_appeared)
	_planning_panel.hide()
	_inventory_panel.hide()
	_compost_panel.hide()
	_blocker.hide()
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	_blocker.visible = DialogueManager.is_playing()
	if not GameState.get_flag(NUDGE_FLAG):
		_play_nudge()


## Opens the planning panel (read only with a note when tonight's shift is done).
func open_table() -> void:
	_planning_panel.open()
	if not _planning_panel.is_locked() and _planning_panel.is_pantry_empty():
		_play_line(NO_INGREDIENTS_TIMELINE)


func open_inventory() -> void:
	_inventory_panel.open()


func open_compost() -> void:
	_compost_panel.open()


## Starts a new dungeon run (the dungeon scene begins a run on an empty payload).
func enter_dungeon() -> void:
	SceneRouter.goto(&"dungeon_map", {})


func _on_planning_appeared() -> void:
	if _planning_panel.visible and not DialogueManager.is_playing():
		_tour.maybe_start(_planning_panel)


func _play_nudge() -> void:
	# Set first so the nudge can never play twice, even if the player leaves early.
	GameState.set_flag(NUDGE_FLAG)
	await _play_line(NUDGE_TIMELINE)


## Plays an Obi timeline with the kitchen input blocked.
func _play_line(timeline: StringName) -> void:
	# Block input right away: dialogue_started only fires a frame later.
	_blocker.show()
	# The intro may still be shutting its overlay down (skip button): let it finish first.
	while DialogueManager.is_playing():
		await DialogueManager.timeline_finished
	await DialogueManager.play(timeline)


func _on_dialogue_started(_timeline: StringName) -> void:
	_blocker.show()


func _on_dialogue_finished(_timeline: StringName) -> void:
	_blocker.hide()
