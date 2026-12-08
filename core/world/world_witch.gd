class_name WorldWitch
extends CharacterBody3D
## The witch walking a dungeon room: keyboard movement on the ground plane
## (Input Map actions move_left / move_right / move_up / move_down). She only moves
## while [member input_enabled]; the room world turns it off during fights and overlays.

@export_range(0.5, 20.0, 0.1) var speed: float = 5.5
## How fast she reaches full speed and stops (metres per second squared).
@export_range(1.0, 200.0, 1.0) var acceleration: float = 45.0

var input_enabled: bool = false

@onready var _visual: PlaceholderBillboard = $Visual


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = WorldLayers.WITCH
	collision_mask = WorldLayers.SOLID


func _physics_process(delta: float) -> void:
	var dir := Vector2.ZERO
	if input_enabled:
		dir = Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var wanted := Vector3(dir.x, 0.0, dir.y) * speed
	velocity = velocity.move_toward(wanted, acceleration * delta)
	if velocity.length_squared() > 0.0001:
		move_and_slide()
		global_position.y = 0.0


func stop() -> void:
	velocity = Vector3.ZERO


func get_visual() -> PlaceholderBillboard:
	return _visual
