@tool
class_name FightCameraSettings
extends Resource
## The behind-the-party fight shot and the hop-in (SDD 9): the still home shot a fight is framed with when the
## party stands in front of the enemies, and the small hop each actor makes into its place. Edit
## `data/world/fight_camera_settings.tres`. The follow camera itself stays in [CameraSettings]. Every time is in
## seconds; 0 or less means immediate.

const DEFAULT_PATH := "res://data/world/fight_camera_settings.tres"

static var _cached: FightCameraSettings

@export_group("Home shot")
## Tilt of the home shot, in degrees (90 = straight down). Lower than the follow camera: it looks over the witch.
@export_range(5.0, 60.0, 0.5) var home_pitch_degrees: float = 18.0
## Vertical field of view of the home shot, in degrees.
@export_range(10.0, 100.0, 0.5) var home_fov: float = 40.0
## Metres the camera is moved sideways towards the enemy side (rotation stays exactly north), so the witch hides
## the enemies less. 0 = dead centre.
@export_range(0.0, 6.0, 0.1) var side_offset: float = 0.0
## Closest and farthest framing distance of the home shot, in metres from the group's centre. The farthest is only a
## safety net: the camera pulls back as far as it takes for every living enemy to fit (a spawn, a big group), and a
## group that still does not fit logs a warning naming the room and encounter. The flat row pulls back up to the
## larger of this and [member CameraSettings.frame_max_distance].
@export_range(1.0, 40.0, 0.5) var min_distance: float = 4.0
@export_range(5.0, 200.0, 0.5) var max_distance: float = 80.0

@export_group("Hop-in")
## Height of the hop an actor makes into its place, in metres.
@export_range(0.0, 3.0, 0.05) var hop_height: float = 0.6
## How much the block squashes when it lands (0 = not at all, 0.25 = a quarter shorter).
@export_range(0.0, 0.6, 0.01) var hop_squash: float = 0.25
## Duration of the landing squash.
@export_range(0.0, 1.0, 0.01) var squash_seconds: float = 0.12
## Delay between one actor's hop and the next one's.
@export_range(0.0, 0.5, 0.01) var hop_stagger_seconds: float = 0.04
## Dust particles of a landing (0 = none) and how long the puff lives.
@export_range(0, 40) var dust_particles: int = 8
@export_range(0.0, 2.0, 0.05) var dust_seconds: float = 0.4
@export var dust_color: Color = Color(0.85, 0.8, 0.75, 0.7)

@export_group("Enemy turn shots")
## How far the camera pushes in from the home shot towards the acting enemy, as a fraction of the distance from
## the home camera to the enemy's chest, at full strength.
@export_range(0.0, 0.6, 0.01) var push_in_fraction: float = 0.22
## Degrees the camera turns towards the acting enemy at full strength.
@export_range(0.0, 15.0, 0.1) var push_in_turn_degrees: float = 3.0
## Strength of the push-in of a non-attacking action (guard, buff, heal), as a fraction of an attack's.
@export_range(0.0, 1.0, 0.01) var non_attack_push_fraction: float = 0.5
## Fraction of the viewport kept clear around the witch and Obi: the push-in never takes them closer to the edge.
@export_range(0.0, 0.3, 0.01) var push_in_edge_margin: float = 0.08
## Seconds a push-in takes at x1.
@export_range(0.0, 1.0, 0.01) var push_in_seconds: float = 0.22
## Seconds the ease back to the home shot takes at x1.
@export_range(0.0, 1.0, 0.01) var home_ease_seconds: float = 0.25
## The most the camera may add to an enemy turn at x1 (the home ease is capped to it, divided by the speed).
@export_range(0.0, 1.0, 0.01) var max_added_seconds: float = 0.25
## Camera kick sizes (camera offset units): the smallest hit, the biggest, and a fully blocked hit (the clank).
@export_range(0.0, 1.0, 0.005) var kick_min_size: float = 0.04
@export_range(0.0, 1.0, 0.005) var kick_max_size: float = 0.16
@export_range(0.0, 1.0, 0.005) var kick_clank_size: float = 0.025
## Damage that gives the biggest kick.
@export_range(1, 100) var kick_full_damage: int = 12
## Seconds a kick takes to settle at x1, and how many shakes it makes while it does.
@export_range(0.0, 1.0, 0.01) var kick_seconds: float = 0.18
@export_range(0.0, 6.0, 0.1) var kick_shake_cycles: float = 1.5
@export_group("Victory")
## Seconds the camera eases towards the party under the Victory banner, at x1.
@export_range(0.0, 3.0, 0.05) var victory_ease_seconds: float = 0.6
## How far (fraction of the way) the camera moves towards the party's chest.
@export_range(0.0, 0.6, 0.01) var victory_push_fraction: float = 0.16
## The ease never lasts longer than this fraction of the banner's time, so it cannot delay the fight's end.
@export_range(0.1, 1.0, 0.05) var victory_max_banner_fraction: float = 0.8
@export_group("Speed")
## Per playback speed (key = the speed multiplier, 1 / 2 / 4): the factor on every camera time, on the push-in
## strength and on the kick size. A speed uses the row of the largest key at or below it; below the smallest key
## the fallback is 1.
@export var speed_time_scale: Dictionary[int, float] = {1: 1.0, 2: 0.5, 4: 0.25}
@export var speed_push_scale: Dictionary[int, float] = {1: 1.0, 2: 0.7, 4: 0.3}
@export var speed_kick_scale: Dictionary[int, float] = {1: 1.0, 2: 0.8, 4: 0.5}


## The shared file, loaded once; a fresh default when it cannot be loaded.
static func load_default() -> FightCameraSettings:
	if _cached == null:
		var loaded: FightCameraSettings = load(DEFAULT_PATH) as FightCameraSettings
		_cached = loaded if loaded != null else FightCameraSettings.new()
	return _cached


## The home shot's rotation (tilt down, exactly north): same sign convention as [method CameraSettings.view_rotation].
func home_rotation() -> Vector3:
	return Vector3(-deg_to_rad(home_pitch_degrees), 0.0, 0.0)


## The value of the largest key at or below [param speed] in [param table], else [param fallback].
static func step_value(table: Dictionary, speed: float, fallback: float) -> float:
	var best_key: float = -INF
	var result: float = fallback
	for key: Variant in table:
		var k: float = float(key)
		if k <= speed and k > best_key:
			best_key = k
			result = float(table[key])
	return result


func time_scale(speed: float) -> float:
	return step_value(speed_time_scale, speed, 1.0)


func push_scale(speed: float) -> float:
	return step_value(speed_push_scale, speed, 1.0)


func kick_scale(speed: float) -> float:
	return step_value(speed_kick_scale, speed, 1.0)
