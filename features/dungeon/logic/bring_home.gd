class_name BringHome
extends RefCounted
## What the witch carries home from a lost run (ADR `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`).
## Node-free; [BringHomeScreen] shows it. She picks up to [member limit] KINDS of ingredient, each in the full amount the
## run gathered; the rest of what the run gathered is lost. Substance is never at risk. What was in the pantry before the
## run is not in here at all, so it is safe, also when it is of the same kind.
##
## Saved shape (the scene's own data, see [method validate_resume]):
## [code]{"gathered": {ingredient id: units}, "kept": {ingredient id: units}}[/code]. The pick itself is not saved.

const KEY_GATHERED := "gathered"
const KEY_KEPT := "kept"

## Ingredient id -> units this run gathered, at risk.
var gathered: Dictionary[StringName, int] = {}
## Ingredient id -> units that come home whatever is picked (Substance).
var kept: Dictionary[StringName, int] = {}
## How many kinds she can carry ([member GameState.carry_home_kinds]).
var limit: int = 0
var _picked: Array[StringName] = []


## With no more kinds than she can carry, everything is picked already.
func _init(at_risk: Dictionary[StringName, int], always_kept: Dictionary[StringName, int], kinds: int) -> void:
	gathered = _positive(at_risk)
	kept = _positive(always_kept)
	limit = maxi(kinds, 0)
	if gathered.size() <= limit:
		_picked.assign(gathered.keys())


## What [param run] gathered as saved data: everything but [param substance_id] is at risk.
static func data_of(run: RunState, substance_id: StringName) -> Dictionary:
	var at_risk: Dictionary = {}
	var safe: Dictionary = {}
	var gains: Dictionary[StringName, int] = run.gains_by_ingredient(substance_id)
	for id: StringName in gains:
		if gains[id] > 0:
			(safe if id == substance_id else at_risk)[String(id)] = gains[id]
	return {KEY_GATHERED: at_risk, KEY_KEPT: safe}


## Whether there is anything to choose: a run that gathered nothing (or only Substance) just goes home.
static func has_choice(data: Dictionary) -> bool:
	return not (data.get(KEY_GATHERED, {}) as Dictionary).is_empty()


## The choice from [method data_of] data, fresh or read from a save; null when the data cannot be used.
static func from_data(data: Dictionary, kinds: int) -> BringHome:
	var r := SaveReader.new(data)
	var ids: Dictionary = GameStateCodec.known_ingredient_ids()
	var at_risk: Dictionary[StringName, int] = r.counts(KEY_GATHERED, ids)
	var safe: Dictionary[StringName, int] = r.counts(KEY_KEPT, ids)
	return BringHome.new(at_risk, safe, kinds) if r.error.is_empty() else null


## The hook [method SaveScenes.validate_resume] calls at launch: why the saved choice cannot be resumed, or "".
static func validate_resume(data: Dictionary) -> String:
	return "" if from_data(data, 0) != null else "the ingredients of the lost run are malformed"


func is_picked(id: StringName) -> bool:
	return _picked.has(id)


func picked_count() -> int:
	return _picked.size()


## Whether another kind can still be picked.
func can_pick_more() -> bool:
	return picks_left() > 0


## How many more kinds could be picked now: the free hands, or the kinds left if those are fewer.
func picks_left() -> int:
	return maxi(mini(limit, gathered.size()) - _picked.size(), 0)


## Picks or unpicks [param id]. False (nothing changed) for what is not at risk and for one kind too many.
func toggle(id: StringName) -> bool:
	if _picked.has(id):
		_picked.erase(id)
		return true
	if not gathered.has(id) or _picked.size() >= limit:
		return false
	_picked.append(id)
	return true


## Ingredient id -> units that stay behind with the picks as they are.
func lost() -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: StringName in gathered:
		if not _picked.has(id):
			out[id] = gathered[id]
	return out


## The bundle to take out of [param pantry] (ingredient id -> units) for what stays behind, never more
## than is there.
func to_remove(pantry: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var behind: Dictionary[StringName, int] = lost()
	for id: StringName in behind:
		var units: int = mini(behind[id], pantry.get(id, 0))
		if units > 0:
			out[id] = units
	return out


static func _positive(counts: Dictionary[StringName, int]) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for id: StringName in counts:
		if counts[id] > 0:
			out[id] = counts[id]
	return out
