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
## Extra bones per defeated enemy of an encounter.
var bones_per_enemy: int = 0
## Extra ingredients per gathering press.
var gather_bonus: int = 0
## Free rerolls per run.
var rerolls: int = 0
var low_health_damage_percent: int = 0
var low_health_percent: int = 50
var block_breaker_percent: int = 0
var paw_uses: int = 0
var turn_moonlight: int = 0
## Added to the most Moonlight the meter holds in a fight.
var moonlight_cap_bonus: int = 0
## Second Wind's percent (the best one of the ranked stars), 0 = none.
var second_wind_percent: int = 0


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


## Adds [param star]'s effects at [param rank] (per-rank values times the rank; max Moonlight and Second Wind have
## their own value per rank, [method StarData.moonlight_cap_at], [method StarData.second_wind_at]).
func add_star(star: StarData, rank: int = 1) -> void:
	sacrifice_unlocked = sacrifice_unlocked or star.unlocks_sacrifice
	max_health_bonus += star.max_health_bonus * rank
	heal_after_won_fight += star.heal_after_won_fight * rank
	start_block += star.start_block * rank
	bones_per_enemy += star.bones_per_enemy * rank
	gather_bonus += star.gather_bonus * rank
	rerolls += star.rerolls * rank
	if star.low_health_damage_percent > 0:
		low_health_damage_percent += star.low_health_damage_percent * rank
		low_health_percent = star.low_health_percent
	block_breaker_percent += star.block_breaker_percent * rank
	paw_uses += star.paw_uses * rank
	turn_moonlight += star.turn_moonlight * rank
	moonlight_cap_bonus += star.moonlight_cap_at(rank)
	second_wind_percent = maxi(second_wind_percent, star.second_wind_at(rank))


## The fight-time part for a [CombatRequest]. [param second_wind_spent]: Second Wind was already used this run (the
## passive is then left out).
func to_witch_passives(second_wind_spent: bool = false) -> WitchPassives:
	var passives := WitchPassives.new()
	passives.sacrifice_unlocked = sacrifice_unlocked
	passives.start_block = start_block
	passives.low_health_damage_percent = low_health_damage_percent
	passives.low_health_percent = low_health_percent
	passives.block_breaker_percent = block_breaker_percent
	passives.paw_uses = paw_uses
	passives.turn_moonlight = turn_moonlight
	passives.moonlight_cap_bonus = moonlight_cap_bonus
	passives.second_wind_percent = 0 if second_wind_spent else second_wind_percent
	return passives
