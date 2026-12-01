class_name OutcomeBadge
extends VBoxContainer
## The drag-over preview on one combatant (PRD `static-mana-pool`): small chips for the damage it would take,
## a skull when it would die, and the block / healing it would gain. Shown by [CombatantView] while a hand card
## hovers over the sequence column; it only displays the numbers it is given.

## Chip colours (icon and number).
@export var damage_color: Color = Color(1.0, 0.42, 0.36)
@export var death_color: Color = Color(1.0, 0.25, 0.22)
@export var block_color: Color = Color(0.55, 0.78, 1.0)
@export var heal_color: Color = Color(0.5, 0.95, 0.55)
## Background of every chip.
@export var chip_background: Color = Color(0.06, 0.04, 0.09, 0.88)
## Text on the death chip.
@export var death_text: String = "DIES"

@onready var _death_chip: PanelContainer = %DeathChip
@onready var _damage_chip: PanelContainer = %DamageChip
@onready var _block_chip: PanelContainer = %BlockChip
@onready var _heal_chip: PanelContainer = %HealChip

## What the badge shows right now (tests read these).
var damage_shown: int = 0
var dies_shown: bool = false
var block_shown: int = 0
var heal_shown: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_chip(_death_chip, death_color, true)
	_style_chip(_damage_chip, damage_color, false)
	_style_chip(_block_chip, block_color, false)
	_style_chip(_heal_chip, heal_color, false)
	(_death_chip.get_node(^"HBox/Label") as Label).text = death_text
	clear()


func _style_chip(chip: PanelContainer, color: Color, strong: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.55) if strong else chip_background
	style.border_color = color
	style.set_border_width_all(3 if strong else 2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 8.0
	style.content_margin_right = 10.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override(&"panel", style)
	(chip.get_node(^"HBox/Icon") as CombatIcon).color = color.lightened(0.15) if strong else color
	(chip.get_node(^"HBox/Label") as Label).add_theme_color_override(&"font_color", Color.WHITE if strong else color)


## Shows the preview: [param damage] health plus block lost, [param dies], block and healing gained. Zeroes hide their chip.
func show_outcome(damage: int, dies: bool, block: int, heal: int) -> void:
	damage_shown = damage
	dies_shown = dies
	block_shown = block
	heal_shown = heal
	_set_chip(_damage_chip, damage > 0, "-%d" % damage)
	_death_chip.visible = dies
	_set_chip(_block_chip, block > 0, "+%d" % block)
	_set_chip(_heal_chip, heal > 0, "+%d" % heal)
	visible = damage > 0 or dies or block > 0 or heal > 0


func clear() -> void:
	show_outcome(0, false, 0, 0)


## True while some chip is showing.
func is_showing() -> bool:
	return visible


func _set_chip(chip: PanelContainer, on: bool, text: String) -> void:
	chip.visible = on
	if on:
		(chip.get_node(^"HBox/Label") as Label).text = text
