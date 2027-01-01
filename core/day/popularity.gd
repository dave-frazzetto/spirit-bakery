class_name Popularity
extends RefCounted
## The shop-wide popularity score (PRD cafe-and-popularity FR-1, FR-2, FR-4, FR-14): node-free static rules over
## [member GameState.popularity] with the numbers of [BakerySettings] ([method DayCycle.bakery_settings]).
## Popularity only scales how many cafe guests come (never more than the pastries on sale) and how fast; it never limits what they order (ADR
## popularity-only-scales-cafe-guests-it-never-gates-what-they-order, which retires the recipe cost tiers).
##
## Every change goes through [method change] (or [method set_value] for the debug menu): it clamps and emits
## [signal EventBus.popularity_changed] with the delta actually applied. The pure functions take the value and the
## settings as parameters (null settings read [method DayCycle.bakery_settings]) so tests use in-memory fixtures;
## the short wrappers read GameState.

## The settings in use: [param settings] when given, else the designer file (or the test override).
static func settings_or_default(settings: BakerySettings = null) -> BakerySettings:
	return settings if settings != null else DayCycle.bakery_settings()


#region GameState
## Today's popularity.
static func value() -> int:
	return GameState.popularity


## Adds [param delta] (negative to lose), clamped to the settings range. Emits popularity_changed only when the
## value moved. Returns the delta actually applied.
static func change(delta: int) -> int:
	return set_value(GameState.popularity + delta) if delta != 0 else 0


## Sets popularity to [param new_value], clamped (debug menu). Returns the delta actually applied.
static func set_value(new_value: int) -> int:
	var before: int = GameState.popularity
	var after: int = clamp_value(new_value)
	if after == before:
		return 0
	GameState.popularity = after
	EventBus.popularity_changed.emit(after, after - before)
	return after - before


## Adds the win amount (a correct serve). Returns the delta applied.
static func win() -> int:
	return change(win_amount())


## Takes the fail amount off (a failed serve, an expired bubble, a wrong delivery). Returns the delta applied.
static func fail() -> int:
	return change(-fail_amount())


## Guests a cafe session brings at today's popularity.
static func guests_for_session() -> int:
	return guests_for(GameState.popularity)


## Seconds between two arrivals at today's popularity.
static func arrival_interval() -> float:
	return arrival_interval_for(GameState.popularity)

#endregion


#region Pure rules
## [param new_value] clamped to the settings' popularity range.
static func clamp_value(new_value: int, settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings_or_default(settings)
	return clampi(new_value, s.popularity_min, maxi(s.popularity_max, s.popularity_min))


## Popularity a correct serve gives.
static func win_amount(settings: BakerySettings = null) -> int:
	return maxi(settings_or_default(settings).serve_win_popularity, 0)


## Popularity a failure takes off (a positive number): the win amount times the fail factor, rounded.
static func fail_amount(settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings_or_default(settings)
	return maxi(roundi(win_amount(s) * s.serve_fail_factor), 0)


## Share of the popularity range [param popularity_value] has reached, 0 to 1.
static func progress(popularity_value: int, settings: BakerySettings = null) -> float:
	var s: BakerySettings = settings_or_default(settings)
	if s.popularity_max <= s.popularity_min:
		return 0.0
	return clampf(inverse_lerp(float(s.popularity_min), float(s.popularity_max), float(popularity_value)), 0.0, 1.0)


## Guests popularity alone would bring: base to max, linear in popularity, rounded. Who really comes also depends on
## the pastries: [method guests_with_stock].
static func guests_for(popularity_value: int, settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings_or_default(settings)
	return maxi(roundi(lerpf(s.customers_per_session_base, s.customers_per_session_max,
			progress(popularity_value, s))), 0)


## Guests a session really brings: the smaller of [method guests_for] and the pastries on sale, drink-only guests
## counted like the others. Jinxed pastries are only served at the tables, so at most one per chair counts
## ([param seats]). Nobody comes to a room without chairs. An upper bound: [CafeSession] lowers the counter's share when the
## tables ask for plain pastries while jinxed ones are left.
static func guests_with_stock(popularity_value: int, plain: int, jinxed: int, seats: int,
		settings: BakerySettings = null) -> int:
	if seats <= 0:
		return 0
	return mini(guests_for(popularity_value, settings), maxi(plain, 0) + clampi(jinxed, 0, seats))


## Seconds between arrivals: the low-popularity interval to the high-popularity one, linear in popularity.
static func arrival_interval_for(popularity_value: int, settings: BakerySettings = null) -> float:
	var s: BakerySettings = settings_or_default(settings)
	return maxf(lerpf(s.arrival_interval_seconds_low, s.arrival_interval_seconds_high, progress(popularity_value, s)),
			0.01)
#endregion
