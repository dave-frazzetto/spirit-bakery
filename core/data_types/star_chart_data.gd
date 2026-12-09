class_name StarChartData
extends Resource
## A familiar's star chart (PRD familiar-constellations): a root star shared by every constellation, the
## constellations and all their stars. Read-only data; the rules are in [StarChart] (core/familiars).

## Id of the star every constellation grows from (it has no requirements and belongs to no constellation).
@export var root_star: StringName = &""
@export var constellations: Array[ConstellationData] = []
@export var stars: Array[StarData] = []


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
