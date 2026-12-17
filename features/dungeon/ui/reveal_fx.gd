class_name RevealFx
extends Control
## The 2D effects of the level-up reveal: sparkle bursts, the shock ring and flash of a rare landing. This node draws
## over the cards; [member behind] is its twin under them. Nothing here takes the pointer.

const BURST: PackedScene = preload("res://features/dungeon/ui/reveal_burst.tscn")
const RING: Texture2D = preload("res://features/dungeon/ui/reveal_ring.tres")
const ADDITIVE: Material = preload("res://core/ui/juice/additive.tres")

## Where effects that belong behind the cards are drawn.
@export var behind: Control

@onready var _flash: ColorRect = %Flash

var _flash_tween: Tween


## Sparkles fly out of [param at]. [param reach]: 1 is the puff of a common card; more flies further and lives longer.
func burst(at: Vector2, color: Color, sparkles: int, reach: float = 1.0, under_cards: bool = false) -> void:
	if sparkles <= 0:
		return
	var node: CPUParticles2D = BURST.instantiate()
	node.position = at
	node.amount = sparkles
	node.color = color
	node.initial_velocity_min *= reach
	node.initial_velocity_max *= reach * 1.4
	node.lifetime *= lerpf(0.8, 1.2, clampf((reach - 1.0) / 2.0, 0.0, 1.0))
	node.finished.connect(node.queue_free)
	(behind if under_cards else self).add_child(node)
	node.emitting = true


## A ring of light that opens behind the cards.
func ring(at: Vector2, color: Color, width: float, seconds: float) -> void:
	var node := Sprite2D.new()
	node.texture = RING
	node.material = ADDITIVE
	node.modulate = color
	node.position = at
	node.scale = Vector2.ONE * 0.2
	behind.add_child(node)
	var tween: Tween = node.create_tween().set_parallel()
	tween.tween_property(node, ^"scale", Vector2.ONE * width / RING.get_width(), seconds) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, ^"modulate:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)


func flash(color: Color, strength: float, seconds: float) -> void:
	_end_flash()
	_flash.color = Color(color, strength)
	_flash.show()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, ^"color:a", 0.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_flash_tween.tween_callback(_flash.hide)


func _end_flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	_flash.hide()


func clear() -> void:
	_end_flash()
	for layer: Control in [self, behind]:
		for node: Node in layer.get_children():
			if node is Node2D:
				node.queue_free()
