class_name BlinkFrames
extends Node
## Plays an [IconAnimation] (blink, glance) on a node that has a `texture` property: a TextureRect, a Sprite3D or
## an [ArtView]. Add it as a child of the thing to animate (or set [member target]). Every instance rolls its own
## random numbers, so three of the same icon never blink together.

## What to play. Null or fewer than two frames: nothing happens.
@export var animation: IconAnimation:
	set(value):
		if value == animation:
			return
		animation = value
		_restart()
## The node whose `texture` is driven; the parent when empty.
@export var target: Node

var _rng := RandomNumberGenerator.new()
var _sequence: Array[Texture2D] = []
var _hold: Texture2D = null
var _elapsed: float = 0.0
var _wait: float = 0.0
var _playing: bool = false


func _ready() -> void:
	_rng.randomize()
	_restart()


func _process(delta: float) -> void:
	if animation == null or animation.frames.size() < 2:
		return
	if _playing:
		_elapsed += delta
		if _hold != null:
			if _elapsed >= animation.glance_duration:
				_rest()
		else:
			var index: int = IconAnimation.sequence_index(_elapsed, animation.blink_duration, _sequence.size())
			if index < 0:
				_rest()
			else:
				_show(_sequence[index])
		return
	_wait -= delta
	if _wait <= 0.0:
		_begin()


## Shows [param frame] now and rests on it (a screenshot or test: a blink caught half way).
func show_frame(frame: Texture2D) -> void:
	_show(frame)


## Starts a blink at once (tests, screenshots).
func blink_now() -> void:
	if animation != null and animation.frames.size() >= 2:
		_begin(false)


func _begin(allow_glance: bool = true) -> void:
	_sequence = animation.blink_sequence()
	_hold = null
	if allow_glance and not animation.glance_frames.is_empty() and _rng.randf() < animation.glance_chance:
		_hold = animation.glance_frames[_rng.randi_range(0, animation.glance_frames.size() - 1)]
		_show(_hold)
	_elapsed = 0.0
	_playing = true


func _rest() -> void:
	_playing = false
	_hold = null
	_show(animation.frames[0])
	_wait = _rng.randf_range(animation.min_interval, maxf(animation.min_interval, animation.max_interval))


func _restart() -> void:
	_playing = false
	_hold = null
	set_process(animation != null and animation.frames.size() >= 2)
	if animation == null or animation.frames.size() < 2 or not is_inside_tree():
		return
	_show(animation.frames[0])
	_wait = _rng.randf_range(animation.min_interval, maxf(animation.min_interval, animation.max_interval))


func _show(frame: Texture2D) -> void:
	var node: Node = target if target != null else get_parent()
	if node != null and frame != null:
		node.set("texture", frame)
