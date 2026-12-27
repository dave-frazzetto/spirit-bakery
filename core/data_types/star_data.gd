class_name StarData
extends Resource
## One star of a familiar's star chart (PRD familiar-constellations). One `.tres` per star in
## `data/familiars/<familiar>/stars/`, listed in the familiar's [StarChartData]. The player spends bought stars on it
## ([StarChart.spend]): the first lights it (rank 1), each next one adds a rank up to [member max_rank]. Ranks live in
## `GameState.familiar_stars`. Every effect field below is the value PER RANK (value x rank), except the pairs with a
## `_per_rank` partner (max Moonlight, Second Wind): the first field is rank 1, the partner what each next rank adds.
## The effects of every ranked star are summed by [FamiliarModifiers] and boost the witch (never the familiar).

## Stable id, unique inside its chart, stored in GameState.familiar_stars. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Star"
## Optional flavour line shown above the effect lines on the chart (the effect lines are built from the fields).
@export_multiline var description: String = ""
## How many stars can be spent on it: 1 lights it, each further one is a rank.
@export_range(1, 3) var max_rank: int = 1
## Star ids (same chart) that must all have rank 1 or more before this one can be lit: the lines of the constellation.
@export var requires: Array[StringName] = []
## Id of the [ConstellationData] it belongs to (empty for the chart's root star, which all constellations share).
@export var constellation: StringName = &""
## Where it sits on the chart, normalized: (0, 0) top left, (1, 1) bottom right, (0.5, 0.5) the centre. The chart
## scene scales it to its own size.
@export var position: Vector2 = Vector2(0.5, 0.5)

@export_group("Effects (per rank)")
## Unlocks sacrificing a hand card for mana in dungeon fights (any rank; locked until a star with this is lit).
@export var unlocks_sacrifice: bool = false
## Added to the witch's max HP when a dungeon run starts (on top of GameState.max_health), per rank.
@export_range(0, 999, 1, "or_greater") var max_health_bonus: int = 0
## HP the witch heals after every won fight of a run (capped at her max), per rank.
@export_range(0, 999, 1, "or_greater") var heal_after_won_fight: int = 0
## Block the witch starts every dungeon fight with, per rank.
@export_range(0, 999, 1, "or_greater") var start_block: int = 0
## Extra bones every defeated enemy of the encounter gives (spawned enemies still give none), per rank.
@export_range(0, 99) var bones_per_enemy: int = 0
## Extra ingredients of the spot's first yield on every press of a gathering spot, per rank.
@export_range(0, 99) var gather_bonus: int = 0
## Free rerolls per run (shared by every Obi level-up offer and the bone shop stock), per rank.
@export_range(0, 99) var rerolls: int = 0
## Extra damage percent while the witch is at or below [member low_health_percent] of her max HP, per rank.
@export_range(0, 999, 1, "or_greater") var low_health_damage_percent: int = 0
## The share of max HP (percent) at or below which [member low_health_damage_percent] applies.
@export_range(1, 100) var low_health_percent: int = 50
## Extra damage percent against an enemy that has Block (shield charges are not pierced), per rank.
@export_range(0, 999, 1, "or_greater") var block_breaker_percent: int = 0
## Uses of Obi's Paw per fight, per rank (click Obi to arm it: the next card costs 0 mana).
@export_range(0, 9) var paw_uses: int = 0
## Moonlight gained at the start of every player turn, per rank.
@export_range(0, 99) var turn_moonlight: int = 0
## Raises the most Moonlight the meter holds in a dungeon fight ([member CombatSettings.moonlight_cap]) by this at rank 1.
@export_range(0, 99) var moonlight_cap_bonus: int = 0
## Added to [member moonlight_cap_bonus] for every rank above the first.
@export_range(0, 99) var moonlight_cap_bonus_per_rank: int = 0
## Once per run a lethal hit leaves the witch at this percent of her max HP at rank 1 (rounded up, at least 1).
@export_range(0, 100) var second_wind_percent: int = 0
## Added to [member second_wind_percent] for every rank above the first.
@export_range(0, 100) var second_wind_percent_per_rank: int = 0


## Second Wind's percent at [param rank] (0 when the star has none).
func second_wind_at(rank: int) -> int:
	if second_wind_percent <= 0 or rank < 1:
		return 0
	return mini(second_wind_percent + second_wind_percent_per_rank * (rank - 1), 100)


## The max Moonlight added at [param rank] (0 when the star has none).
func moonlight_cap_at(rank: int) -> int:
	if moonlight_cap_bonus <= 0 or rank < 1:
		return 0
	return moonlight_cap_bonus + moonlight_cap_bonus_per_rank * (rank - 1)


## The effect lines of the star at [param rank] (rank 0 reads as rank 1: what lighting it gives), built from the
## effect fields, joined with ", ". Empty when the star has no effect. Percentages only, never multipliers.
func effect_text(rank: int = 1) -> String:
	var n: int = maxi(rank, 1)
	var parts: PackedStringArray = []
	if unlocks_sacrifice:
		parts.append("Sacrifice a card for mana in fights")
	if max_health_bonus > 0:
		parts.append("+%d max HP" % (max_health_bonus * n))
	if heal_after_won_fight > 0:
		parts.append("Heal %d HP after each won fight" % (heal_after_won_fight * n))
	if start_block > 0:
		parts.append("Start each fight with %d Block" % (start_block * n))
	if bones_per_enemy > 0:
		parts.append("+%d bone per defeated enemy" % (bones_per_enemy * n))
	if gather_bonus > 0:
		parts.append("+%d ingredient per gathering press" % (gather_bonus * n))
	if rerolls > 0:
		parts.append("%d free reroll%s per run (card offers, bone shop)" % [rerolls * n, "" if rerolls * n == 1 else "s"])
	if low_health_damage_percent > 0:
		parts.append("+%d%% damage at or below %d%% HP" % [low_health_damage_percent * n, low_health_percent])
	if block_breaker_percent > 0:
		parts.append("+%d%% damage to enemies with Block" % (block_breaker_percent * n))
	if paw_uses > 0:
		parts.append("Obi's Paw: %d use%s per fight, click Obi, the next card costs 0 mana" % [paw_uses * n, "" if paw_uses * n == 1 else "s"])
	if turn_moonlight > 0:
		parts.append("+%d Moonlight at the start of every turn" % (turn_moonlight * n))
	if moonlight_cap_bonus > 0:
		parts.append("+%d max Moonlight" % moonlight_cap_at(n))
	if second_wind_percent > 0:
		parts.append("Once per run, a lethal hit leaves you at %d%% HP" % second_wind_at(n))
	return ", ".join(parts)
