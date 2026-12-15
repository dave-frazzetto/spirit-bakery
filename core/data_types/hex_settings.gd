class_name HexSettings
extends Resource
## What hexing a card costs (PRD hexed-cards). Edit `data/bakery/hex_settings.tres`.

const DEFAULT_PATH := "res://data/bakery/hex_settings.tres"

## Obols for the first hex.
@export_range(0, 9999) var base_price: int = 20
## Obols added to the price for every copy already hexed in the deck (hex number n costs base + step * (n - 1)).
@export_range(0, 9999) var price_step: int = 10

static var _default: HexSettings


## The project settings (cached), or the built-in defaults when the file is missing.
static func get_default() -> HexSettings:
	if _default == null:
		_default = load(DEFAULT_PATH) as HexSettings if ResourceLoader.exists(DEFAULT_PATH) else HexSettings.new()
	return _default


## The Obols the hex after [param hexed_count] hexed copies costs.
func price_after(hexed_count: int) -> int:
	return base_price + price_step * maxi(hexed_count, 0)
