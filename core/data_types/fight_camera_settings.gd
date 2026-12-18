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
## Closest and farthest framing distance of the home shot, in metres from the group's centre.
@export_range(1.0, 40.0, 0.5) var min_distance: float = 4.0
@export_range(5.0, 120.0, 0.5) var max_distance: float = 40.0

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


## The shared file, loaded once; a fresh default when it cannot be loaded.
static func load_default() -> FightCameraSettings:
	if _cached == null:
		var loaded: FightCameraSettings = load(DEFAULT_PATH) as FightCameraSettings
		_cached = loaded if loaded != null else FightCameraSettings.new()
	return _cached


## The home shot's rotation (tilt down, exactly north): same sign convention as [method CameraSettings.view_rotation].
func home_rotation() -> Vector3:
	return Vector3(-deg_to_rad(home_pitch_degrees), 0.0, 0.0)
