class_name StoryTriggers
extends RefCounted
## The fixed list of story trigger ids and the context keys hosts pass with them (ADR
## `story-beats-selected-from-data-by-a-story-director`, designer guide `data/story/README.md`).
##
## Gameplay code never names a timeline: at one of these moments it calls
## [code]await StoryDirector.fire(StoryTriggers.X, context)[/code] and the [StoryDirector] plays whatever
## [StoryBeat]s in `data/story` match. Keep the list short and coarse; every trigger is documented with the
## host that fires it and the context keys it carries. A beat whose trigger is not in [constant ALL] is a data
## error (the data test checks it).

#region Triggers
## The dungeon host loaded a room and the witch can act in it (in the prologue: after the fall-in).
## Fired by DungeonRun. Context: run_mode, node_id, way_home.
const ROOM_ENTERED := &"room_entered"
## The camera has framed a fight, before the "Fight!" banner. Fired by DungeonRun for every fight.
## Context: run_mode, node_id, encounter.
const FIGHT_STARTING := &"fight_starting"
## The witch lost a fight (or a double knock-out), before the run ends. Fired by DungeonRun.
## Context: run_mode, node_id, encounter.
const FIGHT_LOST := &"fight_lost"
## The witch won a fight, before bones and rewards. Fired by DungeonRun. Context: run_mode, node_id, encounter.
const FIGHT_WON := &"fight_won"
## The player abandoned a run (the pause menu asks first), right before going home; never the prologue nor a run
## already won. Fired by DungeonRun without waiting, so its beats only set flags ([method BeatAction.is_immediate]) and
## what is said about it is said at home. Context: run_mode, node_id.
const RUN_ABANDONED := &"run_abandoned"
## A lost run is over and she picks what to carry home (every time the screen opens, Continue included; not when nothing
## was gathered). Fired by BringHomeScreen. Context: touch.
const BRING_HOME_OPENED := &"bring_home_opened"
## A play linked a card to the previous one (the sequence grew), after its playback. Fired by the combat scene
## only when its payload carries a story context ([code]CombatScene.KEY_STORY_CONTEXT[/code]).
## Context: the host's story context (run_mode, node_id, encounter).
const SEQUENCE_LINKED := &"sequence_linked"
## The Moonlight meter has grown into view in a dungeon fight (once per save, after the opening hand). Fired by the
## combat scene only when its payload carries a story context. Context: the host's story context.
const MOONLIGHT_REVEALED := &"moonlight_revealed"
## A play locked Moonlight (a paid Spend card or a paid Moon-phase link; an unpaid one never), after its playback and
## after [constant SEQUENCE_LINKED] when the same play also linked. Fired by the combat scene only when its payload
## carries a story context and the meter is shown. Context: the host's story context.
const MOONLIGHT_SPENT := &"moonlight_spent"
## An enemy swallowed the familiar (the Abyss Devourer's phase two), after the enemy turn's playback. Until it is free
## [constant SEQUENCE_LINKED] and [constant MOONLIGHT_SPENT] are not fired: it is not there to explain anything. Fired by
## the combat scene only when its payload carries a story context. Context: the host's story context.
const FAMILIAR_SWALLOWED := &"familiar_swallowed"
## The witch rested at a campfire (after the heal). Fired by the campfire perk. Context: run_mode, node_id.
const CAMPFIRE_RESTED := &"campfire_rested"
## The bone shop opened on a node. Fired by the shop perk. Context: run_mode, node_id.
const SHOP_OPENED := &"shop_opened"
## The bakery scene is ready (every visit). Fired by the bakery. Context: touch.
const BAKERY_ENTERED := &"bakery_entered"
## The table opened the night shift planning with an empty pantry (and the table not locked). Fired by the
## bakery. Context: touch.
const PLANNING_WITHOUT_INGREDIENTS := &"planning_without_ingredients"
## Pastry Time's title has gone, before the warm-up (every shift). Fired by Pastry Time. Context: touch.
const PASTRY_TIME_STARTED := &"pastry_time_started"

## The witch approached a sacrificial well (before its choice). Fired by DungeonRun.
## Context: run_mode, node_id, well_state ([constant WELL_READY] or [constant WELL_SPENT]).
const WELL_APPROACHED := &"well_approached"
## The sacrificial well answers: the witch cannot pay, offers bones at full health, or fed it. Fired by DungeonRun.
## Context: run_mode, node_id, well_reply ([constant REPLY_POOR], [constant REPLY_CHARITY], [constant REPLY_FED]).
const WELL_ANSWERED := &"well_answered"

## The witch came near a walk-in find while exploring (once per room). Fired by DungeonRun.
## Context: run_mode, node_id, find.
const FIND_APPROACHED := &"find_approached"

## Every trigger id. A beat's trigger must be one of these.
const ALL: Array[StringName] = [
	ROOM_ENTERED,
	FIGHT_STARTING,
	FIGHT_LOST,
	FIGHT_WON,
	RUN_ABANDONED,
	BRING_HOME_OPENED,
	SEQUENCE_LINKED,
	MOONLIGHT_REVEALED,
	MOONLIGHT_SPENT,
	FAMILIAR_SWALLOWED,
	CAMPFIRE_RESTED,
	SHOP_OPENED,
	BAKERY_ENTERED,
	PLANNING_WITHOUT_INGREDIENTS,
	PASTRY_TIME_STARTED,
	WELL_APPROACHED,
	WELL_ANSWERED,
	FIND_APPROACHED,
]
#endregion

#region Context keys
## StringName: [constant MODE_RUN] for a dungeon run, [constant MODE_PROLOGUE] for the New Game prologue.
const RUN_MODE := &"run_mode"
## StringName: the [EncounterData] file's basename, e.g. &"abyss_edge" (see [method encounter_id]).
const ENCOUNTER := &"encounter"
## StringName: the current map node id of the run.
const NODE_ID := &"node_id"
## bool: touch mode is on ([code]InputMode.is_touch()[/code]).
const TOUCH := &"touch"

## StringName: whether the approached well can still be fed ([constant WELL_READY], [constant WELL_SPENT]).
const WELL_STATE := &"well_state"
## StringName: the well's answer ([constant REPLY_POOR], [constant REPLY_CHARITY], [constant REPLY_FED]).
const WELL_REPLY := &"well_reply"

## StringName: the kind of the approached find ([member FindData.id]).
const FIND := &"find"

## bool: the small pentagram that takes the witch home lies where she arrived in this room.
const WAY_HOME := &"way_home"

## Every context key, for documentation and data checks.
const CONTEXT_KEYS: Array[StringName] = [RUN_MODE, ENCOUNTER, NODE_ID, TOUCH, WELL_STATE, WELL_REPLY, FIND, WAY_HOME]

## Values of [constant WELL_STATE].
const WELL_READY := &"ready"
const WELL_SPENT := &"spent"
## Values of [constant WELL_REPLY].
const REPLY_POOR := &"poor"
const REPLY_CHARITY := &"charity"
const REPLY_FED := &"fed"

## Values of [constant RUN_MODE].
const MODE_RUN := &"run"
const MODE_PROLOGUE := &"prologue"
#endregion


## The [constant ENCOUNTER] value of [param encounter]: its file's basename (&"" when it has no file).
static func encounter_id(encounter: Resource) -> StringName:
	if encounter == null or encounter.resource_path.is_empty():
		return &""
	return StringName(encounter.resource_path.get_file().get_basename())
