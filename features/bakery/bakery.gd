extends Control
## Bakery kitchen (SDD 9, Night Shift SDD 11): one 2D kitchen with clickable
## spots. The cauldron (the working-table spot, node TableButton) opens the night shift spell book, the pantry the
## inventory, the compost bin the spoiled ingredients and the door starts a
## dungeon run. Its story moments are triggers for the StoryDirector: every visit announces
## [constant StoryTriggers.BAKERY_ENTERED] (Obi's once-per-game nudge to the Abyss is a beat), and the cauldron
## opening with an empty pantry announces [constant StoryTriggers.PLANNING_WITHOUT_INGREDIENTS] (Obi's hint,
## 16.1; its beat is once per run, so reopening the book for the upgrades does not replay it). The first time something can be planned, Obi's tour of the panel plays (15).
##
## The day loop (PRD bakery-day-loop): the orders board lists today's orders, the shop spot goes to the shop front,
## the door allows one expedition a day (locked with a note once used), the cauldron one preparation a day (cold, with
## a note, once done: PRD spell-book-planning FR-1), and the DayHud shows the day, the Obols and the Go to sleep moon. On waking the summary of
## yesterday's sales shows first; closing it opens the orders board once that day.
##
## The spell book is one overlay with three sections (ADR bakery-book-overlay-with-sections-and-a-stage): recipes
## (tonight's planning), upgrades (bought with Obols, PRD bakery-day-loop slice 2) and familiars; it opens from the
## cauldron, hot or cold. The garden's back door appears once the Open Garden upgrade is owned and opens the garden
## panel.

## Scene id of the shop front.
const SHOP_FRONT_SCENE := &"shop_front"
## Door note and tooltip once today's expedition was made.
@export var door_locked_text: String = "Come back tomorrow"
## Cauldron note once today's preparation is done (the cauldron goes cold).
@export var table_done_text: String = "The cauldron is cold until tomorrow"

@onready var _table: KitchenSpot = %TableButton
@onready var _cauldron: Cauldron = _table.art_node() as Cauldron
@onready var _inventory: KitchenSpot = %InventoryButton
@onready var _compost: KitchenSpot = %CompostButton
@onready var _door: KitchenSpot = %DoorButton
@onready var _orders_board: KitchenSpot = %OrdersBoardButton
@onready var _shop: KitchenSpot = %ShopButton
@onready var _garden: KitchenSpot = %GardenButton
@onready var _garden_panel: GardenPanel = %GardenPanel
@onready var _orders_panel: OrdersBoardPanel = %OrdersBoardPanel
@onready var _summary_popup: DaySummaryPopup = %DaySummaryPopup
@onready var _day_hud: DayHud = %DayHud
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
	_orders_board.pressed.connect(open_orders_board)
	_shop.pressed.connect(open_shop_front)
	_garden.pressed.connect(open_garden)
	_planning_panel.appeared.connect(_on_planning_appeared)
	_summary_popup.closed.connect(_on_summary_closed)
	_planning_panel.hide()
	_inventory_panel.hide()
	_compost_panel.hide()
	_orders_panel.hide()
	_summary_popup.hide()
	_garden_panel.hide()
	_blocker.hide()
	EventBus.bakery_upgrades_changed.connect(_refresh_upgrades)
	_refresh_upgrades()
	EventBus.door_lock_changed.connect(func(_locked: bool) -> void: _refresh_locks())
	EventBus.shift_lock_changed.connect(func(_locked: bool) -> void: _refresh_locks())
	_refresh_locks()
	EventBus.dialogue_started.connect(_on_dialogue_started)
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	_blocker.visible = DialogueManager.is_playing()
	if GameState.last_day_summary != null:
		_summary_popup.show_summary(GameState.last_day_summary)
	# Autosave on arrival: waking up, back from a run, after the intro or Pastry Time (before the story beat awaits).
	SaveScenes.register(&"bakery", func() -> Dictionary: return {})
	SaveGame.save_now(&"wake" if GameState.last_day_summary != null else &"bakery")
	_tell(StoryTriggers.BAKERY_ENTERED)


func _exit_tree() -> void:
	SaveScenes.unregister(&"bakery", self)


## Opens the spell book on its recipes (planning read only, with a note, when tonight's shift is done).
func open_table() -> void:
	_planning_panel.open()
	if not _planning_panel.is_locked() and _planning_panel.is_pantry_empty():
		_tell(StoryTriggers.PLANNING_WITHOUT_INGREDIENTS)


func open_inventory() -> void:
	_inventory_panel.open()


func open_compost() -> void:
	_compost_panel.open()


## Opens the garden panel (only reachable once the garden is owned).
func open_garden() -> void:
	_garden_panel.open()


func garden_spot() -> KitchenSpot:
	return _garden


## Opens today's orders board (marks it seen today).
func open_orders_board() -> void:
	_orders_panel.open()


## Goes to the shop front.
func open_shop_front() -> void:
	SceneRouter.goto(SHOP_FRONT_SCENE)


## Starts a new dungeon run (the dungeon scene begins a run on an empty payload). One expedition a day.
func enter_dungeon() -> void:
	if GameState.door_used_today:
		return
	SceneRouter.goto(&"dungeon", {})


## The wake-up summary popup (read by tests).
func summary_popup() -> DaySummaryPopup:
	return _summary_popup


func orders_panel() -> OrdersBoardPanel:
	return _orders_panel


func day_hud() -> DayHud:
	return _day_hud


func _refresh_locks() -> void:
	_door.set_locked(GameState.door_used_today, door_locked_text)
	_table.set_note(table_done_text if GameState.shift_locked else "")
	_cauldron.set_hot(not GameState.shift_locked)


## The garden's back door shows only once the garden is owned.
func _refresh_upgrades() -> void:
	_garden.visible = BakeryModifiers.current().garden
	if not _garden.visible:
		_garden_panel.hide()


## The summary was read: it is not shown again, and the day's orders follow once.
func _on_summary_closed() -> void:
	GameState.last_day_summary = null
	if not GameState.orders_board_seen_today:
		open_orders_board()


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
