extends Node3D
## The bakery: a small walkable 2.5D room, a witch's hut that is also a nice bakery (ADR the-bakery-is-a-walkable-room).
## The witch walks it like the shop front ([WorldWitch], [WorldObi], [FollowCamera], [WorldSpot]s with a reach, a floating
## prompt and, in touch mode, the interact button of [WorldControls]). What she can use:
## the cauldron (the spell book, Night Shift SDD 11: one overlay, ADR bakery-book-overlay-with-sections-and-a-stage; it
## opens hot or cold), the pantry (the inventory), the compost bin, the door to the shop front, the door to the Abyss
## (one expedition a day: locked, with a note, once used) and, once the Open Garden upgrade is owned, the garden's back
## door. Obi's pointers are triggers for the StoryDirector: every visit announces [constant StoryTriggers.BAKERY_ENTERED]
## (his once-per-game nudge to the Abyss is a beat), and the cauldron opening with an empty pantry announces
## [constant StoryTriggers.PLANNING_WITHOUT_INGREDIENTS] (its beat is once per run, so reopening the book for the
## upgrades does not replay it). The first time something can be planned, Obi's tour of the panel plays (15).
##
## The shop's onboarding ([ShopOnboarding]): after the first bake the shop door glows until the first guest was served
## there, and a witch who comes home from her first shop session without having seen Obi's Go to sleep line gets it here.
##
## The day loop (PRD bakery-day-loop): the cauldron allows one preparation a day (cold, with a note, once done: PRD
## spell-book-planning FR-1), and the DayHud shows the day, the Obols and the Go to sleep moon. On waking the summary of
## yesterday's sales shows first. The panels are overlays on a CanvasLayer over the room: while one (or the summary, the
## tour, a dialogue) is up the witch stands still and no prompt shows. Where she appears follows where she came from
## ([member SceneRouter.previous_scene_id]): at the shop door, at the Abyss door, else near the cauldron.

## Scene id of the shop front.
const SHOP_FRONT_SCENE := &"shop_front"
# Onboarding: cauldron_glow_after_defeat (data/onboarding/catalogue.tres)
# Onboarding: cauldron_glow_after_abandon (data/onboarding/catalogue.tres)
## Story flags: the first defeat's, or the first abandoned run's, bakery part is due or its cauldron glow is on (set by
## that beat's first part, cleared when the witch uses the cauldron). Quitting and continuing keeps them.
const HINT_FLAGS: Array[StringName] = [&"first_defeat_hint", &"first_abandon_hint"]

@export_group("Tours")
## Obi's tour of the spell book's recipes.
@export var recipe_tour: TourSteps = preload("res://data/night_shift/tour_steps.tres")
## Obi points at the Go to sleep moon after the first shop session.
@export var sleep_tour: TourSteps = preload("res://data/bakery/sleep_tour.tres")

@export_group("Prompts")
## Floating prompts (keyboard).
@export var cauldron_prompt: String = "E: spell book"
@export var pantry_prompt: String = "E: pantry"
@export var compost_prompt: String = "E: compost bin"
@export var shop_prompt: String = "E: shop"
@export var abyss_prompt: String = "E: the Abyss"
@export var garden_prompt: String = "E: garden"
## The touch interact button's words.
@export var cauldron_verb: String = "spell book"
@export var pantry_verb: String = "pantry"
@export var compost_verb: String = "compost"
@export var shop_verb: String = "shop"
@export var abyss_verb: String = "the Abyss"
@export var garden_verb: String = "garden"
@export_group("Notes")
## The Abyss door's note once today's expedition was made.
@export var door_locked_text: String = "Come back tomorrow"
## Cauldron note once today's preparation is done (the cauldron goes cold).
@export var table_done_text: String = "The cauldron is cold until tomorrow"

@onready var _witch: WorldWitch = %Witch
@onready var _obi: WorldObi = %Obi
@onready var _camera: FollowCamera = %Camera
@onready var _cauldron: WorldCauldron = %Cauldron
@onready var _cauldron_spot: WorldSpot = %CauldronSpot
@onready var _pantry_spot: WorldSpot = %PantrySpot
@onready var _compost_spot: WorldSpot = %CompostSpot
@onready var _shop_door: WorldDoor = %ShopDoor
@onready var _abyss_door: WorldDoor = %AbyssDoor
@onready var _garden_door: WorldDoor = %GardenDoor
@onready var _from_cauldron: Marker3D = %FromCauldron
@onready var _from_shop: Marker3D = %FromShop
@onready var _from_abyss: Marker3D = %FromAbyss
@onready var _controls: WorldControls = %WorldControls
@onready var _garden_panel: GardenPanel = %GardenPanel
@onready var _summary_popup: DaySummaryPopup = %DaySummaryPopup
@onready var _day_hud: DayHud = %DayHud
@onready var _planning_panel: PlanningPanel = %PlanningPanel
@onready var _inventory_panel: InventoryView = %InventoryPanel
@onready var _compost_panel: CompostPanel = %CompostPanel
@onready var _tour: GuidedTour = %GuidedTour
## Full-screen control that swallows mouse clicks while a dialogue overlay is up.
@onready var _blocker: Control = %InputBlocker

var _interaction: String = ""
var _panels_hidden: bool = false
var _left: bool = false


func _ready() -> void:
	_witch.global_position = _spawn_point() * Vector3(1, 0, 1)
	_witch.stop()
	_witch.input_enabled = true
	_obi.target = _witch
	_obi.place_near(_witch.global_position)
	_camera.target = _witch
	_camera.snap()
	_planning_panel.appeared.connect(_on_planning_appeared)
	_summary_popup.closed.connect(_on_summary_closed)
	_tour.target_pressed.connect(_on_tour_target_pressed)
	_planning_panel.hide()
	_inventory_panel.hide()
	_compost_panel.hide()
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
	SaveScenes.register(self, &"bakery", func() -> Dictionary: return {})
	SaveGame.save_now(&"wake" if GameState.last_day_summary != null else &"bakery")
	_after_arrival()


func _process(_delta: float) -> void:
	_check_onboarding()
	_check_interactions()


func _exit_tree() -> void:
	SaveScenes.unregister(&"bakery", self)


#region Host / test API
## Opens the spell book on its recipes (planning read only, with a note, when tonight's shift is done).
func open_table() -> void:
	# Using the cauldron answers the hint of the first trip home: the glow stops for good (once a recipe is known).
	if _cauldron_hint_due() and _knows_a_recipe():
		for flag: StringName in HINT_FLAGS:
			GameState.set_flag(flag, false)
		_cauldron.set_hint(false)
	_planning_panel.open()
	# Obi's "nothing to bake" line: an empty pantry, or no recipe known yet (PRD ingredient-discovery: a first defeat
	# at the abyss edge brings home Ghostwheat but no Substance, too little for any recipe, and the book opens empty).
	if not _planning_panel.is_locked() and (_planning_panel.is_pantry_empty() or not _knows_a_recipe()):
		_tell(StoryTriggers.PLANNING_WITHOUT_INGREDIENTS)


func open_inventory() -> void:
	_inventory_panel.open()


func open_compost() -> void:
	_compost_panel.open()


## Opens the garden panel (only reachable once the garden is owned).
func open_garden() -> void:
	_garden_panel.open()


## Goes to the shop front.
func open_shop_front() -> void:
	if _left:
		return
	_left = true
	SceneRouter.goto(SHOP_FRONT_SCENE)


## Starts a new dungeon run (the dungeon scene begins a run on an empty payload). One expedition a day.
func enter_dungeon() -> void:
	if GameState.door_used_today or _left:
		return
	_left = true
	SceneRouter.goto(&"dungeon", {})


## A soft pulsing golden glow round the cauldron that says "come here" (never on a cold cauldron). Used after the
## first defeat's or first abandoned run's bakery lines; [method open_table] ends it.
func set_cauldron_hint(on: bool) -> void:
	_cauldron.set_hint(on and not GameState.shift_locked)


## The wake-up summary popup (read by tests).
func summary_popup() -> DaySummaryPopup:
	return _summary_popup


func day_hud() -> DayHud:
	return _day_hud


func get_witch() -> WorldWitch:
	return _witch


func cauldron() -> WorldCauldron:
	return _cauldron


func shop_door() -> WorldDoor:
	return _shop_door


func abyss_door() -> WorldDoor:
	return _abyss_door


func garden_door() -> WorldDoor:
	return _garden_door


func controls() -> WorldControls:
	return _controls


## True while an overlay (spell book, inventory, compost, garden, wake-up summary, the tour) or a dialogue is up: the
## witch stands still and no prompt shows.
func is_panel_open() -> bool:
	return _planning_panel.visible or _inventory_panel.visible or _compost_panel.visible or _garden_panel.visible \
			or _summary_popup.visible or _tour.is_running() or _blocker.visible or DialogueManager.is_playing()


## The words on the interact prompt now ("" when none shows).
func prompt_text() -> String:
	return _controls.prompt_text()
#endregion


#region Where she appears
func _spawn_point() -> Vector3:
	match SceneRouter.previous_scene_id:
		SHOP_FRONT_SCENE:
			return _from_shop.global_position
		&"dungeon", &"bring_home", &"prologue":
			return _from_abyss.global_position
	return _from_cauldron.global_position
#endregion


#region Interactions
func _check_interactions() -> void:
	var panel: bool = is_panel_open()
	# The key that just closed a panel (Space is also ui_accept) must not use the spot the witch stands at too.
	var panel_last_frame: bool = _panels_hidden
	_witch.input_enabled = not _left and not panel
	if panel != _panels_hidden:
		_panels_hidden = panel
		_controls.set_touch_controls_hidden(panel)
		_controls.set_hint_visible(not panel)
	if panel:
		_set_interaction(null)
		return
	var choice: WorldInteraction = null if _left else _pick_interaction()
	_set_interaction(choice)
	if choice != null and choice.action.is_valid() and not panel_last_frame \
			and Input.is_action_just_pressed(&"interact"):
		choice.action.call()


func _set_interaction(choice: WorldInteraction) -> void:
	var verb: String = choice.verb if choice != null else ""
	if verb != _interaction:
		_interaction = verb
		_controls.set_interaction(verb)
	# Touch mode has an on-screen button that names the action, so the floating prompt shows only what is not one.
	var shown: bool = choice != null and not choice.text.is_empty() \
			and (choice.verb.is_empty() or not InputMode.is_touch()) and not _camera.is_position_behind(choice.at)
	_controls.show_prompt(choice.text if shown else "", _camera.unproject_position(choice.at) if shown else Vector2.ZERO)


## The nearest thing the witch can use (or read) where she stands.
func _pick_interaction() -> WorldInteraction:
	var options: Array[WorldInteraction] = []
	_offer(options, _cauldron_spot, cauldron_verb, cauldron_prompt, open_table)
	_offer(options, _pantry_spot, pantry_verb, pantry_prompt, open_inventory)
	_offer(options, _compost_spot, compost_verb, compost_prompt, open_compost)
	_offer(options, _shop_door, shop_verb, shop_prompt, open_shop_front)
	# A used door offers nothing: its own note ("Come back tomorrow") already says why.
	if not GameState.door_used_today:
		_offer(options, _abyss_door, abyss_verb, abyss_prompt, enter_dungeon)
	if _garden_door.visible:
		_offer(options, _garden_door, garden_verb, garden_prompt, open_garden)
	var best: WorldInteraction = null
	for option: WorldInteraction in options:
		if best == null or option.distance < best.distance:
			best = option
	return best


func _offer(options: Array[WorldInteraction], spot: WorldSpot, verb: String, text: String, action: Callable) -> void:
	if spot.is_in_reach(_witch):
		options.append(WorldInteraction.make(verb, text, action, spot.prompt_position(), spot.ground_distance(_witch)))
#endregion


func _refresh_locks() -> void:
	_abyss_door.set_locked(GameState.door_used_today)
	_abyss_door.set_note(door_locked_text if GameState.door_used_today else "")
	_cauldron.set_note(table_done_text if GameState.shift_locked else "")
	_cauldron.set_hot(not GameState.shift_locked)


## The garden's back door shows only once the garden is owned.
func _refresh_upgrades() -> void:
	_garden_door.visible = BakeryModifiers.current().garden
	if not _garden_door.visible:
		_garden_panel.hide()


## The summary was read: it is not shown again.
func _on_summary_closed() -> void:
	GameState.last_day_summary = null


func _on_planning_appeared() -> void:
	if _planning_panel.visible and not DialogueManager.is_playing():
		# Obi's recipe tour: never seen and something can be planned (SDD 16.2).
		if BookTabs.tour_may_start() and _planning_panel.has_addable_recipe() \
				and _tour.play(recipe_tour, _planning_panel.highlight_rect, BookTabs.TOUR_FLAG):
			BookTabs.record_onboarding()


## The shop's onboarding in the kitchen: the shop door's glow, and the Go to sleep line when it is still due.
func _check_onboarding() -> void:
	_shop_door.set_hint(ShopOnboarding.door_hint_due())
	_day_hud.set_sleep_hint_blocked(_left or is_panel_open())
	if not ShopOnboarding.sleep_tour_due() or _left or is_panel_open() or SceneRouter.is_changing():
		return
	if _tour.play(sleep_tour, _tour_area, ShopOnboarding.SLEEP_FLAG):
		_day_hud.sleep_button().set_hint(true)


func _tour_area(_area: StringName) -> Rect2:
	return _day_hud.sleep_button().get_global_rect()


## The moon was clicked while Obi pointed at it.
func _on_tour_target_pressed(_area: StringName) -> void:
	_day_hud.sleep_button().go_to_sleep()


## The arrival's story: the visit's beats play (the bakery part of the first defeat or the first abandoned run
## among them), then the cauldron glows while that hint is due, even when the dialogue was skipped.
func _after_arrival() -> void:
	await _tell(StoryTriggers.BAKERY_ENTERED)
	# No glow while the book would open empty: the hint flag stays set and the glow comes on a later visit.
	if is_inside_tree() and not _left and _cauldron_hint_due() and _knows_a_recipe():
		set_cauldron_hint(true)


func _cauldron_hint_due() -> bool:
	return HINT_FLAGS.any(func(flag: StringName) -> bool: return GameState.get_flag(flag))


## True when the spell book has at least one known recipe (RecipeDiscovery).
func _knows_a_recipe() -> bool:
	return not RecipeDiscovery.known(_planning_panel.book.recipes).is_empty()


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
