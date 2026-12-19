class_name Candle
extends Node3D
## A candle of the bakery: a stub of wax with a little flame and a soft warm halo that flickers. Presentation only;
## every candle rolls its own timing, so a row of them never pulses in step.

## How fast the flame flickers, in flickers per second.
@export_range(0.5, 20.0, 0.5) var flicker_speed: float = 7.0
## How far the flame and its halo swell and shrink (share of their size).
@export_range(0.0, 0.5, 0.01) var flicker_amount: float = 0.18

var _phase: float = 0.0

@onready var _flame: Node3D = $Flame
@onready var _halo: Node3D = $Halo


func _ready() -> void:
	_phase = randf() * TAU
	flicker_speed *= randf_range(0.8, 1.25)


func _process(delta: float) -> void:
	_phase += delta * flicker_speed
	var swell: float = 1.0 + flicker_amount * (0.6 * sin(_phase) + 0.4 * sin(_phase * 2.3 + 1.0))
	_flame.scale = Vector3(1.0 / swell, swell, 1.0 / swell)
	_halo.scale = Vector3.ONE * (0.92 + 0.16 * swell)
