@tool
class_name PlaceholderBillboard
extends Node3D
## A 2D placeholder actor or prop standing on the 3D ground (SDD 3, 14): a block
## drawn in code (eyes, optional witch hat or prop lines) with its name written on
## it. It always faces the fixed tilted camera, leaning back by [member lean] of the
## camera pitch so it reads upright. Real art later = set [member texture], or
## [member sprite_frames] for animated pixel art (idle loops; attack, hit and death
## play with the fight movements).
## Also plays the simple fight movements (lunge, hit shake, death fade).

## Real art. When null the placeholder block is drawn.
@export var texture: Texture2D:
	set(value):
		texture = value
		_rebuild()
## Draws [member texture] with nearest filtering (a pixel art still stays crisp); off keeps the smooth default.
@export var pixel_art: bool = false:
	set(value):
		pixel_art = value
		_rebuild()
## Animated art (pixel art frames, drawn sharp): animations named idle (looping), attack, hit and death; any of
## them may be missing. Used instead of [member texture] when set; the frames' width is [member block_size].x.
@export var sprite_frames: SpriteFrames:
	set(value):
		sprite_frames = value
		_rebuild()
## Draws the art this many times bigger than [member block_size] (from the feet; an enemy's
## [member EnemyData.sprite_scale]). The block's size for layout is unchanged.
@export_range(0.1, 5.0, 0.05) var art_scale: float = 1.0:
	set(value):
		art_scale = value
		_rebuild()
## The looping animation of [member sprite_frames] she stands in: played on a rebuild, after a one-shot animation
## ends and on [method restore]. Setting it switches the loop at once (a one-shot still playing finishes first).
@export var idle_animation: StringName = ANIM_IDLE:
	set(value):
		if value != idle_animation:
			var previous: StringName = idle_animation
			idle_animation = value
			_switch_idle(previous)
## Playback speed of [member sprite_frames], times each animation's own speed.
@export_range(0.0, 10.0, 0.05) var animation_speed_scale: float = 1.0:
	set(value):
		animation_speed_scale = value
		if _sprite is AnimatedSprite3D:
			(_sprite as AnimatedSprite3D).speed_scale = value
## Size of the block in metres (the witch hat is drawn above it).
@export var block_size: Vector2 = Vector2(0.8, 1.0):
	set(value):
		block_size = value
		_rebuild()
@export var color: Color = Color(0.5, 0.3, 0.6):
	set(value):
		color = value
		_rebuild()
@export var eyes: bool = true:
	set(value):
		eyes = value
		_rebuild()
@export var decoration: PlaceholderPainter.Decoration = PlaceholderPainter.Decoration.NONE:
	set(value):
		decoration = value
		_rebuild()
## Name written on the block.
@export var label_text: String = "":
	set(value):
		label_text = value
		_rebuild()
@export_range(8, 128) var label_font_size: int = 56:
	set(value):
		label_font_size = value
		_rebuild()
## Seen from behind (the party in a fight, SDD 9): the placeholder block is drawn without eyes (the hat stays).
@export var facing_away: bool = false:
	set(value):
		facing_away = value
		_rebuild()
## Real art for [member facing_away]; used instead of [member texture] while facing away, when set.
@export var back_texture: Texture2D:
	set(value):
		back_texture = value
		_rebuild()
## Material the art is drawn with instead of the plain sprite (the bakery's cauldron: live art with a soft glow).
@export var art_material: Material:
	set(value):
		art_material = value
		_rebuild()
## No [GlowSprite] tints it: the glow shines behind it or round it (characters and lamps in the dungeon). Off = an
## ordinary drawing, brightened by a halo in front of it.
@export var glow_proof: bool = false:
	set(value):
		if value != glow_proof:
			glow_proof = value
			_update_shield()
## 1 = fully faces the camera (leans back by the whole pitch), 0 = stands vertical.
@export_range(0.0, 1.0, 0.05) var lean: float = 0.6
## Radians the drawn block tilts sideways round its foot, in its own plane (a shaken gathering spot sways).
var tilt: float = 0.0

const PIXELS_PER_METRE := 100.0
const ANIM_IDLE := &"idle"
const ANIM_ATTACK := &"attack"
const ANIM_HIT := &"hit"
const ANIM_DEATH := &"death"

## The drawing's own brightness ([method set_brightness]).
var _brightness: float = 1.0
var _face: Node3D
## A Sprite3D, or an AnimatedSprite3D when [member sprite_frames] is set.
var _sprite: SpriteBase3D
var _label: Label3D
## Set by [method lay_over], a child of [member _sprite].
var _laid_over: Node3D
var _image_height_m: float = 1.0
var _tween: Tween
## Picks the idle loop's starting frame (its own generator: the game's seeded randomness is untouched).
var _idle_rng := RandomNumberGenerator.new()
var _dead: bool = false
## What the drawing was last turned for ([method _orient]): the camera's and its own rotation, [member tilt] and
## [member lean] (INF: turn it again).
var _seen_camera: Basis
var _seen_own: Basis
var _seen_turn: Vector2 = Vector2.INF
var _hop_tween: Tween
var _hop_mover: Node3D
var _hop_target: Vector3 = Vector3.ZERO
## Settings of the hop-in (null = the shared `data/world/fight_camera_settings.tres`).
var hop_settings: FightCameraSettings


func _ready() -> void:
	_rebuild()


func _process(_delta: float) -> void:
	_orient()


## True from [method play_death] until [method restore]: a [GroundShadow] goes with it.
func is_dead() -> bool:
	return _dead


## Top of the drawn image in world space, plus [param above] metres.
func get_top_global(above: float = 0.0) -> Vector3:
	if _face == null:
		return global_position + Vector3.UP * (block_size.y + above)
	return _face.global_transform * Vector3(0, _image_height_m + above, 0)


## A point of the drawing in world space, given as a share of its size from the left and from the top.
func get_point_global(share: Vector2) -> Vector3:
	var at := Vector3((share.x - 0.5) * block_size.x * art_scale, (1.0 - share.y) * _image_height_m, 0.0)
	return _face.global_transform * at if _face != null else global_position + at


func get_block_height() -> float:
	return _image_height_m


## Lays [param node] over the drawing, so it leans, sways, fades and goes with it; its origin is the middle of the drawing's
## foot. It replaces the last one (null: none) and is hidden while the drawing is greyed out.
func lay_over(node: Node3D) -> void:
	if _laid_over != null:
		_laid_over.free()
	_laid_over = node
	_hang_laid_over()


## What [method set_brightness] last got.
func get_brightness() -> float:
	return _brightness


## Greys out the block (depleted spot, spent centrepiece) or restores it.
func set_dimmed(dimmed: bool) -> void:
	if _laid_over != null:
		_laid_over.visible = not dimmed
	if _sprite != null:
		_sprite.modulate = (Color(0.45, 0.45, 0.5) if dimmed else Color.WHITE) * Color(_brightness, _brightness, _brightness)


## Darkens a prop's drawing for a dim room (1 = as drawn). For scenery: a fight movement or [method restore] on an
## actor paints over it.
func set_brightness(value: float) -> void:
	_brightness = value
	set_dimmed(false)


## Changes [member idle_animation] keeping the current frame: a walker turning mid-stride does not restart its step.
func turn_idle_animation(anim: StringName) -> void:
	var animated := _sprite as AnimatedSprite3D
	if animated == null:
		idle_animation = anim
		return
	var frame: int = animated.frame
	var progress: float = animated.frame_progress
	idle_animation = anim
	if animated.animation == anim:
		animated.set_frame_and_progress(frame, progress)


#region Fight movements
## Slides towards [param target] (world position; down to it for one that floats) and back. No target: a hop in place.
func play_lunge(target: Variant, duration: float) -> void:
	if _face == null:
		return
	_reset_motion()
	if duration <= 0.0:
		return
	var offset := Vector3(0, 0.35, 0)
	if target is Vector3:
		var to: Vector3 = (target as Vector3) - global_position
		if to.length() > 0.05:
			offset = to.normalized() * minf(to.length() * 0.45, 1.2)
	_play_anim(ANIM_ATTACK)
	_tween = create_tween()
	_tween.tween_property(_face, ^"position", offset, duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_face, ^"position", Vector3.ZERO, duration * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Hops by [param offset] (billboard-local metres) and back: a small bob, no target needed.
func play_hop(offset: Vector3, duration: float) -> void:
	if _face == null:
		return
	_reset_motion()
	if duration <= 0.0:
		return
	_tween = create_tween()
	_tween.tween_property(_face, ^"position", offset, duration * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_face, ^"position", Vector3.ZERO, duration * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## Turns once around the vertical axis (the flat sprite squashes through its edge).
func play_spin(duration: float) -> void:
	if _face == null:
		return
	_reset_motion()
	if duration <= 0.0:
		return
	_tween = create_tween()
	_tween.tween_method(_set_spin, 0.0, 1.0, duration)
	_tween.tween_callback(_set_spin.bind(0.0))


## Rises by [param height] metres and settles back.
func play_rise(height: float, duration: float) -> void:
	play_hop(Vector3(0, height, 0), duration)


func _set_spin(t: float) -> void:
	var x: float = cos(t * TAU)
	_sprite.scale.x = x
	_label.scale.x = x


## Shakes sideways and flashes red.
func play_hit(duration: float) -> void:
	if _face == null:
		return
	_reset_motion()
	if duration <= 0.0:
		return
	_play_anim(ANIM_HIT)
	_sprite.modulate = Color(1.0, 0.45, 0.45)
	_tween = create_tween()
	var step: float = duration / 5.0
	for x: float in [0.14, -0.12, 0.08, -0.04, 0.0]:
		_tween.tween_property(_face, ^"position", Vector3(x, 0, 0), step)
	_tween.parallel().tween_property(_sprite, ^"modulate", Color.WHITE, step)


## Fades out and sinks a little; one that floats falls to the floor. The world hides the whole group after the fight.
func play_death(duration: float) -> void:
	if _face == null:
		return
	_reset_motion()
	_dead = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	if duration <= 0.0:
		_face.visible = false
		return
	var height: float = maxf(global_position.y, 0.0)
	var melt: float = _anim_length(ANIM_DEATH)
	if melt > 0.0:
		# Animated art melts by its own frames, then fades where it lies.
		_play_anim(ANIM_DEATH)
		_label.modulate.a = 0.0
		_tween = create_tween()
		_tween.tween_property(_face, ^"position", Vector3(0, -height, 0), melt).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_sprite, ^"modulate:a", 0.0, maxf(duration, 0.3))
		return
	_tween = create_tween().set_parallel()
	_tween.tween_property(_sprite, ^"modulate:a", 0.0, duration)
	_tween.tween_property(_label, ^"modulate:a", 0.0, duration)
	_tween.tween_property(_face, ^"position", Vector3(0, -maxf(height, 0.25), 0), duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Comes up out of the ground in [param duration] seconds, whatever it is drawn as: it starts wholly under the floor, which
## hides what is still below it. [param height]: metres its place is above the floor (it goes on floating there).
func play_float_up(duration: float, height: float = 0.0) -> void:
	if _face == null:
		return
	_reset_motion()
	if duration <= 0.0:
		return
	_face.position = Vector3(0.0, -_image_height_m - 0.1 - height, 0.0)
	_tween = create_tween()
	_tween.tween_property(_face, ^"position", Vector3.ZERO, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Leaves the stage: a hop of [param height] metres up, then it fades in the air. Like [method play_death] its shadow goes
## too, but no death frames play; [method play_return] brings it back.
func play_leave(height: float, duration: float) -> void:
	if _face == null:
		return
	_reset_motion()
	_dead = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	if duration <= 0.0:
		_face.visible = false
		return
	_tween = create_tween()
	_tween.tween_property(_face, ^"position", Vector3(0, height, 0), duration * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_sprite, ^"modulate:a", 0.0, duration * 0.5)
	_tween.parallel().tween_property(_label, ^"modulate:a", 0.0, duration * 0.5)
	_tween.tween_property(_face, ^"visible", false, 0.0)


## Back on the stage after [method play_leave], with a hop.
func play_return(height: float, duration: float) -> void:
	restore()
	play_hop(Vector3(0, height, 0), duration)


## Hops [param mover] (default: this node; a witch or Obi passes their whole body) to [param target] (world position,
## the ground height stays): it travels with a sine ease while the block rises and falls, then squashes on landing
## and puffs dust. [param delay] + hop + squash fit inside [param seconds]. [param seconds] <= 0 places it at once.
func play_hop_to(target: Vector3, seconds: float, mover: Node3D = null, delay: float = 0.0) -> void:
	var body: Node3D = mover if mover != null else self
	stop_hop()
	var start: Vector3 = body.global_position if body.is_inside_tree() else body.position
	var end := Vector3(target.x, start.y, target.z)
	if seconds <= 0.0 or _face == null or not is_inside_tree():
		_place(body, end)
		return
	var cfg: FightCameraSettings = hop_settings if hop_settings != null else FightCameraSettings.load_default()
	_hop_mover = body
	_hop_target = end
	var squash: float = minf(cfg.squash_seconds, seconds * 0.3)
	var wait: float = clampf(delay, 0.0, seconds * 0.5)
	var flight: float = maxf(seconds - wait - squash, 0.02)
	_hop_tween = create_tween()
	if wait > 0.0:
		_hop_tween.tween_interval(wait)
	_hop_tween.tween_method(_hop_step.bind(body, start, end, cfg.hop_height), 0.0, 1.0, flight)
	_hop_tween.tween_callback(_land.bind(body, end, cfg))
	if squash > 0.0 and cfg.hop_squash > 0.0:
		_hop_tween.tween_method(_set_squash.bind(cfg.hop_squash), 0.0, 1.0, squash)
	_hop_tween.tween_callback(_end_hop.bind(false))


## True while a hop-in is under way (including its landing squash).
func is_hopping() -> bool:
	return _hop_tween != null and _hop_tween.is_valid() and _hop_tween.is_running()


## Stops a hop-in where it is: the block drops back to the ground and the squash ends. The mover is not moved.
func stop_hop() -> void:
	_end_hop(false)


## Cuts a hop-in short and puts the mover on its target at once (staging dropped or the fight ended mid-hop).
func settle_hop() -> void:
	_end_hop(true)


## Undoes any fight movement (lost fight: the group stays as it was).
func restore() -> void:
	if _face == null:
		return
	stop_hop()
	_reset_motion()
	_dead = false
	_face.visible = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.modulate = Color.WHITE
	_label.modulate = Color.WHITE
	_play_idle(false)


## Plays [param anim] of [member sprite_frames] from its first frame (nothing without it or that animation).
func _play_anim(anim: StringName) -> void:
	var animated := _sprite as AnimatedSprite3D
	if animated == null or sprite_frames == null or not sprite_frames.has_animation(anim):
		return
	animated.play(anim)
	animated.set_frame_and_progress(0, 0.0)


## Seconds [param anim] of [member sprite_frames] lasts once (0 when it is missing or loops).
func _anim_length(anim: StringName) -> float:
	if not _sprite is AnimatedSprite3D or sprite_frames == null or not sprite_frames.has_animation(anim):
		return 0.0
	if sprite_frames.get_animation_loop(anim):
		return 0.0
	var speed: float = sprite_frames.get_animation_speed(anim)
	if speed <= 0.0:
		return 0.0
	var total: float = 0.0
	for i: int in sprite_frames.get_frame_count(anim):
		total += sprite_frames.get_frame_duration(anim, i)
	return total / speed


## The idle loop; [param random_start] starts it at a random frame so a group never breathes in step.
func _play_idle(random_start: bool) -> void:
	var animated := _sprite as AnimatedSprite3D
	if animated == null or sprite_frames == null or not sprite_frames.has_animation(idle_animation):
		return
	animated.play(idle_animation)
	if random_start:
		animated.set_frame_and_progress(_idle_rng.randi() % maxi(sprite_frames.get_frame_count(idle_animation), 1), _idle_rng.randf())


## [member idle_animation] changed from [param previous]: plays it from its first frame, unless a one-shot animation
## is under way (it goes on to the new idle when it ends).
func _switch_idle(previous: StringName) -> void:
	var animated := _sprite as AnimatedSprite3D
	if animated == null or sprite_frames == null:
		return
	if animated.animation != previous and animated.is_playing() and not sprite_frames.get_animation_loop(animated.animation):
		return
	_play_idle(false)


func _on_animation_finished() -> void:
	var animated := _sprite as AnimatedSprite3D
	if animated != null and animated.animation != ANIM_DEATH:
		_play_idle(false)
#endregion


func _place(body: Node3D, at: Vector3) -> void:
	if body.is_inside_tree():
		body.global_position = at
	else:
		body.position = at


func _hop_step(t: float, body: Node3D, from: Vector3, to: Vector3, height: float) -> void:
	_place(body, from.lerp(to, 0.5 - 0.5 * cos(PI * t)))
	if _face != null:
		_face.position.y = sin(PI * t) * height


func _land(body: Node3D, at: Vector3, cfg: FightCameraSettings) -> void:
	_place(body, at)
	if _face != null:
		_face.position.y = 0.0
	DustPuff.spawn(body.get_parent() if body.get_parent() != null else self, at, cfg)


func _set_squash(t: float, amount: float) -> void:
	if _sprite == null:
		return
	var k: float = sin(PI * t) * amount
	_sprite.scale = Vector3(1.0 + k * 0.5, 1.0 - k, 1.0)
	_label.scale = _sprite.scale


## Ends the hop tween; [param complete] also puts the mover on its target.
func _end_hop(complete: bool) -> void:
	if _hop_tween != null and _hop_tween.is_valid():
		_hop_tween.kill()
	_hop_tween = null
	if complete and _hop_mover != null and is_instance_valid(_hop_mover):
		_place(_hop_mover, _hop_target)
	_hop_mover = null
	if _face != null:
		_face.position.y = 0.0
		_sprite.scale = Vector3.ONE
		_label.scale = Vector3.ONE


func _reset_motion() -> void:
	if _hop_tween != null:
		_end_hop(true)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_face.position = Vector3.ZERO
	_sprite.scale = Vector3.ONE
	_label.scale = Vector3.ONE
	_sprite.modulate = Color(_sprite.modulate, 1.0) if _sprite.modulate.a > 0.0 else Color.WHITE


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _face == null:
		_face = Node3D.new()
		_face.name = &"Face"
		add_child(_face, false, Node.INTERNAL_MODE_FRONT)
		_make_sprite()
		_label = Label3D.new()
		_label.name = &"Label"
		_label.pixel_size = 0.004
		_label.outline_size = 6
		_label.modulate = Color.WHITE
		_label.outline_modulate = Color(0.05, 0.03, 0.08)
		_label.shaded = false
		_label.double_sided = true
		_label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_face.add_child(_label)
	if (sprite_frames != null) != (_sprite is AnimatedSprite3D):
		_sprite.free()
		_make_sprite()
	var tex_size: Vector2
	var animated := _sprite as AnimatedSprite3D
	if animated != null:
		animated.sprite_frames = sprite_frames
		animated.speed_scale = animation_speed_scale
		var names: PackedStringArray = sprite_frames.get_animation_names()
		var first: StringName = idle_animation if sprite_frames.has_animation(idle_animation) else (StringName(names[0]) if not names.is_empty() else &"")
		var frame0: Texture2D = null
		if first != &"" and sprite_frames.get_frame_count(first) > 0:
			frame0 = sprite_frames.get_frame_texture(first, 0)
		tex_size = frame0.get_size() if frame0 != null else Vector2.ONE
		_play_idle(true)
	else:
		var tex: Texture2D = texture
		if facing_away and back_texture != null:
			tex = back_texture
		if tex == null:
			var body_px := Vector2i(roundi(block_size.x * PIXELS_PER_METRE), roundi(block_size.y * PIXELS_PER_METRE))
			tex = ImageTexture.create_from_image(PlaceholderPainter.paint(body_px, color, eyes and not facing_away, decoration))
		(_sprite as Sprite3D).texture = tex
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST if pixel_art \
				else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tex_size = tex.get_size()
	_sprite.material_override = art_material
	_sprite.pixel_size = block_size.x * art_scale / maxf(tex_size.x, 1.0)
	_image_height_m = tex_size.y * _sprite.pixel_size
	_sprite.offset = Vector2(0, tex_size.y * 0.5)
	_label.text = label_text
	_label.font_size = label_font_size
	_label.width = maxf(block_size.x * 1.3, 0.9) / _label.pixel_size
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Lower part of the block, slightly in front of the sprite so it is drawn on it.
	_label.position = Vector3(0, block_size.y * 0.32, 0.02)
	_update_shield()
	_orient()


## Creates the drawn image: a Sprite3D, or an AnimatedSprite3D (pixel art, sharp) with [member sprite_frames].
func _make_sprite() -> void:
	if sprite_frames != null:
		var animated := AnimatedSprite3D.new()
		animated.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		animated.animation_finished.connect(_on_animation_finished)
		animated.animation_changed.connect(_update_shield)
		animated.frame_changed.connect(_update_shield)
		_sprite = animated
	else:
		_sprite = Sprite3D.new()
	_sprite.name = &"Sprite"
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.pixel_size = 1.0 / PIXELS_PER_METRE
	_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_face.add_child(_sprite)
	_face.move_child(_sprite, 0)
	_hang_laid_over()


func _hang_laid_over() -> void:
	if _laid_over != null and _sprite != null and _laid_over.get_parent() == null:
		_sprite.add_child(_laid_over)


## Lays the glow shield over the drawing as it is now ([member glow_proof]), or takes it off.
func _update_shield() -> void:
	if _sprite == null:
		return
	if not glow_proof:
		_sprite.material_overlay = null
		return
	var shown: Texture2D = null
	var animated := _sprite as AnimatedSprite3D
	if animated == null:
		shown = (_sprite as Sprite3D).texture
	elif animated.sprite_frames != null and animated.sprite_frames.has_animation(animated.animation) \
			and animated.frame < animated.sprite_frames.get_frame_count(animated.animation):
		shown = animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)
	if shown == null:
		_sprite.material_overlay = null
	elif _sprite.material_overlay == null:
		_sprite.material_overlay = GlowSprite.shield_material(shown)
	else:
		GlowSprite.set_shield_art(_sprite.material_overlay as ShaderMaterial, shown)


## Turns the drawing to the camera; does nothing while neither has turned since the last time.
func _orient() -> void:
	if _face == null or not is_inside_tree():
		return
	var pitch: float
	var yaw: float = 0.0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and cam.is_inside_tree():
		var turn := Vector2(tilt, lean)
		if turn == _seen_turn and cam.global_basis == _seen_camera and global_basis == _seen_own:
			return
		_seen_turn = turn
		_seen_camera = cam.global_basis
		_seen_own = global_basis
		var forward: Vector3 = -cam.global_basis.z.normalized()
		pitch = asin(clampf(-forward.y, -1.0, 1.0))
		yaw = cam.global_basis.orthonormalized().get_euler(EULER_ORDER_YXZ).y
	else:
		_seen_turn = Vector2.INF
		# No current camera (in the editor): lean as the game camera will (data/world/camera_settings.tres).
		pitch = deg_to_rad(CameraSettings.load_default().pitch_degrees)
	_face.global_basis = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch * lean) * Basis(Vector3.BACK, tilt)) \
			.scaled(global_basis.get_scale())
