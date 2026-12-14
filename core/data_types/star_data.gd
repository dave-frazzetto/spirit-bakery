class_name StarData
extends Resource
## One star of a familiar's star chart (PRD familiar-constellations). One `.tres` per star in
## `data/familiars/<familiar>/stars/`, listed in the familiar's [StarChartData]. Lighting it with the chart's currency
## ([StarChart.light]) is permanent for the game; lit ids live in `GameState.familiar_stars`. The effects of every lit
## star are summed by [FamiliarModifiers] and boost the witch (never the familiar).

## Stable id, unique inside its chart, stored in GameState.familiar_stars. Never change after release.
@export var id: StringName = &""
@export var display_name: String = "Star"
## What lighting it does, shown on the chart.
@export_multiline var description: String = ""
## Price in the chart's currency ([member StarChartData.currency]; Obols when none, as for Obi), paid when it is lit.
@export_range(0, 9999) var cost: int = 2
## Star ids (same chart) that must all be lit before this one can be lit: the lines of the constellation.
@export var requires: Array[StringName] = []
## Id of the [ConstellationData] it belongs to (empty for the chart's root star, which all constellations share).
@export var constellation: StringName = &""
## Where it sits on the chart, normalized: (0, 0) top left, (1, 1) bottom right, (0.5, 0.5) the centre. The chart
## scene scales it to its own size.
@export var position: Vector2 = Vector2(0.5, 0.5)

@export_group("Effects")
## Unlocks sacrificing a hand card for mana in dungeon fights (locked until a star with this is lit).
@export var unlocks_sacrifice: bool = false
## Added to the witch's max HP when a dungeon run starts (on top of GameState.max_health).
@export_range(0, 99) var max_health_bonus: int = 0
## HP the witch heals after every won fight of a run (capped at her max).
@export_range(0, 99) var heal_after_won_fight: int = 0
## Sequences of at least this many player cards deal [member sequence_damage_multiplier] damage (0 = no effect).
@export_range(0, 20) var sequence_damage_min_length: int = 0
## Multiplier of the witch's card damage while the sequence is long enough (1.0 = none). Several lit stars never
## stack: the highest applicable multiplier wins.
@export_range(1.0, 5.0, 0.05) var sequence_damage_multiplier: float = 1.0
## Block the witch starts every dungeon fight with.
@export_range(0, 99) var start_block: int = 0


## Short effect line built from the effect fields (the description is shown when set).
func effect_text() -> String:
	var parts: PackedStringArray = []
	if unlocks_sacrifice:
		parts.append("Sacrifice a card for mana in fights")
	if max_health_bonus > 0:
		parts.append("+%d max HP" % max_health_bonus)
	if heal_after_won_fight > 0:
		parts.append("Heal %d HP after each won fight" % heal_after_won_fight)
	if sequence_damage_min_length > 0 and sequence_damage_multiplier > 1.0:
		parts.append("Sequences of %d+ deal x%s damage" % [sequence_damage_min_length,
				String.num(sequence_damage_multiplier, 2)])
	if start_block > 0:
		parts.append("Start each fight with %d Block" % start_block)
	return ", ".join(parts)
