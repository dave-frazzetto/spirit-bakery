class_name CombatSettings
extends Resource
## Designer-tunable combat rule settings (SDD 7.3 "one setting", 11.1). Edit `data/combat/combat_settings.tres`.

## The player turn ends by itself as soon as no hand card can be played any more, even after sacrificing
## the others for mana (second prototype SDD). The End Turn button still works at any time.
@export var auto_end_turn: bool = true
@export_group("Mana")
## The mana pool is set to this at the start of every player turn (unspent mana is lost at the end of the
## turn, never carried over).
@export_range(0, 12) var mana_per_turn: int = 3
## Mana gained by sacrificing any hand card (flat: every card gives the same).
@export_range(0, 5) var sacrifice_mana: int = 1
@export_group("")
@export_group("Sequence combinations")
## A card may cost up to [member max_cost_step] more than the previous one.
@export var allow_ascending: bool = true
## A card may cost up to [member max_cost_step] less than the previous one. Off in the current rules.
@export var allow_descending: bool = false
## A card may repeat the previous cost.
@export var allow_same_cost: bool = true
## A card may share the previous colour (card kind: attack, defense, utility).
@export var allow_same_kind: bool = true
## A Wildcard card ([member CardData.wildcard]) links to any card, before and after it.
@export var allow_wildcard: bool = true
## Largest cost difference that still counts as ascending or descending (1 = neighbouring costs only).
@export_range(1, 5) var max_cost_step: int = 1
@export_group("")
## Label of the witch's sequence damage passive from lit familiar stars (shown as a trait line under her, see
## [method WitchPassives.describe]).
@export var sequence_might_name: String = "Lantern's Might"
## Cards drawn at the start of each player turn. The whole hand is discarded at the end of the turn, so every turn
## starts with a fresh hand of this size (SDD 6 FR-6). Draws by effects have no per-turn limit.
@export_range(1, 12) var hand_size: int = 3
@export_group("Enemies")
## Most enemies alive at once (SDD 6 FR-32): a spawn (a split) past it fails.
@export_range(1, 8) var max_living_enemies: int = 4
@export_group("")
@export_group("Moonlight")
## Template of the witch's Moonlight status (the meter, PRD new-moonlight-meter: it fills as her cards resolve, spenders
## pay from it, only the end of her turn empties it). Null = a plain [MoonlightStatus] with id `moonlight`.
@export var moonlight: MoonlightStatus
## Most Moonlight the reserve meter holds at once, free plus locked (what the sequence's spenders paid); a gain with no
## room left is lost. 0 = no cap. Obi's Moonstruck star adds to it per fight ([method CombatEngine.moonlight_cap]);
## never write to it at run time. No card asks for more (test_combat_data checks it).
@export_range(0, 999) var moonlight_cap: int = 6
## Moonlight added after each resolution of a player card in the sequence (first play, replays, echoes; FR-1).
@export_range(0, 99) var moonlight_per_resolution: int = 1
@export_group("")


## The Moonlight status template ([member moonlight], or a default one).
func moonlight_template() -> MoonlightStatus:
	if moonlight != null:
		return moonlight
	var fallback := MoonlightStatus.new()
	fallback.id = &"moonlight"
	fallback.display_name = "Moonlight"
	return fallback


## The combinations switched on above, as [enum SequenceTracker.Combination] values.
func allowed_combinations() -> Array[SequenceTracker.Combination]:
	var out: Array[SequenceTracker.Combination] = []
	if allow_ascending:
		out.append(SequenceTracker.Combination.ASCENDING)
	if allow_descending:
		out.append(SequenceTracker.Combination.DESCENDING)
	if allow_same_cost:
		out.append(SequenceTracker.Combination.SAME_COST)
	if allow_same_kind:
		out.append(SequenceTracker.Combination.SAME_KIND)
	if allow_wildcard:
		out.append(SequenceTracker.Combination.WILDCARD)
	return out
