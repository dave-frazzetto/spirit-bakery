class_name RewardPool
extends Resource
## The cards that can be offered after a won combat (SDD 7.11) and how an offer
## is put together. Edit `data/dungeon/reward_pool.tres`.

## The folder scanned for the cards that may be offered (every card with "In reward pool" on, see
## [member CardData.in_reward_pool]; inactive, tokens, hexed and Legendary cards never). Empty = no scan (a pool built in memory).
@export_dir var scan_dir: String = ""
## An explicit card list, used instead of the scan when it is not empty. Not saved: tests and sims inject cards here to
## stay free of designer data. Rarity is read from each card.
var cards: Array[CardData] = []
var _scanned: Array[CardData] = []
var _did_scan: bool = false
## How many cards an offer shows.
@export_range(1, 6) var offer_size: int = 3
## Levels up to and including this one offer commons only (0% uncommon, 0% rare); the ramp below is unchanged after it.
@export_range(0, 20) var common_only_levels: int = 2
## Rarity by map depth (SDD dreams card pool FR-25), the same for every fight and the bone shop. Level 1 is the
## first map node. Each offer slot rolls independently; common takes the rest.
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


## The cards an offer may draw from: [member cards] when set, else the scan of [member scan_dir] (once). Only cards with
## [member CardData.in_reward_pool] on, never an inactive card ([method CardData.is_active]: inactive beats In reward pool),
## a token, a hexed, a hidden or a Legendary card, no duplicates, no empty slot.
func available_cards() -> Array[CardData]:
	var source: Array[CardData] = cards
	if source.is_empty() and not scan_dir.is_empty():
		if not _did_scan:
			_scanned = CardLibrary.load_cards(scan_dir)
			_did_scan = true
		source = _scanned
	var out: Array[CardData] = []
	for card: CardData in source:
		if card == null or not card.is_active() or not card.in_reward_pool or card.token or card.hexed or card.hidden or card.rarity == CardData.Rarity.LEGENDARY or out.has(card):
			continue
		out.append(card)
	return out
