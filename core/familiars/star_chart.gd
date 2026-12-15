class_name StarChart
extends RefCounted
## The star currency of a familiar's star chart (PRD familiar-constellations, ADR
## familiar-stars-are-a-capped-point-currency-bought-with-obols). The player BUYS stars with Obols ([method buy]): the
## n-th star costs base + step * (n - 1), up to a cap of a fraction of the chart's total ranks
## ([method StarChartData.star_cap]). A bought star is then SPENT on a star of the chart ([method spend]): the first
## lights it (rank 1), each next one adds a rank up to its max_rank, and every star it requires needs rank 1 first.
## [method respec] returns every spent star to the pool for free (the price never goes down). The pure [method check]
## takes its inputs; the rest changes GameState (whose setters emit EventBus.familiar_stars_changed). Charts come
## from the roster of [method FamiliarModifiers.roster].

enum Verdict {
	## One star can be spent on it now.
	OK,
	## No such familiar, chart or star.
	UNKNOWN,
	## Already at its max rank.
	MAXED,
	## Its constellation is not revealed yet.
	HIDDEN,
	## A required star has no rank yet.
	LOCKED,
	## No unspent star to spend.
	NO_STARS,
}


## Whether one unspent star of [param unspent] can be spent on [param star_id] of [param chart] with [param ranks]
## (star id -> rank) already spent.
static func check(chart: StarChartData, ranks: Dictionary, star_id: StringName, unspent: int) -> Verdict:
	var star: StarData = chart.find_star(star_id) if chart != null else null
	if star == null:
		return Verdict.UNKNOWN
	if not chart.is_star_revealed(star):
		return Verdict.HIDDEN
	if int(ranks.get(star_id, 0)) >= star.max_rank:
		return Verdict.MAXED
	for required: StringName in star.requires:
		if int(ranks.get(required, 0)) < 1:
			return Verdict.LOCKED
	if unspent < 1:
		return Verdict.NO_STARS
	return Verdict.OK


## Short player-facing reason for [param verdict] (empty for OK).
static func verdict_text(verdict: Verdict) -> String:
	match verdict:
		Verdict.UNKNOWN:
			return "Unknown star"
		Verdict.MAXED:
			return "Fully ranked"
		Verdict.HIDDEN:
			return "Its constellation is still hidden"
		Verdict.LOCKED:
			return "Light the star before it first"
		Verdict.NO_STARS:
			return "No unspent star"
	return ""


## The star chart of familiar [param familiar_id] (null when it has none).
static func chart_of(familiar_id: StringName) -> StarChartData:
	var familiar: FamiliarData = FamiliarModifiers.roster().find(familiar_id)
	return familiar.star_chart if familiar != null else null


## Star id -> rank of [param familiar_id] in GameState (a copy).
static func ranks_of(familiar_id: StringName) -> Dictionary[StringName, int]:
	return GameState.get_star_ranks(familiar_id)


## The rank of [param star_id] (0 = not lit).
static func rank(familiar_id: StringName, star_id: StringName) -> int:
	return GameState.get_star_ranks(familiar_id).get(star_id, 0)


static func is_lit(familiar_id: StringName, star_id: StringName) -> bool:
	return rank(familiar_id, star_id) > 0


#region The point currency
## Stars ever bought for [param familiar_id].
static func bought(familiar_id: StringName) -> int:
	return GameState.get_stars_bought(familiar_id)


## Stars spent on star ranks (the sum of every rank).
static func spent(familiar_id: StringName) -> int:
	var n: int = 0
	var ranks: Dictionary[StringName, int] = ranks_of(familiar_id)
	for star_id: StringName in ranks:
		n += ranks[star_id]
	return n


## Bought stars not spent yet.
static func unspent(familiar_id: StringName) -> int:
	return maxi(bought(familiar_id) - spent(familiar_id), 0)


## Most stars the chart of [param familiar_id] lets the player buy (0 without a chart).
static func cap(familiar_id: StringName) -> int:
	var chart: StarChartData = chart_of(familiar_id)
	return chart.star_cap() if chart != null else 0


## Obols the next star of [param familiar_id] costs (0 without a chart).
static func next_price(familiar_id: StringName) -> int:
	var chart: StarChartData = chart_of(familiar_id)
	return chart.star_price(bought(familiar_id)) if chart != null else 0


## Whether the cap is reached (nothing more to buy).
static func at_cap(familiar_id: StringName) -> bool:
	return bought(familiar_id) >= cap(familiar_id)


## Whether a star can be bought now: below the cap and with the Obols for it.
static func can_buy(familiar_id: StringName) -> bool:
	return chart_of(familiar_id) != null and not at_cap(familiar_id) and GameState.obols >= next_price(familiar_id)


## Buys one star with Obols (paid at once, no refund). False, nothing changes, when at the cap or too poor.
static func buy(familiar_id: StringName) -> bool:
	if not can_buy(familiar_id):
		return false
	GameState.add_obols(-next_price(familiar_id))
	GameState.set_stars_bought(familiar_id, bought(familiar_id) + 1)
	return true
#endregion


#region Spending
## Whether one star can be spent on [param star_id] of [param familiar_id] now.
static func can_spend(familiar_id: StringName, star_id: StringName) -> Verdict:
	return check(chart_of(familiar_id), ranks_of(familiar_id), star_id, unspent(familiar_id))


## Spends one unspent star on [param star_id]: lights it or adds a rank. False (nothing changes) when
## [method can_spend] says no.
static func spend(familiar_id: StringName, star_id: StringName) -> bool:
	if can_spend(familiar_id, star_id) != Verdict.OK:
		return false
	var ranks: Dictionary[StringName, int] = ranks_of(familiar_id)
	ranks[star_id] = ranks.get(star_id, 0) + 1
	GameState.set_star_ranks(familiar_id, ranks)
	return true


## Free respec: every spent star returns to the unspent pool (the stars bought and their price stay). Callers keep it
## to the bakery, never during a run. False when nothing was spent.
static func respec(familiar_id: StringName) -> bool:
	if spent(familiar_id) == 0:
		return false
	GameState.set_star_ranks(familiar_id, {} as Dictionary[StringName, int])
	return true
#endregion


#region Debug
## Debug: one more star bought for free (price and cap ignored).
static func grant_star(familiar_id: StringName) -> void:
	GameState.set_stars_bought(familiar_id, bought(familiar_id) + 1)


## Debug: sets the rank of [param star_id] to [param new_rank] (0..max_rank) for free, requirements ignored. Bought
## stars are topped up so no star is spent that was not bought. False when unknown, hidden or unchanged.
static func set_rank(familiar_id: StringName, star_id: StringName, new_rank: int) -> bool:
	var chart: StarChartData = chart_of(familiar_id)
	var star: StarData = chart.find_star(star_id) if chart != null else null
	if star == null or not chart.is_star_revealed(star):
		return false
	var target: int = clampi(new_rank, 0, star.max_rank)
	var ranks: Dictionary[StringName, int] = ranks_of(familiar_id)
	if ranks.get(star_id, 0) == target:
		return false
	ranks[star_id] = target
	GameState.set_star_ranks(familiar_id, ranks)
	var missing: int = spent(familiar_id) - bought(familiar_id)
	if missing > 0:
		GameState.set_stars_bought(familiar_id, bought(familiar_id) + missing)
	return true


## Debug: forgets every star bought and spent (the price starts over).
static func reset(familiar_id: StringName) -> void:
	GameState.set_star_ranks(familiar_id, {} as Dictionary[StringName, int])
	GameState.set_stars_bought(familiar_id, 0)
#endregion


## Stars of [param familiar_id] with a rank, counting the root and revealed constellations only.
static func lit_count(familiar_id: StringName) -> int:
	return count_lit(chart_of(familiar_id), ranks_of(familiar_id))


## Stars of [param familiar_id] that can be lit at all: the root plus the stars of revealed constellations.
static func total_count(familiar_id: StringName) -> int:
	var chart: StarChartData = chart_of(familiar_id)
	return chart.revealed_stars().size() if chart != null else 0


## How many of [param chart]'s revealed stars (root included) have a rank in [param ranks].
static func count_lit(chart: StarChartData, ranks: Dictionary) -> int:
	if chart == null:
		return 0
	var n: int = 0
	for star: StarData in chart.revealed_stars():
		if int(ranks.get(star.id, 0)) > 0:
			n += 1
	return n
