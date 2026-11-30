extends Control
## Bakery kitchen (SDD 9): one 2D kitchen with three clickable spots. The working
## table opens the recipe panel, the pantry the inventory panel and the door
## starts a dungeon run. On the first visit Obi suggests going to the Abyss.

## Story flag set (once) when Obi's first-visit nudge has been shown.
const NUDGE_FLAG := &"bakery_nudge_seen"
const NUDGE_TIMELINE := &"obi_bakery_nudge"

@onready var _table: KitchenSpot = %TableButton
@onready var _inventory: KitchenSpot = %InventoryButton
@onready var _door: KitchenSpot = %DoorButton
@onready var _recipe_panel: RecipePanel = %RecipePanel
@onready var _inventory_panel: InventoryPanel = %InventoryPanel
## Full-screen control that swallows mouse clicks while a dialogue overlay is up.
@onready var _blocker: Control = %InputBlocker


func _ready() -> void:
	_table.pressed.connect(open_recipes)
	_inventory.pressed.connect(open_inventory)
	_door.pressed.connect(enter_dungeon)
	_recipe_panel.hide()
	_inventory_panel.hide()
	_blocker.hide()
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	_blocker.visible = DialogueManager.is_playing()
	if not GameState.get_flag(NUDGE_FLAG):
		_play_nudge()


func open_recipes() -> void:
	_recipe_panel.open()


func open_inventory() -> void:
	_inventory_panel.open()


## Starts a new dungeon run (the dungeon scene begins a run on an empty payload).
func enter_dungeon() -> void:
	SceneRouter.goto(&"dungeon_map", {})


func _play_nudge() -> void:
	# Set first so the nudge can never play twice, even if the player leaves early.
	GameState.set_flag(NUDGE_FLAG)
	# Block input right away: dialogue_started only fires a frame later.
	_blocker.show()
	# The intro may still be shutting its overlay down (skip button): let it finish first.
	while DialogueManager.is_playing():
		await DialogueManager.timeline_finished
	await DialogueManager.play(NUDGE_TIMELINE)


func _on_dialogue_started(_timeline: StringName) -> void:
	_blocker.show()


func _on_dialogue_finished(_timeline: StringName) -> void:
	_blocker.hide()
