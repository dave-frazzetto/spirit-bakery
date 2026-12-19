class_name CosmeticPicker
extends RefCounted
## Decides which cosmetic prop stands in which [CosmeticSlot] of a planned room. Node-free and a pure function of the
## room's seed, so Continue rebuilds the same props. Props never touch the plan's playability, which is why this
## runs after [RoomPlanCheck] has passed.

## What one slot got.
class Pick:
	extends RefCounted
	var prop: CosmeticProp
	## A small move off the slot's middle, in metres, so two rooms do not line their props up the same way.
	var jitter: Vector2 = Vector2.ZERO

const JITTER := 0.25
## A prop already used in the room counts this much less each time (variety).
const REPEAT_WEIGHT := 0.35


## (section, cosmetic slot index) -> pick, for the slots that get a prop.
static func pick(plan: RoomPlan, library: CosmeticPropLibrary) -> Dictionary[Vector2i, Pick]:
	var out: Dictionary[Vector2i, Pick] = {}
	if library == null or library.props.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = RoomSeed.fnv1a("%d:cosmetics" % plan.seed_value)
	var used: Dictionary[StringName, int] = {}
	for i: int in plan.placed.size():
		var info: SectionInfo = plan.placed[i].info
		for k: int in info.cosmetics.size():
			var slot: SectionInfo.CosmeticSlotInfo = info.cosmetics[k]
			# Always draw the same numbers per slot, so a skipped slot does not shift the others.
			var roll: float = rng.randf()
			var choice: float = rng.randf()
			var jitter := Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER))
			if roll >= slot.fill_chance * plan.cosmetic_density:
				continue
			var prop: CosmeticProp = _choose(library, slot, plan.level, used, choice)
			if prop == null:
				continue
			used[prop.id] = used.get(prop.id, 0) + 1
			var made := Pick.new()
			made.prop = prop
			made.jitter = jitter
			out[Vector2i(i, k)] = made
	return out


static func _choose(library: CosmeticPropLibrary, slot: SectionInfo.CosmeticSlotInfo, level: int,
		used: Dictionary[StringName, int], choice: float) -> CosmeticProp:
	var candidates: Array[CosmeticProp] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for prop: CosmeticProp in library.props:
		if prop == null or not prop.fits(slot.placement, slot.max_size, level):
			continue
		var count: int = used.get(prop.id, 0)
		if prop.max_per_room > 0 and count >= prop.max_per_room:
			continue
		var weight: float = prop.weight * pow(REPEAT_WEIGHT, count)
		if weight <= 0.0:
			continue
		candidates.append(prop)
		weights.append(weight)
		total += weight
	if candidates.is_empty():
		return null
	var at: float = choice * total
	for n: int in candidates.size():
		at -= weights[n]
		if at < 0.0:
			return candidates[n]
	return candidates[candidates.size() - 1]
