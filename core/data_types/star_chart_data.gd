class_name StarChartData
extends Resource
## A familiar's star chart (PRD familiar-constellations): a root star shared by every constellation, the
## constellations and all their stars. Read-only data; the rules are in [StarChart] (core/familiars).

## Price of the first star bought, in Obols (ADR familiar-stars-are-a-capped-point-currency-bought-with-obols).
@export_range(0, 9999) var star_base_price: int = 10
## What each further star costs more than the one before: the n-th star bought costs base + step * (n - 1).
@export_range(0, 999) var star_price_step: int = 5
## Stars that can be bought: this fraction of the total ranks of the purchasable stars (rounded down).
@export_range(0.0, 1.0, 0.05) var cap_fraction: float = 0.6

## Id of the star every constellation grows from (it has no requirements and belongs to no constellation).
@export var root_star: StringName = &""
@export var constellations: Array[ConstellationData] = []
@export var stars: Array[StarData] = []


## Total ranks of the stars that can be spent on now: the root and the stars of revealed constellations (the
## unrevealed placeholder stars do not count).
func total_ranks() -> int:
	var n: int = 0
	for star: StarData in revealed_stars():
		n += star.max_rank
	return n


## Most stars the player can buy: floor([member cap_fraction] x [method total_ranks]).
func star_cap() -> int:
	return floori(cap_fraction * float(total_ranks()) + 0.0001)


## Obols the next star costs when [param bought] stars were bought so far (respec never lowers it).
func star_price(bought: int) -> int:
	return star_base_price + star_price_step * maxi(bought, 0)


## The star with [param id], or null.
func find_star(id: StringName) -> StarData:
	for star: StarData in stars:
		if star != null and star.id == id:
			return star
	return null


## The constellation with [param id], or null.
func find_constellation(id: StringName) -> ConstellationData:
	for constellation: ConstellationData in constellations:
		if constellation != null and constellation.id == id:
			return constellation
	return null


## Whether [param star] belongs to a revealed constellation (the root always counts as revealed).
func is_star_revealed(star: StarData) -> bool:
	if star == null:
		return false
	if star.id == root_star or star.constellation == &"":
		return true
	var constellation: ConstellationData = find_constellation(star.constellation)
	return constellation != null and constellation.revealed


## Stars of [param constellation_id], chart order (the root excluded).
func stars_of(constellation_id: StringName) -> Array[StarData]:
	var out: Array[StarData] = []
	for star: StarData in stars:
		if star != null and star.id != root_star and star.constellation == constellation_id:
			out.append(star)
	return out


## Stars that can ever be lit now: the root plus the stars of revealed constellations, chart order.
func revealed_stars() -> Array[StarData]:
	var out: Array[StarData] = []
	for star: StarData in stars:
		if is_star_revealed(star):
			out.append(star)
	return out
