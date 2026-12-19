class_name UpgradeShop
extends RefCounted
## Buying bakery upgrades with Obols (PRD bakery-day-loop FR-12, FR-13, FR-16). The pure queries take their inputs;
## [method buy], [method grant] and [method remove] change GameState and emit EventBus.bakery_upgrades_changed. The
## catalog is [method BakeryModifiers.catalog].


## Upgrades shown in the shop, catalog order: the active ones whose requirements are all owned (owned ones included).
static func visible_upgrades(catalog: UpgradeCatalog, owned: Array[StringName]) -> Array[BakeryUpgrade]:
	var out: Array[BakeryUpgrade] = []
	if catalog == null:
		return out
	for upgrade: BakeryUpgrade in catalog.upgrades:
		if upgrade != null and upgrade.is_active() and requirements_met(upgrade, owned):
			out.append(upgrade)
	return out


static func requirements_met(upgrade: BakeryUpgrade, owned: Array[StringName]) -> bool:
	for id: StringName in upgrade.requires:
		if not owned.has(id):
			return false
	return true


## Active, not owned yet, requirements owned and affordable.
static func can_buy(upgrade: BakeryUpgrade, owned: Array[StringName], obols: int) -> bool:
	return upgrade != null and upgrade.is_active() and not owned.has(upgrade.id) and requirements_met(upgrade, owned) and obols >= upgrade.cost


## Buys the catalog upgrade [param id] with GameState's Obols; false (nothing changes) when it cannot be bought.
static func buy(id: StringName) -> bool:
	var upgrade: BakeryUpgrade = BakeryModifiers.catalog().find(id)
	if not can_buy(upgrade, GameState.bakery_upgrades, GameState.obols):
		return false
	GameState.add_obols(-upgrade.cost)
	_own(id)
	return true


## Debug: owns [param id] for free (requirements ignored). False when unknown or already owned.
static func grant(id: StringName) -> bool:
	if BakeryModifiers.catalog().find(id) == null or GameState.bakery_upgrades.has(id):
		return false
	_own(id)
	return true


## Debug: removes [param id] from the owned upgrades (no refund; upgrades that require it stay owned).
static func remove(id: StringName) -> bool:
	if not GameState.bakery_upgrades.has(id):
		return false
	GameState.bakery_upgrades.erase(id)
	EventBus.bakery_upgrades_changed.emit()
	return true


static func _own(id: StringName) -> void:
	GameState.bakery_upgrades.append(id)
	EventBus.bakery_upgrades_changed.emit()
