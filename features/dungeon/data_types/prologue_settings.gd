class_name PrologueSettings
extends Resource
## Tunables of the prologue (PRD `prologue`): the cold open New Game plays before the intro. A [DungeonRun]
## whose [member DungeonRun.prologue] is set plays this instead of a real run: the witch and Obi fall into
## the first room, talk, the enemy ambushes the witch near the door, and whatever the fight's outcome the
## screen fades to black and the flashback scene ([member next_scene_id]) plays. Nothing persistent changes.
## Edit `data/dungeon/prologue.tres`.

## The prologue's map: a [DungeonLayout] scene whose start stop holds the room and the ambushing guard.
@export var layout: PackedScene
## The witch's deck for the prologue fight (GameState's deck is never touched).
@export var deck: DeckData
## Health the witch starts the fight with (her maximum stays [member GameState.max_health]).
@export_range(1, 999) var start_health: int = 10
@export_group("Arrival")
## Metres above the spawn the witch and Obi fall from.
@export_range(0.0, 40.0, 0.5) var fall_height: float = 9.0
## Seconds of the fall (0 = they are simply there).
@export_range(0.0, 5.0, 0.05) var fall_seconds: float = 0.9
## Dialogue timeline played once they have landed.
@export var arrival_timeline: StringName = &"prologue_arrival"
@export_group("Ambush")
## Metres (on the ground) between the witch and the hidden enemy at which it appears and the fight starts.
@export_range(0.5, 20.0, 0.1) var ambush_radius: float = 2.5
## Seconds of the enemy's pop-in when it appears.
@export_range(0.0, 2.0, 0.05) var ambush_pop_seconds: float = 0.25
## Dialogue timeline played when the enemy has appeared and the camera frames the fight, before the "Fight!" banner
## (empty = none).
@export var ambush_timeline: StringName = &"prologue_ambush"
@export_group("Ending")
## Dialogue timeline played when the witch loses the fight (instead of Obi's defeat line).
@export var defeat_timeline: StringName = &"prologue_defeat"
## Seconds of the fade to black after the defeat, before the witch's line plays over the black (0 = cut to black).
@export_range(0.0, 5.0, 0.05) var defeat_fade_seconds: float = 1.2
## Text shown on the black screen before the flashback.
@export var flashback_text: String = "Some time earlier..."
## Seconds of the fade to black (and of the text's fade-in).
@export_range(0.0, 5.0, 0.05) var fade_seconds: float = 1.0
## Seconds the text stays on the black screen before the next scene.
@export_range(0.0, 10.0, 0.1) var flashback_hold_seconds: float = 1.6
## Scene id routed to when the prologue ends (the narrative intro).
@export var next_scene_id: StringName = &"intro"
