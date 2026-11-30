class_name RewardGenerator
extends RefCounted
## Builds the "pick one of three" reward offer after a won combat (SDD 7.11).
## Node-free and seeded. A rare card is added to an offer with the pool's
## [member RewardPool.rare_offer_chance]; the other slots hold common / medium
## cards, never the same card twice. Small or empty pools give smaller offers.

var pool: RewardPool


func _init(reward_pool: RewardPool = null) -> void:
	pool = reward_pool


func generate(rng: RandomNumberGenerator) -> Array[CardData]:
	var offer: Array[CardData] = []
	if pool == null:
		return offer
	var rares: Array[CardData] = []
	var others: Array[CardData] = []
	for card: CardData in pool.cards:
		if card == null or rares.has(card) or others.has(card):
			continue
		if card.rarity == CardData.Rarity.RARE:
			rares.append(card)
		else:
			others.append(card)
	var size: int = maxi(pool.offer_size, 0)
	if size == 0:
		return offer
	if not rares.is_empty() and rng.randf() < pool.rare_offer_chance:
		offer.append(rares[rng.randi_range(0, rares.size() - 1)])
	while offer.size() < size and not others.is_empty():
		var index: int = _pick_weighted(others, rng)
		offer.append(others[index])
		others.remove_at(index)
	# A pool without enough common / medium cards falls back on the rest of the rares.
	var spare_rares: Array[CardData] = []
	for card: CardData in rares:
		if not offer.has(card):
			spare_rares.append(card)
	while offer.size() < size and not spare_rares.is_empty():
		var rare_index: int = rng.randi_range(0, spare_rares.size() - 1)
		offer.append(spare_rares[rare_index])
		spare_rares.remove_at(rare_index)
	_shuffle(offer, rng)
	return offer


func _shuffle(cards: Array[CardData], rng: RandomNumberGenerator) -> void:
	for i: int in range(cards.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: CardData = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp


func _weight_of(card: CardData) -> float:
	var weight: float = pool.common_weight if card.rarity == CardData.Rarity.COMMON else pool.medium_weight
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
