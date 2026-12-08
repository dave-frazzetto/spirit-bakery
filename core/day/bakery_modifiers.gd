class_name BakeryModifiers
extends RefCounted
## The summed effects of every owned bakery upgrade (PRD bakery-day-loop FR-14). Node-free: the shop opening, the
## night shift yield and spoilage and the garden read it. Built fresh whenever needed, never cached, so buying or
## removing an upgrade takes effect at once.

const CATALOG_PATH := "res://data/bakery/upgrade_catalog.tres"

## Tests inject an in-memory catalog here; null reads the designer file above.
static var catalog_override: UpgradeCatalog = null

## Extra walk-in customers each opening.
var extra_walk_ins: int = 0
## Extra pastries per baked batch.
var extra_yield_per_batch: int = 0
## Obols each walk-in pays for a drink.
var drink_income: int = 0
var ingredients_never_spoil: bool = false
## Tables and chairs in the shop front.
var cafe_tables: bool = false
## The kitchen garden is open.
var garden: bool = false


## The upgrade catalog (override or designer file; empty when missing).
static func catalog() -> UpgradeCatalog:
	if catalog_override != null:
		return catalog_override
	return load(CATALOG_PATH) as UpgradeCatalog if ResourceLoader.exists(CATALOG_PATH) else UpgradeCatalog.new()


## Sums the effects of the upgrades of [param catalog] whose id is in [param owned] (unknown ids are ignored,
## duplicates count once).
static func from_owned(p_catalog: UpgradeCatalog, owned: Array[StringName]) -> BakeryModifiers:
	var mods := BakeryModifiers.new()
	if p_catalog == null:
		return mods
	var counted: Dictionary[StringName, bool] = {}
	for upgrade: BakeryUpgrade in p_catalog.upgrades:
		if upgrade == null or not owned.has(upgrade.id) or counted.has(upgrade.id):
			continue
		counted[upgrade.id] = true
		mods.extra_walk_ins += upgrade.extra_walk_ins
		mods.extra_yield_per_batch += upgrade.extra_yield_per_batch
		mods.drink_income += upgrade.drink_income
		mods.ingredients_never_spoil = mods.ingredients_never_spoil or upgrade.ingredients_never_spoil
		mods.cafe_tables = mods.cafe_tables or upgrade.unlocks_cafe_tables
		mods.garden = mods.garden or upgrade.unlocks_garden
	return mods


## The modifiers of the upgrades owned in GameState.
static func current() -> BakeryModifiers:
	return from_owned(catalog(), GameState.bakery_upgrades)


## Clears the test override.
static func reset_overrides() -> void:
	catalog_override = null
