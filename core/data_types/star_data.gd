class_name StarData
extends Resource
## One star of a familiar's star chart (PRD familiar-constellations). One `.tres` per star in
## `data/familiars/<familiar>/stars/`, listed in the familiar's [StarChartData]. The player spends bought stars on it
## ([StarChart.spend]): the first lights it (rank 1), each next one adds a rank up to [member max_rank]. Ranks live in
## `GameState.familiar_stars`. Every effect field below is the value PER RANK; the effects of every ranked star are
## summed by [FamiliarModifiers] (value x rank) and boost the witch (never the familiar).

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
@export_range(0, 99) var max_health_bonus: int = 0
## HP the witch heals after every won fight of a run (capped at her max), per rank.
@export_range(0, 99) var heal_after_won_fight: int = 0
## Block the witch starts every dungeon fight with, per rank.
@export_range(0, 99) var start_block: int = 0


## The effect lines of the star at [param rank] (rank 0 reads as rank 1: what lighting it gives), built from the
## effect fields, joined with ", ". Empty when the star has no effect.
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
	return ", ".join(parts)
