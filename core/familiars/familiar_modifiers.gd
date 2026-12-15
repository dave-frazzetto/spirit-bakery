class_name FamiliarModifiers
extends RefCounted
## The summed effects of every ranked star of every familiar (PRD familiar-constellations): each star's per-rank
## value times its rank. Node-free: the dungeon run reads it when a run starts (max HP, heal after a won fight) and
## turns it into the [WitchPassives] of each fight (sacrifice, start block). Built fresh whenever needed, never
## cached, so spending a star takes effect at the next run.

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


## The familiar roster (override or designer file; empty when missing).
static func roster() -> FamiliarRoster:
	if roster_override != null:
		return roster_override
	return load(ROSTER_PATH) as FamiliarRoster if ResourceLoader.exists(ROSTER_PATH) else FamiliarRoster.new()


## Sums the stars of [param p_roster]'s charts by rank: [param ranks] is familiar id -> {star id -> rank}. Only
## revealed stars count (the root and stars of revealed constellations), a rank is clamped to the star's max_rank.
## Unknown familiars and star ids are ignored.
static func from_ranks(p_roster: FamiliarRoster, ranks: Dictionary) -> FamiliarModifiers:
	var mods := FamiliarModifiers.new()
	if p_roster == null:
		return mods
	for familiar: FamiliarData in p_roster.familiars:
		if familiar == null or familiar.star_chart == null or not ranks.has(familiar.id):
			continue
		var of_familiar: Dictionary = ranks[familiar.id]
		for star: StarData in familiar.star_chart.revealed_stars():
			if star == null or not of_familiar.has(star.id):
				continue
			var rank: int = clampi(int(of_familiar[star.id]), 0, star.max_rank)
			if rank > 0:
				mods.add_star(star, rank)
	return mods


## The modifiers of the stars ranked in GameState.
static func current() -> FamiliarModifiers:
	return from_ranks(roster(), GameState.familiar_stars)


## Clears the test override.
static func reset_overrides() -> void:
	roster_override = null


## Adds [param star]'s effects at [param rank] (per-rank values times the rank).
func add_star(star: StarData, rank: int = 1) -> void:
	sacrifice_unlocked = sacrifice_unlocked or star.unlocks_sacrifice
	max_health_bonus += star.max_health_bonus * rank
	heal_after_won_fight += star.heal_after_won_fight * rank
	start_block += star.start_block * rank


## The fight-time part (sacrifice, start block) for a [CombatRequest].
func to_witch_passives() -> WitchPassives:
	var passives := WitchPassives.new()
	passives.sacrifice_unlocked = sacrifice_unlocked
	passives.start_block = start_block
	return passives
