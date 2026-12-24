class_name RewardGenerator
extends RefCounted
## Builds the "pick one of three" reward offer after a won combat and the bone shop's stock.
## Node-free and seeded. Each slot rolls its rarity from the map level and the run's pity (see [method rarity_chances]); an empty
## rarity falls back to the next lower one, then upward. Never the same card twice; small pools give smaller offers.

var pool: RewardPool
## Cards per dream school in the player's deck (see [member RewardPool.school_weight_per_card]).
var _school_counts: Dictionary[int, int] = {}


func _init(reward_pool: RewardPool = null, deck: Array[CardData] = []) -> void:
	pool = reward_pool
	for card: CardData in deck:
		if card != null and card.school != CardData.School.NONE:
			_school_counts[card.school] = _school_counts.get(card.school, 0) + 1


## Chances for one slot at 1-based map [param level] (a [member MapNodeData.level]): x = uncommon, y = rare. Each is
## its base plus the [param pity] steps ([RarityPity], null = none), clamped by the room's ceiling. Common takes the
## rest; the sum is kept at 1 at most (rare first).
func rarity_chances(level: int, pity: RarityPity = null) -> Vector2:
	if pool == null:
		return Vector2.ZERO
	var uncommon_pity: int = pity.uncommon if pity != null else 0
	var rare_pity: int = pity.rare if pity != null else 0
	var rare: float = clampf(pool.rare_base + pool.rare_pity_step * float(rare_pity), 0.0, pool.rare_ceiling(level))
	var uncommon: float = clampf(pool.uncommon_base + pool.uncommon_pity_step * float(uncommon_pity), 0.0,
			pool.uncommon_ceiling(level))
	uncommon = clampf(uncommon, 0.0, 1.0 - rare)
	return Vector2(uncommon, rare)


## Offer at map [param level]; [param size] -1 means [member RewardPool.offer_size]. [param forced] (debug menu): the
## rarity of each slot ([enum CardData.Rarity]) in place of its roll; -1 or a missing entry rolls as usual. [param pity]:
## the run's counters (see [method rarity_chances]), read only: the caller records the offer once it is settled.
func generate_offer(level: int, rng: RandomNumberGenerator, size: int = -1, forced: Array[int] = [],
		pity: RarityPity = null) -> Array[CardData]:
	var offer: Array[CardData] = []
	if pool == null:
		return offer
	var commons: Array[CardData] = []
	var uncommons: Array[CardData] = []
	var rares: Array[CardData] = []
	for card: CardData in pool.available_cards():
		match card.rarity:
			CardData.Rarity.RARE:
				rares.append(card)
			CardData.Rarity.UNCOMMON:
				uncommons.append(card)
			_:
				commons.append(card)
	var chances: Vector2 = rarity_chances(level, pity)
	for i: int in maxi(pool.offer_size if size < 0 else size, 0):
		var roll: float = rng.randf()
		var rarity: int = forced[i] if i < forced.size() else -1
		if rarity < 0:
			rarity = CardData.Rarity.RARE if roll < chances.y \
					else CardData.Rarity.UNCOMMON if roll < chances.y + chances.x else CardData.Rarity.COMMON
		var source: Array[CardData]
		if rarity == CardData.Rarity.RARE:
			source = _first_filled([rares, uncommons, commons])
		elif rarity == CardData.Rarity.UNCOMMON:
			source = _first_filled([uncommons, commons, rares])
		else:
			source = _first_filled([commons, uncommons, rares])
		if source.is_empty():
			break
		var index: int = _pick_weighted(source, rng)
		offer.append(source[index])
		source.remove_at(index)
	_shuffle(offer, rng)
	return offer


## The first non-empty bucket of [param order] (the fallback chain), or an empty one.
func _first_filled(order: Array[Array]) -> Array[CardData]:
	for bucket: Array in order:
		if not bucket.is_empty():
			return bucket
	return []


func _shuffle(cards: Array[CardData], rng: RandomNumberGenerator) -> void:
	for i: int in range(cards.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: CardData = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


## Pick weight: the build affinity of the card's school.
func _weight_of(card: CardData) -> float:
	var weight: float = 1.0
	if card.school != CardData.School.NONE:
		weight *= 1.0 + pool.school_weight_per_card * float(_school_counts.get(card.school, 0))
	return maxf(weight, 0.0001)


func _pick_weighted(cards: Array[CardData], rng: RandomNumberGenerator) -> int:
	var total: float = 0.0
	for card: CardData in cards:
		total += _weight_of(card)
	var roll: float = rng.randf() * total
	for i: int in cards.size():
		roll -= _weight_of(cards[i])
		if roll < 0.0:
			return i
	return cards.size() - 1
