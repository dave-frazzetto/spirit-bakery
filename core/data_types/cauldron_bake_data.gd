@tool
class_name CauldronBakeData
extends Resource
## One recipe's hand-set Pastry Time bake (SDD 14, "A bake per recipe"): where the Heat and Stir zones sit, how hard one
## press or one turn kicks, how fast each gauge sinks and how long the ring takes to fill. Set on
## [member RecipeData.bake]; [CauldronBake] (features/pastry_time/logic) reads it. The numbers never change and are never
## random, so each recipe can be learned. A gauge runs from 0 to 100: the zone (its ends included) is good, the jinx
## area (above or below the zone) is bad, everything else is harmless. The defaults are the Plain Bun's. A tool script only
## so that [member check] can warn in the Inspector while the numbers are being set.

## Which of a gauge's ranges a level is in: LOW and HIGH are the harmless levels below and above the zone.
enum GaugeRange { LOW, ZONE, HIGH, JINX }

## The top of a gauge.
const LEVEL_MAX: float = 100.0
## The fastest press rhythm a recipe may ask for to hold its heat.
const MAX_HOLD_PRESSES_PER_SEC: float = 4.0
## The fastest stirring a recipe may ask for to hold its stir, turns per second.
const MAX_HOLD_TURNS_PER_SEC: float = 2.5

## What is wrong with these numbers (overlapping areas and the other limits), kept up to date while you edit. Read only,
## never saved.
@export_custom(PROPERTY_HINT_MULTILINE_TEXT, "", PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY)
var check: String:
	get:
		var problems: PackedStringArray = broken_limits()
		return "OK" if problems.is_empty() else "WARNING: " + "\nWARNING: ".join(problems)

@export_group("Heat")
## Bottom of the heat zone.
@export_range(0.0, 100.0, 1.0) var heat_zone_start: float = 40.0
## Top of the heat zone.
@export_range(0.0, 100.0, 1.0) var heat_zone_end: float = 80.0
## Bottom of the heat's jinx area. The area may sit above or below the zone and may touch it, but not overlap it (see
## [member check]). Outside both nothing happens: the ring drains and nothing jinxes.
@export_range(0.0, 100.0, 1.0) var heat_jinx_start: float = 80.0
## Top of the heat's jinx area.
@export_range(0.0, 100.0, 1.0) var heat_jinx_end: float = 100.0
## Heat added by one press.
@export_range(0.0, 100.0, 0.5) var heat_per_press: float = 12.0
## Heat lost per second, all the time.
@export_range(0.0, 100.0, 0.5) var heat_fall_per_sec: float = 12.0

@export_group("Stir")
## Bottom of the stir zone.
@export_range(0.0, 100.0, 1.0) var stir_zone_start: float = 40.0
## Top of the stir zone.
@export_range(0.0, 100.0, 1.0) var stir_zone_end: float = 80.0
## Bottom of the stir's jinx area. The area may sit above or below the zone and may touch it, but not overlap it (see
## [member check]). Outside both nothing happens: the ring drains and nothing jinxes.
@export_range(0.0, 100.0, 1.0) var stir_jinx_start: float = 80.0
## Top of the stir's jinx area.
@export_range(0.0, 100.0, 1.0) var stir_jinx_end: float = 100.0
## Stir added by one full turn around the pot (half a turn gives half).
@export_range(0.0, 100.0, 0.5) var stir_per_turn: float = 14.0
## Stir lost per second, all the time.
@export_range(0.0, 100.0, 0.5) var stir_fall_per_sec: float = 10.0

@export_group("Ring")
## Seconds both gauges must stay in their zones to fill the ring from empty.
@export_range(0.1, 30.0, 0.1) var charge_seconds: float = 3.0


func heat_range_of(level: float) -> GaugeRange:
	return _range_of(level, heat_zone_start, heat_zone_end, heat_jinx_start, heat_jinx_end)


func stir_range_of(level: float) -> GaugeRange:
	return _range_of(level, stir_zone_start, stir_zone_end, stir_jinx_start, stir_jinx_end)


## The limits of SDD 14 ("Limits every recipe must respect") this bake breaks, one line each; empty when it is valid.
func broken_limits() -> PackedStringArray:
	var out := PackedStringArray()
	_check_gauge(out, "heat", "press", heat_zone_start, heat_zone_end, heat_jinx_start, heat_jinx_end,
			heat_per_press, heat_fall_per_sec, MAX_HOLD_PRESSES_PER_SEC)
	_check_gauge(out, "stir", "turn", stir_zone_start, stir_zone_end, stir_jinx_start, stir_jinx_end,
			stir_per_turn, stir_fall_per_sec, MAX_HOLD_TURNS_PER_SEC)
	if charge_seconds <= 0.0:
		out.append("the ring takes no time to fill")
	return out


## Where the zone and the jinx area share a level, the zone wins.
static func _range_of(level: float, start: float, end: float, jinx_start: float, jinx_end: float) -> GaugeRange:
	if level >= start and level <= end:
		return GaugeRange.ZONE
	if level >= jinx_start and level <= jinx_end:
		return GaugeRange.JINX
	return GaugeRange.LOW if level < start else GaugeRange.HIGH


static func _check_gauge(out: PackedStringArray, gauge: String, input: String, start: float, end: float,
		jinx_start: float, jinx_end: float, per_input: float, fall: float, max_rate: float) -> void:
	if start >= end:
		out.append("%s zone does not start below its end" % gauge)
	if start <= 0.0:
		out.append("%s zone leaves no low range" % gauge)
	if jinx_start >= jinx_end:
		out.append("%s jinx area does not start below its end" % gauge)
	elif jinx_start < end and jinx_end > start:
		out.append("%s jinx area (%d to %d) overlaps the zone (%d to %d)" % [gauge, jinx_start, jinx_end, start, end])
	if jinx_start <= 0.0:
		out.append("%s jinx area starts at 0, so an untouched pot jinxes by itself" % gauge)
	if per_input <= 0.0:
		out.append("one %s adds no %s" % [input, gauge])
		return
	if per_input >= end - start:
		out.append("one %s is not smaller than the %s zone" % [input, gauge])
	if fall / per_input > max_rate:
		out.append("holding the %s takes more than %.1f %ss per second" % [gauge, max_rate, input])
