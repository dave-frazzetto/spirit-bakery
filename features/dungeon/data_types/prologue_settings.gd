class_name PrologueSettings
extends Resource
## Structural tunables of the prologue (PRD `prologue`): the cold open New Game plays before the intro. A
## [DungeonRun] whose [member DungeonRun.prologue] is set plays this instead of a real run: the witch and Obi fall
## into the first room, the enemy ambushes the witch near the door, and whatever the fight's outcome the screen
## fades to black and the flashback scene ([member next_scene_id]) plays. Nothing persistent changes.
## Edit `data/dungeon/prologue.tres`. The prologue's lines (arrival, ambush, the witch's defeat line with its fade
## to black) are story beats in `data/story` with the condition run_mode == prologue, not settings here.

## The prologue's room: a hand-made layout holding the ambushing guard (the map is this one room).
@export var room: PackedScene
## Shown on the map screen's title (the prologue has none to open).
@export var map_name: String = "Somewhere dark"
## The witch's deck for the prologue fight (GameState's deck is never touched).
@export var deck: DeckData
## Health the witch starts the fight with (her maximum stays [member GameState.max_health]).
@export_range(1, 999, 1, "or_greater") var start_health: int = 10
@export_group("Arrival")
## Metres above the spawn the witch and Obi fall from.
@export_range(0.0, 40.0, 0.5) var fall_height: float = 9.0
## Seconds of the fall (0 = they are simply there).
@export_range(0.0, 5.0, 0.05) var fall_seconds: float = 0.9
@export_group("Ambush")
## Metres (on the ground) between the witch and the hidden enemy at which it appears and the fight starts.
@export_range(0.5, 20.0, 0.1) var ambush_radius: float = 2.5
## Seconds of the enemy's pop-in when it appears.
@export_range(0.0, 2.0, 0.05) var ambush_pop_seconds: float = 0.25
@export_group("Music")
## Loops from the ambush until the hit that kills the witch (empty = no music). Looping is set in its Import tab.
@export var combat_music: AudioStream
## Volume of the music.
@export_range(-40.0, 6.0, 0.5) var combat_music_db: float = -6.0
## Seconds of the music's fade-out.
@export_range(0.0, 10.0, 0.05) var combat_music_fade_seconds: float = 1.5
@export_group("Ending")
## Text shown on the black screen before the flashback.
@export var flashback_text: String = "Some time earlier..."
## Seconds of the fade to black (and of the text's fade-in; after a defeat the screen is already black).
@export_range(0.0, 5.0, 0.05) var fade_seconds: float = 1.0
## Seconds the text stays on the black screen before the next scene.
@export_range(0.0, 10.0, 0.1) var flashback_hold_seconds: float = 1.6
## Scene id routed to when the prologue ends (the narrative intro).
@export var next_scene_id: StringName = &"intro"


## The prologue's map: one node, the room above.
func build_map() -> DungeonMapData:
	return DungeonMapData.single(&"n0_prologue", room, map_name)
