@tool
class_name CameraSettings
extends Resource
## The 3D world camera of the whole game (dungeon rooms, the prologue and the shop front): lens, tilt, follow
## distance and the fight framing. Edit `data/world/camera_settings.tres`; every [FollowCamera] reads it, and the
## camera previews in the room layouts and the shop front update in the editor as you change it. A scene may only
## add its own [member FollowCamera.extra_distance] and [member FollowCamera.focus_shift] on top.

const DEFAULT_PATH := "res://data/world/camera_settings.tres"

@export_group("Lens")
## Vertical field of view, in degrees. Lower = flatter, more zoomed in.
@export_range(10.0, 100.0, 0.5) var fov: float = 45.0
## How far the camera sees, in metres.
@export_range(20.0, 1000.0, 1.0) var far: float = 200.0

@export_group("Follow")
## How far the camera tilts down, in degrees (90 = straight down).
@export_range(20.0, 85.0, 0.5) var pitch_degrees: float = 52.0
## Distance from the followed point while exploring, in metres.
@export_range(3.0, 60.0, 0.5) var distance: float = 16.0
## Higher = snappier follow.
@export_range(0.5, 30.0, 0.1) var follow_speed: float = 6.0
## The followed point relative to the witch's feet (a little above them; negative z looks further ahead).
@export var focus_offset: Vector3 = Vector3(0, 0.6, -1.5)

@export_group("Fight framing")
## Screen area (fractions of the viewport) the framed actors' bodies, feet to head, must fit in during a
## fight: right of the overlay's sequence column, below the top bar plus the enemies' badges (which stand on
## their heads in the depth formation; under their feet in the flat row) and above the hand band minus the
## witch's and Obi's badges (which hang under their feet).
## The group is centred in it, as close as it fits. The right edge leaves half a badge width free, so the
## last enemy's badge stays on screen.
@export var frame_rect: Rect2 = Rect2(0.2, 0.26, 0.68, 0.40)
## Closest and farthest camera distance (metres from the group's centre) for a framed fight.
@export_range(2.0, 40.0, 0.5) var frame_min_distance: float = 6.0
@export_range(5.0, 120.0, 0.5) var frame_max_distance: float = 60.0


static func load_default() -> CameraSettings:
	var loaded: CameraSettings = load(DEFAULT_PATH) as CameraSettings
	return loaded if loaded != null else CameraSettings.new()


## The camera's rotation (fixed tilt, no yaw).
func view_rotation() -> Vector3:
	return Vector3(-deg_to_rad(pitch_degrees), 0.0, 0.0)


## Where the camera sits to follow [param feet] (the witch's position), [param extra_distance] metres further
## back and with the followed point moved by [param focus_shift].
func follow_position(feet: Vector3, extra_distance: float = 0.0, focus_shift: Vector3 = Vector3.ZERO) -> Vector3:
	var p: float = deg_to_rad(pitch_degrees)
	return feet + focus_offset + focus_shift + Vector3(0, sin(p), cos(p)) * (distance + extra_distance)
