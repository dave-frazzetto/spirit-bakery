class_name TimingBar
extends RefCounted
## Pastry Time's timing bar rules (PRD pastry-time-timing-bar): where the pointer is after some seconds and which zone
## a press lands on. Pure functions of the bar's [TimingBarData] and the elapsed seconds of that bar (the scene counts
## them only while it runs, so the game menu's pause stops the pointer), never frame time or randomness.
##
## The pointer starts at the left end and sweeps back and forth; [param max_sweeps] one-way sweeps without a press
## resolve the bar as normal. On the return sweep it meets the red Jinxed zone before the right Good zone.

## One-way sweeps before an unpressed bar resolves as normal.
const DEFAULT_MAX_SWEEPS: int = 3


## The pointer's position (0 = left end, 1 = right end) after [param elapsed] seconds on [param bar].
static func pointer_at(bar: TimingBarData, elapsed: float) -> float:
	if bar == null or bar.sweep_seconds <= 0.0:
		return 0.0
	var sweeps: float = maxf(elapsed, 0.0) / bar.sweep_seconds
	var index: int = floori(sweeps)
	var phase: float = sweeps - index
	# Outward sweeps (even) run left to right; the return ones retrace the same path, so each place keeps its speed.
	var u: float = phase if index % 2 == 0 else 1.0 - phase
	return clampf(shape(bar, u), 0.0, 1.0)


## Position along the bar for [param u] (0..1, the share of one left-to-right sweep): the bar's [enum
## TimingBarData.Motion] as a monotonic remap, so the pointer only changes speed, never direction, inside a sweep.
static func shape(bar: TimingBarData, u: float) -> float:
	var s: float = clampf(bar.motion_strength, 0.0, 0.95)
	match bar.motion:
		TimingBarData.Motion.FAST_SLOW_FAST:
			# Speed 1 + s cos(2 pi u): fast at both ends, slowest in the middle.
			return u + s * sin(TAU * u) / TAU
		TimingBarData.Motion.SURGES:
			# Speed 1 - s cos(2 pi n u): almost a pause at each k / n, a rush between them.
			var n: float = float(maxi(bar.surges, 1))
			return u - s * sin(TAU * n * u) / (TAU * n)
		TimingBarData.Motion.SLOW_THEN_FAST:
			# Speed (1 - s) + 3 s u^2: slow at the left end, fastest at the right.
			return (1.0 - s) * u + s * u * u * u
	return u


## The zone a press after [param elapsed] seconds lands on.
static func press(bar: TimingBarData, elapsed: float) -> TimingBarData.Zone:
	if bar == null:
		return TimingBarData.Zone.NORMAL
	return bar.zone_at(pointer_at(bar, elapsed))


## Seconds after which an unpressed bar resolves as normal.
static func timeout_seconds(bar: TimingBarData, max_sweeps: int = DEFAULT_MAX_SWEEPS) -> float:
	if bar == null:
		return 0.0
	return bar.sweep_seconds * maxi(max_sweeps, 1)


## True once an unpressed bar has run [param max_sweeps] sweeps (it resolves as normal).
static func timed_out(bar: TimingBarData, elapsed: float, max_sweeps: int = DEFAULT_MAX_SWEEPS) -> bool:
	return elapsed >= timeout_seconds(bar, max_sweeps)


## Seconds into the first outward sweep at which the pointer reaches [param position] (bisection on the monotonic
## shape): for tests, bots and the instant mode's "press on the sweet spot".
static func time_at(bar: TimingBarData, position: float) -> float:
	if bar == null:
		return 0.0
	var lo: float = 0.0
	var hi: float = 1.0
	for i: int in 40:
		var mid: float = (lo + hi) * 0.5
		if shape(bar, mid) < position:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5 * bar.sweep_seconds
