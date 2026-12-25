class_name StoryBeat
extends Resource
## One story beat (designer guide `data/story/README.md`): when [member trigger] fires and every condition holds,
## the [code]StoryDirector[/code] plays [member actions] in order. Save one `.tres` per beat in `data/story`.
##
## Selection ([BeatSelector]): beats with an empty [member slot] are additive and all play (higher
## [member priority] first). Beats sharing a slot compete and exactly one plays: the highest priority, then the
## most conditions (the most specific wins, so a beat with a condition overrides a no-condition default), then
## the id. A once-only beat is skipped once its record is set; the record is set when the beat STARTS, so a
## skipped or interrupted beat does not replay. Shared Resource: never changed at runtime.

## How often a beat may play.
enum OnceScope {
	NONE, ## Every time it matches.
	RUN, ## Once per dungeon run (the record is cleared when a run starts).
	SAVE, ## Once per game: the record is the story flag [member once_flag] in GameState (saved with the game).
}

## [member stage_prop]: Obi's freed friend, hopping in where the monster fell on `fight_won` (the dungeon host stages it).
const PROP_OBI_FRIEND := &"obi_friend"

## Unique id (by convention the file name), used for ordering, logs, events and the default once flag.
@export var id: StringName = &""
## The trigger it answers, one of [constant StoryTriggers.ALL] (e.g. &"fight_lost").
@export var trigger: StringName = &""
## All must hold for the beat to play. Their count is the beat's specificity.
@export var conditions: Array[BeatCondition] = []
## Higher plays first among additive beats, and wins a slot before specificity is compared.
@export var priority: int = 0
## Exclusive group: of the matching beats in one slot only one plays. Empty = additive (always plays).
@export var slot: StringName = &""
## How often it may play.
@export var once: OnceScope = OnceScope.NONE
## [constant OnceScope.SAVE]: the story flag recording that it played. Empty = "<id>_seen". Set it to keep an
## existing flag name (saved games keep working).
@export var once_flag: StringName = &""
## Optional context key: the once record is kept per value of this key (e.g. &"node_id": once per shop node).
@export var once_per: StringName = &""
## A prop the host stages in the world while the beat plays (see [constant PROP_OBI_FRIEND]); empty = none. A host that
## does not know the prop, or has nowhere to put it, plays the beat without it.
@export var stage_prop: StringName = &""
## What it does, in order.
@export var actions: Array[BeatAction] = []

@export_group("Onboarding")
## The mechanics it teaches, ids of the onboarding catalogue (`data/onboarding/catalogue.tres`). A beat either
## teaches (at least one id) or is [member story_only]; `test_onboarding_catalogue` refuses a beat with neither.
## When a tagged mechanic changes, the lines change with it (CLAUDE.md "Onboarding follows mechanics").
@export var teaches: Array[StringName] = []
## True for a pure story beat that teaches no rule (the prologue, Obi's freed friend, a defeat line).
@export var story_only: bool = false


## The SAVE-scope story flag: [member once_flag], or "<id>_seen" when empty.
func get_once_flag() -> StringName:
	if once_flag != &"":
		return once_flag
	return StringName(String(id) + "_seen")


## Specificity: the number of conditions.
func specificity() -> int:
	return conditions.size()


## True when none of its actions waits or shows anything ([method BeatAction.is_immediate]).
func is_immediate() -> bool:
	return actions.all(func(action: BeatAction) -> bool: return action == null or action.is_immediate())


## Every timeline its actions play (data checks, tests).
func timelines() -> Array[StringName]:
	var out: Array[StringName] = []
	for action: BeatAction in actions:
		if action is PlayTimelineAction and (action as PlayTimelineAction).timeline != &"":
			out.append((action as PlayTimelineAction).timeline)
	return out
