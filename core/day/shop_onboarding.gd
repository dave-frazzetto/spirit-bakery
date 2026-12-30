class_name ShopOnboarding
extends RefCounted
## The shop's first-time onboarding, node-free rules over GameState: which part is due now. Each part is recorded by
## its own story flag when its tour ends, so a quit in the middle shows it again. The bakery and the shop front play
## the parts ([GuidedTour]); the lines are in `data/bakery/` (shop_open_tour, shop_serve_tour, shop_counter_tour,
## sleep_tour). It does not
## count as the day's spell book onboarding ([BookTabs]).

## Obi showed the pastries and the sign.
const OPEN_FLAG := &"shop_open_tour_seen"
## Obi showed how to serve a guest.
const SERVE_FLAG := &"shop_serve_tour_seen"
## Obi said that he sells at the counter to the guests without a chair.
const COUNTER_FLAG := &"shop_counter_tour_seen"
## Obi pointed at the Go to sleep moon.
const SLEEP_FLAG := &"sleep_tour_seen"


# Onboarding: shop_door_glow (data/onboarding/catalogue.tres)
## True while the bakery's shop door should glow: the shop can open today and she never learned to serve.
static func door_hint_due() -> bool:
	return DayCycle.shop_available() and not GameState.get_flag(SERVE_FLAG)


static func open_tour_due() -> bool:
	return DayCycle.shop_available() and not GameState.get_flag(OPEN_FLAG)


static func serve_tour_due() -> bool:
	return not GameState.get_flag(SERVE_FLAG)


## The host plays it at the first guest who stands at the counter, after the serving part.
static func counter_tour_due() -> bool:
	return GameState.get_flag(SERVE_FLAG) and not GameState.get_flag(COUNTER_FLAG)


## True once today's shop session was held (the host also waits for it to end).
static func sleep_tour_due() -> bool:
	return GameState.shop_session_done_today and not GameState.get_flag(SLEEP_FLAG)
