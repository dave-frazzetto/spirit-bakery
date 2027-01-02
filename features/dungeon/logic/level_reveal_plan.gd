class_name LevelRevealPlan
extends RefCounted
## The rules of the level-up reveal (PRD `level-up-crystal-ball-reveal`), node-free: the order the cards of an offer
## lie and flip in, and what each flip plays. [LevelReveal] animates the steps.

## What a flip plays. PLAIN is the quick re-deal of a reroll: the same for every rarity.
enum Effect { PLAIN, COMMON, UNCOMMON, RARE }


## One card's turn to flip.
class Step:
	extends RefCounted
	## Slot of the card in the sorted offer.
	var index: int = 0
	var card: CardData
	var effect: Effect = Effect.COMMON
	## Shake before the flip: how long, and its strength (drawn pixels) at the start and at the end.
	var shake_seconds: float = 0.0
	var shake_from: float = 0.0
	var shake_to: float = 0.0
	## Flight around the viewer between the shake and the flip.
	var flight_seconds: float = 0.0
	var flip_seconds: float = 0.0
	## Wait after the flip, before the next card's turn (0 after the last card).
	var pause_seconds: float = 0.0


## [param offer] by ascending rarity; cards of the same rarity keep their order. The one place an offer is sorted.
static func sorted(offer: Array[CardData]) -> Array[CardData]:
	var result: Array[CardData] = []
	for rarity: int in CardData.Rarity.values():
		for card: CardData in offer:
			if card.rarity == rarity:
				result.append(card)
	return result


## The flips of [param offer] (already sorted), left to right. [param plain]: a reroll's quick re-deal.
static func steps(offer: Array[CardData], settings: LevelRevealSettings, plain: bool = false) -> Array[Step]:
	var result: Array[Step] = []
	for i: int in offer.size():
		var step := Step.new()
		step.index = i
		step.card = offer[i]
		step.effect = Effect.PLAIN if plain else effect_of(offer[i].rarity)
		step.flip_seconds = settings.redeal_flip_seconds if plain else settings.flip_seconds
		match step.effect:
			Effect.UNCOMMON:
				step.shake_seconds = settings.uncommon_shake_seconds
				step.shake_from = settings.uncommon_shake
				step.shake_to = settings.uncommon_shake
			Effect.RARE:
				# It starts like an uncommon, then goes on and grows.
				step.shake_seconds = settings.rare_shake_seconds
				step.shake_from = settings.uncommon_shake
				step.shake_to = settings.rare_shake
				step.flight_seconds = settings.rare_flight_seconds
		if i < offer.size() - 1:
			step.pause_seconds = settings.redeal_pause_seconds if plain else settings.card_pause_seconds
		result.append(step)
	return result


static func effect_of(rarity: CardData.Rarity) -> Effect:
	match rarity:
		CardData.Rarity.COMMON:
			return Effect.COMMON
		CardData.Rarity.UNCOMMON:
			return Effect.UNCOMMON
	return Effect.RARE
