class_name CauldronBake
extends RefCounted
## One slot's bake at the cauldron (SDD 14, "The two gauges" and "Charge, jinx and grace"): the Heat and Stir levels,
## the charge ring and the jinx meter. No frame time is read and nothing is random: the caller says how much time passed
## and what the player did, so tests and bots play it exactly like the scene.
##
## Order inside one step: the inputs are added (presses, turns), both levels sink, both are clamped to 0..100, then the
## jinx meter moves and, unless it just filled, the ring moves. A jinx therefore wins a tie with a full ring. A big
## [param delta] is cut into sub-steps of at most [constant MAX_SUB_STEP] seconds: presses land in the first one (they
## are single moments), turns are spread evenly (stirring is continuous), so a long frame gives what many short ones do.

enum Status { RUNNING, BAKED, JINXED }

const MAX_SUB_STEP: float = 1.0 / 120.0
## Slack for the float sums that fill the meters.
const _FULL: float = 1.0 - 0.000001

## Levels, 0..100.
var heat: float = 0.0
var stir: float = 0.0
## The ring, 0..1.
var charge: float = 0.0
## The hidden jinx meter, 0..1.
var jinx: float = 0.0
var status: Status = Status.RUNNING

var _data: CauldronBakeData
var _drain_factor: float = 0.5
var _grace_sec: float = 1.0
var _clear_factor: float = 2.0
var _pinned: bool = false


## [param p_data] null: the default bake. [param settings] null: the default settings' numbers.
func _init(p_data: CauldronBakeData = null, settings: PastryTimeSettings = null) -> void:
	_data = p_data if p_data != null else CauldronBakeData.new()
	var numbers: PastryTimeSettings = settings if settings != null else PastryTimeSettings.new()
	_drain_factor = numbers.charge_drain_factor
	_grace_sec = numbers.jinx_grace_sec
	_clear_factor = numbers.jinx_clear_factor


## Moves the bake on by [param delta] seconds with [param presses] heat presses and [param turns] turns of stirring.
## Once BAKED or JINXED, further steps change nothing.
func step(delta: float, presses: int = 0, turns: float = 0.0) -> Status:
	if status != Status.RUNNING:
		return status
	delta = maxf(delta, 0.0)
	var count: int = maxi(1, ceili(delta / MAX_SUB_STEP - 0.000001))
	var dt: float = delta / count
	var turns_each: float = maxf(turns, 0.0) / count
	for i: int in count:
		_sub_step(dt, maxi(presses, 0) if i == 0 else 0, turns_each)
		if status != Status.RUNNING:
			break
	return status


## The heat zone as (start, end).
func heat_range() -> Vector2:
	return Vector2(_data.heat_zone_start, _data.heat_zone_end)


## The stir zone as (start, end).
func stir_range() -> Vector2:
	return Vector2(_data.stir_zone_start, _data.stir_zone_end)


## The heat's jinx area as (start, end); it may sit above or below the zone.
func heat_jinx_range() -> Vector2:
	return Vector2(_data.heat_jinx_start, _data.heat_jinx_end)


## The stir's jinx area as (start, end); it may sit above or below the zone.
func stir_jinx_range() -> Vector2:
	return Vector2(_data.stir_jinx_start, _data.stir_jinx_end)


func both_in_zone() -> bool:
	return _data.heat_range_of(heat) == CauldronBakeData.GaugeRange.ZONE \
			and _data.stir_range_of(stir) == CauldronBakeData.GaugeRange.ZONE


func heat_in_jinx() -> bool:
	return _data.heat_range_of(heat) == CauldronBakeData.GaugeRange.JINX


func stir_in_jinx() -> bool:
	return _data.stir_range_of(stir) == CauldronBakeData.GaugeRange.JINX


## True while either gauge is in its jinx range.
func in_jinx() -> bool:
	return heat_in_jinx() or stir_in_jinx()


## Holds both levels where they are put: inputs and sinking no longer move them (screenshots).
func pin_levels(p_heat: float, p_stir: float) -> void:
	heat = clampf(p_heat, 0.0, CauldronBakeData.LEVEL_MAX)
	stir = clampf(p_stir, 0.0, CauldronBakeData.LEVEL_MAX)
	_pinned = true


func unpin_levels() -> void:
	_pinned = false


func _sub_step(dt: float, presses: int, turns: float) -> void:
	if not _pinned:
		heat = clampf(heat + presses * _data.heat_per_press - _data.heat_fall_per_sec * dt,
				0.0, CauldronBakeData.LEVEL_MAX)
		stir = clampf(stir + turns * _data.stir_per_turn - _data.stir_fall_per_sec * dt,
				0.0, CauldronBakeData.LEVEL_MAX)
	var jinx_step: float = dt / maxf(_grace_sec, 0.001)
	if in_jinx():
		jinx = minf(jinx + jinx_step, 1.0)
		if jinx >= _FULL:
			jinx = 1.0
			status = Status.JINXED
			return
	else:
		jinx = maxf(jinx - jinx_step * _clear_factor, 0.0)
	var fill_step: float = dt / maxf(_data.charge_seconds, 0.001)
	if both_in_zone():
		charge = minf(charge + fill_step, 1.0)
		if charge >= _FULL:
			charge = 1.0
			status = Status.BAKED
	else:
		charge = maxf(charge - fill_step * _drain_factor, 0.0)
