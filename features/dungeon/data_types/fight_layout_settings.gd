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

@export_group("Depth formation")
## False = the flat row only.
@export var depth_enabled: bool = true
## Whether the mirrored depth formation (enemies to the left) is tried when the first does not fit.
@export var try_mirrored: bool = true
## Metres (x) between two enemies of a row in the depth formations (times the boss scale). Wider than the flat
## row's spacing so a back-row enemy shows through the gap between the two in front.
@export_range(0.5, 6.0, 0.05) var depth_enemy_spacing: float = 2.4
## Metres (z) between the party line and the front enemy row.
@export_range(0.5, 12.0, 0.05) var depth_party_gap: float = 4.5
## Metres (z) between the front and the back enemy row.
@export_range(0.5, 6.0, 0.05) var depth_row_gap: float = 1.8
## Metres (x) between the witch and the centre of the enemy rows (enemies to the right, mirrored to the left).
@export_range(0.0, 8.0, 0.05) var depth_lateral_offset: float = 2.0
## Enemy badges hang above their heads in the depth formations (the row always keeps them below the feet).
@export var enemy_badges_above: bool = true
## Metres the badges of back-row enemies are lifted above their heads (depth formations), so they clear the
## badges of the front row standing just before them on screen.
@export_range(0.0, 3.0, 0.05) var badge_back_row_lift: float = 1.0
## Metres toward the camera of a below-the-feet badge anchor in the flat row.
@export_range(0.0, 1.0, 0.01) var badge_below_feet_row: float = 0.1
## Same for the depth formations (the home camera is lower, so the anchor sits further out).
@export_range(0.0, 1.0, 0.01) var badge_below_feet_depth: float = 0.2
## Smallest xz distance (metres) between a spawn place and any living enemy; keep it at or below half of the
## enemy spacing so the front flanks stay usable.
@export_range(0.1, 3.0, 0.05) var spawn_place_gap: float = 0.9
