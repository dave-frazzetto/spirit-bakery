class_name UpgradesPanel
extends BakeryPanel
## The renovation ledger (PRD bakery-day-loop FR-13): a grid of [UpgradeCard]s for every upgrade whose requirements
## are owned ([method UpgradeShop.visible_upgrades], catalog order; hidden ones are not shown), with the Obols at
## hand. Buying goes through [method UpgradeShop.buy]; the grid follows EventBus.obols_changed and
## bakery_upgrades_changed, so upgrades a purchase unlocks appear at once.

## The card prefab.
@export var card_scene: PackedScene = preload("res://features/bakery/upgrade_card.tscn")
## Text of the Obols line; %d is the Obols at hand.
@export var obols_format: String = "%d Obols to spend"
## Line shown after a purchase; %s is the upgrade's name.
@export var bought_format: String = "%s is yours!"

## Upgrade id -> its card (rebuilt on every refresh).
var cards: Dictionary[StringName, UpgradeCard] = {}

@onready var _grid: GridContainer = %UpgradeGrid
@onready var _obols_label: Label = %ObolsLabel
@onready var _bought_label: Label = %BoughtLabel


func _ready() -> void:
	EventBus.obols_changed.connect(func(_obols: int) -> void: _refresh())
	EventBus.bakery_upgrades_changed.connect(_refresh)
	super._ready()


func open() -> void:
	_bought_label.text = ""
	super.open()


## Buys [param id] (false when it cannot be bought).
func buy(id: StringName) -> bool:
	var upgrade: BakeryUpgrade = BakeryModifiers.catalog().find(id)
	if not UpgradeShop.buy(id):
		return false
	_bought_label.text = bought_format % upgrade.display_name
	return true


## The shown upgrade ids, in grid order (read by tests and screenshots).
func shown_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in cards:
		out.append(id)
	return out


func _refresh() -> void:
	if not is_node_ready():
		return
	_obols_label.text = obols_format % GameState.obols
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	cards.clear()
	var owned: Array[StringName] = GameState.bakery_upgrades
	for upgrade: BakeryUpgrade in UpgradeShop.visible_upgrades(BakeryModifiers.catalog(), owned):
		var card := card_scene.instantiate() as UpgradeCard
		card.setup(upgrade, owned.has(upgrade.id), GameState.obols)
		# Deferred: the purchase rebuilds the grid, which frees the pressed button.
		card.buy_requested.connect(buy, CONNECT_DEFERRED)
		_grid.add_child(card)
		cards[upgrade.id] = card
