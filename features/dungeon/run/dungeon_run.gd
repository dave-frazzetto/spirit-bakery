class_name DungeonRun
extends Node
## Host of one explorable dungeon run (Explorable Abyss SDD 3-13), scene id
## [code]dungeon[/code]. It owns the [RunState], swaps rooms inside one [RoomWorld]
## (no router switch between rooms), and runs the overlays: HUD, overview map,
## inventory ([InventoryView], `I`),
## "Fight!" banner, the combat overlay (built by id through
## [method SceneRouter.instantiate]), perk overlays, card rewards and the summary.
##
## Flow: start node -> room. Door i -> the map travel ([MapTravel]: the witch's token walks the map) -> next node i
## -> its room. Touching an enemy ->
## camera frames the fight, banner, combat overlay. Lost: the defeat line, run lost,
## bakery. Won: health back to the run, enemy gone, substance to [GameState], bones, camera back, grace, exploring.
## Won fights give bones (per enemy, [member DungeonSettings.bones_per_enemy]) that fly to the HUD's ankh
## ([BoneBurst]) and fill Obi's EXP bar: the bones earned are Obi's EXP ([ObiLevel], ADR
## obi-levels-trigger-card-offers). Once they have landed, every level gained gives one 3-card offer (rarity by the
## node's depth), shown one after another, each skippable; the camera is released once, after the last.
## Sacrificial well ([SacrificialWell], [WellRules]): approaching it announces [constant StoryTriggers.WELL_APPROACHED],
## then "Feed N bones" / "Leave"; its replies are [constant StoryTriggers.WELL_ANSWERED] beats; a feeding's heal flies
## as blood drops ([BloodDrops]) into the health bar. Centrepiece -> perk overlay (one use per visit; the shop
## never runs out of uses). Pentagram, pressed: the first time it is the trap that summons the boss ([method _summon_boss]),
## once he is beaten -> run won, summary, bakery. The small one where she arrives ([WayHome], between the first and the
## final room) asks, then ends the run with everything kept: summary, bakery ([method _go_home]). Ingredients and substance go to GameState the moment they
## are gathered or won; the deck lives only in the run. Lost: she brings home a few kinds of what the run gathered, picked
## in the scene [member bring_home_scene_id] ([BringHome]). Abandoned: the state from before the run comes back ([RunUndo]).
##
## Narrative is data (ADR `story-beats-selected-from-data-by-a-story-director`): the host only announces moments
## to the [code]StoryDirector[/code] ([StoryTriggers]: room entered, fight starting, fight lost / won) with its
## story context ([method story_context]) and waits for the beats in the DIALOGUE state. It never names a timeline.
##
## Prologue mode ([member prologue] set, scene id [code]prologue[/code], PRD `prologue`): the cold open of a new
## game. The map, deck and starting health come from the [PrologueSettings]; the witch and Obi fall into the
## room, the hidden guard ambushes the witch near the door, and win or lose the screen fades to black with the
## flashback text and routes to [member PrologueSettings.next_scene_id]. Its lines (arrival, ambush, the witch's
## defeat line) are beats whose condition is run_mode == prologue. A Skip button cancels the story and jumps to
## the flashback at any time. Nothing persistent changes: no run events, no rewards; the HUD only shows how to
## walk (no map, inventory, deck or abandon).

enum State { EXPLORING, FIGHT_INTRO, COMBAT, REWARD, PERK, MAP, INVENTORY, DIALOGUE, SUMMARY, ENDED, WELL, TRAVEL, DISCOVERY, SUMMON, ASK_HOME }

const SUMMARY_ICON: PackedScene = preload("res://core/ui/item_icon.tscn")
const SUMMARY_BOOK: RecipeBook = preload("res://data/recipe_book.tres")
## Payload key (bool, tests): no glides, banners or fades; the combat overlay is instant too.
const KEY_INSTANT := &"dungeon_instant"
## Payload: generate the dungeon map from this seed (debug and tests; a normal run picks a random one).
const KEY_MAP_SEED := &"dungeon_map_seed"
## Payload key ([CombatSettings], optional): passed on to every fight.
const KEY_COMBAT_SETTINGS := &"combat_settings"
# Combat overlay payload keys (the combat scene's contract: CombatScene.KEY_*).
const _COMBAT_KEY_STAGE := &"combat_stage"
const _COMBAT_KEY_INSTANT := &"combat_instant"
const _COMBAT_KEY_AUTO_RETURN := &"combat_auto_return"
const _COMBAT_KEY_STORY_CONTEXT := &"combat_story_context"

## How the dungeon map is generated (data/dungeon/map_generation_settings.tres); the map comes from the run's seed.
@export var map_settings: MapGenerationSettings
## Ready-made map data (tests); used instead of generating one when set. A run on it cannot be saved.
@export var map_data: DungeonMapData
## Which room scene each node plays in.
## Rule tunables (grace, the substance ingredient).
@export var settings: DungeonSettings
## Sacrificial well tunables (price, heal).
@export var well_settings: WellSettings
@export_group("Perk overlays")
@export var campfire_overlay: PackedScene
@export var cauldron_overlay: PackedScene
@export var altar_overlay: PackedScene
@export var shop_overlay: PackedScene
@export_group("Flow")
## Scene to go to when the run ends.
@export var bakery_scene_id: StringName = &"bakery"
## Scene where she picks what to carry home from a lost run.
@export var bring_home_scene_id: StringName = &"bring_home"
## Label of the pause menu's abandon action, and what it says before it happens.
@export var abandon_text: String = "Abandon run"
@export_multiline var abandon_note: String = "Everything from this run is lost: ingredients, Substance, bones, new cards and levels. It will be as if you never left, and the door stays open today."
## What the small pentagram at the entrance asks before it takes her home.
@export_multiline var way_home_note: String = "You go home now, with everything you gathered and won. Today's expedition is then over: the door opens again tomorrow."
## First line of the summary after beating the boss, and after going home by the small pentagram.
@export var won_title: String = "Run complete!"
@export var way_home_title: String = "Safely home!"
## Seconds of the camera glide that frames a fight.
@export_range(0.0, 3.0, 0.05) var fight_glide_seconds: float = 0.6
## Seconds the "Fight!" banner stays before the card overlay fades in.
@export_range(0.0, 3.0, 0.05) var fight_banner_seconds: float = 0.8
## Seconds of the camera's ease back to the follow view after a fight.
@export_range(0.0, 3.0, 0.05) var release_seconds: float = 0.5
## Set: this host plays the prologue instead of a run (see the class description).
@export var prologue: PrologueSettings

@onready var _world: RoomWorld = %World
@onready var _hud: DungeonHud = %Hud
@onready var _overview: DungeonOverview = %Overview
@onready var _map_travel: MapTravel = %MapTravel
@onready var _inventory: InventoryView = %Inventory
@onready var _fight_banner: Label = %FightBanner
@onready var _combat_slot: Control = %CombatSlot
@onready var _perk_slot: Control = %PerkSlot
@onready var _level_reveal: LevelReveal = %LevelReveal
@onready var _deck_overlay: Control = %DeckOverlay
@onready var _deck_picker: DeckPicker = %DeckPicker
@onready var _deck_close_button: Button = %DeckCloseButton
@onready var _summary_overlay: Control = %SummaryOverlay
@onready var _summary_label: Label = %SummaryLabel
@onready var _summary_icons: HFlowContainer = %SummaryIcons
@onready var _return_button: Button = %ReturnButton
@onready var _bone_burst: BoneBurst = %BoneBurst
@onready var _well_panel: WellPanel = %WellPanel
@onready var _way_home_panel: ConfirmPanel = %WayHomePanel
@onready var _blood_drops: BloodDrops = %BloodDrops
@onready var _gather_flight: GatherFlight = %GatherFlight
@onready var _ingredient_reveal: IngredientReveal = %IngredientReveal
@onready var _prologue_skip_button: Button = %PrologueSkipButton
@onready var _fight_music: AudioStreamPlayer = %FightMusic
@onready var _music: DungeonMusic = %DungeonMusic
@onready var _flashback: Control = %Flashback
@onready var _flashback_black: ColorRect = %FlashbackBlack
@onready var _flashback_label: Label = %FlashbackLabel

var run: RunState
var instant: bool = false:
	set(value):
		instant = value
		_sync_enemy_motion()
var _combat_settings: Resource
var _state: State = State.EXPLORING
var _next_nodes: Array[MapNodeData] = []
var _combat: Node
var _perk: PerkScene
## Set by [method abandon]: pending story waits and fight follow-ups stop.
var _abandoned: bool = false
## Ingredients found for the first time whose reveal has not played yet, in the order found.
var _discoveries: Array[IngredientData] = []
## The ingredient whose reveal is on screen, or null (still owed to a save until it has played).
var _revealing: IngredientData = null
## The enemy of the fight being played or rewarded.
var _fight_enemy: WorldEnemy
## Prologue: the ending (fade, flashback, routing) has begun; every pending step stops.
var _prologue_ending: bool = false
var _music_fading: bool = false
## Debug contract: the control registered in [LiveSession] while this (non-prologue) run exists.
var _run_control: DungeonRunControl
var _lost_by_debug: bool = false
## The level offers being shown follow a fight (true: the camera is released after the last one).
var _offers_after_fight: bool = false
## Whether the offer on screen is a miniboss's rare pick (not an Obi level's).
var _offer_rare: bool = false
const LEVEL_HEADLINE := "LEVEL UP!"
const RARE_HEADLINE := "MINIBOSS SLAIN!"
## The well being talked to.
var _well: SacrificialWell
## The saved run to resume (payload [constant SaveScenes.KEY_RESUME]); empty for a new run.
var _resume: Dictionary = {}
## The seed the map was generated from (the run's seed; -1 when the map was injected or is the prologue's: the run
## cannot be saved).
var _map_seed: int = -1
## The seed the payload asked the map to be generated from (-1: pick one at random).
var _requested_map_seed: int = -1
## The state at the start of the running fight ([method RunSave.checkpoint]); saves write it while it lasts, so a quit
## during a fight (or its closing lines) restarts the fight. Empty outside a fight.
var _fight_checkpoint: Dictionary = {}
## The run is lost (the killing blow, the banner or the closing lines may still play): the defeat is final, a save now continues where she picks what to
## carry home, and the run can no longer be abandoned.
var _fight_lost: bool = false
## GameState before this run ([method RunUndo.snapshot]), saved with the run: what [method abandon] brings back.
var _before_run: Dictionary = {}
## The Obi card offer on screen (saved, so quitting does not reroll it); empty otherwise.
var _offer_on_screen: Array[CardData] = []
## The current room's arrival lines have finished (saved: false replays them on resume).
var _announced: bool = true


## Enemies roam and chase, and gathering plays its reactions, in real play only: not in the instant test mode and not
## in the prologue's ambush (gathering is also unanimated headless: tests and sims grant each press at once).
func _sync_enemy_motion() -> void:
	if _world != null:
		_world.enemies_move = not instant and not is_prologue()
		_world.animate_gathering = not instant and not is_prologue() and DisplayServer.get_name() != "headless"


func receive_payload(payload: Dictionary) -> void:
	run = payload.get(SceneRouter.KEY_RUN) as RunState
	instant = bool(payload.get(KEY_INSTANT, false))
	_requested_map_seed = int(payload.get(KEY_MAP_SEED, -1))
	_combat_settings = payload.get(KEY_COMBAT_SETTINGS) as Resource
	_resume = payload.get(SaveScenes.KEY_RESUME, {})
	_skip_to_generated = bool(payload.get(SceneRouter.KEY_SKIP_TO_GENERATED, false))
	_skip_to_level = int(payload.get(SceneRouter.KEY_SKIP_TO_LEVEL, 0))


func _ready() -> void:
	_sync_enemy_motion()
	EventBus.story_teleported.connect(_on_story_teleported)
	var resumed: Dictionary = {}
	if not is_prologue() and run == null and not _resume.is_empty():
		resumed = RunSave.decode(_resume, _settings_for_map())
		if not String(resumed["error"]).is_empty():
			# Checked at launch already; only a layout edited since then lands here. The run counts as abandoned.
			push_error("DungeonRun: the saved run cannot be restored (%s); going home" % resumed["error"])
			SceneRouter.goto.call_deferred(bakery_scene_id)
			return
		map_data = resumed["map"]
		_map_seed = resumed["map_seed"]
	elif is_prologue():
		map_data = prologue.build_map()
	elif map_data == null and run != null and run.map != null:
		map_data = run.map
	elif map_data == null and run == null:
		_map_seed = _requested_map_seed if _requested_map_seed >= 0 else int(randi())
		var built: MapBuilder.Built = MapBuilder.build(_settings_for_map(), _map_seed)
		if built == null:
			push_error("DungeonRun: no dungeon map could be generated; going home")
			SceneRouter.goto.call_deferred(bakery_scene_id)
			return
		map_data = built.map
	if map_data == null:
		push_error("DungeonRun: no map (set 'map_data' with a run); falling back to an empty map")
		map_data = DungeonMapData.new()
	if not is_prologue():
		_before_run = RunUndo.snapshot(GameState) if resumed.is_empty() else resumed["before"]
	if is_prologue():
		# A throwaway run: its own deck and health, no run events, GameState untouched.
		var cards: Array[CardData] = []
		if prologue.deck != null:
			# An inactive card never reaches players (ADR cards-have-an-active-switch).
			cards.assign(prologue.deck.cards.filter(func(card: CardData) -> bool: return card != null and card.is_active()))
		run = RunState.start(map_data, cards, GameState.max_health)
		run.health = clampi(prologue.start_health, 1, run.max_health)
	elif not resumed.is_empty():
		# Continue: the saved run, no run_started (the day and the story records are already as they were).
		run = resumed["run"]
		StoryDirector.facts.set_run_records(resumed["story_records"])
	elif run == null:
		# Lit familiar stars: max HP on top of the base, heal after won fights, each fight's witch passives.
		run = RunState.start(map_data, GameState.deck, GameState.max_health, _map_seed, FamiliarModifiers.current())
		EventBus.run_started.emit()
	elif run.map == null:
		run.map = map_data
	if not is_prologue():
		# Debug contract: the debug menu edits this live run through a control in LiveSession.
		_run_control = DungeonRunControl.new(self, run)
		LiveSession.register_run(_run_control)
		# Saves: a run on a generated map resumes at its room; one on injected map data (tests) continues in the bakery.
		if _map_seed < 0:
			SaveScenes.register(self, &"dungeon", func() -> Dictionary: return {}, &"bakery", false)
		else:
			SaveScenes.register(self, &"dungeon", _save_provider)
		EventBus.game_menu_closed.connect(_on_game_menu_closed)
		# Never two questions over each other: opening the menu is a no to this one.
		EventBus.game_menu_opened.connect(_way_home_panel.decline)
		# The pause menu's "Abandon run" (it says what is lost and asks first).
		GameMenu.add_scene_action(abandon_text, abandon, abandon_note)
	if not is_prologue():
		EventBus.ingredient_discovered.connect(_on_ingredient_discovered)
	_world.encounter_triggered.connect(_on_encounter_triggered)
	_world.door_entered.connect(_on_door_entered)
	_world.pentagram_used.connect(_on_pentagram_used)
	_world.way_home_used.connect(_on_way_home_used)
	_way_home_panel.confirmed.connect(_go_home)
	_way_home_panel.declined.connect(_on_way_home_declined)
	_world.centrepiece_used.connect(_on_centrepiece_used)
	_world.gathered.connect(_on_gathered)
	_world.interaction_changed.connect(_hud.set_interaction)
	_world.well_approached.connect(_on_well_approached)
	_world.find_approached.connect(_on_find_approached)
	_well_panel.feed_pressed.connect(_on_well_feed)
	_well_panel.leave_pressed.connect(_on_well_leave)
	_blood_drops.drop_landed.connect(_hud.land_health)
	_gather_flight.icon_landed.connect(_hud.land_ingredients)
	_hud.set_level_settings(settings)
	_hud.deck_requested.connect(_toggle_deck_overlay.bind(true))
	_hud.inventory_requested.connect(toggle_inventory)
	_deck_close_button.pressed.connect(_toggle_deck_overlay.bind(false))
	# After the reveal's own listeners (it notes which card was taken).
	var picker: RewardPicker = _level_reveal.get_picker()
	picker.card_chosen.connect(_on_reward_chosen)
	picker.skipped.connect(_on_reward_skipped)
	picker.reroll_requested.connect(_on_reward_rerolled)
	_return_button.pressed.connect(return_to_bakery)
	_inventory.closed.connect(_on_inventory_closed)
	_prologue_skip_button.pressed.connect(skip_prologue)
	_prologue_skip_button.visible = is_prologue()
	# The prologue shows only how to walk: no map, inventory, deck or abandon (it is not a run).
	_hud.set_walk_only(is_prologue())
	_flashback.visible = false
	_bone_burst.bone_landed.connect(func(value: int, _step: int) -> void: _hud.land_bones(value))
	_fight_banner.visible = false
	_overview.visible = false
	_overview.close_requested.connect(_close_overview)
	_inventory.visible = false
	_deck_overlay.visible = false
	_summary_overlay.visible = false
	var start: MapNodeData = run.get_current_node()
	if start == null:
		var starts: Array[MapNodeData] = run.get_available_nodes()
		if starts.is_empty() or not run.enter_node(starts[0].id):
			push_error("DungeonRun: the map has no start node")
			_set_state(State.ENDED)
			return
		start = run.get_current_node()
	if (_skip_to_generated or _skip_to_level > 0) and resumed.is_empty() and not is_prologue():
		start = _skip_ahead(start, _skip_to_level)
	if resumed.is_empty():
		_load_node(start)
	else:
		_load_node(start, true, resumed["room"])
	if not instant and FirstUseWarmUp.is_due():
		if not await _warm_up():
			return
	if not is_prologue():
		# Both loops run from here to the end of the run; only their volumes change (exploring / fight / the way to the boss).
		_follow_music()
		_music.start()
	if not resumed.is_empty():
		_resume_run(resumed)
		return
	if is_prologue():
		_play_prologue_arrival()
	else:
		_announce_room()


## Once per launch: everything that would freeze the game at its first use is drawn now, under a cover. Nothing else
## happens meanwhile (the state blocks walking, fights and doors). False when the run ended during it.
func _warm_up() -> bool:
	_set_state(State.DIALOGUE)
	var warm_up := FirstUseWarmUp.new()
	add_child(warm_up)
	await warm_up.run(_world, _level_reveal)
	if not is_inside_tree() or _abandoned or _prologue_ending:
		return false
	_set_state(State.EXPLORING)
	warm_up.uncover()
	return true


func _process(_delta: float) -> void:
	_follow_music()
	if not _discoveries.is_empty() and _state == State.EXPLORING and not _deck_overlay.visible \
			and not _gather_flight.is_flying() and not SceneRouter.is_changing():
		_play_discoveries()


## The music hears where the witch is: down the boss's corridor it fades with her steps, and stays silent once he is beaten.
func _follow_music() -> void:
	if not is_prologue():
		_music.follow_room(_world.get_boss_progress(), _world.is_boss_beaten())


## The music of the fight with [param enemy], real runs only (the prologue: [method _start_prologue_music]).
func _start_fight_music(enemy: WorldEnemy, at_once: bool = false) -> void:
	if is_prologue():
		return
	if enemy.role == RoomRules.Role.BOSS:
		_music.start_boss_fight(at_once)
	else:
		_music.start_fight(at_once)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_map") and not event.is_echo():
		if toggle_overview():
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"inventory") and not event.is_echo():
		if toggle_inventory():
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") and _state == State.INVENTORY:
		toggle_inventory()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if not is_prologue():
		SaveScenes.unregister(&"dungeon", self)
	if _run_control != null:
		LiveSession.unregister_run(_run_control)


#region Debug contract
## The debug menu changed the run (deck, stars, health): the HUD shows it.
func on_run_edited() -> void:
	_hud.show_run(run)
	if not _fight_checkpoint.is_empty():
		# A resume restarts the fight from this run block: keep the edit (deck, stars, bones) in it.
		var edited: Dictionary = run.to_dict()
		if not edited.is_empty():
			_fight_checkpoint["run"] = edited


## Run health can be edited while exploring (a fight's health is the fight's, see [CombatFightControl]).
func can_edit_run_health() -> bool:
	return not is_prologue() and not run.ended and (
			_state == State.EXPLORING or _state == State.MAP or _state == State.INVENTORY)


## The game menu closed: a run set to 0 HP from the debug menu is lost now, exactly like a lost fight (Obi's
## defeat line, then what she can carry home).
func _on_game_menu_closed(resumed: bool) -> void:
	if not resumed:
		return
	if run != null and not run.ended and run.health > 0 and _state == State.EXPLORING and _pending_offers() > 0:
		# Debug "+10 bones" / "+1 level": the levels' offers open now, as after a fight.
		_set_state(State.FIGHT_INTRO)
		_start_level_offers(false)
		return
	if run == null or run.ended or run.health > 0 or _lost_by_debug or not can_edit_run_health():
		return
	_lost_by_debug = true
	await _lose_run()


#region Saving and resuming
## What the save holds for the dungeon entry: the whole run at room level; a redirect to the bring-home screen once the
## run is lost; or one to the bakery when the run cannot be described (ended, no room yet, a card that cannot be saved):
## the loot is already in GameState.
func _save_provider() -> Dictionary:
	# A press still playing its reaction is granted now: no save holds a used spot without its ingredients.
	if _world != null:
		_world.flush_gathering()
	if _fight_lost:
		var haul: Dictionary = _haul()
		return {SaveScenes.KEY_CONTINUE_AS: bring_home_scene_id, SaveScenes.KEY_CONTINUE_DATA: haul} \
				if BringHome.has_choice(haul) else _bakery_redirect()
	if run == null or run.ended or run.health < 1 or _state == State.ENDED or _state == State.SUMMARY \
			or run.current_node_id == &"" or _map_seed < 0:
		return _bakery_redirect()
	var data: Dictionary = RunSave.encode(run, _map_seed, _settings_for_map(), _world.snapshot_state(), _offer_on_screen,
			StoryDirector.facts.run_records(), _announced, _fight_checkpoint, _owed_discoveries(), _before_run)
	return data if not data.is_empty() else _bakery_redirect()


## The ids of the reveals still owed: the one on screen first, then the queue. Saved so a save and Continue
## replays them (the discovery itself is already in GameState).
func _owed_discoveries() -> Array[StringName]:
	var out: Array[StringName] = []
	if _revealing != null:
		out.append(_revealing.id)
	for ingredient: IngredientData in _discoveries:
		if not out.has(ingredient.id):
			out.append(ingredient.id)
	return out


func _settings_for_map() -> MapGenerationSettings:
	return map_settings if map_settings != null else load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings


func _bakery_redirect() -> Dictionary:
	return {SaveScenes.KEY_CONTINUE_AS: bakery_scene_id}


## Continue: the room is loaded and its state restored; picks up what was going on. Overlays that were open are not
## restored (their effects were already stored in the run); the witch stands at the room's spawn.
func _resume_run(saved: Dictionary) -> void:
	_announced = true
	for id: StringName in saved.get("pending_discoveries", [] as Array[StringName]):
		_on_ingredient_discovered(id)
	var fight: Dictionary = saved["fight"]
	if not fight.is_empty():
		# The fight restarts from turn 1 at once with the same seed (same shuffle).
		var enemy: WorldEnemy = _world.begin_fight_now(fight["enemy"])
		if enemy != null:
			_fight_checkpoint = {"run": saved["raw_run"], "room": saved["raw_room"],
					"fight": {"enemy": String(fight["enemy"]), "seed": int(fight["seed"])}}
			_fight_enemy = enemy
			_set_state(State.FIGHT_INTRO)
			_start_fight_music(enemy, true)
			await _world.frame_fight(enemy, 0.0)
			if not is_inside_tree() or _abandoned:
				return
			_start_combat(enemy, int(fight["seed"]))
			return
	var offer: Array[CardData] = LevelRevealPlan.sorted(saved["offer"])
	if not offer.is_empty():
		_offers_after_fight = false
		_offer_on_screen = offer
		# The saved offer is the one now owed: a level's while any is pending, else a miniboss's rare pick.
		_offer_rare = (run.pending_level_offers(settings) if settings != null else 0) <= 0 and run.rare_offers_pending > 0
		_level_reveal.set_headline(RARE_HEADLINE if _offer_rare else LEVEL_HEADLINE)
		_set_state(State.REWARD)
		_level_reveal.show_ready(offer, _rerolls_shown(), not _offer_forced())
		return
	if not saved["announced"]:
		await _announce_room()
		if not is_inside_tree() or _abandoned or _state != State.EXPLORING:
			return
	if _pending_offers() > 0:
		_set_state(State.FIGHT_INTRO)
		_start_level_offers(false)
#endregion


## The defeat is final from here on. A lost fight calls it the moment its rules are settled, before the killing blow shows,
## so this save is silent: the corner icon would give the end away.
func _settle_loss() -> void:
	if _fight_lost:
		return
	_fight_lost = true
	GameMenu.remove_scene_action(abandon_text)
	SaveGame.save_now(&"fight_lost", false)


## The run is lost: the closing lines play, then she picks what to carry home (straight home
## when the run gathered nothing).
func _lose_run(encounter: EncounterData = null) -> void:
	_settle_loss()
	SaveGame.save_now(&"fight_lost")
	if not await _tell(StoryTriggers.FIGHT_LOST, encounter):
		return
	_end_run(false)
	_set_state(State.ENDED)
	var haul: Dictionary = _haul()
	if BringHome.has_choice(haul):
		SceneRouter.goto(bring_home_scene_id, {SaveScenes.KEY_RESUME: haul})
	else:
		SceneRouter.goto(bakery_scene_id)


## What the run gathered, as the bring-home screen takes and saves it.
func _haul() -> Dictionary:
	return BringHome.data_of(run, settings.substance.id if settings != null and settings.substance != null else &"")
#endregion


#region Test API
func get_run() -> RunState:
	return run


func get_world() -> RoomWorld:
	return _world


## The combat overlay (a CombatScene) while a fight is on, else null.
func get_combat_overlay() -> Node:
	return _combat if is_instance_valid(_combat) else null


func get_well_panel() -> WellPanel:
	return _well_panel


func get_blood_drops() -> BloodDrops:
	return _blood_drops


func get_reward_picker() -> RewardPicker:
	return _level_reveal.get_picker()


func get_level_reveal() -> LevelReveal:
	return _level_reveal


func get_perk_overlay() -> PerkScene:
	return _perk if is_instance_valid(_perk) else null


func get_overview() -> DungeonOverview:
	return _overview


func get_hud() -> DungeonHud:
	return _hud


func get_state() -> State:
	return _state


func get_summary_text() -> String:
	return _summary_label.text if _summary_overlay.visible else ""


## The summary's brought-home icons (ingredient id -> the count on its badge), for tests.
func get_summary_counts() -> Dictionary[StringName, int]:
	var counts: Dictionary[StringName, int] = {}
	for icon: ItemIcon in _summary_icons.get_children():
		counts[(icon.item as IngredientData).id] = icon.count
	return counts


## The nodes the current room's doors lead to (index = door slot).
func get_next_nodes() -> Array[MapNodeData]:
	return _next_nodes.duplicate()


func is_overview_open() -> bool:
	return _state == State.MAP


func get_inventory() -> InventoryView:
	return _inventory


func is_inventory_open() -> bool:
	return _state == State.INVENTORY


func is_prologue() -> bool:
	return prologue != null


func is_flashback_visible() -> bool:
	return _flashback.visible


## The story context of this run ([StoryTriggers] keys): run mode, current node, touch, and the encounter's id
## when [param encounter] is given.
func story_context(encounter: EncounterData = null) -> Dictionary:
	var context: Dictionary = {
		StoryTriggers.RUN_MODE: StoryTriggers.MODE_PROLOGUE if is_prologue() else StoryTriggers.MODE_RUN,
		StoryTriggers.NODE_ID: run.current_node_id if run != null else &"",
		StoryTriggers.TOUCH: InputMode.is_touch(),
	}
	if encounter != null:
		context[StoryTriggers.ENCOUNTER] = StoryTriggers.encounter_id(encounter)
	return context
#endregion


#region Story
## The peak of a teleport flash (the first defeat): the witch and Obi are gone when the light fades.
func _on_story_teleported() -> void:
	if _world == null:
		return
	var witch: Node3D = _world.get_witch()
	var obi: Node3D = _world.get_obi()
	if witch != null:
		witch.visible = false
	if obi != null:
		obi.visible = false


## Announces [param trigger] to the StoryDirector with this run's context and waits for its beats. While beats
## play the host is in [param state] (DIALOGUE by default); with no matching beat the state is untouched.
## Returns true when the host may go on (still in the tree, the prologue not ending).
func _tell(trigger: StringName, encounter: EncounterData = null, state: State = State.DIALOGUE, extra: Dictionary = {}) -> bool:
	var context: Dictionary = story_context(encounter)
	context.merge(extra, true)
	if not StoryDirector.select(trigger, context).is_empty():
		_set_state(state)
	await StoryDirector.fire(trigger, context)
	return is_inside_tree() and not _prologue_ending and not _abandoned


## The prop the beats of [param trigger] ask for ([member StoryBeat.stage_prop]), standing at [param at]; null when no
## beat that would play wants one (a spent once-only beat stages nothing).
func _stage_beat_prop(trigger: StringName, encounter: EncounterData, at: Vector3) -> FreedFriend:
	for beat: StoryBeat in StoryDirector.select(trigger, story_context(encounter)):
		if beat.stage_prop == StoryBeat.PROP_OBI_FRIEND:
			return _world.stage_friend(at, instant)
	return null


## A room was loaded (doors and the start): its beats play, then the witch explores.
func _announce_room() -> void:
	var before: State = _state
	if not await _tell(StoryTriggers.ROOM_ENTERED, null, State.DIALOGUE, {StoryTriggers.WAY_HOME: _world.get_way_home() != null}):
		return
	if _state == State.DIALOGUE and before == State.EXPLORING:
		_set_state(State.EXPLORING)
	_announced = true
#endregion


#region Rooms and doors
## The seed the dungeon map was generated from (-1 for the prologue or a map handed in by a test).
func get_map_seed() -> int:
	return _map_seed


## The seed of the stitched room on screen (-1: a hand-made room).
func get_room_seed() -> int:
	return _room_seed


## Debug: rebuilds the room on screen from [param seed_value] (-1 = the node's own seed). Only while exploring; the
## witch returns to the spawn, defeated enemies and gathered spots of this room are forgotten.
func rebuild_room(seed_value: int) -> bool:
	if _state != State.EXPLORING or run == null or run.get_current_node() == null or run.get_current_node().recipe == null:
		return false
	var node: MapNodeData = run.get_current_node()
	if seed_value >= 0 and RoomPlanner.plan(node, _next_nodes.size(), run.rng.seed, seed_value) == null:
		return false # that seed gives no valid room: keep the one on screen
	_room_seed_override = seed_value
	_load_node(node)
	return true


## Debug: removes every enemy of the room on screen, without fights or rewards; returns how many groups went (-1: not
## exploring).
func remove_room_enemies() -> int:
	return _world.remove_all_enemies() if can_edit_run_health() else -1


## Debug: walks the run on from [param from] to the first node of map level [param level] or deeper whose room is
## stitched (a recipe), as if the guards before it were beaten; returns it, or the furthest node the map leads to.
func _skip_ahead(from: MapNodeData, level: int) -> MapNodeData:
	var node: MapNodeData = from
	for _step: int in run.map.nodes.size():
		if node.recipe != null and node.level >= level:
			return node
		var next: MapNodeData = null
		for candidate: MapNodeData in run.map.get_next_nodes(node.id):
			if next == null or candidate.recipe != null:
				next = candidate
		if next == null or not run.enter_node(next.id):
			break
		node = next
	return run.get_current_node()


func _load_node(node: MapNodeData, resuming: bool = false, room_state: Dictionary = {}) -> void:
	_next_nodes = run.map.get_next_nodes(node.id)
	_room_seed = -1
	var built: RoomBuilder.Built = null
	if node.recipe != null and not is_prologue():
		var wanted: int = _room_seed_override
		if resuming and wanted < 0:
			# The saved room names the seed it was built from (a String: a seed is a 32-bit int, kept lossless).
			wanted = int(String(room_state.get("room_seed", "-1")))
		built = RoomBuilder.build(node, _next_nodes.size(), run.rng.seed, wanted)
		_room_seed_override = -1
	_world.gather_seed = hash([run.rng.seed, String(node.id), _room_seed if built == null else built.seed_value])
	if built != null:
		_room_seed = built.seed_value
		_world.load_layout(built.layout, node, _next_nodes, settings)
		_world.room_seed = _room_seed
	elif node.room != null and node.recipe == null:
		# A unique hand-made room: the edge of the abyss, the final room.
		_world.room_seed = -1
		_world.load_room(node.room, node, _next_nodes, settings)
	else:
		# A stitched node whose every attempt failed its checks (practically impossible: the recipe tries hundreds of
		# seeds), or a node with neither a recipe nor a room. There is no room to play: end the run rather than hang.
		push_error("DungeonRun: no room for node '%s' (%s)" % [node.id, "no stitched layout passed its checks" if node.recipe != null else "no recipe and no room"])
		# No defeat: end the run and go home with everything that was gathered, so the player is never left on an empty screen.
		_end_run(false)
		_set_state(State.ENDED)
		SceneRouter.goto(bakery_scene_id)
		return
	if resuming:
		_world.restore_state(room_state)
	elif not is_prologue():
		_announced = false
	if run.is_perk_used(node.id):
		_world.mark_centrepiece_spent()
	if _world.get_well() != null and WellRules.is_spent(run, _world.get_well().well_id):
		_world.mark_well_spent()
	_set_state(State.EXPLORING)
	if not is_prologue() and not resuming:
		SaveGame.save_now(&"room")


func _on_door_entered(slot: int) -> void:
	# Doors only fire while exploring (the world polls them only then).
	if _state != State.EXPLORING or slot < 0 or slot >= _next_nodes.size():
		return
	var target: StringName = _next_nodes[slot].id
	if instant or is_prologue():
		if run.enter_node(target):
			_load_node(run.get_current_node())
			_announce_room()
		return
	# The map travel: the map covers the old room, the new room loads behind it while the token walks there.
	# The run enters the node only once the map covers the screen, so a save during the trip sees a whole room.
	_set_state(State.TRAVEL)
	await _map_travel.cover(run)
	if _state != State.TRAVEL:
		return # abandoned during the trip
	if not run.enter_node(target):
		await _map_travel.uncover()
		_set_state(State.EXPLORING)
		return
	_load_node(run.get_current_node())
	if _state != State.EXPLORING:
		_map_travel.stop()
		return # the room could not be built: the run ended
	_set_state(State.TRAVEL)
	await _map_travel.travel(run)
	if _state != State.TRAVEL:
		return
	await _map_travel.uncover()
	if _state != State.TRAVEL:
		return
	_set_state(State.EXPLORING)
	await _announce_room()
	if _state == State.EXPLORING and not run.ended and _pending_offers() > 0:
		# Debug "+10 bones" / "+1 level" used during the trip: the levels' offers open now.
		_set_state(State.FIGHT_INTRO)
		_start_level_offers(false)


## A press, or what lay in the tall grass, was granted (at once, or when its reaction ended: then its icons, the Lucky
## Basket's bonus included, fly from [param source] into the bag and the bag's count waits for them).
func _on_gathered(bundle: Dictionary[StringName, int], source: Node3D, animated: bool) -> void:
	var with_bonus: Dictionary[StringName, int] = run.with_gather_bonus(bundle)
	var units: int = 0
	for id: StringName in with_bonus:
		units += with_bonus[id]
	var fly: bool = animated and source != null and _hud.visible
	if fly:
		_hud.hold_ingredients(units)
	GameState.add_ingredients(with_bonus)
	run.record_drops(with_bonus)
	_hud.show_run(run)
	if fly:
		var lookup: Dictionary[StringName, IngredientData] = {}
		if source is GatheringSpot:
			for part: IngredientAmount in (source as GatheringSpot).yields:
				if part != null and part.ingredient != null:
					lookup[part.ingredient.id] = part.ingredient
		elif source is HiddenIngredient:
			var found: IngredientData = (source as HiddenIngredient).ingredient
			lookup[found.id] = found
		_gather_flight.fly(with_bonus, lookup, _world.gather_screen_point(source), _hud.get_bag_target())
#endregion


#region First-time ingredient reveal
## An ingredient was found for the first time in this save: its reveal waits until the witch is exploring again and the
## gathered icons have landed (after a fight: its lines, bones and offers). Not in the instant test mode.
func _on_ingredient_discovered(id: StringName) -> void:
	if instant or _abandoned:
		return
	var ingredient: IngredientData = RecipeDiscovery.ingredient(id)
	if ingredient != null and not _discoveries.has(ingredient):
		_discoveries.append(ingredient)


## True while discovered ingredients wait for their reveal, or one plays.
func has_pending_discoveries() -> bool:
	return not _discoveries.is_empty() or _state == State.DISCOVERY


## Plays the waiting reveals one at a time; the room is paused meanwhile (the witch stands still, enemies wait).
func _play_discoveries() -> void:
	_set_state(State.DISCOVERY)
	while not _discoveries.is_empty():
		_revealing = _discoveries.pop_front()
		await _ingredient_reveal.play(_revealing)
		_revealing = null
		if not is_inside_tree() or _abandoned or _state != State.DISCOVERY:
			return
	_set_state(State.EXPLORING)
#endregion


#region Overview map
## Opens or closes the overview map. It opens only while exploring (SDD 13).
## Returns true when it toggled.
func toggle_overview() -> bool:
	if _state == State.MAP:
		_set_state(State.EXPLORING)
		return true
	if _state != State.EXPLORING or _deck_overlay.visible or is_prologue():
		return false
	_set_state(State.MAP)
	_overview.open(run)
	return true


## The map asked to be closed (touch: a tap or its close button).
func _close_overview() -> void:
	if _state == State.MAP:
		toggle_overview()
#endregion


#region Inventory
## Opens or closes the inventory (everything owned, this run's gains marked). Like the
## map it opens only while exploring, and exploring pauses while it is open.
## Returns true when it toggled.
func toggle_inventory() -> bool:
	if _state == State.INVENTORY:
		_inventory.close()
		return true
	if _state != State.EXPLORING or _deck_overlay.visible or is_prologue():
		return false
	var substance_id: StringName = settings.substance.id if settings != null and settings.substance != null else &""
	_inventory.set_run_gains(run.gains_by_ingredient(substance_id))
	_inventory.set_run_bones(run.bones)
	_set_state(State.INVENTORY)
	_inventory.open()
	return true


## The view's Close button, `I` or Esc.
func _on_inventory_closed() -> void:
	if _state == State.INVENTORY:
		_set_state(State.EXPLORING)
#endregion


#region Fights
func _on_encounter_triggered(enemy: WorldEnemy) -> void:
	if _state != State.EXPLORING:
		# Cannot fight now: undo the fight the world just began.
		_world.finish_fight(enemy, false)
		return
	_fight_enemy = enemy
	_set_state(State.FIGHT_INTRO)
	_start_prologue_music()
	_start_fight_music(enemy)
	await _open_fight(enemy)


## The witch pressed "Go home" and it is a trap: the boss floats up out of the pentagram, the view shakes as his music
## starts, and his fight opens like any other. Nothing of it is saved before the fight itself is.
func _summon_boss() -> void:
	var boss: WorldEnemy = _world.begin_summon()
	if boss == null:
		return
	_fight_enemy = boss
	_set_state(State.SUMMON)
	await _world.play_summon(boss, instant)
	if not is_inside_tree() or _state != State.SUMMON:
		return
	_start_fight_music(boss)
	if not instant:
		await _world.shake_for_summon()
		if not is_inside_tree() or _state != State.SUMMON:
			return
	_set_state(State.FIGHT_INTRO)
	await _open_fight(boss)


## Frames [param enemy], tells its beats, shows the banner and starts the combat.
func _open_fight(enemy: WorldEnemy) -> void:
	await _world.frame_fight(enemy, 0.0 if instant else fight_glide_seconds)
	if not is_inside_tree() or _prologue_ending:
		return
	# Encounter intros, the prologue's ambush line...
	if not await _tell(StoryTriggers.FIGHT_STARTING, enemy.encounter):
		return
	_set_state(State.FIGHT_INTRO)
	if not instant and fight_banner_seconds > 0.0:
		await _show_fight_banner()
		if not is_inside_tree() or _prologue_ending:
			return
	_start_combat(enemy)


func _show_fight_banner() -> void:
	_fight_banner.visible = true
	_fight_banner.modulate.a = 0.0
	_fight_banner.pivot_offset = _fight_banner.size * 0.5
	_fight_banner.scale = Vector2(1.6, 1.6)
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(_fight_banner, ^"modulate:a", 1.0, fight_banner_seconds * 0.25)
	tween.tween_property(_fight_banner, ^"scale", Vector2.ONE, fight_banner_seconds * 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(fight_banner_seconds * 0.45)
	tween.chain().tween_property(_fight_banner, ^"modulate:a", 0.0, fight_banner_seconds * 0.3)
	await tween.finished
	_fight_banner.visible = false


func is_fight_banner_visible() -> bool:
	return _fight_banner.visible


## [param forced_seed] >= 0 resumes a saved fight: that seed, no new checkpoint and no save (the file holds them).
func _start_combat(enemy: WorldEnemy, forced_seed: int = -1) -> void:
	var request := CombatRequest.new()
	request.encounter = enemy.encounter
	request.deck = run.deck.duplicate()
	request.health = run.health
	request.max_health = run.max_health
	request.witch_passives = run.witch_passives()
	# Seeded from the run, so a seeded run replays the same fights.
	var fight_seed: int = forced_seed if forced_seed >= 0 else run.rng.randi()
	request.rng_seed = fight_seed
	if forced_seed < 0:
		if not is_prologue():
			# After the seed draw: a resume must not draw again. Saves write this until the fight is settled.
			_fight_checkpoint = RunSave.checkpoint(run, _world.snapshot_state(), enemy.get_enemy_id(), fight_seed)
		SaveGame.save_now(&"fight_start")
	var payload: Dictionary = {
		SceneRouter.KEY_COMBAT_REQUEST: request,
		_COMBAT_KEY_STAGE: _world.make_combat_stage(enemy),
		_COMBAT_KEY_INSTANT: instant,
		_COMBAT_KEY_AUTO_RETURN: false,
		# Combat announces sequence_linked with it (Obi's sequence tip is a beat).
		_COMBAT_KEY_STORY_CONTEXT: story_context(enemy.encounter),
		# The Moonlight meter onboarding (once per save): shown, hidden or revealed in this fight.
		MoonlightOnboarding.KEY_METER: MoonlightOnboarding.meter_mode(run.deck, is_prologue()),
	}
	if _combat_settings != null:
		payload[KEY_COMBAT_SETTINGS] = _combat_settings
	_combat = SceneRouter.instantiate(&"combat", payload)
	if _combat == null:
		_on_combat_finished(null)
		return
	_combat.connect(&"combat_finished", _on_combat_finished, CONNECT_ONE_SHOT)
	_combat.connect(&"witch_fell", _fade_prologue_music)
	if not is_prologue():
		_combat.connect(&"fight_lost", _settle_loss)
	_set_state(State.COMBAT)
	_combat_slot.add_child(_combat)


func _on_combat_finished(result: CombatResult) -> void:
	if is_instance_valid(_combat):
		_combat.queue_free()
	_combat = null
	if _prologue_ending:
		return
	var enemy: WorldEnemy = _fight_enemy
	# A "win" at 0 health is a double knock-out: treat it as a loss.
	var won: bool = result != null and result.won and result.health > 0
	# Where the group stood on screen, before it vanishes: the bones fly out of there.
	var bone_points: Array[Vector2] = _world.screen_points_of(enemy) if won else ([] as Array[Vector2])
	# Where the group stood in the room: a beat's prop (Obi's freed friend) appears there.
	var fell_at: Vector3 = enemy.global_position
	_world.finish_fight(enemy, won)
	if is_prologue():
		# The prologue's only fight: no rewards, bones or substance. The host is done (HUD hidden) while its
		# closing beats play (lost: fade to black, the witch's line), then the flashback.
		_fight_enemy = null
		_fade_prologue_music()
		if await _tell(StoryTriggers.FIGHT_WON if won else StoryTriggers.FIGHT_LOST, enemy.encounter, State.ENDED):
			_play_flashback()
		return
	# Settled in one synchronous block, before any await: a save during the closing lines holds the result, so a
	# fight is never replayed after a win and a defeat is final.
	_fight_checkpoint = {}
	if not won:
		_music.fade_out()
		await _lose_run(enemy.encounter)
		return
	_follow_music() # a beaten boss is known before the loops could come back
	_music.end_fight()
	run.set_health_from_combat(result.health)
	if result.second_wind_used:
		run.spend_second_wind()
	var healed: bool = run.heal_after_won_fight() > 0
	var substance: int = substance_for(enemy)
	if substance > 0:
		if settings != null and settings.substance != null:
			GameState.add_ingredient(settings.substance.id, substance)
		run.record_substance(substance)
	var bones: int = RunState.bones_for_encounter(enemy.encounter, settings.bones_per_enemy if settings != null else 0,
			run.bones_per_enemy_bonus())
	if bones > 0:
		run.add_bones(bones)
		_hud.hold_bones(bones)
	# A miniboss also owes one pick of rare cards (saved with the run, so a save during the closing lines keeps it).
	if enemy.role == RoomRules.Role.MINIBOSS:
		run.add_rare_offer()
	if healed or bones > 0:
		_hud.show_run(run)
	SaveGame.save_now(&"fight_end")
	var friend: FreedFriend = _stage_beat_prop(StoryTriggers.FIGHT_WON, enemy.encounter, fell_at)
	if friend != null:
		# Hops in before the lines start; the input stays off meanwhile.
		_set_state(State.DIALOGUE)
		await friend.appear()
		if not is_inside_tree() or _abandoned:
			return
	if not await _tell(StoryTriggers.FIGHT_WON, enemy.encounter):
		return
	if friend != null:
		# Waves and hops away while the bones fly; it frees itself.
		friend.farewell()
	if bones > 0:
		_set_state(State.FIGHT_INTRO)
		await _bone_burst.fly(bone_points, bones, _hud.get_bones_target(), instant)
		if not is_inside_tree() or _abandoned:
			return
	_start_level_offers(true)


## Substance a win over [param enemy] drops: per enemy of its encounter (spawned ones are not in it) by its role
## ([IngredientDrops]); a guard of a room with a recipe supply (the first room) pays at least the Substance that recipe
## needs, so a first Plain Bun is always possible.
func substance_for(enemy: WorldEnemy) -> int:
	if enemy == null:
		return 0
	var drops: IngredientDropSettings = settings.drops() if settings != null else IngredientDropSettings.load_default()
	var substance: int = IngredientDrops.substance_for(drops, enemy.role,
			enemy.encounter.enemies.size() if enemy.encounter != null else 0)
	if enemy.role == RoomRules.Role.GUARD and _world != null:
		substance = maxi(substance, _world.get_supply_substance())
	return substance


## Card offers owed: one per Obi level gained, then one rare pick per miniboss beaten.
func _pending_offers() -> int:
	if run == null:
		return 0
	return (run.pending_level_offers(settings) if settings != null else 0) + run.rare_offers_pending


## Every Obi level gained and not yet rewarded gives one card offer, one after another. The crystal ball opens
## at once ("LEVEL UP!" is written inside it). [param after_fight]: the camera is released after the last offer (else the witch explores).
func _start_level_offers(after_fight: bool) -> void:
	_offers_after_fight = after_fight
	if _pending_offers() > 0:
		_hud.show_run(run)
	_next_level_offer()


## Debug menu: the rarity of each slot of the level-up offers from now on (see [method RewardGenerator.generate_offer]).
## Not saved; empty = the normal rolls.
var forced_rarities: Array[int] = []
## The seed of the stitched room on screen, -1 in a hand-made room (see [RoomBuilder]).
var _skip_to_generated: bool = false
var _skip_to_level: int = 0
var _room_seed: int = -1
## A seed the debug menu asked for: the next room load builds from exactly it.
var _room_seed_override: int = -1


## Shows the next pending level's offer, or ends the offers.
func _next_level_offer() -> void:
	while _pending_offers() > 0:
		var offer: Array[CardData] = _make_offer()
		if offer.is_empty():
			_mark_offered()
			continue
		# Counted as offered once chosen or skipped, so a save while it is on screen keeps it.
		_offer_on_screen = offer
		_level_reveal.set_headline(RARE_HEADLINE if _offer_rare else LEVEL_HEADLINE)
		_set_state(State.REWARD)
		_level_reveal.play(offer, _rerolls_shown(), instant, not _offer_forced())
		return
	_level_reveal.close(instant)
	_offer_rare = false
	if _offers_after_fight:
		_after_reward()
	else:
		_set_state(State.EXPLORING)


## A 3-card offer in the order it is revealed (ascending rarity): the level offers first, whose rarity follows the current
## node's depth, then the miniboss's rare picks (every card rare).
func _make_offer() -> Array[CardData]:
	var node: MapNodeData = run.get_current_node()
	var depth: int = node.level if node != null else 1
	var level_offers: int = run.pending_level_offers(settings) if settings != null else 0
	_offer_rare = level_offers <= 0 and run.rare_offers_pending > 0
	if _offer_rare:
		if run.map.reward_pool == null:
			return []
		var size: int = run.map.reward_pool.offer_size
		var rares: Array[int] = []
		rares.resize(size)
		rares.fill(CardData.Rarity.RARE)
		return LevelRevealPlan.sorted(RewardGenerator.new(run.map.reward_pool, run.deck).generate_offer(depth, run.rng, -1, rares))
	if _offer_forced():
		return LevelRevealPlan.sorted(MoonlightOnboarding.fixed_offer())
	if run.map.reward_pool == null:
		return []
	return LevelRevealPlan.sorted(RewardGenerator.new(run.map.reward_pool, run.deck).generate_offer(depth, run.rng, -1,
			forced_rarities, run.rarity_pity))


## Whether the offer now due is the fixed first one of the Moonlight onboarding: no Skip, no Reroll. Empty list
## (every card inactive): the normal offer.
func _offer_forced() -> bool:
	return not _offer_rare and MoonlightOnboarding.fixed_offer_due(run.levels_offered) and not MoonlightOnboarding.fixed_offer().is_empty()


## Rerolls left for the Reroll button of the run's Keen Eye (-1 hides it: the run has no such star).
func _rerolls_shown() -> int:
	return run.rerolls_left() if run.has_rerolls() else -1


## Keen Eye: a free reroll swaps the offer on screen for a new one of the same depth.
func _on_reward_rerolled() -> void:
	if _offer_on_screen.is_empty() or _offer_forced() or not run.use_reroll():
		return
	var offer: Array[CardData] = _make_offer()
	if offer.is_empty():
		return
	_offer_on_screen = offer
	_level_reveal.redeal(offer, _rerolls_shown(), instant, not _offer_forced())
	SaveGame.save_soon(&"reroll")


func _on_reward_chosen(card: CardData) -> void:
	var offer: Array[CardData] = _offer_on_screen
	_offer_on_screen = []
	_mark_offered(offer)
	run.add_card(card)
	_next_level_offer()


func _on_reward_skipped() -> void:
	var offer: Array[CardData] = _offer_on_screen
	_offer_on_screen = []
	_mark_offered(offer)
	_next_level_offer()


## The offer on screen (or an empty one) is settled: its level or its rare pick is no longer owed. A level offer's
## [param offer] feeds the rarity pity, unless it was the forced Moonlight first offer (a rare pick never does).
func _mark_offered(offer: Array[CardData] = []) -> void:
	if _offer_rare:
		run.mark_rare_offered()
	else:
		var counted: Array[CardData] = []
		if not _offer_forced():
			counted = offer
		run.mark_level_offered(counted)


func _after_reward() -> void:
	_fight_enemy = null
	_set_state(State.FIGHT_INTRO)
	await _world.release_camera(0.0 if instant else release_seconds)
	if not is_inside_tree() or _state != State.FIGHT_INTRO:
		return
	_set_state(State.EXPLORING)
#endregion


#region Perks
func _on_centrepiece_used(_kind: MapNodeData.Kind) -> void:
	open_perk()


## Opens the current perk room's overlay (one use per visit). Returns it, or null when
## it cannot open (not exploring, not a perk room, or already used here).
func open_perk() -> PerkScene:
	var node: MapNodeData = run.get_current_node()
	if _state != State.EXPLORING or node == null or not node.is_perk() or run.is_perk_used(node.id):
		return null
	var scene: PackedScene = _perk_scene_for(node.kind)
	if scene == null:
		return null
	_perk = scene.instantiate() as PerkScene
	_perk.setup_run(run)
	_perk.story_context = story_context()
	_perk.finished.connect(_on_perk_finished, CONNECT_ONE_SHOT)
	_set_state(State.PERK)
	_perk_slot.add_child(_perk)
	return _perk


func _perk_scene_for(kind: MapNodeData.Kind) -> PackedScene:
	match kind:
		MapNodeData.Kind.CAMPFIRE:
			return campfire_overlay
		MapNodeData.Kind.CAULDRON:
			return cauldron_overlay
		MapNodeData.Kind.ALTAR:
			return altar_overlay
		MapNodeData.Kind.SHOP:
			return shop_overlay
	return null


func _on_perk_finished() -> void:
	if is_instance_valid(_perk):
		_perk.queue_free()
	_perk = null
	if run.is_perk_used(run.current_node_id):
		_world.mark_centrepiece_spent()
	_set_state(State.EXPLORING)
#endregion


#region Walk-in finds
## Obi has a line about each kind of find, the first time she comes to one.
func _on_find_approached(kind: StringName) -> void:
	if _state != State.EXPLORING or is_prologue():
		return
	if not await _tell(StoryTriggers.FIND_APPROACHED, null, State.DIALOGUE, {StoryTriggers.FIND: kind}):
		return
	if _state == State.DIALOGUE:
		_set_state(State.EXPLORING)
#endregion


#region Sacrificial well
func _on_well_approached(well: SacrificialWell) -> void:
	if _state != State.EXPLORING or is_prologue() or well_settings == null:
		return
	_well = well
	_set_state(State.WELL)
	var spent: bool = WellRules.is_spent(run, well.well_id)
	var mood: StringName = StoryTriggers.WELL_SPENT if spent else StoryTriggers.WELL_READY
	if not await _tell(StoryTriggers.WELL_APPROACHED, null, State.WELL, {StoryTriggers.WELL_STATE: mood}):
		return
	if spent:
		_end_well()
		return
	var price: int = WellRules.price(run, well_settings)
	var can_pay: bool = run.can_afford(price)
	if not can_pay:
		if not await _tell(StoryTriggers.WELL_ANSWERED, null, State.WELL, {StoryTriggers.WELL_REPLY: StoryTriggers.REPLY_POOR}):
			return
	_set_state(State.WELL)
	_well_panel.open(price, can_pay)


func _on_well_feed() -> void:
	if _state != State.WELL or _well == null:
		return
	_well_panel.close()
	var result: Dictionary = WellRules.feed(run, _well.well_id, well_settings)
	match result["outcome"]:
		WellRules.Outcome.FULL_HEALTH:
			if not await _tell(StoryTriggers.WELL_ANSWERED, null, State.WELL, {StoryTriggers.WELL_REPLY: StoryTriggers.REPLY_CHARITY}):
				return
		WellRules.Outcome.FED:
			var healed: int = int(result["healed"])
			_hud.hold_health(healed)
			_hud.show_run(run)
			if not await _tell(StoryTriggers.WELL_ANSWERED, null, State.WELL, {StoryTriggers.WELL_REPLY: StoryTriggers.REPLY_FED}):
				return
			_set_state(State.WELL)
			await _blood_drops.fly(_world.well_screen_point(), healed, _hud.get_health_target(), instant)
			if not is_inside_tree() or _abandoned:
				return
			_world.mark_well_spent()
	_end_well()


func _on_well_leave() -> void:
	if _state != State.WELL:
		return
	_end_well()


func _end_well() -> void:
	_well_panel.close()
	_well = null
	_set_state(State.EXPLORING)


## Approaches the room's well (tests): as if the witch pressed interact in reach.
func approach_well() -> bool:
	return _world.approach_well()


func is_well_open() -> bool:
	return _state == State.WELL
#endregion


#region Run end
func _on_pentagram_used() -> void:
	var node: MapNodeData = run.get_current_node()
	if _state != State.EXPLORING or node == null or not node.is_final:
		return
	if _world.is_boss_waiting():
		_summon_boss()
		return
	_end_run(true)
	# Won and recorded: nothing is left to abandon.
	GameMenu.remove_scene_action(abandon_text)
	_show_summary(won_title)


## The small pentagram where she arrived: nothing happens before she says yes. A save meanwhile holds the run as it is.
func _on_way_home_used() -> void:
	if _state != State.EXPLORING or is_prologue():
		return
	_set_state(State.ASK_HOME)
	_way_home_panel.ask(way_home_note)


func _on_way_home_declined() -> void:
	if _state == State.ASK_HOME:
		_set_state(State.EXPLORING)


## She said yes: the run ends, not won and not lost, and everything gathered and won is kept (it is in [GameState] already).
## No story moment is announced: nothing was lost and nobody was beaten.
func _go_home() -> void:
	if _state != State.ASK_HOME:
		return
	if not _discoveries.is_empty():
		# The press granted something new that was still on its way to the bag: it is shown first.
		await _play_discoveries()
		if not is_inside_tree() or _state != State.EXPLORING:
			return
	_end_run(false)
	GameMenu.remove_scene_action(abandon_text)
	_show_summary(way_home_title)
	# From here Continue leads to the bakery.
	SaveGame.save_now(&"way_home")


func get_way_home_panel() -> ConfirmPanel:
	return _way_home_panel


func _show_summary(title: String) -> void:
	_summary_label.text = _summary_text(title)
	_fill_summary_icons()
	_set_state(State.SUMMARY)


func _summary_text(title: String) -> String:
	var lines: PackedStringArray = [title, "", "Brought home:"]
	if run.gained.is_empty() and run.substance_gained <= 0:
		lines.append("  nothing this time")
	if run.bones_gained > 0:
		lines.append("")
		lines.append("Bones earned: %d (they stay in the abyss)" % run.bones_gained)
	return "\n".join(lines)


## Fills the brought-home row: one icon with an "xN" badge per ingredient (names are the icons' tooltips).
func _fill_summary_icons() -> void:
	for child: Node in _summary_icons.get_children():
		_summary_icons.remove_child(child)
		child.queue_free()
	var totals: Dictionary[StringName, int] = run.gained.duplicate()
	if run.substance_gained > 0 and settings != null and settings.substance != null:
		totals[settings.substance.id] = totals.get(settings.substance.id, 0) + run.substance_gained
	for ingredient: IngredientData in SUMMARY_BOOK.ingredients:
		if totals.get(ingredient.id, 0) > 0:
			var icon: ItemIcon = SUMMARY_ICON.instantiate()
			icon.icon_size = ItemIcon.IconSize.MEDIUM
			icon.set_item(ingredient, totals[ingredient.id])
			_summary_icons.add_child(icon)


## Leaves the summary for the bakery.
func return_to_bakery() -> void:
	if _state != State.SUMMARY:
		return
	_set_state(State.ENDED)
	SceneRouter.goto(bakery_scene_id)


## Ends the run as if it had never happened and goes home, from any state (exploring, the map, the inventory, a
## dialogue, mid-fight, a reward or a perk): the open overlays close and GameState is again what it was before the run,
## today's expedition included ([RunUndo]; only lines that were heard stay heard). No Obi line here: the first time he
## speaks at home, beat_bakery_after_abandon. GameMenu's "Abandon run" action calls it after asking. Not in the prologue,
## nor once the run has ended or is lost.
func abandon() -> bool:
	if is_prologue() or _state == State.ENDED or _fight_lost:
		return false
	if _state == State.SUMMARY:
		# The run is over and recorded: leaving now is just going home.
		return_to_bakery()
		return true
	_abandoned = true
	_set_state(State.ENDED)
	StoryDirector.cancel()
	if is_instance_valid(_combat):
		if _combat.is_connected(&"combat_finished", _on_combat_finished):
			_combat.disconnect(&"combat_finished", _on_combat_finished)
		_combat.queue_free()
	_combat = null
	if is_instance_valid(_perk):
		if _perk.finished.is_connected(_on_perk_finished):
			_perk.finished.disconnect(_on_perk_finished)
		_perk.queue_free()
	_perk = null
	_fight_enemy = null
	_level_reveal.cancel()
	_well_panel.close()
	_fight_banner.visible = false
	if _world != null:
		_world.end_fight_staging(true)
	# First the end of the run (it grants what is still flying to the bag), then everything is taken back.
	_end_run(false)
	var problem: String = RunUndo.restore(_before_run, GameState)
	if not problem.is_empty():
		push_error("DungeonRun: the state before the run cannot be restored (%s)" % problem)
	# Not awaited: its beats only set flags, which are set when fire() returns; the bakery says the line.
	StoryDirector.fire(StoryTriggers.RUN_ABANDONED, story_context())
	SceneRouter.goto(bakery_scene_id)
	return true


func _end_run(did_win: bool) -> void:
	_world.flush_gathering()
	_fight_checkpoint = {}
	_offer_on_screen = []
	if run.finish(did_win):
		EventBus.run_ended.emit(did_win)
#endregion


func _set_state(state: State) -> void:
	_state = state
	_world.set_exploring(state == State.EXPLORING)
	_overview.visible = state == State.MAP
	if state == State.ENDED or state == State.SUMMARY:
		_map_travel.stop()
		_ingredient_reveal.hide()
	if state != State.INVENTORY:
		_inventory.visible = false
	if state == State.MAP:
		_overview.show_run(run)
	_summary_overlay.visible = state == State.SUMMARY
	if state != State.WELL:
		_well_panel.close()
	if state != State.ASK_HOME:
		_way_home_panel.hide()
	# Combat and perk overlays have their own UI; elsewhere the HUD shows the run.
	_hud.visible = state != State.COMBAT and state != State.PERK and state != State.SUMMARY and state != State.ENDED \
		and state != State.TRAVEL
	_hud.set_exploring(state == State.EXPLORING)
	if state != State.EXPLORING:
		_deck_overlay.visible = false
	_hud.show_run(run)


#region Prologue
## The witch and Obi fall into the room, the arrival dialogue plays, then the witch walks; the room's
## enemies stay hidden until she comes near (the guard's ambush starts the fight).
func _play_prologue_arrival() -> void:
	for enemy: WorldEnemy in _world.get_enemies():
		_world.set_ambush(enemy, prologue.ambush_radius, 0.0 if instant else prologue.ambush_pop_seconds)
	_set_state(State.DIALOGUE)
	await _world.play_fall_in(prologue.fall_height, 0.0 if instant else prologue.fall_seconds)
	if not is_inside_tree() or _prologue_ending:
		return
	if not await _tell(StoryTriggers.ROOM_ENTERED):
		return
	_set_state(State.EXPLORING)


## The fight music starts with the ambush.
func _start_prologue_music() -> void:
	if not is_prologue() or prologue.combat_music == null:
		return
	_fight_music.stream = prologue.combat_music
	_fight_music.volume_db = prologue.combat_music_db
	_fight_music.play()


## Fades the fight music out: on the hit that kills the witch, else when the fight ends or is skipped. Runs once.
func _fade_prologue_music() -> void:
	if not _fight_music.playing or _music_fading:
		return
	_music_fading = true
	var tween: Tween = create_tween()
	tween.tween_property(_fight_music, ^"volume_linear", 0.0, prologue.combat_music_fade_seconds)
	tween.tween_callback(_fight_music.stop)


## Skip button: cancels the story, drops a running fight and goes straight to the flashback.
func skip_prologue() -> void:
	if not is_prologue() or _prologue_ending:
		return
	if is_instance_valid(_combat):
		if _combat.is_connected(&"combat_finished", _on_combat_finished):
			_combat.disconnect(&"combat_finished", _on_combat_finished)
		_combat.queue_free()
	_combat = null
	_play_flashback()


## Fades to black, shows the flashback text, holds, then routes to the prologue's next scene. Runs once.
func _play_flashback() -> void:
	if _prologue_ending:
		return
	_prologue_ending = true
	_fade_prologue_music()
	_set_state(State.ENDED)
	StoryDirector.cancel()
	_prologue_skip_button.visible = false
	_flashback_label.text = prologue.flashback_text
	_flashback.visible = true
	if instant:
		_flashback_black.modulate.a = 1.0
		_flashback_label.modulate.a = 1.0
	else:
		# Already black after a defeat (the defeat beat's fade): only the text fades in.
		_flashback_black.modulate.a = 1.0 if StoryDirector.is_faded_to_black() else 0.0
		_flashback_label.modulate.a = 0.0
		var tween: Tween = create_tween()
		if _flashback_black.modulate.a < 1.0:
			tween.tween_property(_flashback_black, ^"modulate:a", 1.0, prologue.fade_seconds)
		tween.tween_property(_flashback_label, ^"modulate:a", 1.0, prologue.fade_seconds)
		tween.tween_interval(prologue.flashback_hold_seconds)
		await tween.finished
		if not is_inside_tree():
			return
	SceneRouter.goto(prologue.next_scene_id)
#endregion


func _toggle_deck_overlay(show_it: bool) -> void:
	if show_it and _state != State.EXPLORING:
		return
	if show_it:
		_deck_picker.set_cards(run.deck)
	_deck_overlay.visible = show_it
	_world.set_exploring(_state == State.EXPLORING and not show_it)
