class_name RewardPool
extends Resource
## The cards that can be offered after a won combat (SDD 7.11) and how an offer
## is put together. Edit `data/dungeon/reward_pool.tres`.

## Every card that may be offered. Rarity is read from each card.
@export var cards: Array[CardData] = []
## How many cards an offer shows.
@export_range(1, 6) var offer_size: int = 3
## Rarity by map depth (SDD dreams card pool FR-25), the same for every fight and the bone shop. Level 1 is the
## first map node. Each offer slot rolls independently; common takes the rest.
## Levels up to and including this one offer commons only (0% uncommon, 0% rare); the ramp below is unchanged after it.
@export_range(0, 20) var common_only_levels: int = 2
## Uncommon chance per level above the first ...
@export_range(0.0, 1.0, 0.01) var uncommon_per_level: float = 0.12
## ... but never more than this.
@export_range(0.0, 1.0, 0.01) var uncommon_cap: float = 0.5
## Rare chance per level above the second ...
@export_range(0.0, 1.0, 0.01) var rare_per_level: float = 0.06
## ... but never more than this.
@export_range(0.0, 1.0, 0.01) var rare_cap: float = 0.3
## Build affinity (PRD dream-deck): every card of a dream school already in the deck makes that school's cards this
## much more likely in an offer (0.5 = each such card adds half the base weight), so a build can come together in a
## short run.
@export_range(0.0, 5.0, 0.05) var school_weight_per_card: float = 0.5
