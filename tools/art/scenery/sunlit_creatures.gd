extends "res://tools/art/scenery/scenery_builder.gd"
## What flies in the pale fog of the sunlit depths: two small birds, far away, and two huge creatures, the long-tailed
## crane and the sky whale. Shadows in the clouds: flat, two tones of a muted ramp, no outline, no beak, no eye colour.
## Seen from a little above, so one wing reaches up the picture and the other down, and never folded like a bat's.
##   $GODOT --headless --path . -s tools/art/scenery/sunlit_creatures.gd -- <folder> [part of a name]

const SMALL := Vector2i(48, 28)
const SMALL_FRAMES := 4
## 9 m from head to tail at 32 pixels per metre, two thirds of the screen where the witch stands; six frames stay within the
## 4096 pixels every phone can load.
const HUGE := Vector2i(288, 132)
const HUGE_FRAMES := 6

## The frame the huge ones' points are given in; [member _scale] brings them to the true size.
const HUGE_PLAN := Vector2(384, 176)

const SMALL_TONES: PackedStringArray = ["Dungeon cold shadow", "Dungeon cold base"]
const HUGE_TONES: PackedStringArray = ["Dungeon cold shadow", "Dungeon cold base"]

var _scale: float = 1.0


func _draw_all() -> void:
	# Each way is a drawing of its own: the shapes are turned, then the light is laid on again from the top left.
	for way: int in [1, -1]:
		var side: String = "right" if way > 0 else "left"
		strip("birds/sunlit_bird_crane_" + side, SMALL, SMALL_FRAMES, _small_crane.bind(way))
		strip("birds/sunlit_bird_longtail_" + side, SMALL, SMALL_FRAMES, _small_longtail.bind(way))
		strip("birds/sunlit_huge_crane_" + side, HUGE, HUGE_FRAMES, _huge_crane.bind(way))
		strip("birds/sunlit_huge_whale_" + side, HUGE, HUGE_FRAMES, _huge_whale.bind(way))


# --- Shapes: every point is given for a creature flying right --------------------------------------------------------

## [param points] at the drawing's true size, facing [param way].
func _turned(c: Canvas, way: int, points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		var at: Vector2 = point * _scale
		out.append(at if way > 0 else Vector2(c.size.x - at.x, at.y))
	return out


func _oval(c: Canvas, way: int, at: Vector2, radii: Vector2) -> PackedByteArray:
	return c.ellipse(_turned(c, way, [at])[0], radii * _scale)


## A band along a smooth line through [param path], as thick as [param radii] (spread evenly over it), with round ends.
## Canvas.limb does the same dot by dot, far too slow at this size.
func _band(c: Canvas, way: int, path: PackedVector2Array, radii: PackedFloat32Array) -> PackedByteArray:
	var line: PackedVector2Array = Canvas.curve(path)
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var step: int = 4 if line.size() > 80 else 1
	for i: int in range(0, line.size(), step):
		var along: float = float(i) / maxf(line.size() - 1, 1) * (radii.size() - 1)
		var from: int = mini(int(along), radii.size() - 1)
		var radius: float = lerpf(radii[from], radii[mini(from + 1, radii.size() - 1)], smoothstep(0.0, 1.0, along - from))
		var ahead: Vector2 = (line[mini(i + 2, line.size() - 1)] - line[maxi(i - 2, 0)]).normalized()
		upper.append(line[i] + ahead.orthogonal() * radius)
		lower.append(line[i] - ahead.orthogonal() * radius)
	lower.reverse()
	var mask: PackedByteArray = c.polygon(_turned(c, way, upper + lower))
	for end: int in [0, 1]:
		var radius: float = radii[0] if end == 0 else radii[-1]
		if radius >= 1.0:
			mask = Canvas.join(mask, _oval(c, way, path[0] if end == 0 else path[-1], Vector2(radius, radius)))
	return mask


## A long wing: [param front] and [param back] where it leaves the body, a slim arm to [param wrist], and a hand of long
## separate feathers fanned out round [param tip].
func _wing(c: Canvas, way: int, front: Vector2, back: Vector2, wrist: Vector2, tip: Vector2, feathers: int,
		width: float) -> PackedByteArray:
	var out: Vector2 = (tip - wrist).normalized()
	var rear: Vector2 = Vector2(-1, 0)
	var arm: PackedVector2Array = Canvas.curve([front, front.lerp(wrist, 0.55) + Vector2(width * 0.35, 0), wrist, wrist.lerp(tip, 0.4)])
	var trail: PackedVector2Array = Canvas.curve([wrist.lerp(tip, 0.35) + rear * width * 0.9, wrist + rear * width * 1.25,
			back.lerp(wrist, 0.45) + rear * width * 0.5, back])
	var mask: PackedByteArray = c.polygon(_turned(c, way, arm + trail))
	var reach: float = wrist.distance_to(tip)
	for i: int in feathers:
		var share: float = float(i) / maxf(feathers - 1, 1)
		var root: Vector2 = wrist.lerp(tip, 0.3 - 0.35 * share) + rear * width * (0.1 + 0.95 * share)
		var end: Vector2 = root + (out + rear * share * 0.75).normalized() * reach * (0.78 - 0.3 * share)
		mask = Canvas.join(mask, _band(c, way, [root - out * 3.0, root.lerp(end, 0.6) + Vector2(width * 0.06, 0), end],
				[width * 0.2, width * 0.17, 0.6]))
	return mask


## Lays [param mask] on: the darker tone, and the lighter one along its upper left edge, [param light] pixels wide.
func _shade(c: Canvas, mask: PackedByteArray, tones: PackedStringArray, light: int) -> void:
	c.patch(mask, tones[0])
	var lit: PackedByteArray = c.nothing()
	for y: int in c.size.y:
		for x: int in c.size.x:
			var i: int = y * c.size.x + x
			if mask[i] == 1 and not c.inside(mask, x - light, y - light):
				lit[i] = 1
	c.patch(lit, tones[1])


# --- Small birds, far away --------------------------------------------------------------------------------------------

## How far up (-) or down a small bird's wing tips are in each frame.
const SMALL_BEAT: PackedFloat32Array = [-2.5, 0.0, 2.5, 0.0]


## A slim wader: a long bowed neck ahead, legs trailing, broad slow wings.
func _small_crane(c: Canvas, frame: int, way: int) -> void:
	c.grounded = false
	_scale = 1.0
	var beat: float = SMALL_BEAT[frame]
	var y: float = 14.0 - beat * 0.3
	var mask: PackedByteArray = _band(c, way, [Vector2(7, y + 1.5), Vector2(14, y + 1), Vector2(22, y), Vector2(30, y - 0.5),
			Vector2(36, y - 2.5), Vector2(41, y - 2)], [0.6, 0.8, 3.0, 2.4, 1.0, 1.2])
	mask = Canvas.join(mask, _small_wing(c, way, Vector2(29, y), Vector2(14, 2.0 + beat), 9.0))
	mask = Canvas.join(mask, _small_wing(c, way, Vector2(29, y), Vector2(12, 25.5 + beat * 0.7), 10.0))
	_shade(c, mask, SMALL_TONES, 1)


## A round little bird with a tail longer than itself.
func _small_longtail(c: Canvas, frame: int, way: int) -> void:
	c.grounded = false
	_scale = 1.0
	var beat: float = SMALL_BEAT[(frame + 1) % SMALL_FRAMES]
	var y: float = 14.0 - beat * 0.3
	var mask: PackedByteArray = _band(c, way, [Vector2(4, y + 1 + beat * 0.8), Vector2(12, y + 1 - beat * 0.4), Vector2(21, y),
			Vector2(30, y), Vector2(36, y - 1.5), Vector2(39, y - 1.5)], [1.2, 1.0, 1.4, 3.6, 2.6, 2.2])
	mask = Canvas.join(mask, _small_wing(c, way, Vector2(34, y), Vector2(20, 4.0 + beat), 8.0))
	mask = Canvas.join(mask, _small_wing(c, way, Vector2(34, y), Vector2(18, 24.0 + beat * 0.7), 9.0))
	_shade(c, mask, SMALL_TONES, 1)


## A swept wing, broad at the body: forwards to the wrist, then back to [param tip].
func _small_wing(c: Canvas, way: int, shoulder: Vector2, tip: Vector2, width: float) -> PackedByteArray:
	var front: PackedVector2Array = Canvas.curve([shoulder, shoulder.lerp(tip, 0.45) + Vector2(4.5, 0), tip])
	var back: PackedVector2Array = Canvas.curve([tip, shoulder.lerp(tip, 0.5) + Vector2(-2.5, 0), shoulder - Vector2(width, 0)])
	return c.polygon(_turned(c, way, front + back))


# --- Huge creatures --------------------------------------------------------------------------------------------------

## A crane as long as a house: fingered wings, a bowed neck, four tail ribbons that wave behind it.
func _huge_crane(c: Canvas, frame: int, way: int) -> void:
	c.grounded = false
	_scale = HUGE.x / HUGE_PLAN.x
	var turn: float = TAU * frame / HUGE_FRAMES
	var beat: float = sin(turn)
	var y: float = 86.0 - beat * 3.0
	var tail: PackedByteArray = c.nothing()
	for i: int in 4:
		var spread: float = [-20.0, -7.0, 8.0, 22.0][i]
		var length: float = [150.0, 178.0, 170.0, 138.0][i]
		var path := PackedVector2Array()
		for step: int in 6:
			var along: float = step / 5.0
			path.append(Vector2(192.0 - length * along,
					y + 2.0 + spread * pow(along, 0.8) + sin(turn - along * 4.2 + i * 0.5) * 7.0 * along))
		tail = Canvas.join(tail, _band(c, way, path, [4.0, 3.0, 2.4, 2.0, 3.4, 0.6]))
	_shade(c, tail, HUGE_TONES, 1)
	var far: PackedByteArray = _wing(c, way, Vector2(256, y - 4), Vector2(206, y - 4), Vector2(238, y - 40 - beat * 3),
			Vector2(192, 12 - beat * 9), 6, 30.0)
	_shade(c, far, HUGE_TONES, 2)
	var body: PackedByteArray = _band(c, way, [Vector2(180, y + 2), Vector2(212, y), Vector2(244, y), Vector2(274, y - 3),
			Vector2(300, y - 11), Vector2(326, y - 13), Vector2(346, y - 7)], [3.0, 12.0, 15.0, 8.5, 5.0, 4.2, 4.6])
	var head: PackedByteArray = Canvas.join(_oval(c, way, Vector2(348, y - 6), Vector2(8, 6)),
			_band(c, way, [Vector2(350, y - 6), Vector2(364, y - 3), Vector2(380, y + 1)], [4.0, 2.6, 0.7]))
	var crest: PackedByteArray = _band(c, way, [Vector2(346, y - 9), Vector2(334, y - 17), Vector2(318, y - 19 + beat * 2)],
			[2.0, 1.5, 0.6])
	var near: PackedByteArray = _wing(c, way, Vector2(256, y + 5), Vector2(200, y + 5), Vector2(232, y + 44 - beat * 5),
			Vector2(176, 160 - beat * 9), 7, 33.0)
	_shade(c, Canvas.join(Canvas.join(body, near), Canvas.join(head, crest)), HUGE_TONES, 2)


## A whale of the air: a long calm body, fins like wings, streamers under the jaw and a row of pale spots along its back.
func _huge_whale(c: Canvas, frame: int, way: int) -> void:
	c.grounded = false
	_scale = HUGE.x / HUGE_PLAN.x
	var turn: float = TAU * frame / HUGE_FRAMES
	var beat: float = sin(turn)
	var y: float = 86.0
	var spine := PackedVector2Array()
	for x: float in [44.0, 84.0, 128.0, 178.0, 232.0, 288.0, 340.0]:
		spine.append(Vector2(x, y + sin(turn - (340.0 - x) / 90.0) * 10.0 * pow((340.0 - x) / 300.0, 1.3)))
	var root: Vector2 = spine[0]
	var sway: float = sin(turn - 3.6) * 5.0
	# The far fin and the far half of the tail first: they lie behind the body.
	var far: PackedByteArray = _fin(c, way, Vector2(284, y - 20), Vector2(196, 16 - beat * 6), 34.0)
	_shade(c, far, HUGE_TONES, 2)
	var body: PackedByteArray = _band(c, way, spine, [4.0, 7.0, 13.0, 23.0, 31.0, 32.0, 21.0])
	var flukes: PackedByteArray = Canvas.join(_fluke(c, way, root, Vector2(8, root.y - 34 + sway)),
			_fluke(c, way, root, Vector2(5, root.y + 34 + sway)))
	var streamers: PackedByteArray = c.nothing()
	for i: int in 3:
		var from := Vector2(338.0 - i * 13.0, y + 17.0 + i * 5.0)
		var wave: float = sin(turn + i * 0.9) * 5.0
		streamers = Canvas.join(streamers, _band(c, way, [from, from + Vector2(-14, 15), from + Vector2(-32, 21 + wave),
				from + Vector2(-54, 25 - wave)], [2.6, 2.0, 1.5, 0.5]))
	var near: PackedByteArray = _fin(c, way, Vector2(274, y + 20), Vector2(168, 163 - beat * 7), 40.0)
	_shade(c, Canvas.join(Canvas.join(body, flukes), Canvas.join(near, streamers)), HUGE_TONES, 2)
	for i: int in 7:
		var on: Vector2 = spine[2].lerp(spine[5], i / 6.0)
		on.y -= 7.0 + 5.0 * sin(PI * i / 6.0)
		c.patch(_oval(c, way, on, Vector2(3.4, 2.2) * (0.7 + 0.4 * sin(PI * i / 6.0))), HUGE_TONES[1])


## A long fin, bowed forwards and pointed.
func _fin(c: Canvas, way: int, shoulder: Vector2, tip: Vector2, width: float) -> PackedByteArray:
	var front: PackedVector2Array = Canvas.curve([shoulder, shoulder.lerp(tip, 0.35) + Vector2(9, 0), shoulder.lerp(tip, 0.72) + Vector2(7, 0), tip])
	var back: PackedVector2Array = Canvas.curve([tip, shoulder.lerp(tip, 0.65) + Vector2(-14, 0),
			shoulder.lerp(tip, 0.3) + Vector2(-width * 0.62, 0), shoulder - Vector2(width, 0)])
	return c.polygon(_turned(c, way, front + back))


func _fluke(c: Canvas, way: int, root: Vector2, tip: Vector2) -> PackedByteArray:
	var front: PackedVector2Array = Canvas.curve([root + Vector2(8, 0), root.lerp(tip, 0.5) + Vector2(7, 0), tip])
	var back: PackedVector2Array = Canvas.curve([tip, root.lerp(tip, 0.45) + Vector2(-4, 0), root - Vector2(6, 0)])
	return c.polygon(_turned(c, way, front + back))
