class_name OwnedUpgradeLine
extends PanelContainer
## One owned bakery upgrade on the spell book's Upgrades stage: its icon, name and what it does, inked in gold on the
## dark stage. Presentation only.

## Shown when the upgrade has no description.
@export var no_effect_text: String = "Its effect is still settling into the bakery."

var upgrade: BakeryUpgrade

@onready var _icon: ArtView = %Icon
@onready var _name_label: Label = %NameLabel
@onready var _effect_label: Label = %EffectLabel


func _ready() -> void:
	_build()


func setup(p_upgrade: BakeryUpgrade) -> void:
	upgrade = p_upgrade
	if is_node_ready():
		_build()


func _build() -> void:
	if upgrade == null:
		return
	_icon.texture = upgrade.icon
	_icon.color = upgrade.placeholder_color
	_icon.label_text = upgrade.display_name.left(1)
	_name_label.text = upgrade.display_name
	var effect: String = upgrade.description.strip_edges()
	_effect_label.text = no_effect_text if effect.is_empty() else effect
