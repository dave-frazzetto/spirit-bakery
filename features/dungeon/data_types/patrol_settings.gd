class_name PatrolSettings
extends Resource
## How the enemies of a dungeon room move while the witch explores (`data/dungeon/patrol_settings.tres`, read by
## [WorldEnemy] and the node-free [EnemyPatrol]): they idle and wander a little round their home, and when the witch
## comes close and they can see her they walk after her; touching her starts the fight like walking into them does.
## The witch walks at 5.5 m/s, so she can always outrun a chase.

@export_group("Wandering")
## How far from its home a roaming enemy strays, in metres.
@export_range(0.0, 8.0, 0.1) var roam_radius: float = 2.5
@export_range(0.1, 4.0, 0.05) var walk_speed: float = 1.1
## It stands still for a random time in this range between two walks, in seconds.
@export_range(0.0, 10.0, 0.1) var idle_min_seconds: float = 1.2
@export_range(0.0, 10.0, 0.1) var idle_max_seconds: float = 3.5
## A little bob of the picture while it walks (metres) and a breathing sway while it stands.
@export_range(0.0, 0.3, 0.01) var walk_bob: float = 0.08
@export_range(0.0, 0.3, 0.01) var idle_sway: float = 0.06

@export_group("Chasing")
## A roaming enemy starts after the witch from this far, when it can see her (metres).
@export_range(0.5, 20.0, 0.1) var roam_aggro_radius: float = 6.0
## A guard stays by its door and only goes for her from this far.
@export_range(0.5, 20.0, 0.1) var post_aggro_radius: float = 3.5
@export_range(0.5, 8.0, 0.1) var chase_speed: float = 3.2
## It gives up when she is further than the aggro radius times this, or it is this far from home (metres), or it has not
## seen her for [member lose_sight_seconds].
@export_range(1.0, 4.0, 0.1) var release_factor: float = 1.6
@export_range(1.0, 20.0, 0.5) var leash: float = 9.0
@export_range(0.0, 10.0, 0.1) var lose_sight_seconds: float = 2.0
## Walking back home after a chase.
@export_range(0.1, 6.0, 0.1) var return_speed: float = 2.0
