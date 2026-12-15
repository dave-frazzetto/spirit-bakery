class_name UpgradesBook
extends VBoxContainer
## The spell book's Upgrades pages (PRD bakery-day-loop FR-13): the Obols at hand and every upgrade that can still be
## bought ([method UpgradeShop.visible_upgrades] minus the owned ones, catalog order) as [UpgradeEntry]s, a few per
## page; the overlay turns the pages ([method set_page]). Buying goes through [method UpgradeShop.buy]; the page
## follows EventBus.obols_changed and bakery_upgrades_changed, so upgrades a purchase unlocks appear at once.

## The page count changed (after a purchase or new Obols): the overlay updates its page arrows.
signal pages_changed()

@export var entry_scene: PackedScene = preload("res://features/bakery/book/upgrade_entry.tscn")
## Upgrades shown on one page.
@export_range(1, 8) var entries_per_page: int = 3
## Text of the Obols line; %d is the Obols at hand.
@export var obols_format: String = "%d Obols to spend"
## Line shown after a purchase; %s is the upgrade's name.
@export var bought_format: String = "%s is yours!"

## Upgrade id -> its entry (every page; rebuilt on every refresh).
var entries: Dictionary[StringName, UpgradeEntry] = {}
var _page: int = 0

@onready var _entries_box: VBoxContainer = %Entries
@onready var _obols_label: Label = %ObolsLabel
@onready var _bought_label: Label = %BoughtLabel
@onready var _empty_label: Label = %EmptyLabel


func _ready() -> void:
	EventBus.obols_changed.connect(func(_obols: int) -> void: refresh())
	EventBus.bakery_upgrades_changed.connect(refresh)
	refresh()


## Clears the purchase line (the book opened again).
func reset() -> void:
	_bought_label.text = ""
	_page = 0
	refresh()


## Buys [param id] (false when it cannot be bought).
func buy(id: StringName) -> bool:
	var upgrade: BakeryUpgrade = BakeryModifiers.catalog().find(id)
	if not UpgradeShop.buy(id):
		return false
	SaveGame.save_now(&"upgrade")
	_bought_label.text = bought_format % upgrade.display_name
	return true


## The upgrades on sale, in book order (read by checks and screenshots).
func shown_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(entries.keys())
	return out


func page_count() -> int:
	return maxi(1, ceili(float(entries.size()) / float(maxi(entries_per_page, 1))))


func current_page() -> int:
	return _page


## Shows page [param page] (clamped).
func set_page(page: int) -> void:
	_page = clampi(page, 0, page_count() - 1)
	var i: int = 0
	for id: StringName in entries:
		entries[id].visible = floori(float(i) / float(maxi(entries_per_page, 1))) == _page
		i += 1


func refresh() -> void:
	if not is_node_ready():
		return
	var pages_before: int = page_count()
	_obols_label.text = obols_format % GameState.obols
	for child: Node in _entries_box.get_children():
		_entries_box.remove_child(child)
		child.queue_free()
	entries.clear()
	var owned: Array[StringName] = GameState.bakery_upgrades
	for upgrade: BakeryUpgrade in UpgradeShop.visible_upgrades(BakeryModifiers.catalog(), owned):
		if owned.has(upgrade.id):
			continue
		var entry := entry_scene.instantiate() as UpgradeEntry
		entry.setup(upgrade, owned.duplicate(), GameState.obols)
		# Deferred: the purchase rebuilds the page, which frees the pressed button.
		entry.buy_requested.connect(buy, CONNECT_DEFERRED)
		_entries_box.add_child(entry)
		entries[upgrade.id] = entry
	_empty_label.visible = entries.is_empty()
	set_page(_page)
	if page_count() != pages_before:
		pages_changed.emit()
