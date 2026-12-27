class_name FamiliarRules
extends Resource
## The fight rules a familiar brings (ADR a-familiar-s-fight-rules-travel-with-its-deck-into-the-combat-request). A deck
## ([member DeckData.rules]) carries it into [member CombatRequest.rules]; the combat engine reads only this, never card
## or familiar names. A request without rules fights with Obi's: the Moonlight meter, card sacrifice, full healing.

## The meter the witch fills.
enum Meter {
	MOONLIGHT, ## Obi: +1 per card resolution, locked room (CombatSettings holds its numbers).
	FEAR, ## Oni: gained from enemy hits that take health and from health sacrifices, kept between turns.
}
## What the witch gives up for mana.
enum Sacrifice {
	CARD, ## Obi: a hand card (CombatSettings.sacrifice_mana).
	HEALTH, ## Oni: health, at a price that rises during the turn.
}

## The familiar these rules belong to ([member CombatRequest.familiar]).
@export var familiar: StringName = &"obi"
@export var meter: Meter = Meter.MOONLIGHT
@export var sacrifice: Sacrifice = Sacrifice.CARD
## In a fight, healing the witch only refills the health she lost since she last ended a turn (the grey part of the bar).
@export var heals_recent_loss_only: bool = false

@export_group("Fear")
@export_range(1, 99) var fear_cap: int = 10
## Fear gained for each enemy hit that takes health.
@export_range(0, 99) var fear_per_hit: int = 1
## Fear gained for each health sacrifice, however much health it costs.
@export_range(0, 99) var fear_per_sacrifice: int = 0

@export_group("Health sacrifice")
## Health the first sacrifice of a turn costs.
@export_range(1, 99) var first_price: int = 1
## Added to the price by each sacrifice of the same turn.
@export_range(0, 99) var price_step: int = 1
## Mana each sacrifice gives.
@export_range(1, 99) var mana_per_sacrifice: int = 1
