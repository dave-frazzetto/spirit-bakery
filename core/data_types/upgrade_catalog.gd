class_name UpgradeCatalog
extends Resource
## Every bakery upgrade on sale (PRD bakery-day-loop FR-12). Edit `data/bakery/upgrade_catalog.tres`; the order
## here is the order of the spell book's Upgrades pages.

@export var upgrades: Array[BakeryUpgrade] = []


## The upgrade with [param id], or null.
func find(id: StringName) -> BakeryUpgrade:
	for upgrade: BakeryUpgrade in upgrades:
		if upgrade != null and upgrade.id == id:
			return upgrade
	return null
