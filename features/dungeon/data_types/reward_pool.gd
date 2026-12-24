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
## Rarity of a level-up offer slot (Trello "pity counter with a depth ceiling", ADR
## `reward-rarity-is-a-base-plus-two-pity-counters-clamped-by-a-per-room-ceiling`): each chance is its base plus one
## step per settled offer in a row that showed none of it ([RarityPity]), never above the ceiling of the room (map
## level). The bone shop rolls with no pity. Each slot rolls independently; common takes the rest. Placeholder numbers.
## Uncommon chance of a slot with no pity.
@export_range(0.0, 1.0, 0.01) var uncommon_base: float = 0.15
## Added to the uncommon chance for every settled offer in a row with no uncommon or rare card.
@export_range(0.0, 1.0, 0.01) var uncommon_pity_step: float = 0.08
## Rare chance of a slot with no pity.
@export_range(0.0, 1.0, 0.01) var rare_base: float = 0.03
## Added to the rare chance for every settled offer in a row with no rare card.
@export_range(0.0, 1.0, 0.01) var rare_pity_step: float = 0.04
## Highest uncommon chance by room: entry 0 is map level 1 (the abyss edge), entry 1 level 2, ...; the last entry holds
## for every deeper level. Empty = never uncommon.
@export var uncommon_ceiling_by_level: PackedFloat32Array = PackedFloat32Array([0.0, 0.3, 0.4, 0.45, 0.5])
## Highest rare chance by room, read like [member uncommon_ceiling_by_level]. 0 = no rare in that room, whatever the pity.
@export var rare_ceiling_by_level: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.15, 0.25, 0.3])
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


## The uncommon ceiling of 1-based map [param level] (see [member uncommon_ceiling_by_level]).
func uncommon_ceiling(level: int) -> float:
	return _ceiling(uncommon_ceiling_by_level, level)


## The rare ceiling of 1-based map [param level] (see [member rare_ceiling_by_level]).
func rare_ceiling(level: int) -> float:
	return _ceiling(rare_ceiling_by_level, level)


static func _ceiling(table: PackedFloat32Array, level: int) -> float:
	if table.is_empty():
		return 0.0
	return clampf(table[clampi(level - 1, 0, table.size() - 1)], 0.0, 1.0)
