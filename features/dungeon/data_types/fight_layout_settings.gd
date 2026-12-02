class_name FightLayoutSettings
extends Resource
## How the actors line up when a fight starts in a room (QoL SDD: fight layout). Edit
## `data/dungeon/fight_layout.tres`. The witch and Obi stand on the left, the enemies on the right in
## encounter order (front enemy nearest the witch), all on one row facing the camera. The row is moved to
## the nearest open floor that fits it, and spread until no two combat badges overlap on screen.
## The camera framing (screen rect, closest distance) is on [FollowCamera].

## Metres between Obi and the witch.
@export_range(0.5, 6.0, 0.05) var ally_spacing: float = 1.6
## Metres between two enemies of the group (times the boss scale for a boss).
@export_range(0.5, 6.0, 0.05) var enemy_spacing: float = 1.8
## Metres between the witch and the front enemy.
@export_range(0.5, 10.0, 0.05) var group_gap: float = 3.0
## Half the depth (z) of floor the row needs, in metres (the actors' feet and their lunges).
@export_range(0.2, 3.0, 0.05) var half_depth: float = 0.6
## Extra free floor wanted around the row (walls, props, other enemies, doors), in metres.
@export_range(0.0, 4.0, 0.05) var comfort_margin: float = 1.0
## Smallest free floor accepted around the row when the comfortable one does not fit anywhere.
@export_range(0.0, 2.0, 0.05) var min_margin: float = 0.3
## How far (metres) from the touch point the row may move to find open floor.
@export_range(1.0, 40.0, 0.5) var search_radius: float = 14.0
## Grid step (metres) of the search for open floor.
@export_range(0.1, 2.0, 0.05) var search_step: float = 0.5
## Width of one combat badge on screen (pixels of the 1920x1080 base viewport); match the overlay's
## [code]CombatantView.badge_width[/code].
@export_range(40.0, 600.0, 1.0) var badge_width_px: float = 200.0
## Free pixels wanted between two neighbouring badges.
@export_range(0.0, 200.0, 1.0) var badge_gap_px: float = 16.0
## How many times the row may be widened to keep the badges apart.
@export_range(0, 10) var spread_iterations: int = 4
