class_name Popularity
extends RefCounted
## The shop-wide popularity score (PRD cafe-and-popularity FR-1, FR-2, FR-4, FR-7, FR-14, ADR
## recipe-cost-tier-derived-from-walk-in-price): node-free static rules over [member GameState.popularity] with the
## numbers of [BakerySettings] ([method DayCycle.bakery_settings]).
##
## Every change goes through [method change] (or [method set_value] for the debug menu): it clamps and emits
## [signal EventBus.popularity_changed] with the delta actually applied. The pure functions take the value and the
## settings as parameters (null settings read [method DayCycle.bakery_settings]) so tests use in-memory fixtures;
## the short wrappers read GameState.

## Popularity tiers, also the cost tiers of recipes (a guest orders only up to the popularity tier).
enum Tier { LOW, MID, HIGH }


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


## Adds the win amount (a filled order, a correct delivery). Returns the delta applied.
static func win() -> int:
	return change(win_amount())


## Takes the fail amount off (a failed order, an expired bubble, a wrong delivery). Returns the delta applied.
static func fail() -> int:
	return change(-fail_amount())


## Today's tier.
static func tier() -> Tier:
	return tier_for(GameState.popularity)


## Guests a cafe session brings at today's popularity.
static func guests_for_session() -> int:
	return guests_for(GameState.popularity)


## Seconds between two arrivals at today's popularity.
static func arrival_interval() -> float:
	return arrival_interval_for(GameState.popularity)


## True when a cafe guest may order [param recipe] today (its cost tier at or below the popularity tier).
static func guests_may_order(recipe: RecipeData) -> bool:
	return recipe != null and recipe_tier(recipe) <= tier()
#endregion


#region Pure rules
## [param new_value] clamped to the settings' popularity range.
static func clamp_value(new_value: int, settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings_or_default(settings)
	return clampi(new_value, s.popularity_min, maxi(s.popularity_max, s.popularity_min))


## Popularity a filled order or a correct delivery gives.
static func win_amount(settings: BakerySettings = null) -> int:
	return maxi(settings_or_default(settings).order_win_popularity, 0)


## Popularity a failure takes off (a positive number): the win amount times the fail factor, rounded.
static func fail_amount(settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings_or_default(settings)
	return maxi(roundi(win_amount(s) * s.order_fail_factor), 0)


## The tier of popularity [param popularity_value].
static func tier_for(popularity_value: int, settings: BakerySettings = null) -> Tier:
	var s: BakerySettings = settings_or_default(settings)
	if popularity_value >= s.popularity_tier_high_from:
		return Tier.HIGH
	if popularity_value >= s.popularity_tier_mid_from:
		return Tier.MID
	return Tier.LOW


## The player-facing word of [param p_tier] (settings' tier names; the enum name when missing).
static func tier_name(p_tier: Tier, settings: BakerySettings = null) -> String:
	var names: Array[String] = settings_or_default(settings).tier_names
	if p_tier >= 0 and p_tier < names.size():
		return names[p_tier]
	return String(Tier.keys()[p_tier]).capitalize()


## Cost tier of a price: below cost_tier_mid_from low, below cost_tier_high_from mid, else high.
static func cost_tier(price: int, settings: BakerySettings = null) -> Tier:
	var s: BakerySettings = settings_or_default(settings)
	if price >= s.cost_tier_high_from:
		return Tier.HIGH
	if price >= s.cost_tier_mid_from:
		return Tier.MID
	return Tier.LOW


## Cost tier of [param recipe], from its walk-in price.
static func recipe_tier(recipe: RecipeData, settings: BakerySettings = null) -> Tier:
	return cost_tier(recipe.walk_in_price if recipe != null else 0, settings)


## Share of the popularity range [param popularity_value] has reached, 0 to 1.
static func progress(popularity_value: int, settings: BakerySettings = null) -> float:
	var s: BakerySettings = settings_or_default(settings)
	if s.popularity_max <= s.popularity_min:
		return 0.0
	return clampf(inverse_lerp(float(s.popularity_min), float(s.popularity_max), float(popularity_value)), 0.0, 1.0)


## Guests a session brings: base to max, linear in popularity, rounded.
static func guests_for(popularity_value: int, settings: BakerySettings = null) -> int:
	var s: BakerySettings = settings_or_default(settings)
	return maxi(roundi(lerpf(s.customers_per_session_base, s.customers_per_session_max,
			progress(popularity_value, s))), 0)


## Seconds between arrivals: the low-popularity interval to the high-popularity one, linear in popularity.
static func arrival_interval_for(popularity_value: int, settings: BakerySettings = null) -> float:
	var s: BakerySettings = settings_or_default(settings)
	return maxf(lerpf(s.arrival_interval_seconds_low, s.arrival_interval_seconds_high, progress(popularity_value, s)),
			0.01)
#endregion
