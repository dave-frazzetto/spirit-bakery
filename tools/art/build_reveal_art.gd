extends SceneTree
## Draws the pixel art of the level-up reveal (PRD level-up-crystal-ball-reveal) at its true size; one drawn pixel is 4
## screen pixels. The ball, its mist and the cushion are drawn by features/dungeon/ui/crystal_ball.gdshaderinc, because they
## grow on screen; it takes its colours and its noise from here.
##   assets/art/cards/card_back.png        the back of a card, 72x100
##   assets/art/cards/card_back_far.png    the same back drawn smaller, for cards still far away: 6 frames in 72x100 cells
##   assets/art/reveal/ball_colours.png    the palette colours of the ball, one pixel each, in the order of the shader
##   assets/art/reveal/ball_stars.png      tiny stars inside the ball, repeats with no seam
##   assets/art/reveal/fog_noise.png       seamless grey noise the shader cuts into steps of mist (not seen itself)
##   assets/art/reveal/sparkle.png         a white star in 3 frames, big to small, tinted by the particles
## Run: $GODOT --headless --path . -s tools/art/build_reveal_art.gd   (then --import so Godot picks the PNGs up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Palette := preload("res://tools/art/art_palette.gd")

const CARD := Vector2i(72, 100)
## Widths of the smaller backs, the largest first ([CardBack] shows them in this order).
const FAR_WIDTHS: Array[int] = [66, 60, 54, 48, 42, 36]
const NOISE_PX := 256
const STARS_PX := 256
const STARS := 80
## The order is that of the constants in crystal_ball.gdshaderinc.
const BALL_COLOURS: Array[String] = [
	"Neutral dark", "Witch purple dark", "Witch purple shadow", "Witch purple base", "Witch purple light",
	"Witch white dark", "Witch white shadow", "Witch white base", "Obi blue shadow",
	"Link pink dark", "Link pink shadow", "Moonlight yellow dark", "Moonlight yellow shadow", "Moonlight yellow base",
	"Moonlight yellow light",
]
const SPARKLE: Array[String] = [
	"....w......................",
	"....w......................",
	"....w........w.............",
	"...www.......w.............",
	"wwwwwwwww..wwwww......w....",
	"...www.......w.............",
	"....w........w.............",
	"....w......................",
	"....w......................",
]

var _palette := Palette.new()


func _init() -> void:
	_save("res://assets/art/cards/card_back.png", _card_back(CARD))
	_save("res://assets/art/cards/card_back_far.png", _far_backs())
	_save("res://assets/art/reveal/ball_colours.png", _ball_colours())
	_save("res://assets/art/reveal/ball_stars.png", _stars())
	_save("res://assets/art/reveal/fog_noise.png", _noise())
	_save("res://assets/art/reveal/sparkle.png", _sparkle())
	quit()


func _save(path: String, image: Image) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var error: Error = Ownership.new().save_png(image, path)
	print("%s: %s" % [path, "ok" if error == OK else error_string(error)])


func _far_backs() -> Image:
	var strip: Image = Image.create(CARD.x * FAR_WIDTHS.size(), CARD.y, false, Image.FORMAT_RGBA8)
	for i: int in FAR_WIDTHS.size():
		var px := Vector2i(FAR_WIDTHS[i], roundi(float(FAR_WIDTHS[i]) * CARD.y / CARD.x / 2.0) * 2)
		strip.blit_rect(_card_back(px), Rect2i(Vector2i.ZERO, px), Vector2i(i * CARD.x, 0) + (CARD - px) / 2)
	return strip


## A golden frame round a purple night with a sun, a moon in it, and a small star in every corner. Both sides even.
func _card_back(px: Vector2i) -> Image:
	var image: Image = Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
	var grow: float = float(px.x) / CARD.x
	var mid: Vector2 = Vector2(px) * 0.5
	for y: int in px.y:
		for x: int in px.x:
			var edge: int = mini(mini(x, y), mini(px.x - 1 - x, px.y - 1 - y))
			if mini(x, px.x - 1 - x) + mini(y, px.y - 1 - y) < 1:
				continue
			# Lit from the top left: the upper and left bars of the frame are lighter.
			var lit: bool = mini(x, y) < mini(px.x - 1 - x, px.y - 1 - y)
			var colour: String = _medallion(Vector2(x + 0.5, y + 0.5) - mid, grow)
			if edge == 0 or edge == 3:
				colour = "Neutral dark"
			elif edge == 1:
				colour = "Moonlight yellow base" if lit else "Moonlight yellow shadow"
			elif edge == 2:
				colour = "Moonlight yellow shadow" if lit else "Moonlight yellow dark"
			elif edge == 6:
				colour = "Moonlight yellow shadow"
			image.set_pixel(x, y, _palette.named(colour))
	var inset: int = roundi(6 + 6 * grow)
	for at: Vector2i in [Vector2i(inset, inset), Vector2i(px.x - 1 - inset, inset), Vector2i(inset, px.y - 1 - inset),
			px - Vector2i.ONE * (inset + 1)]:
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			image.set_pixelv(at + step, _palette.named("Moonlight yellow shadow"))
		image.set_pixelv(at, _palette.named("Moonlight yellow light"))
	return image


## The colour at [param p] from the middle of the card: a sun with long and short rays round a dark disc with a moon.
func _medallion(p: Vector2, grow: float) -> String:
	var far: float = p.length()
	var disc: float = 12.5 * grow
	if far <= disc - 2.0:
		var moon: bool = (p - Vector2(-1, 0) * grow).length() <= 8.0 * grow and (p - Vector2(3.5, -1.5) * grow).length() > 6.6 * grow
		if moon:
			return "Moonlight yellow light" if p.x < -3.0 * grow else "Moonlight yellow base"
		return "Neutral dark"
	if far <= disc:
		return "Moonlight yellow base" if p.x + p.y < 0.0 else "Moonlight yellow shadow"
	if far <= disc + 1.5:
		return "Witch purple dark"
	var turn: float = p.angle() / (PI / 8.0)
	var ray: int = posmod(roundi(turn), 16)
	var length: float = (27.0 if ray % 4 == 0 else 23.0 if ray % 2 == 0 else 18.0) * grow
	var along: float = (far - disc) / (length - disc)
	if along < 1.0 and absf(sin((turn - roundf(turn)) * PI / 8.0)) * far <= lerpf(2.2 * grow, 0.55, along):
		return "Moonlight yellow shadow" if ray % 2 == 1 else "Moonlight yellow base"
	return "Witch purple dark"


func _ball_colours() -> Image:
	var image: Image = Image.create(BALL_COLOURS.size(), 1, false, Image.FORMAT_RGBA8)
	for i: int in BALL_COLOURS.size():
		image.set_pixel(i, 0, _palette.named(BALL_COLOURS[i]))
	return image


func _stars() -> Image:
	var image: Image = Image.create(STARS_PX, STARS_PX, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in STARS:
		var at := Vector2i(rng.randi_range(2, STARS_PX - 3), rng.randi_range(2, STARS_PX - 3))
		if i % 6 == 0:
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				image.set_pixelv(at + step, _palette.named("Witch purple light"))
		image.set_pixelv(at, _palette.named("Witch white light"))
	return image


## Evened out: every grey covers the same area, so a threshold in the shader is close to a share of the picture.
func _noise() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.4
	var image: Image = noise.get_seamless_image(NOISE_PX, NOISE_PX, false, false, 0.25, true)
	image.convert(Image.FORMAT_L8)
	var greys: PackedByteArray = image.get_data()
	var count: PackedInt32Array = []
	count.resize(256)
	for grey: int in greys:
		count[grey] += 1
	var below: int = 0
	var evened: PackedByteArray = []
	for grey: int in 256:
		evened.append(clampi(roundi(255.0 * (below + count[grey] * 0.5) / greys.size()), 0, 255))
		below += count[grey]
	for i: int in greys.size():
		greys[i] = evened[greys[i]]
	return Image.create_from_data(NOISE_PX, NOISE_PX, false, Image.FORMAT_L8, greys)


func _sparkle() -> Image:
	var image: Image = Image.create(SPARKLE[0].length(), SPARKLE.size(), false, Image.FORMAT_RGBA8)
	for y: int in image.get_height():
		for x: int in image.get_width():
			if SPARKLE[y][x] == "w":
				image.set_pixel(x, y, _palette.named("Witch white light"))
	return image
