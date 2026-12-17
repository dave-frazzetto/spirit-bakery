class_name LevelRevealSettings
extends Resource
## Tunables of the level-up reveal (PRD `level-up-crystal-ball-reveal`). Edit `data/dungeon/level_reveal_settings.tres`.
## Rules in [LevelRevealPlan], animated by [LevelReveal].

@export_group("Screen")
## Seconds the dark background takes to fade in.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_in_seconds: float = 0.8
## Seconds the screen takes to fade out after the last offer.
@export_range(0.0, 5.0, 0.05, "suffix:s") var fade_out_seconds: float = 0.4
@export_group("Cards")
## Seconds the three card backs take to appear.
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
