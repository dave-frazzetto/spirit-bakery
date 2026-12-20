class_name HomeMusicSettings
extends Resource
## The music of everything outside the dungeon (main menu, intro, bakery, shop...), played by the [HomeMusic] autoload.
## Edit `data/audio/home_music_settings.tres`. The dungeon ([DungeonMusic]), the prologue and Pastry Time have their own.

## The loop. Looping is set in its Import tab.
@export var music: AudioStream
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Scene ids ([SceneRouter]) where it is silent; it plays in every other scene.
@export var silent_scenes: Array[StringName] = []
## Scene id -> seconds to wait before it comes back there (the shift results: after the jingle).
@export var return_delay_by_scene: Dictionary[StringName, float] = {}
## Seconds of the fade when it starts or comes back.
@export_range(0.0, 10.0, 0.05, "suffix:s") var fade_in_seconds: float = 2.0
## Seconds of the fade to silence when a silent scene opens.
@export_range(0.0, 10.0, 0.05, "suffix:s") var fade_out_seconds: float = 1.0


## Whether it is heard in [param scene_id]. No known scene (a test, a scene run alone): silent.
func plays_in(scene_id: StringName) -> bool:
	return scene_id != &"" and not silent_scenes.has(scene_id)


func return_delay(scene_id: StringName) -> float:
	return return_delay_by_scene.get(scene_id, 0.0)
