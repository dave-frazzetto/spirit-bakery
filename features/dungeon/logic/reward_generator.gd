class_name RewardGenerator
extends RefCounted
## Builds the "pick one of three" reward offer after a won combat (SDD 7.11).
## Node-free and seeded. A rare card is added to an offer with the pool's
## [member RewardPool.rare_offer_chance]; the other slots hold common / uncommon
## cards, never the same card twice. Small or empty pools give smaller offers.

## NORMAL: optional fights (commons, uncommons, an occasional rare). GUARD: guard and boss
## fights, never a common; the rare share grows with the depth of the map node.
enum Tier { NORMAL, GUARD }

var pool: RewardPool


func _init(reward_pool: RewardPool = null) -> void:
	pool = reward_pool


## Offer for [param tier]; [param depth] is the 1-based [member MapNodeData.level].
func generate_offer(tier: Tier, depth: int, rng: RandomNumberGenerator) -> Array[CardData]:
	if tier == Tier.NORMAL:
		return generate(rng)
	var offer: Array[CardData] = []
	if pool == null:
		return offer
	var rares: Array[CardData] = []
	var uncommons: Array[CardData] = []
	for card: CardData in pool.cards:
		if card == null or rares.has(card) or uncommons.has(card):
			continue
		if card.rarity == CardData.Rarity.RARE:
			rares.append(card)
		elif card.rarity == CardData.Rarity.UNCOMMON:
			uncommons.append(card)
	var chance: float = guard_rare_chance(depth)
	for i: int in maxi(pool.offer_size, 0):
		var want_rare: bool = rng.randf() < chance
		var source: Array[CardData] = rares if want_rare else uncommons
		if source.is_empty():
			source = uncommons if want_rare else rares
		if source.is_empty():
			break
		var index: int = rng.randi_range(0, source.size() - 1)
		offer.append(source[index])
		source.remove_at(index)
	_shuffle(offer, rng)
	return offer


## Chance that one guard reward slot is rare at map level [param depth].
func guard_rare_chance(depth: int) -> float:
	if pool == null:
		return 0.0
	var raw: float = pool.guard_rare_chance_base + pool.guard_rare_chance_per_level * float(maxi(depth, 1) - 1)
	return clampf(raw, 0.0, pool.guard_rare_chance_max)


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
	# A pool without enough common / uncommon cards falls back on the rest of the rares.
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
	var weight: float = pool.common_weight if card.rarity == CardData.Rarity.COMMON else pool.uncommon_weight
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
