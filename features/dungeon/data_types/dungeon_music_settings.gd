class_name DungeonMusicSettings
extends Resource
## The music of a dungeon run: two loops of the same length that play in sync, one heard while exploring and one in a
## fight, and the boss fight's own track; played by [DungeonMusic]. Edit `data/dungeon/dungeon_music_settings.tres`. The prologue has its own music
## ([PrologueSettings]).

@export_group("Loops")
## Heard while exploring (rooms, the map, offers, perks, the summary). Looping is set in its Import tab.
@export var exploration: AudioStream
## Heard during a fight. Same length as the exploration loop, so the two never drift. Looping is set in its Import tab.
@export var combat: AudioStream
## Heard during the boss fight, from its beginning. Any length. Looping is set in its Import tab. Empty: the combat loop.
@export var boss: AudioStream
@export_group("Volume")
## Volume of the whole music.
@export_range(-40.0, 6.0, 0.5, "suffix:dB") var volume_db: float = 0.0
## Added to the exploration loop only.
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var exploration_trim_db: float = 0.0
## Added to the combat loop only.
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var combat_trim_db: float = 0.0
## Added to the boss track only.
@export_range(-24.0, 12.0, 0.5, "suffix:dB") var boss_trim_db: float = -6.0
@export_group("Fades")
## Seconds of the crossfade from exploration to combat, when a fight starts.
@export_range(0.0, 10.0, 0.05, "suffix:s") var to_combat_seconds: float = 1.2
## Seconds of the crossfade back to exploration, when a fight is won.
@export_range(0.0, 10.0, 0.05, "suffix:s") var to_exploration_seconds: float = 2.5
## Seconds of the fade-in when the run starts.
@export_range(0.0, 10.0, 0.05, "suffix:s") var fade_in_seconds: float = 2.0
## Seconds of the fade to silence when a fight is lost (the boss's too), and of whatever loop is still heard when the
## boss fight starts.
@export_range(0.0, 10.0, 0.05, "suffix:s") var fade_out_seconds: float = 1.5
## Seconds of the boss track's fade-in. 0: at full from its first beat.
@export_range(0.0, 10.0, 0.05, "suffix:s") var boss_fade_in_seconds: float = 0.0
## Seconds of the boss track's fade to silence, when the boss is beaten.
@export_range(0.0, 10.0, 0.05, "suffix:s") var boss_fade_out_seconds: float = 3.0
@export_group("Way to the boss")
## How far along the boss's corridor the exploration loop has faded to nothing (0.5 = halfway). It follows the witch's
## place, so it comes back when she walks back.
@export_range(0.05, 1.0, 0.05) var silent_at: float = 0.5
## The fastest the corridor's fade may run from full to silent, however far she moves at once: no jump when she is
## placed somewhere. Keep it shorter than her walk there (about 5 s).
@export_range(0.0, 5.0, 0.05, "suffix:s") var follow_seconds: float = 1.0
