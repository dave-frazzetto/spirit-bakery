class_name EncounterData
extends Resource
## A fight (SDD 7.1). Adding a fight = adding an encounter file.

@export var display_name: String = "Encounter"
## Enemies in front-to-back order.
@export var enemies: Array[EnemyData] = []
## Optional background texture.
@export var background: Texture2D
## Background colour used while there is no texture.
@export var background_color: Color = Color(0.12, 0.1, 0.16)
## Optional special rules: effects resolved once at the start of the fight,
## with the first enemy as source (for example "all enemies start with 5 block").
@export var start_effects: Array[CardEffect] = []
## Substance awarded every time this encounter is won (the non-spoiling ingredient).
@export_range(0, 99) var substance_reward: int = 1
## Dialogue timeline played when this fight is first met in the dungeon, before the fight starts
## (once per game: it sets the story flag "<timeline>_seen"). Empty = none.
@export var intro_timeline: StringName = &""
