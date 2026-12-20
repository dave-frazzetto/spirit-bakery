extends AudioStreamPlayer
## HomeMusic autoload: one loop heard everywhere outside the dungeon. It follows [signal SceneRouter.scene_changed], so
## it runs on without a cut from scene to scene, fades out in the scenes listed as silent and later goes on from where
## it stopped. Scenes never call it. Tunables: [HomeMusicSettings]. It keeps playing while the game menu pauses the tree.

@export var settings: HomeMusicSettings

## 0 = silent, 1 = full.
var _level: float = 0.0
var _audible: bool = false
var _delay: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	SceneRouter.scene_changed.connect(follow_scene)
	# SceneRouter names the first scene in its own deferred call, queued before this one.
	_follow_first_scene.call_deferred()


func _exit_tree() -> void:
	stop()


## Plays or fades out, as the settings say for [param scene_id].
func follow_scene(scene_id: StringName) -> void:
	if settings == null or settings.music == null:
		return
	_audible = settings.plays_in(scene_id)
	_delay = settings.return_delay(scene_id) if _audible and _level <= 0.0 else 0.0
	set_process(true)


## True while it plays or is about to (fading in, or waiting for its delay).
func is_audible() -> bool:
	return _audible


func get_level() -> float:
	return _level


func _follow_first_scene() -> void:
	follow_scene(SceneRouter.current_scene_id)


func _process(delta: float) -> void:
	if _delay > 0.0:
		_delay -= delta
		return
	if _audible and (not playing or stream_paused):
		_start_or_resume()
	var seconds: float = settings.fade_in_seconds if _audible else settings.fade_out_seconds
	var target: float = 1.0 if _audible else 0.0
	_level = target if seconds <= 0.0 else move_toward(_level, target, delta / seconds)
	volume_linear = _level * db_to_linear(settings.volume_db)
	if _level == target:
		if not _audible:
			stream_paused = true
		set_process(false)


func _start_or_resume() -> void:
	stream_paused = false
	if not playing:
		stream = settings.music
		play()
