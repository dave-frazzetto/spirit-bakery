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
@export_range(1.0, 4.0, 0.05) var inspector_card_scale: float = 2.5
## Font sizes of the inspector's keyword list.
@export_range(10, 60) var inspector_keyword_font_size: int = 36
@export_range(10, 60) var inspector_description_font_size: int = 30
## Font size of the long-press tooltip bubble.
@export_range(10, 60) var tooltip_font_size: int = 34

@export_group("Combat")
## Scale of a selected (tapped) hand card, grown from its bottom edge so its text is readable.
@export_range(1.0, 2.5, 0.05) var selected_card_scale: float = 1.45

@export_group("Rendering")
## 3D render scale on touch devices (the UI stays sharp): phone screens are small and dense, their GPUs weak.
@export_range(0.25, 1.0, 0.05) var scaling_3d_scale: float = 0.75

static var _default: TouchSettings


## The project settings (cached), or the defaults when the file is missing.
static func get_default() -> TouchSettings:
	if _default == null:
		_default = load(DEFAULT_PATH) as TouchSettings if ResourceLoader.exists(DEFAULT_PATH) else TouchSettings.new()
	return _default
