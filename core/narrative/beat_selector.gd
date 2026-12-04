class_name BeatSelector
extends RefCounted
## Picks the story beats a trigger plays (ADR `story-beats-selected-from-data-by-a-story-director`). Node-free and
## pure: it never changes the beats, the context or the facts ([method record_once] is the director's write).
##
## Rules, in order:
## 1. keep the beats whose trigger matches, whose conditions all hold and whose once record is not set;
## 2. every non-empty slot plays exactly one beat: the highest priority, then the most conditions
##    (specificity: a beat with a condition beats a no-condition default), then the smallest id;
## 3. additive beats (empty slot) all play.
## The result is ordered by priority (high first), then id; a slot's winner takes its place by its own priority.


## The beats [param trigger] plays with [param context], in play order.
static func select(trigger: StringName, context: Dictionary, beats: Array[StoryBeat], facts: StoryFacts) -> Array[StoryBeat]:
	var chosen: Array[StoryBeat] = []
	var slot_winners: Dictionary[StringName, StoryBeat] = {}
	for beat: StoryBeat in beats:
		if beat == null or beat.trigger != trigger or not is_eligible(beat, context, facts):
			continue
		if beat.slot == &"":
			chosen.append(beat)
		elif not slot_winners.has(beat.slot) or _wins_slot(beat, slot_winners[beat.slot]):
			slot_winners[beat.slot] = beat
	chosen.append_array(slot_winners.values())
	chosen.sort_custom(_plays_before)
	return chosen


## Conditions hold and the once record is not set.
static func is_eligible(beat: StoryBeat, context: Dictionary, facts: StoryFacts) -> bool:
	for condition: BeatCondition in beat.conditions:
		if condition != null and not condition.is_met(context, facts):
			return false
	return not is_spent(beat, context, facts)


## The beat is once-only and its record is set.
static func is_spent(beat: StoryBeat, context: Dictionary, facts: StoryFacts) -> bool:
	match beat.once:
		StoryBeat.OnceScope.SAVE:
			return facts.get_flag(once_key(beat, context))
		StoryBeat.OnceScope.RUN:
			return facts.has_run_record(once_key(beat, context))
	return false


## Sets the beat's once record (call when it starts). Does nothing for [constant StoryBeat.OnceScope.NONE].
static func record_once(beat: StoryBeat, context: Dictionary, facts: StoryFacts) -> void:
	match beat.once:
		StoryBeat.OnceScope.SAVE:
			facts.set_flag(once_key(beat, context))
		StoryBeat.OnceScope.RUN:
			facts.add_run_record(once_key(beat, context))


## The once record's key: SAVE the story flag ([method StoryBeat.get_once_flag]), RUN the beat id; with
## [member StoryBeat.once_per] the context value is appended ("<key>@<value>").
static func once_key(beat: StoryBeat, context: Dictionary) -> StringName:
	var key: String = String(beat.get_once_flag()) if beat.once == StoryBeat.OnceScope.SAVE else String(beat.id)
	if beat.once_per != &"":
		key += "@" + str(context.get(beat.once_per, ""))
	return StringName(key)


## [param a] wins a slot over [param b]: higher priority, then more conditions, then the smaller id.
static func _wins_slot(a: StoryBeat, b: StoryBeat) -> bool:
	if a.priority != b.priority:
		return a.priority > b.priority
	if a.specificity() != b.specificity():
		return a.specificity() > b.specificity()
	return String(a.id) < String(b.id)


static func _plays_before(a: StoryBeat, b: StoryBeat) -> bool:
	if a.priority != b.priority:
		return a.priority > b.priority
	return String(a.id) < String(b.id)
