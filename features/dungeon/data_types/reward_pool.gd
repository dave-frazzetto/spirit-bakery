class_name RewardPool
extends Resource
## The cards that can be offered after a won combat (SDD 7.11) and how an offer
## is put together. Edit `data/dungeon/reward_pool.tres`.

## Every card that may be offered. Rarity is read from each card.
@export var cards: Array[CardData] = []
## How many cards an offer shows.
@export_range(1, 6) var offer_size: int = 3
## Chance that an offer contains one rare card (about one offer in three).
@export_range(0.0, 1.0, 0.01) var rare_offer_chance: float = 1.0 / 3.0
## Relative chance of a common card being picked for a free slot.
@export_range(0.0, 10.0, 0.05) var common_weight: float = 1.0
## Relative chance of an uncommon card being picked for a free slot.
@export_range(0.0, 10.0, 0.05) var uncommon_weight: float = 0.6
## Build affinity (PRD dream-deck): every card of a dream school already in the deck makes that school's cards this
## much more likely in an offer (0.5 = each such card adds half the base weight), so a build can come together in a
## short run.
@export_range(0.0, 5.0, 0.05) var school_weight_per_card: float = 0.5
## Guard rewards (never a common): chance that a slot is rare at depth 1 ...
@export_range(0.0, 1.0, 0.01) var guard_rare_chance_base: float = 0.15
## ... plus this much for every further map level ...
@export_range(0.0, 1.0, 0.01) var guard_rare_chance_per_level: float = 0.1
## ... but never more than this.
@export_range(0.0, 1.0, 0.01) var guard_rare_chance_max: float = 0.75
