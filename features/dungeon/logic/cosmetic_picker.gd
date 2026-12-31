class_name CosmeticPicker
extends RefCounted
## Decides which cosmetic prop stands in which [CosmeticSlot] of a planned room. Node-free and a pure function of the
## room's seed, so Continue rebuilds the same props. It runs after [RoomPlanCheck] has passed; the solid props that would
## be in the way are then taken out by [SolidPropCheck], so props never touch the plan's playability.

## What one slot got.
class Pick:
	extends RefCounted
	var prop: CosmeticProp
	## A small move off the slot's middle, in metres, so two rooms do not line their props up the same way.
	var jitter: Vector2 = Vector2.ZERO

## The numbers drawn for one slot.
class Draw:
	extends RefCounted
	var slot: SectionInfo.CosmeticSlotInfo
	var roll: float = 0.0
	var choice: float = 0.0
	var jitter: Vector2 = Vector2.ZERO

const JITTER := 0.25
## Metres between a slot and the drawings of the room's find.
const FIND_CLEAR := 0.6
## How far from an exit door its lit slot may stand, in metres.
const EXIT_REACH := 8.0
## A prop already used in the room counts this much less each time (variety).
const REPEAT_WEIGHT := 0.35


## (section, cosmetic slot index) -> pick, for the slots that get a prop. The slot nearest each used exit is decided
## first and takes a lit thing ([member CosmeticProp.lights_exits]) when its biome has one that fits,
## whatever its chance.
static func pick(plan: RoomPlan, library: CosmeticPropLibrary) -> Dictionary[Vector2i, Pick]:
	var out: Dictionary[Vector2i, Pick] = {}
	if library == null or library.props.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = RoomSeed.fnv1a("%d:cosmetics" % plan.seed_value)
	var draws: Dictionary[Vector2i, Draw] = {}
	for i: int in plan.placed.size():
		var info: SectionInfo = plan.placed[i].info
		for k: int in info.cosmetics.size():
			# Always draw the same numbers per slot, so a skipped slot does not shift the others.
			var draw := Draw.new()
			draw.slot = info.cosmetics[k]
			draw.roll = rng.randf()
			draw.choice = rng.randf()
			draw.jitter = Vector2(rng.randf_range(-JITTER, JITTER), rng.randf_range(-JITTER, JITTER))
			draws[Vector2i(i, k)] = draw
	_drop_under_find(plan, draws)
	var used: Dictionary[StringName, int] = {}
	for key: Vector2i in _exit_slots(plan, draws):
		var draw: Draw = draws[key]
		var lit: CosmeticProp = _choose(library, plan, key, draw, used, out, true)
		if lit != null:
			_take(out, used, key, lit, draw.jitter)
	for key: Vector2i in draws:
		var draw: Draw = draws[key]
		if out.has(key) or draw.roll >= draw.slot.fill_chance * plan.cosmetic_density:
			continue
		var prop: CosmeticProp = _choose(library, plan, key, draw, used, out)
		if prop != null:
			_take(out, used, key, prop, draw.jitter)
	return out


## No prop under the room's find. The numbers were drawn, so the other slots keep theirs.
static func _drop_under_find(plan: RoomPlan, draws: Dictionary[Vector2i, Draw]) -> void:
	if plan.find == null:
		return
	var covers: Array[Rect2] = plan.find.covers()
	for key: Vector2i in draws.keys():
		if FindPicker.distance_to(covers, plan.placed[key.x].offset + draws[key].slot.pos) < FIND_CLEAR:
			draws.erase(key)


static func _take(out: Dictionary[Vector2i, Pick], used: Dictionary[StringName, int], key: Vector2i, prop: CosmeticProp,
		jitter: Vector2) -> void:
	used[prop.id] = used.get(prop.id, 0) + 1
	var made := Pick.new()
	made.prop = prop
	made.jitter = jitter
	out[key] = made


## The cosmetic slot nearest each used exit door, within [constant EXIT_REACH] metres, each slot once.
static func _exit_slots(plan: RoomPlan, draws: Dictionary[Vector2i, Draw]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for door_key: Vector2i in plan.door_slots:
		var door: SectionInfo.Door = plan.placed[door_key.x].info.doors[door_key.y]
		var at: Vector2 = plan.placed[door_key.x].offset + door.pos
		var best := Vector2i(-1, -1)
		var best_distance: float = EXIT_REACH
		for i: int in plan.placed.size():
			var info: SectionInfo = plan.placed[i].info
			for k: int in info.cosmetics.size():
				var distance: float = at.distance_to(plan.placed[i].offset + info.cosmetics[k].pos)
				if distance < best_distance and draws.has(Vector2i(i, k)) and not out.has(Vector2i(i, k)):
					best = Vector2i(i, k)
					best_distance = distance
		if best.x >= 0:
			out.append(best)
	return out


## True when a prop like [param prop] already stands within [param reach] metres of slot [param key].
static func _repeats(plan: RoomPlan, key: Vector2i, prop: CosmeticProp, out: Dictionary[Vector2i, Pick], reach: float) -> bool:
	var at: Vector2 = _slot_at(plan, key)
	return out.keys().any(func(other: Vector2i) -> bool:
		return out[other].prop.id == prop.id and at.distance_to(_slot_at(plan, other)) < reach)


static func _slot_at(plan: RoomPlan, key: Vector2i) -> Vector2:
	var placed: RoomPlan.Placed = plan.placed[key.x]
	return placed.world(placed.info.cosmetics[key.y].pos)


## A prop of the room's biome for slot [param key], or null. One like it close by rules it out, so a biome of few kinds
## leaves a slot empty rather than stand two of a kind side by side; [param lit_only] (an exit) takes it all the same.
static func _choose(library: CosmeticPropLibrary, plan: RoomPlan, key: Vector2i, draw: Draw,
		used: Dictionary[StringName, int], out: Dictionary[Vector2i, Pick], lit_only: bool = false) -> CosmeticProp:
	var candidates: Array[CosmeticProp] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for prop: CosmeticProp in library.props:
		if prop == null or not prop.fits(draw.slot.placement, draw.slot.max_size, plan.biome) \
				or (lit_only and not prop.lights_exits):
			continue
		var count: int = used.get(prop.id, 0)
		if prop.max_per_room > 0 and count >= prop.max_per_room:
			continue
		var weight: float = prop.weight * pow(REPEAT_WEIGHT, count)
		if weight <= 0.0 or (not lit_only and _repeats(plan, key, prop, out, library.repeat_distance)):
			continue
		candidates.append(prop)
		weights.append(weight)
		total += weight
	if candidates.is_empty():
		return null
	var at: float = draw.choice * total
	for n: int in candidates.size():
		at -= weights[n]
		if at < 0.0:
			return candidates[n]
	return candidates[candidates.size() - 1]
