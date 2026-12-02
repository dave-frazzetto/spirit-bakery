class_name ShopSettings
extends Resource
## Prices and stock of the bone shop (the blind spirit's room). Edit `data/dungeon/shop_settings.tres`.
## All numbers are prototype placeholders; the balance pass comes later.

## Cards for sale on each visit, drawn from the map's reward pool like a normal reward offer.
@export_range(1, 10) var stock_size: int = 5
## Chance that the stock holds one rare card.
@export_range(0.0, 1.0, 0.01) var rare_chance: float = 0.5
@export_group("Prices (bones)")
@export_range(0, 999) var price_common: int = 15
@export_range(0, 999) var price_uncommon: int = 25
@export_range(0, 999) var price_rare: int = 40
## Price of the first card removal of the run ...
@export_range(0, 999) var removal_price: int = 20
## ... plus this much for every card already removed at a shop this run.
@export_range(0, 999) var removal_price_step: int = 10


func price_of(card: CardData) -> int:
	if card == null:
		return 0
	match card.rarity:
		CardData.Rarity.RARE:
			return price_rare
		CardData.Rarity.UNCOMMON:
			return price_uncommon
	return price_common
