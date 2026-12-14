class_name StarChart
extends RefCounted
## Lighting the stars of a familiar's star chart with its currency: Obols when the chart sets none (Obi; ADR
## familiar-stars-cost-obols), else an ingredient (PRD familiar-constellations). The pure [method check]
## takes its inputs; [method light], [method grant], [method unlight] and [method reset] change GameState (whose
## setter emits EventBus.familiar_stars_changed). Lighting is permanent for the game: no refund, no respec; only New
## Game (and the debug menu) clears stars. Charts come from the roster of [method FamiliarModifiers.roster].

enum Verdict {
	## The star can be lit now.
	OK,
	## No such familiar, chart or star.
	UNKNOWN,
	## Already lit.
	LIT,
	## Its constellation is not revealed yet.
	HIDDEN,
	## A required star is not lit yet.
	LOCKED,
	## Not enough of the chart's currency.
	TOO_POOR,
}


## Whether [param star_id] of [param chart] can be lit with [param lit] stars already lit and [param held] of the
## chart's currency to spend.
static func check(chart: StarChartData, lit: Array[StringName], star_id: StringName, held: int) -> Verdict:
	var star: StarData = chart.find_star(star_id) if chart != null else null
	if star == null:
		return Verdict.UNKNOWN
	if lit.has(star_id):
		return Verdict.LIT
	if not chart.is_star_revealed(star):
		return Verdict.HIDDEN
	for required: StringName in star.requires:
		if not lit.has(required):
			return Verdict.LOCKED
	if held < star.cost:
		return Verdict.TOO_POOR
	return Verdict.OK


## Short player-facing reason for [param verdict] (empty for OK).
static func verdict_text(verdict: Verdict) -> String:
	match verdict:
		Verdict.UNKNOWN:
			return "Unknown star"
		Verdict.LIT:
			return "Already lit"
		Verdict.HIDDEN:
			return "Its constellation is still hidden"
		Verdict.LOCKED:
			return "Light the stars before it first"
		Verdict.TOO_POOR:
			return "Not enough Obols"
	return ""


## The star chart of familiar [param familiar_id] (null when it has none).
static func chart_of(familiar_id: StringName) -> StarChartData:
	var familiar: FamiliarData = FamiliarModifiers.roster().find(familiar_id)
	return familiar.star_chart if familiar != null else null


## Lit star ids of [param familiar_id] in GameState (a copy).
static func lit_stars(familiar_id: StringName) -> Array[StringName]:
	return GameState.get_lit_stars(familiar_id)


static func is_lit(familiar_id: StringName, star_id: StringName) -> bool:
	return lit_stars(familiar_id).has(star_id)


## How much of [param chart]'s currency GameState holds (0 without a chart): its Obols, or the ingredient count.
static func held(chart: StarChartData) -> int:
	if chart == null:
		return 0
	if chart.uses_obols():
		return GameState.obols
	return GameState.get_ingredient_count(chart.currency_id())


## Whether [param star_id] of [param familiar_id] can be lit now with GameState's stars and currency, minus
## [param reserved] of it set aside elsewhere (tonight's bake plan; only an ingredient currency can be reserved).
static func can_light(familiar_id: StringName, star_id: StringName, reserved: int = 0) -> Verdict:
	var chart: StarChartData = chart_of(familiar_id)
	return check(chart, lit_stars(familiar_id), star_id, held(chart) - maxi(reserved, 0))


## Lights [param star_id], paying its cost in the chart's currency at once (Obols or GameState's ingredients),
## never touching the [param reserved] amount; false (nothing changes) when [method can_light] says no.
static func light(familiar_id: StringName, star_id: StringName, reserved: int = 0) -> bool:
	if can_light(familiar_id, star_id, reserved) != Verdict.OK:
		return false
	var chart: StarChartData = chart_of(familiar_id)
	var cost: int = chart.find_star(star_id).cost
	if cost > 0:
		if chart.uses_obols():
			GameState.add_obols(-cost)
		elif not GameState.remove_ingredient(chart.currency_id(), cost):
			return false
	_add(familiar_id, star_id)
	return true


## Debug: lights [param star_id] for free, its requirements ignored. False when unknown, hidden or already lit.
static func grant(familiar_id: StringName, star_id: StringName) -> bool:
	var chart: StarChartData = chart_of(familiar_id)
	var star: StarData = chart.find_star(star_id) if chart != null else null
	if star == null or not chart.is_star_revealed(star) or is_lit(familiar_id, star_id):
		return false
	_add(familiar_id, star_id)
	return true


## Debug: puts [param star_id] out (no refund; stars that require it stay lit). False when it was not lit.
static func unlight(familiar_id: StringName, star_id: StringName) -> bool:
	var lit: Array[StringName] = lit_stars(familiar_id)
	if not lit.has(star_id):
		return false
	lit.erase(star_id)
	GameState.set_lit_stars(familiar_id, lit)
	return true


## Debug: puts out every star of [param familiar_id] (no refund).
static func reset(familiar_id: StringName) -> void:
	GameState.set_lit_stars(familiar_id, [] as Array[StringName])


## Lit stars of [param familiar_id] that count on the chart: the root and the stars of revealed constellations.
static func lit_count(familiar_id: StringName) -> int:
	return count_lit(chart_of(familiar_id), lit_stars(familiar_id))


## Stars of [param familiar_id] that can be lit at all: the root plus the stars of revealed constellations.
static func total_count(familiar_id: StringName) -> int:
	var chart: StarChartData = chart_of(familiar_id)
	return chart.revealed_stars().size() if chart != null else 0


## How many of [param chart]'s revealed stars (root included) are in [param lit].
static func count_lit(chart: StarChartData, lit: Array[StringName]) -> int:
	if chart == null:
		return 0
	var n: int = 0
	for star: StarData in chart.revealed_stars():
		if lit.has(star.id):
			n += 1
	return n


static func _add(familiar_id: StringName, star_id: StringName) -> void:
	var lit: Array[StringName] = lit_stars(familiar_id)
	lit.append(star_id)
	GameState.set_lit_stars(familiar_id, lit)
