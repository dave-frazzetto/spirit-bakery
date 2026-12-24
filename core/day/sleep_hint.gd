class_name SleepHint
extends RefCounted
## When the Go to sleep moon should light its quiet ring (ADR
## go-to-sleep-is-taught-once-after-the-first-cafe-then-only-a-quiet-ring-when-the-day-is-spent-and-idle): the first
## time, Obi's line after the first cafe session's end card teaches it ([ShopOnboarding.sleep_tour_due]); afterwards
## nothing speaks, the moon's ring alone lights when the day is spent and the player has been idle for
## [member BakerySettings.sleep_hint_idle_seconds]. Node-free rules over GameState; the idle time itself is transient
## (counted by [SleepIdleRing], never saved).


## True when nothing is left to do today but sleep: today's expedition is used, the cauldron is done (cold after
## Pastry Time, or nothing it could bake tonight: no known recipe the pantry covers, e.g. an empty book) and the shop
## cannot hold a session any more (held already, never opened, or nothing to sell).
static func day_is_spent() -> bool:
	return GameState.door_used_today and (GameState.shift_locked or not DayCycle.can_bake_tonight()) \
			and not (DayCycle.shop_available() and DayCycle.has_something_to_sell())


## True when the moon's ring should light after [param idle_seconds] without input.
static func ring_due(idle_seconds: float) -> bool:
	return day_is_spent() and idle_seconds >= DayCycle.bakery_settings().sleep_hint_idle_seconds
