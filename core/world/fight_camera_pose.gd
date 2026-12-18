class_name FightCameraPose
extends RefCounted
## One fight camera pose: where it stands, how it is turned and its lens, plus whether the points fitted the frame.

var position: Vector3 = Vector3.ZERO
## Euler rotation (the home shot looks exactly north: only the tilt is set).
var rotation: Vector3 = Vector3.ZERO
var fov: float = 40.0
## Framing distance from the points' centre, in metres.
var distance: float = 0.0
var fits: bool = true
