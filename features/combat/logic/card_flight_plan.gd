class_name CardFlightPlan
extends RefCounted
## Where a played witch card flies (SDD 9, card flights): node-free. Attack streaks to the enemy it hits, a Sweep
## sends one copy per living enemy, Defense flies to the witch, Utility loops above the party and never targets an
## enemy. A card's first fire takes longer than a replay; times divide by the playback speed; instant means no flight.

const NO_SLOT := -1000

enum Shape { STREAK, FLY_TO, LOOP }


class Leg extends RefCounted:
	## Stage slot flown to ([constant NO_SLOT] for the Utility loop).
	var slot: int = NO_SLOT
	var shape: Shape = Shape.STREAK
	var seconds: float = 0.0


var kind: int = CardData.Kind.ATTACK
var replay: bool = false
var legs: Array[Leg] = []


## Seconds until the card lands (the hit, the ward, the number): the first leg's time, 0.0 when empty.
func land_time() -> float:
	return 0.0 if legs.is_empty() else legs[0].seconds


func is_empty() -> bool:
	return legs.is_empty()


## [param aimed_slots] are the enemies the card hits; [param living_enemy_slots] every living enemy slot.
static func build(kind: int, replay: bool, aimed_slots: Array[int], living_enemy_slots: Array[int],
		sweep: bool, speed: float, instant: bool, settings: CardFlightSettings) -> CardFlightPlan:
	var plan := CardFlightPlan.new()
	plan.kind = kind
	plan.replay = replay
	if instant or settings == null:
		return plan
	var secs: float = maxf(settings.seconds(kind, replay) / maxf(speed, 0.01), settings.min_seconds)
	if kind == CardData.Kind.DEFENSE:
		plan._add(CombatStage.WITCH, Shape.FLY_TO, secs)
	elif kind == CardData.Kind.ATTACK:
		var slots: Array[int] = []
		if sweep:
			slots = living_enemy_slots.duplicate()
		else:
			for s in aimed_slots:
				if living_enemy_slots.has(s) and not slots.has(s):
					slots.append(s)
			if slots.is_empty() and not living_enemy_slots.is_empty():
				slots.append(living_enemy_slots[0])
		for s in slots:
			plan._add(s, Shape.STREAK, secs)
	else:
		plan._add(NO_SLOT, Shape.LOOP, secs)
	return plan


func _add(slot: int, shape: Shape, secs: float) -> void:
	var leg := Leg.new()
	leg.slot = slot
	leg.shape = shape
	leg.seconds = secs
	legs.append(leg)
