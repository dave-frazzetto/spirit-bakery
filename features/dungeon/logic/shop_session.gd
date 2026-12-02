class_name ShopSession
extends RefCounted
## Rules of one bone-shop visit (node-free, unit tested). The stock of a shop node is drawn once per run
## from the reward pool (seeded by the run) and kept in [member RunState.shop_stocks], so leaving and
## talking to the spirit again shows the same cards. Buying adds the card to the run deck; removing takes
## a card out of the run deck. Both cost bones; the deck never drops below [member RunState.min_deck_size].

var run: RunState
var settings: ShopSettings
var node_id: StringName


func _init(run_state: RunState, shop_settings: ShopSettings, pool: RewardPool, shop_node_id: StringName) -> void:
	run = run_state
	settings = shop_settings if shop_settings != null else ShopSettings.new()
	node_id = shop_node_id
	if not run.shop_stocks.has(node_id):
		run.shop_stocks[node_id] = _draw_stock(pool)


## Cards still for sale.
func get_stock() -> Array[CardData]:
	var stock: Array[CardData] = []
	stock.assign(run.shop_stocks.get(node_id, []))
	return stock


func price_at(index: int) -> int:
	var stock: Array = run.shop_stocks.get(node_id, [])
	if index < 0 or index >= stock.size():
		return -1
	return settings.price_of(stock[index] as CardData)


func can_buy(index: int) -> bool:
	var price: int = price_at(index)
	return price >= 0 and run.can_afford(price)


## Buys the card at [param index]: pays, adds it to the run deck, takes it off the shelf.
func buy(index: int) -> CardData:
	if not can_buy(index):
		return null
	var stock: Array = run.shop_stocks[node_id]
	var card: CardData = stock[index] as CardData
	run.spend_bones(price_at(index))
	stock.remove_at(index)
	run.add_card(card)
	return card


## What the next removal costs.
func removal_price() -> int:
	return settings.removal_price + settings.removal_price_step * run.shop_removals


func can_remove() -> bool:
	return run.can_remove_card() and run.can_afford(removal_price())


## Pays and removes the card at [param index] of the run deck.
func remove(index: int) -> bool:
	if not can_remove() or index < 0 or index >= run.deck.size():
		return false
	var price: int = removal_price()
	if not run.remove_card_at(index):
		return false
	run.spend_bones(price)
	run.shop_removals += 1
	return true


func _draw_stock(pool: RewardPool) -> Array[CardData]:
	if pool == null:
		return []
	# A throwaway copy sized for the shelf: the shared pool resource is never changed.
	var shelf: RewardPool = pool.duplicate() as RewardPool
	shelf.offer_size = settings.stock_size
	shelf.rare_offer_chance = settings.rare_chance
	return RewardGenerator.new(shelf).generate(run.rng)
