class_name RarityPity
extends RefCounted
## The run's two rarity pity counters (ADR `reward-rarity-is-a-base-plus-two-pity-counters-clamped-by-a-per-room-ceiling`):
## settled level-up offers in a row that showed no uncommon-or-rare card ([member uncommon]) and no rare card
## ([member rare]). Each raises its chance by a step in [RewardPool]; the room's ceiling still clamps the chance, but the
## count keeps growing while clamped, so the first room whose ceiling opens is boosted. Only the offer the player
## finally took or skipped is recorded: never a Keen Eye reroll, the bone shop stock, a miniboss rare pick or the forced
## Moonlight first offer. Saved with the [RunState], reset with the run.

## Settled offers in a row with no uncommon or rare card.
var uncommon: int = 0
## Settled offers in a row with no rare card.
var rare: int = 0


## A level-up [param offer] was settled (taken or skipped): an uncommon or better resets [member uncommon], a rare
## resets [member rare], each counter without its rarity grows by one. An empty offer changes nothing.
func record(offer: Array[CardData]) -> void:
	if offer.is_empty():
		return
	var best: int = CardData.Rarity.COMMON
	for card: CardData in offer:
		if card != null and card.rarity != CardData.Rarity.LEGENDARY:
			best = maxi(best, card.rarity)
	uncommon = 0 if best >= CardData.Rarity.UNCOMMON else uncommon + 1
	rare = 0 if best >= CardData.Rarity.RARE else rare + 1
