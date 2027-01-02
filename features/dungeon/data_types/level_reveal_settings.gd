class_name LevelRevealSettings
extends Resource
## Tunables of the level-up reveal (PRD `level-up-crystal-ball-reveal`). Edit `data/dungeon/level_reveal_settings.tres`.
## Rules in [LevelRevealPlan], animated by [LevelReveal]. Colours are the palette's.

## Screen pixels of one drawn pixel, as in the whole UI (core/ui/UI_SET.md). The reveal moves and grows by whole ones.
const PIXEL := 4.0

@export_group("Screen")
## Seconds the dark background and the ball take to fade in.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_in_seconds: float = 0.3
## Seconds of the zoom into the ball. The way in (fade, zoom, fog) takes 2 seconds in all.
@export_range(0.0, 20.0, 0.05, "suffix:s") var zoom_seconds: float = 1.7
## How far into the zoom the fog starts to clear (0.5 = half way); "LEVEL UP!" fades with it.
@export_range(0.0, 1.0, 0.01) var fog_clear_start: float = 0.5
## Seconds the fog takes to clear.
@export_range(0.0, 20.0, 0.05, "suffix:s") var fog_clear_seconds: float = 0.85
## Width of the ball on screen when it appears, and when the viewer is inside it (the screen is 1920 wide).
@export_range(50.0, 4000.0, 10.0, "suffix:px") var ball_start_size: float = 640.0
@export_range(50.0, 4000.0, 10.0, "suffix:px") var ball_end_size: float = 2100.0
## How many times a second the mist moves on; every step is a whole drawn pixel (0 = it stands still).
@export_range(0.0, 30.0, 0.5) var mist_steps_per_second: float = 8.0
## Taps or clicks that skip the ritual (never the first one of a save).
@export_range(1, 10) var skip_taps: int = 3
## Seconds the rest of the ritual is squeezed into after a skip.
@export_range(0.0, 2.0, 0.05, "suffix:s") var skip_seconds: float = 0.35
## Seconds the screen takes to fade out after the last offer.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_out_seconds: float = 0.4
@export_group("Cards")
## Seconds the three card backs take to appear for the second and later levels of a batch.
@export_range(0.0, 5.0, 0.05, "suffix:s") var backs_fade_seconds: float = 0.4
## Pause on the three backs before the first flip.
@export_range(0.0, 5.0, 0.05, "suffix:s") var backs_pause_seconds: float = 0.8
## Seconds one card takes to turn over.
@export_range(0.05, 3.0, 0.05, "suffix:s") var flip_seconds: float = 0.35
## Pause between one card's reveal and the next.
@export_range(0.0, 5.0, 0.05, "suffix:s") var card_pause_seconds: float = 0.6
## Seconds after the last flip before a card can be picked, so a leftover tap never picks one.
@export_range(0.0, 2.0, 0.05, "suffix:s") var pick_guard_seconds: float = 0.4
## Seconds the cards not taken need to fade out; the taken one follows.
@export_range(0.0, 2.0, 0.05, "suffix:s") var leave_seconds: float = 0.3
@export_group("Common")
## Sparkles of the small puff when the card turns.
@export_range(0, 200) var common_sparkles: int = 10
@export var common_color: Color = Color(1.0, 0.949, 0.651)
@export_group("Uncommon")
## Seconds the card shakes before it turns.
@export_range(0.0, 5.0, 0.05, "suffix:s") var uncommon_shake_seconds: float = 0.5
## Strength of the shake: how far the card jumps to each side, in drawn pixels.
@export_range(0.0, 12.0, 0.5) var uncommon_shake: float = 1.0
@export_range(0, 200) var uncommon_sparkles: int = 28
## Glow and sparkles.
@export var uncommon_color: Color = Color(0.239, 0.576, 0.878)
@export_range(0.0, 3.0, 0.05) var uncommon_glow: float = 0.9
## Speed of the glow's pulse.
@export_range(0.0, 10.0, 0.1) var uncommon_pulse: float = 2.4
@export_group("Rare")
## Seconds the card shakes; the shake starts like an uncommon's and grows to [member rare_shake].
@export_range(0.0, 10.0, 0.05, "suffix:s") var rare_shake_seconds: float = 1.5
@export_range(0.0, 12.0, 0.5) var rare_shake: float = 4.0
## Seconds of the flight around the viewer, and how many times it goes round.
@export_range(0.0, 10.0, 0.05, "suffix:s") var rare_flight_seconds: float = 2.0
@export_range(1, 3) var rare_flight_turns: int = 1
## Sparkles of the landing (each of the two colours).
@export_range(0, 300) var rare_sparkles: int = 70
@export var rare_gold: Color = Color(1.0, 0.824, 0.247)
@export var rare_purple: Color = Color(0.541, 0.322, 0.8)
@export_range(0.0, 3.0, 0.05) var rare_glow: float = 1.15
@export_range(0.0, 10.0, 0.1) var rare_pulse: float = 1.5
## Strength of the screen flash at the landing (0 = none) and how long it takes to fade.
@export_range(0.0, 1.0, 0.05) var rare_flash: float = 0.55
@export_range(0.0, 2.0, 0.05, "suffix:s") var rare_flash_seconds: float = 0.45
## How far the screen shakes at the landing, and for how long.
@export_range(0.0, 60.0, 1.0, "suffix:px") var rare_quake: float = 14.0
@export_range(0.0, 2.0, 0.05, "suffix:s") var rare_quake_seconds: float = 0.45
@export_group("Reroll")
## Seconds of each quick flip after a reroll (the same for every rarity).
@export_range(0.05, 3.0, 0.05, "suffix:s") var redeal_flip_seconds: float = 0.2
## Pause between the quick flips.
@export_range(0.0, 2.0, 0.05, "suffix:s") var redeal_pause_seconds: float = 0.08
