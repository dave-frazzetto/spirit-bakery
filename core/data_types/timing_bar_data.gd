class_name TimingBarData
extends Resource
## One recipe's hand-made Pastry Time bar (PRD pastry-time-timing-bar, ADR
## pastry-time-is-one-timing-bar-per-plan-slot-with-a-hand-made-bar-per-recipe): where the sweet spot sits, how wide
## the zones are, how fast the pointer sweeps and how it moves. Set on [member RecipeData.timing_bar]. The movement is
## always the same for a recipe (never random), so it can be learned; [TimingBar] (features/pastry_time/logic) reads it.
##
## Zones, left to right, always in this order: normal, Good, Perfect, Good, Jinxed (red), normal. Positions are
## fractions of the bar (0 = left end, 1 = right end); a zone that would run past an end is cut there.

## What a press lands on.
enum Zone { NORMAL, GOOD, PERFECT, JINXED }

## How the pointer moves along one sweep. The speed profile belongs to the bar's places, so the return sweep is
## fast and slow at the same spots as the outward one.
enum Motion {
	STEADY, ## Constant speed.
	FAST_SLOW_FAST, ## Fast at both ends, slow in the middle ([member motion_strength]: how much slower).
	SURGES, ## Rush, pause, rush, like bubbling: [member surges] pauses per sweep.
	SLOW_THEN_FAST, ## Slow and dreamy at the left end, speeding up hard to the right.
}

## Centre of the Perfect zone, 0..1 along the bar.
@export_range(0.0, 1.0, 0.01) var sweet_spot: float = 0.5
## Width of the Perfect zone, as a fraction of the bar.
@export_range(0.0, 1.0, 0.005) var perfect_width: float = 0.08
## Width of EACH Good zone (one on either side of Perfect).
@export_range(0.0, 1.0, 0.005) var good_width: float = 0.08
## Width of the red Jinxed zone, right past the right Good zone.
@export_range(0.0, 1.0, 0.005) var jinx_width: float = 0.06
## Seconds the pointer takes for one sweep from one end to the other.
@export_range(0.2, 10.0, 0.05) var sweep_seconds: float = 1.4
@export var motion: Motion = Motion.STEADY
## How strong the speed change is (0 = steady; near 1 = almost stops at the slow points).
@export_range(0.0, 0.95, 0.05) var motion_strength: float = 0.5
## SURGES: pauses per sweep.
@export_range(1, 6) var surges: int = 2


## The bar's zones as [code][start, end, Zone][/code] triples, left to right, cut at the bar's ends; the space between
## them (both ends) is normal.
func zones() -> Array[Array]:
	var half: float = perfect_width * 0.5
	var p0: float = sweet_spot - half
	var p1: float = sweet_spot + half
	var raw: Array[Array] = [
		[p0 - good_width, p0, Zone.GOOD],
		[p0, p1, Zone.PERFECT],
		[p1, p1 + good_width, Zone.GOOD],
		[p1 + good_width, p1 + good_width + jinx_width, Zone.JINXED],
	]
	var out: Array[Array] = []
	for zone: Array in raw:
		var start: float = clampf(zone[0], 0.0, 1.0)
		var end: float = clampf(zone[1], 0.0, 1.0)
		if end > start:
			out.append([start, end, zone[2]])
	return out


## The zone at [param position] (0..1 along the bar). An edge belongs to the zone on its left, except the Perfect
## zone, which keeps both of its edges.
func zone_at(position: float) -> Zone:
	var found: Zone = Zone.NORMAL
	for zone: Array in zones():
		if position >= zone[0] and position <= zone[1]:
			if zone[2] == Zone.PERFECT:
				return Zone.PERFECT
			if found == Zone.NORMAL:
				found = zone[2]
	return found


## Display name of a zone ("Normal", "Good", "Perfect", "Jinxed").
static func zone_name(zone: Zone) -> String:
	match zone:
		Zone.GOOD:
			return "Good"
		Zone.PERFECT:
			return "Perfect"
		Zone.JINXED:
			return "Jinxed"
	return "Normal"
