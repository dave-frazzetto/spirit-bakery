class_name ParasiteEyeSettings
extends Resource
## The blink of the parasite's eye (`data/dungeon/scenery/parasite_eye.tres`); [ParasiteEyes] draws it.

const PATH := "res://data/dungeon/scenery/parasite_eye.tres"

## The eye's pixels (concept_art/parasite_eye): squares of 17 pixels with the eye in the middle, small, medium and large
## downwards, open, halfway and closed side by side.
@export var sheet: Texture2D
## Seconds one blink takes.
@export_range(0.05, 2.0, 0.01) var blink_seconds: float = 0.25
## Share of that time the lids are shut; before and after it they are halfway.
@export_range(0.0, 1.0, 0.05) var closed_share: float = 0.4
## The shortest and the longest time from one blink of an eye to its next, in seconds.
@export var every_seconds: Vector2 = Vector2(4.0, 9.0)
