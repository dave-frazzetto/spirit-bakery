class_name LevelRevealSettings
extends Resource
## Tunables of the level-up reveal (PRD `level-up-crystal-ball-reveal`). Edit `data/dungeon/level_reveal_settings.tres`.
## Rules in [LevelRevealPlan], animated by [LevelReveal].

@export_group("Screen")
## Seconds the dark background and the ball take to fade in.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_in_seconds: float = 0.8
## Seconds of the zoom into the ball.
@export_range(0.0, 20.0, 0.1, "suffix:s") var zoom_seconds: float = 5.0
## How far into the zoom the fog starts to clear (0.4 = 40%).
@export_range(0.0, 1.0, 0.01) var fog_clear_start: float = 0.4
## Seconds the fog takes to clear.
@export_range(0.0, 20.0, 0.1, "suffix:s") var fog_clear_seconds: float = 4.0
## Width of the ball on screen when it appears, and when the viewer is inside it (the screen is 1920 wide).
@export_range(50.0, 4000.0, 10.0, "suffix:px") var ball_start_size: float = 420.0
@export_range(50.0, 4000.0, 10.0, "suffix:px") var ball_end_size: float = 2100.0
## How visible the ball's glass still is from inside (1 = as from outside).
@export_range(0.0, 1.0, 0.05) var glass_inside_alpha: float = 0.45
## Speed of the drifting fog (1 = normal).
@export_range(0.0, 10.0, 0.1) var fog_speed: float = 1.0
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
@export_group("Reroll")
## Seconds of each quick flip after a reroll (the same for every rarity).
@export_range(0.05, 3.0, 0.05, "suffix:s") var redeal_flip_seconds: float = 0.2
## Pause between the quick flips.
@export_range(0.0, 2.0, 0.05, "suffix:s") var redeal_pause_seconds: float = 0.08
