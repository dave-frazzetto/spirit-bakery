class_name MoonlightRevealSettings
extends Resource
## Tunables of the Moonlight meter's reveal (the first fight with a Moonlight card, once per save): the meter grows
## upwards from its bottom edge with a trail of sparkles riding its top edge, the moon icon pops, and a soft glow
## stays while Obi explains it. Saved as data/combat/moonlight_reveal_settings.tres.

@export_group("Growth")
## Seconds the meter takes to grow from its bottom edge to its top.
@export_range(0.2, 5.0, 0.05) var reveal_time: float = 1.7
## Fraction of the growth the fade-in takes.
@export_range(0.1, 1.0, 0.05) var fade_fraction: float = 0.6
@export var reveal_trans: Tween.TransitionType = Tween.TRANS_SINE
@export var reveal_ease: Tween.EaseType = Tween.EASE_OUT
@export_group("Sparkles")
@export var sparkle_color: Color = Color(0.75, 0.88, 1.0, 1.0)
@export_range(1, 200) var sparkle_amount: int = 40
@export_range(0.1, 3.0, 0.05) var sparkle_lifetime: float = 0.9
@export_range(1.0, 40.0, 0.5) var sparkle_size: float = 8.0
@export_group("Icon pop")
## Scale the moon icon pops to when the growth reaches it, and the seconds it takes to settle.
@export_range(1.0, 3.0, 0.05) var icon_pop_scale: float = 1.7
@export_range(0.1, 2.0, 0.05) var icon_pop_seconds: float = 0.45
@export_group("Glow")
## The glow kept around the meter while Obi talks.
@export var glow_color: Color = Color(0.7, 0.85, 1.0, 1.0)
@export_range(0.0, 2.0, 0.05) var glow_strength: float = 0.9
@export_range(0.0, 10.0, 0.1) var glow_pulse_speed: float = 3.0
## Seconds the glow takes to fade in and, after the lines, to settle.
@export_range(0.05, 3.0, 0.05) var glow_fade_seconds: float = 0.5
