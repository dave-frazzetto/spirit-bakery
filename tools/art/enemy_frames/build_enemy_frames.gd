extends SceneTree
## Builds an enemy's animation frames from its one Pixelorama drawing (pixel art: the frames are the drawing bent
## and squashed pixel by pixel with nearest sampling, so every frame keeps the drawing's own colours and grid).
##
## Input, in assets/art/enemies/<id>/:
##   <id>.pxo           the drawing (visible layers of frame 1 are flattened; a hidden reference layer is ignored)
##   parts/*.png        eye overlays on the full canvas, transparent except what changes: eyes_half, eyes_closed
##                      (the creature's own eyes), crown_eye_half, crown_eye_closed, crown_eye_glow1, crown_eye_glow2
##                      (the parasite's eye). Made from the drawing the first time (eyes found by colour: near-white
##                      eyes, a yellow parasite eye); after that they are kept, so they can be redrawn by hand.
##                      Delete one to make it again.
## Output:
##   frames/<anim>.png  one horizontal strip per animation (idle, attack, hit, death), each frame the canvas plus
##                      HEADROOM empty rows on top
##   frames/<id>_frames.pxo   every frame in one Pixelorama project, one tag per animation (to look at or retouch)
##   <id>.png           the still (first idle frame): EnemyData.sprite, the 2D views
##   data/enemies/sprites/<id>_frames.tres   the SpriteFrames the game plays (EnemyData.sprite_frames), written on
##                      a run where the strips are already imported
## Run (build.sh does all three): $GODOT --headless --path . -s tools/art/enemy_frames/build_enemy_frames.gd -- <id>
## then $GODOT --headless --path . --import, then the build again for the .tres.
## The motion of each animation is the table in [method _motion] (the "sludge" body: bends from its foot).

const ART_DIR := "res://assets/art/enemies/%s/"
const TRES_DIR := "res://data/enemies/sprites/"

## Animations in order: name, frames per second, loops.
const ANIMS := [
	["idle", 12.0, true],
	["attack", 20.0, false],
	["hit", 20.0, false],
	["death", 18.0, false],
]
const FRAME_COUNTS := {"idle": 48, "attack": 12, "hit": 8, "death": 18}
## Empty rows added above the drawing so a stretch never cuts the top off (the game sizes a billboard by its width,
## so the creature keeps its size).
const HEADROOM := 8

enum Eyes { OPEN, HALF, CLOSED }
enum Crown { OPEN, HALF, CLOSED, GLOW1, GLOW2 }

var _id: String
var _size: Vector2i
## Frame size: the drawing plus [constant HEADROOM].
var _frame: Vector2i
var _base: Image
var _parts: Dictionary[String, Image] = {}


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_id = args[0] if args.size() > 0 else "strange_creature"
	var dir: String = ART_DIR % _id
	_base = _read_pxo(dir + _id + ".pxo")
	if _base == null:
		push_error("No drawing at %s%s.pxo" % [dir, _id])
		quit(1)
		return
	_size = _base.get_size()
	_frame = _size + Vector2i(0, HEADROOM)
	_load_or_make_parts(dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "frames"))
	var all_frames: Array[Image] = []
	var tags: Array = []
	for anim: Array in ANIMS:
		var name: String = anim[0]
		var frames: Array[Image] = []
		var steps: Array[Dictionary] = _motion(name)
		for step: Dictionary in steps:
			frames.append(_render(step))
		_save_strip(frames, dir + "frames/%s.png" % name)
		tags.append({"name": name, "from": all_frames.size() + 1, "to": all_frames.size() + frames.size(), "fps": anim[1]})
		all_frames.append_array(frames)
		if name == "idle":
			frames[0].save_png(dir + _id + ".png")
	_write_pxo(dir + "frames/%s_frames.pxo" % _id, dir + _id + ".pxo", all_frames, tags)
	print("frames: %d in %d animations -> %sframes/" % [all_frames.size(), ANIMS.size(), dir])
	if _write_sprite_frames(dir):
		print("sprite frames -> %s%s_frames.tres" % [TRES_DIR, _id])
	else:
		print("strips not imported yet: run --import, then this build again for the .tres")
	quit(0)


#region Motion
## One dictionary per frame: sy (height), sx_top / sx_bottom (width at the top / foot), lean (pixels the top moves
## sideways), wave + wave_phase (an S-shaped wobble up the body), eyes, crown (overlay states).
func _motion(anim: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n: int = FRAME_COUNTS[anim]
	match anim:
		"idle":
			for i: int in n:
				var p: float = float(i) / n
				var s: float = sin(TAU * p * 2.0)
				var glow: float = 0.5 + 0.5 * sin(TAU * p * 2.0 - 1.2)
				var f := _step(1.0 + 0.03 * s, 1.6 * sin(TAU * p * 2.0 + 0.9))
				f.sx_top = 1.0 - 0.03 * s
				f.wave = 0.9
				f.wave_phase = p * 2.0
				f.crown = Crown.OPEN if glow < 0.35 else (Crown.GLOW1 if glow < 0.8 else Crown.GLOW2)
				if i in [20, 22]:
					f.crown = Crown.HALF
				elif i == 21:
					f.crown = Crown.CLOSED
				if i in [36, 38]:
					f.eyes = Eyes.HALF
				elif i == 37:
					f.eyes = Eyes.CLOSED
				out.append(f)
		"attack":
			# Rear back, spring, strike towards the viewer (the head swells), settle.
			var rows := [
				[0.97, -1.0, 1.0, Crown.GLOW1], [0.94, -2.5, 0.98, Crown.GLOW2], [0.93, -3.5, 0.97, Crown.GLOW2],
				[1.06, -1.0, 0.96, Crown.GLOW2], [1.0, 3.0, 1.1, Crown.GLOW2], [0.9, 5.0, 1.16, Crown.GLOW2],
				[0.88, 5.5, 1.18, Crown.GLOW2], [0.9, 4.5, 1.14, Crown.GLOW1], [0.95, 2.5, 1.08, Crown.GLOW1],
				[1.03, 0.5, 1.0, Crown.OPEN], [1.01, -0.7, 1.0, Crown.OPEN], [1.0, 0.0, 1.0, Crown.OPEN],
			]
			for r: Array in rows:
				var f := _step(r[0], r[1])
				f.sx_top = r[2]
				f.sx_bottom = 1.0 + maxf(0.0, 1.0 - r[0]) * 0.4
				f.crown = r[3]
				out.append(f)
		"hit":
			var rows := [
				[0.88, -4.0, Eyes.CLOSED, Crown.CLOSED], [0.9, -3.5, Eyes.CLOSED, Crown.CLOSED],
				[0.97, 2.0, Eyes.HALF, Crown.HALF], [1.04, 2.5, Eyes.OPEN, Crown.OPEN],
				[1.0, -1.5, Eyes.OPEN, Crown.OPEN], [0.99, 1.0, Eyes.OPEN, Crown.OPEN],
				[1.0, -0.5, Eyes.OPEN, Crown.OPEN], [1.0, 0.0, Eyes.OPEN, Crown.OPEN],
			]
			for r: Array in rows:
				var f := _step(r[0], r[1])
				f.sx_bottom = 1.0 + maxf(0.0, 1.0 - r[0]) * 0.7
				f.sx_top = 1.0 + maxf(0.0, 1.0 - r[0]) * 0.5
				f.eyes = r[2]
				f.crown = r[3]
				out.append(f)
		"death":
			# A gasp upwards, then it melts into a puddle with the parasite's crown on top.
			for i: int in n:
				var k: float = float(i) / (n - 1)
				var melt: float = smoothstep(0.0, 1.0, clampf((k - 0.12) / 0.88, 0.0, 1.0))
				var f := _step(lerpf(1.05 if i > 0 else 1.0, 0.12, melt), sin(k * PI * 3.0) * 1.5 * (1.0 - melt))
				f.sx_bottom = lerpf(1.0, 1.3, melt)
				f.sx_top = lerpf(1.0, 1.2, melt)
				f.wave = 2.0 * sin(k * PI)
				f.wave_phase = k * 3.0
				f.eyes = Eyes.OPEN if i == 0 else Eyes.CLOSED
				f.crown = Crown.GLOW2 if i == 0 else (Crown.HALF if i == 1 else Crown.CLOSED)
				out.append(f)
	return out


func _step(sy: float, lean: float) -> Dictionary:
	return {"sy": sy, "lean": lean, "sx_top": 1.0, "sx_bottom": 1.0, "wave": 0.0, "wave_phase": 0.0,
		"eyes": Eyes.OPEN, "crown": Crown.OPEN}
#endregion


#region Rendering
## The drawing with the frame's eye overlays, bent by the frame's motion: each output pixel takes the nearest source
## pixel (no blending, so only the drawing's own colours appear). The foot stays on the bottom row.
func _render(f: Dictionary) -> Image:
	var src: Image = _base.duplicate()
	var eye_part: String = ["", "eyes_half", "eyes_closed"][f.eyes]
	var crown_part: String = ["", "crown_eye_half", "crown_eye_closed", "crown_eye_glow1", "crown_eye_glow2"][f.crown]
	for part: String in [eye_part, crown_part]:
		if part != "" and _parts.has(part):
			src.blend_rect(_parts[part], Rect2i(Vector2i.ZERO, _size), Vector2i.ZERO)
	var out := Image.create_empty(_frame.x, _frame.y, false, Image.FORMAT_RGBA8)
	var w: float = _size.x
	var h: float = _size.y
	var cx: float = w * 0.5
	for y: int in _frame.y:
		var hs: float = (float(_frame.y) - (y + 0.5)) / f.sy
		if hs >= h:
			continue
		var sy_px: int = int(h - hs)
		var t: float = hs / h
		var off: float = f.lean * pow(t, 1.6) + f.wave * sin(TAU * f.wave_phase + t * PI * 1.5) * t
		var sx: float = lerpf(f.sx_bottom, f.sx_top, t)
		for x: int in _size.x:
			var sx_px: int = floori(cx + (x + 0.5 - cx - off) / sx)
			if sx_px < 0 or sx_px >= _size.x or sy_px < 0 or sy_px >= _size.y:
				continue
			out.set_pixel(x, y, src.get_pixel(sx_px, sy_px))
	return out


func _save_strip(frames: Array[Image], path: String) -> void:
	var strip := Image.create_empty(_frame.x * frames.size(), _frame.y, false, Image.FORMAT_RGBA8)
	for i: int in frames.size():
		strip.blit_rect(frames[i], Rect2i(Vector2i.ZERO, _frame), Vector2i(i * _frame.x, 0))
	strip.save_png(path)
#endregion


#region Eye overlays
func _load_or_make_parts(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir + "parts"))
	var made: Dictionary[String, Image] = _make_parts()
	for part: String in made:
		var path: String = dir + "parts/%s.png" % part
		if FileAccess.file_exists(path):
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			img.convert(Image.FORMAT_RGBA8)
			_parts[part] = img
		elif made[part] != null:
			made[part].save_png(path)
			_parts[part] = made[part]


## Finds the eyes by colour and draws their other states. The creature's eyes: near-white pixels, each with a dark
## brow row above; half shut = the white turns the body's shadow colour, shut = a dark lid line and the brow becomes
## skin. The parasite's eye: the yellow pixels; half = only its middle rows, shut = one dark line, glow = brighter
## yellow (glow2 also lights the ring of parasite pixels round it).
func _make_parts() -> Dictionary[String, Image]:
	var whites: Array[Vector2i] = []
	var yellows: Array[Vector2i] = []
	var counts: Dictionary[Color, int] = {}
	for y: int in _size.y:
		for x: int in _size.x:
			var c: Color = _base.get_pixel(x, y)
			if c.a < 0.5:
				continue
			counts[c] = counts.get(c, 0) + 1
			if c.r > 0.75 and c.g > 0.75 and c.b > 0.75:
				whites.append(Vector2i(x, y))
			elif c.r > 0.8 and c.g > 0.65 and c.b < 0.5:
				yellows.append(Vector2i(x, y))
	var skin: Color = _most_common(counts, func(c: Color) -> bool: return c.b > c.r and c.v > 0.3)
	var shadow: Color = _most_common(counts, func(c: Color) -> bool: return c.b > c.r and c.v <= 0.4 and c.v > 0.15)
	var red: Color = _most_common(counts, func(c: Color) -> bool: return c.r > 0.6 and c.g < 0.3)
	var ink: Color = _most_common(counts, func(c: Color) -> bool: return c.v < 0.1)
	var parts: Dictionary[String, Image] = {}
	parts["eyes_half"] = _blank()
	parts["eyes_closed"] = _blank()
	for p: Vector2i in whites:
		parts["eyes_half"].set_pixelv(p, shadow)
		parts["eyes_closed"].set_pixelv(p, ink)
		# The pupil between two whites shuts too, and the brow above becomes skin.
		for q: Vector2i in [p + Vector2i.RIGHT, p + Vector2i.LEFT]:
			if _base.get_pixelv(q).v < 0.1 and _base.get_pixelv(q).a > 0.5:
				parts["eyes_closed"].set_pixelv(q, ink)
		for dx: int in [-1, 0, 1]:
			var b: Vector2i = p + Vector2i(dx, -1)
			if _inside(b) and _base.get_pixelv(b).v < 0.1 and _base.get_pixelv(b).a > 0.5:
				parts["eyes_closed"].set_pixelv(b, skin)
	for key: String in ["crown_eye_half", "crown_eye_closed", "crown_eye_glow1", "crown_eye_glow2"]:
		parts[key] = _blank()
	if not yellows.is_empty():
		var box := Rect2i(yellows[0], Vector2i.ONE)
		for p: Vector2i in yellows:
			box = box.expand(p).expand(p + Vector2i.ONE)
		var mid: int = box.position.y + box.size.y / 2
		var eye_cells: Array[Vector2i] = []
		for y: int in range(box.position.y, box.end.y):
			for x: int in range(box.position.x, box.end.x):
				var c: Color = _base.get_pixel(x, y)
				var is_yellow: bool = Vector2i(x, y) in yellows
				var is_slit: bool = c.a > 0.5 and c.v < 0.1 and _has_neighbour(Vector2i(x, y), yellows)
				if is_yellow or is_slit:
					eye_cells.append(Vector2i(x, y))
		for p: Vector2i in eye_cells:
			if absi(p.y - mid) > 1:
				parts["crown_eye_half"].set_pixelv(p, red)
			parts["crown_eye_closed"].set_pixelv(p, ink if p.y == mid else red)
		var light := Color(1.0, 0.98, 0.85)
		for p: Vector2i in yellows:
			var c: Color = _base.get_pixelv(p)
			parts["crown_eye_glow1"].set_pixelv(p, c.lerp(light, 0.4))
			parts["crown_eye_glow2"].set_pixelv(p, c.lerp(light, 0.8))
		var ring := Color(1.0, 0.48, 0.3)
		for p: Vector2i in yellows:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q: Vector2i = p + d
				var c: Color = _base.get_pixelv(q) if _inside(q) else Color.TRANSPARENT
				if c.a > 0.5 and c.r > 0.5 and c.g < 0.3 and q not in yellows:
					parts["crown_eye_glow2"].set_pixelv(q, ring)
	return parts


func _blank() -> Image:
	return Image.create_empty(_size.x, _size.y, false, Image.FORMAT_RGBA8)


func _inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < _size.x and p.y < _size.y


func _has_neighbour(p: Vector2i, set_: Array[Vector2i]) -> bool:
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if p + d in set_:
			return true
	return false


func _most_common(counts: Dictionary[Color, int], keep: Callable) -> Color:
	var best := Color.BLACK
	var best_n: int = -1
	for c: Color in counts:
		if keep.call(c) and counts[c] > best_n:
			best = c
			best_n = counts[c]
	return best
#endregion


#region Pixelorama files
## Flattens the visible pixel layers of the first frame of a .pxo (Pixelorama 1.x: a zip of data.json and raw RGBA
## cel images, each cel the size and offset data.json gives).
func _read_pxo(path: String) -> Image:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return null
	var data: Dictionary = JSON.parse_string(zip.read_file("data.json").get_string_from_utf8())
	var size := Vector2i(int(data.size_x), int(data.size_y))
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var layers: Array = data.layers
	var cels: Array = data.frames[0].cels
	for i: int in layers.size():
		var layer: Dictionary = layers[i]
		if not layer.get("visible", true) or int(layer.get("type", 0)) != 0:
			continue
		var cel: Dictionary = cels[i]
		var cel_size: Vector2i = size
		if cel.has("image_size"):
			cel_size = str_to_var(cel.image_size)
		var offset := Vector2i.ZERO
		if cel.has("offset"):
			var nums: PackedStringArray = String(cel.offset).trim_prefix("(").trim_suffix(")").split(",")
			offset = Vector2i(int(nums[0].to_float()), int(nums[1].to_float()))
		var bytes: PackedByteArray = zip.read_file("image_data/frames/1/layer_%d" % (i + 1))
		if bytes.size() != cel_size.x * cel_size.y * 4:
			continue
		var img := Image.create_from_data(cel_size.x, cel_size.y, false, Image.FORMAT_RGBA8, bytes)
		var opacity: float = float(layer.get("opacity", 1.0)) * float(cel.get("opacity", 1.0))
		if opacity < 1.0:
			for y: int in cel_size.y:
				for x: int in cel_size.x:
					var c: Color = img.get_pixel(x, y)
					img.set_pixel(x, y, Color(c, c.a * opacity))
		out.blend_rect(img, Rect2i(Vector2i.ZERO, cel_size), offset)
	zip.close()
	return out


## Writes every frame into one Pixelorama project (one layer, a tag per animation; each frame's duration makes the
## animation play at its own speed against the project's 12 fps).
func _write_pxo(path: String, source_path: String, frames: Array[Image], tags: Array) -> void:
	var src := ZIPReader.new()
	src.open(source_path)
	var data: Dictionary = JSON.parse_string(src.read_file("data.json").get_string_from_utf8())
	var mimetype: PackedByteArray = src.read_file("mimetype")
	src.close()
	var layer: Dictionary = (data.layers as Array)[-1].duplicate(true)
	layer.name = "frames"
	layer.visible = true
	layer.locked = false
	layer.opacity = 1.0
	layer.parent = -1
	data.layers = [layer]
	var project_fps: float = 12.0
	data.fps = project_fps
	var frame_list: Array = []
	var colours := ["#5aa0d6", "#d65a5a", "#d6b85a", "#8a5ad6"]
	var tag_list: Array = []
	for t: int in tags.size():
		var tag: Dictionary = tags[t]
		tag_list.append({"name": tag.name, "color": colours[t % colours.size()], "from": tag.from, "to": tag.to})
		for i: int in range(tag.from, tag.to + 1):
			frame_list.append({"cels": [{"image_size": var_to_str(_frame), "metadata": {}, "offset": "(0, 0)",
				"opacity": 1.0, "ui_color": "(0.0, 0.0, 0.0, 0.0)", "z_index": 0}],
				"duration": project_fps / float(tag.fps), "metadata": {}})
	data.frames = frame_list
	data.size_x = _frame.x
	data.size_y = _frame.y
	data.tags = tag_list
	data.current_frame = 0
	data.current_layer = 0
	data.reference_images = []
	var zip := ZIPPacker.new()
	zip.open(path)
	zip.start_file("mimetype")
	zip.write_file(mimetype)
	zip.close_file()
	zip.start_file("data.json")
	zip.write_file(JSON.stringify(data).to_utf8_buffer())
	zip.close_file()
	zip.start_file("preview.png")
	zip.write_file(frames[0].save_png_to_buffer())
	zip.close_file()
	for i: int in frames.size():
		zip.start_file("image_data/frames/%d/layer_1" % (i + 1))
		zip.write_file(frames[i].get_data())
		zip.close_file()
	zip.close()
#endregion


## The game's SpriteFrames: one animation per strip, cut into atlas frames. Only once the strips are imported.
func _write_sprite_frames(dir: String) -> bool:
	var sf := SpriteFrames.new()
	for anim: Array in ANIMS:
		var name: String = anim[0]
		var strip_path: String = dir + "frames/%s.png" % name
		if not ResourceLoader.exists(strip_path):
			return false
		var strip: Texture2D = load(strip_path)
		if strip.get_width() != _frame.x * FRAME_COUNTS[name] or strip.get_height() != _frame.y:
			return false
		sf.add_animation(name)
		sf.set_animation_speed(name, anim[1])
		sf.set_animation_loop(name, anim[2])
		for i: int in FRAME_COUNTS[name]:
			var frame := AtlasTexture.new()
			frame.atlas = strip
			frame.region = Rect2(i * _frame.x, 0, _frame.x, _frame.y)
			frame.filter_clip = true
			sf.add_frame(name, frame)
	sf.remove_animation(&"default")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TRES_DIR))
	return ResourceSaver.save(sf, TRES_DIR + "%s_frames.tres" % _id) == OK
