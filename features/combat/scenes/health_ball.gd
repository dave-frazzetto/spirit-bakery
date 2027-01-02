class_name HealthBall
extends LiquidBall
## The witch's health in a fight, bottom left: the red ball falls with her health and holds the number, her block is a small
## shield on it (none without block). What a held card would do to her shows over it ([OutcomeBadge]). It shows only what the
## scene tells it (values of the event playback).

@onready var _shield: Control = %Shield
@onready var _block_number: Label = %BlockNumber
@onready var _outcome_badge: OutcomeBadge = %OutcomeBadge

var _health: int = 0
var _max_health: int = 1
## Health lost that a heal can still give back (Oni's rules): the grey liquid on the red.
var _lost: int = 0
var _block: int = 0


func show_health(health: int, max_health: int, lost: int = 0, animate: bool = false) -> void:
	_health = health
	_max_health = maxi(1, max_health)
	_lost = lost
	_number.text = str(health)
	_set_extra(&"lost" if lost > 0 else &"", float(health + lost) / _max_health if lost > 0 else 0.0)
	_set_level(float(health) / _max_health, animate)
	_refresh_tip()


func show_block(block: int) -> void:
	_block = block
	_shield.visible = block > 0
	_block_number.text = str(block)
	_refresh_tip()


func get_shown_health() -> int:
	return _health


func get_shown_block() -> int:
	return _block


func get_outcome_badge() -> OutcomeBadge:
	return _outcome_badge


func _refresh_tip() -> void:
	var lines: PackedStringArray = ["Health: %d / %d" % [_health, _max_health]]
	if _block > 0:
		lines.append("Block %d: takes that much damage before your health does." % _block)
	if _lost > 0:
		lines.append("Grey part (%d): health lost since you last ended a turn. Healing only refills this." % _lost)
	tooltip_text = "\n".join(lines)
