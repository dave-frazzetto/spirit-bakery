extends Control
## Bakery kitchen (SDD 9, Night Shift SDD 11): one 2D kitchen with clickable
## spots. The working table opens the night shift planning panel, the pantry the
## inventory, the compost bin the spoiled ingredients and the door starts a
## dungeon run. Its story moments are triggers for the StoryDirector: every visit announces
## [constant StoryTriggers.BAKERY_ENTERED] (Obi's once-per-game nudge to the Abyss is a beat), and the table
## opening with an empty pantry announces [constant StoryTriggers.PLANNING_WITHOUT_INGREDIENTS] (Obi's hint,
## 16.1). The first time something can be planned, Obi's tour of the panel plays (15).

@onready var _table: KitchenSpot = %TableButton
@onready var _inventory: KitchenSpot = %InventoryButton
@onready var _compost: KitchenSpot = %CompostButton
@onready var _door: KitchenSpot = %DoorButton
@onready var _planning_panel: PlanningPanel = %PlanningPanel
@onready var _inventory_panel: InventoryView = %InventoryPanel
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
	_tell(StoryTriggers.BAKERY_ENTERED)


## Opens the planning panel (read only with a note when tonight's shift is done).
func open_table() -> void:
	_planning_panel.open()
	if not _planning_panel.is_locked() and _planning_panel.is_pantry_empty():
		_tell(StoryTriggers.PLANNING_WITHOUT_INGREDIENTS)


func open_inventory() -> void:
	_inventory_panel.open()


func open_compost() -> void:
	_compost_panel.open()


## Starts a new dungeon run (the dungeon scene begins a run on an empty payload).
func enter_dungeon() -> void:
	SceneRouter.goto(&"dungeon", {})


func _on_planning_appeared() -> void:
	if _planning_panel.visible and not DialogueManager.is_playing():
		_tour.maybe_start(_planning_panel)


## Announces a story trigger with the kitchen input blocked while its beats play.
func _tell(trigger: StringName) -> void:
	var context: Dictionary = {StoryTriggers.TOUCH: InputMode.is_touch()}
	if StoryDirector.select(trigger, context).is_empty():
		return
	# Block input right away: dialogue_started only fires a frame later.
	_blocker.show()
	# The intro may still be shutting its overlay down (skip button): let it finish first.
	while DialogueManager.is_playing():
		await DialogueManager.timeline_finished
	await StoryDirector.fire(trigger, context)
	if is_inside_tree() and not DialogueManager.is_playing():
		# Nothing may have played after all (e.g. its once record was set meanwhile): never leave the kitchen blocked.
		_blocker.hide()


func _on_dialogue_started(_timeline: StringName) -> void:
	_blocker.show()


func _on_dialogue_finished(_timeline: StringName) -> void:
	_blocker.hide()
