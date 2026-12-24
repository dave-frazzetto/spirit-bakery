class_name BakeryModifiers
extends RefCounted
## The summed effects of every owned bakery upgrade (PRD bakery-day-loop FR-14). Node-free: the shop opening, the
## night shift yield and spoilage and the garden read it. Built fresh whenever needed, never cached, so buying or
## removing an upgrade takes effect at once.

const CATALOG_PATH := "res://data/bakery/upgrade_catalog.tres"

## Tests inject an in-memory catalog here; null reads the designer file above.
static var catalog_override: UpgradeCatalog = null

## Recipe slots added to the bake plan.
var extra_plan_slots: int = 0
## Extra pastries per filled recipe slot of a bake.
var extra_pastries_per_slot: int = 0
var ingredients_never_spoil: bool = false
## The espresso machine stands behind the counter (PRD cafe-and-popularity FR-23).
var espresso_machine: bool = false
## The espresso mini game's milk station works: cappuccinos (PRD cafe-and-popularity FR-25).
var milk_steamer: bool = false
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
		mods.extra_plan_slots += upgrade.extra_plan_slots
		mods.extra_pastries_per_slot += upgrade.extra_pastries_per_slot
		mods.ingredients_never_spoil = mods.ingredients_never_spoil or upgrade.ingredients_never_spoil
		mods.espresso_machine = mods.espresso_machine or upgrade.unlocks_espresso_machine
		mods.milk_steamer = mods.milk_steamer or upgrade.unlocks_milk_steamer
		mods.garden = mods.garden or upgrade.unlocks_garden
	return mods


## The modifiers of the upgrades owned in GameState.
static func current() -> BakeryModifiers:
	return from_owned(catalog(), GameState.bakery_upgrades)


## Clears the test override.
static func reset_overrides() -> void:
	catalog_override = null
