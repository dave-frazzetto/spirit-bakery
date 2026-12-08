class_name ShopQueue
extends RefCounted
## Pacing of the shop front (PRD bakery-day-loop FR-10), node-free: when the next customer walks in, how long a
## customer stays at the counter, the fast-forward speed and where each place in the line is. The scene moves the
## spirits; this class only answers "now?" and "where?".
##
## A new customer comes in every [member seconds_per_customer] (scaled by [member speed]) while the line has room.
## The customer at the front stands at the counter for [method service_seconds], then leaves and the line moves up.

## Fast-forward steps: normal speed, faster, then everything at once.
enum Pace { NORMAL, FAST, INSTANT }

## Seconds one customer takes (ShopConfig.seconds_per_customer).
var seconds_per_customer: float = 1.5
## Customers allowed in the line at once, the one at the counter included.
var max_in_line: int = 4
## Share of [member seconds_per_customer] the front customer spends at the counter (the rest is walking up).
var service_share: float = 0.75
## How much faster everything runs on [constant Pace.FAST].
var fast_multiplier: float = 4.0

var pace: Pace = Pace.NORMAL

var _since_spawn: float = INF


func _init(p_seconds_per_customer: float = 1.5, p_max_in_line: int = 4) -> void:
	seconds_per_customer = maxf(p_seconds_per_customer, 0.01)
	max_in_line = maxi(p_max_in_line, 1)


## Time multiplier for every movement and timer of the shop front.
func speed() -> float:
	return fast_multiplier if pace == Pace.FAST else 1.0


## Advances the spawn clock by [param delta] real seconds (scaled by the speed).
func tick(delta: float) -> void:
	_since_spawn += delta * speed()


## True when the next customer should walk in now: some are still to come, the line has room and the last one came
## in long enough ago (the first one comes in at once).
func should_spawn(still_to_come: int, in_line: int) -> bool:
	return pace != Pace.INSTANT and still_to_come > 0 and in_line < max_in_line \
			and _since_spawn >= seconds_per_customer


## Call when a customer walked in.
func mark_spawned() -> void:
	_since_spawn = 0.0


## Seconds (at speed 1) the front customer stays at the counter with its speech bubble.
func service_seconds() -> float:
	return seconds_per_customer * service_share


## Next fast-forward step: NORMAL -> FAST -> INSTANT (stays INSTANT). Returns the new pace.
func advance_pace() -> Pace:
	match pace:
		Pace.NORMAL:
			pace = Pace.FAST
		_:
			pace = Pace.INSTANT
	return pace


## Where place [param index] of the line stands: the counter spot, then one [param step] further per place.
static func slot_position(counter: Vector3, step: Vector3, index: int) -> Vector3:
	return counter + step * maxi(index, 0)
