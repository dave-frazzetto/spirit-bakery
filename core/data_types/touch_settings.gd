class_name TouchSettings
extends Resource
## Tunables of the touch controls (phones and tablets, mostly the web build): gesture timings, the long-press
## inspector and tooltip, the dungeon stick and the combat hand. Edit `data/ui/touch_settings.tres`. Only used while
## [InputMode] is in touch mode; the mouse and keyboard game never reads these.

const DEFAULT_PATH := "res://data/ui/touch_settings.tres"

@export_group("Gestures")
## Seconds a finger must rest (within [member tap_slop]) before it counts as a long press (inspect / tooltip).
@export_range(0.15, 2.0, 0.05) var long_press_sec: float = 0.42
## How far (game pixels, 1920x1080 space) a finger may wander and still be a tap or a long press; beyond it the
## gesture is a drag.
@export_range(2.0, 80.0, 1.0) var tap_slop: float = 22.0
## A second tap this soon after the first (and within [member tap_slop] of it) is a double tap.
@export_range(0.1, 0.8, 0.01) var double_tap_sec: float = 0.32

@export_group("Inspector")
## Scale of the card in the long-press card inspector (1 = hand size).
@export_range(1.0, 4.0, 0.05) var inspector_card_scale: float = 1.8

@export_group("HUD")
## The smallest tap area (game pixels) of a small HUD button such as the dungeon's bag; it grows around the button,
## the drawing stays as it is.
@export var hud_tap_min_size: Vector2 = Vector2(120, 96)

@export_group("Combat")
## Scale of a selected (tapped) hand card, grown from its bottom edge so its text is readable.
@export_range(1.0, 2.5, 0.05) var selected_card_scale: float = 1.25
## How far above the finger (game pixels) a dragged aiming card measures its nearest-enemy aim and draws the arrow
## tip, so the thumb does not cover the enemy it aims at.
@export_range(0.0, 300.0, 1.0) var aim_thumb_offset: float = 90.0
## A tap with an aiming card selected plays it on the nearest enemy when the tap is inside an enemy's zone or
## within this many pixels of that enemy's aim point; farther (HUD buttons, empty corners) it just puts the card back.
@export_range(0.0, 1200.0, 10.0) var tap_aim_reach: float = 320.0

@export_group("Rendering")
## 3D render scale on touch devices (the UI stays sharp): phone screens are small and dense, their GPUs weak.
@export_range(0.25, 1.0, 0.05) var scaling_3d_scale: float = 0.75
## The dungeon's bloom (soft halos round lamps and eyes): extra passes over the whole screen, so off on phones.
@export var world_glow: bool = false
## Pictures per second of the bakery's bubbling cauldron (it is drawn apart from the room); 0 = every frame.
@export_range(0.0, 60.0, 1.0) var cauldron_fps: float = 15.0

static var _default: TouchSettings


## The project settings (cached), or the defaults when the file is missing.
static func get_default() -> TouchSettings:
	if _default == null:
		_default = load(DEFAULT_PATH) as TouchSettings if ResourceLoader.exists(DEFAULT_PATH) else TouchSettings.new()
	return _default
