class_name FamiliarModifiers
extends RefCounted
## The summed effects of every lit star of every familiar (PRD familiar-constellations). Node-free: the dungeon run
## reads it when a run starts (max HP, heal after a won fight) and turns it into the [WitchPassives] of each fight
## (start block, sequence damage). Built fresh whenever needed, never cached, so lighting a star takes effect at the
## next run.

const ROSTER_PATH := "res://data/familiars/familiar_roster.tres"

## Tests inject an in-memory roster here; null reads the designer file above.
static var roster_override: FamiliarRoster = null

## Whether a lit star unlocks sacrificing a card for mana in dungeon fights.
var sacrifice_unlocked: bool = false
## Added to the witch's max HP at the start of a run.
var max_health_bonus: int = 0
## HP healed after each won fight of a run.
var heal_after_won_fight: int = 0
## Block at the start of every dungeon fight.
var start_block: int = 0
## Minimum sequence length -> damage multiplier (the highest per length is kept). Never stacked: see
## [method sequence_multiplier].
var sequence_damage: Dictionary[int, float] = {}


## The familiar roster (override or designer file; empty when missing).
static func roster() -> FamiliarRoster:
	if roster_override != null:
		return roster_override
	return load(ROSTER_PATH) as FamiliarRoster if ResourceLoader.exists(ROSTER_PATH) else FamiliarRoster.new()


## Sums the stars of [param p_roster]'s charts whose ids are lit in [param lit] (familiar id -> lit star ids).
## Only revealed stars count (the root and stars of revealed constellations), as on the chart's counter. Unknown
## familiars and star ids are ignored; a star listed twice counts once.
static func from_lit(p_roster: FamiliarRoster, lit: Dictionary) -> FamiliarModifiers:
	var mods := FamiliarModifiers.new()
	if p_roster == null:
		return mods
	for familiar: FamiliarData in p_roster.familiars:
		if familiar == null or familiar.star_chart == null or not lit.has(familiar.id):
			continue
		var ids: Array = lit[familiar.id]
		for star: StarData in familiar.star_chart.revealed_stars():
			if star == null or not ids.has(star.id):
				continue
			mods.add_star(star)
	return mods


## The modifiers of the stars lit in GameState.
static func current() -> FamiliarModifiers:
	return from_lit(roster(), GameState.familiar_stars)


## Clears the test override.
static func reset_overrides() -> void:
	roster_override = null


## Adds [param star]'s effects.
func add_star(star: StarData) -> void:
	sacrifice_unlocked = sacrifice_unlocked or star.unlocks_sacrifice
	max_health_bonus += star.max_health_bonus
	heal_after_won_fight += star.heal_after_won_fight
	start_block += star.start_block
	if star.sequence_damage_min_length > 0 and star.sequence_damage_multiplier > 1.0:
		var length: int = star.sequence_damage_min_length
		sequence_damage[length] = maxf(sequence_damage.get(length, 1.0), star.sequence_damage_multiplier)


## The damage multiplier for a sequence of [param length] player cards: the highest applicable one, 1.0 when none.
func sequence_multiplier(length: int) -> float:
	return WitchPassives.best_multiplier(sequence_damage, length)


## The fight-time part (sacrifice, start block, sequence damage) for a [CombatRequest].
func to_witch_passives() -> WitchPassives:
	var passives := WitchPassives.new()
	passives.sacrifice_unlocked = sacrifice_unlocked
	passives.start_block = start_block
	passives.sequence_damage = sequence_damage.duplicate()
	return passives
