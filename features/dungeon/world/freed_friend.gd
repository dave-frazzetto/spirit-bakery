class_name FreedFriend
extends Node3D
## Obi's friend, freed from the parasite (story beat `obi_friend_freed`): a small pink box (placeholder art, a real
## texture is one field of [member body]) that hops out where the monster fell, stays for the talk and then waves,
## hops off to the side of the room and pops away. It has no collision and no state: it never blocks the witch, is
## never saved, and frees itself when it is done (or with the room).
##
## The host ([DungeonRun]) places it with [method RoomWorld.stage_friend], awaits [method appear] before the lines and
## [method farewell] after them. [member instant] (tests) makes both return at once.

## Where it hops in from, relative to where it stands (towards the door the monster guarded).
@export var arrive_from: Vector3 = Vector3(0.0, 0.0, -1.3)
@export_range(0.1, 2.0, 0.05) var arrive_seconds: float = 0.55
## Little hops in place, saying goodbye.
@export_range(0, 6) var wave_hops: int = 3
@export_range(0.1, 1.0, 0.05) var wave_hop_seconds: float = 0.32
@export_range(0.05, 1.5, 0.05) var wave_hop_height: float = 0.4
## Where it hops to afterwards, relative to where it stood (out of the way of the door and the party).
@export var leave_offset: Vector3 = Vector3(3.6, 0.0, 2.2)
@export_range(0.1, 2.0, 0.05) var leave_seconds: float = 0.7
## How long it takes to shrink away at the end.
@export_range(0.05, 1.0, 0.05) var vanish_seconds: float = 0.25
## Tests: no tweens, everything is done at once.
var instant: bool = false

@onready var body: PlaceholderBillboard = $Body

var _home: Vector3 = Vector3.ZERO
var _gone: bool = false


## Stands the friend at [param at] (world position). Call after adding it to the tree.
func place_at(at: Vector3) -> void:
	_home = Vector3(at.x, 0.0, at.z)
	global_position = _home


## Hops in from [member arrive_from]; returns when it has landed.
func appear() -> void:
	if instant or not is_inside_tree():
		global_position = _home
		return
	global_position = _home + arrive_from
	body.play_hop_to(_home, arrive_seconds, self)
	await get_tree().create_timer(arrive_seconds).timeout


## Waves (little hops), hops off to the side, shrinks away and frees itself; returns when it is gone.
func farewell() -> void:
	if _gone:
		return
	if instant or not is_inside_tree():
		_vanish_now()
		return
	print("SCRATCH f start")
	for hop: int in wave_hops:
		body.play_hop(Vector3(0.0, wave_hop_height, 0.0), wave_hop_seconds)
		await get_tree().create_timer(wave_hop_seconds).timeout
		if _gone or not is_inside_tree():
			return
	print("SCRATCH f hopto")
	body.play_hop_to(_home + leave_offset, leave_seconds, self)
	await get_tree().create_timer(leave_seconds + 0.3).timeout
	if _gone or not is_inside_tree():
		return
	print("SCRATCH f tween")
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"scale", Vector3(0.01, 0.01, 0.01), vanish_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await tween.finished
	print("SCRATCH f tweened")
	_vanish_now()


## Gone at once (the room changes, a scene ends, tests).
func vanish_now() -> void:
	_vanish_now()


func is_gone() -> bool:
	return _gone


func _vanish_now() -> void:
	if _gone:
		return
	_gone = true
	print("SCRATCH vanish")
	visible = false
	queue_free()
	print("SCRATCH freed queued")
