class_name UpgradesStage
extends VBoxContainer
## The spell book's stage for the Upgrades section: the upgrades the bakery owns, catalog order, each an
## [OwnedUpgradeLine] with what it does (a placeholder line while none is owned). Follows
## EventBus.bakery_upgrades_changed.

@export var line_scene: PackedScene = preload("res://features/bakery/book/owned_upgrade_line.tscn")

@onready var _lines_box: VBoxContainer = %OwnedLines
@onready var _none_label: Label = %NoneLabel
@onready var _scroll: Control = %Scroll


func _ready() -> void:
	EventBus.bakery_upgrades_changed.connect(refresh)
	refresh()


## The owned upgrade ids shown, in order (read by checks and screenshots).
func shown_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for child: Node in _lines_box.get_children():
		if child is OwnedUpgradeLine and (child as OwnedUpgradeLine).upgrade != null:
			out.append((child as OwnedUpgradeLine).upgrade.id)
	return out


func refresh() -> void:
	if not is_node_ready():
		return
	for child: Node in _lines_box.get_children():
		_lines_box.remove_child(child)
		child.queue_free()
	var catalog: UpgradeCatalog = BakeryModifiers.catalog()
	if catalog != null:
		for upgrade: BakeryUpgrade in catalog.upgrades:
			if upgrade == null or not GameState.bakery_upgrades.has(upgrade.id):
				continue
			var line := line_scene.instantiate() as OwnedUpgradeLine
			line.setup(upgrade)
			_lines_box.add_child(line)
	_none_label.visible = _lines_box.get_child_count() == 0
	_scroll.visible = not _none_label.visible
