extends SceneTree
## Puts the pieces of draw_street.gd together as on a screen of <width>x<height> drawn pixels, to look at them without the game.
##   $GODOT --headless --path . -s tools/art/street/preview.gd -- <folder of the pieces> <out.png> [480x270]    # STREET_PREVIEW_DONE

const Street := preload("res://tools/art/street/draw_street.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: PackedStringArray = (args[2] if args.size() > 2 else "480x270").split("x")
	var size := Vector2i(wanted[0].to_int(), wanted[1].to_int())
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for piece: String in ["stars", "dusk", "moon", "houses_far", "houses_near", "ground", "ground_lit", "chimney_smoke", "bakery", "lamp", "lamp_halo"]:
		var image: Image = Image.load_from_file("%s/%s_1.png" % [args[0], piece])
		var place: Rect2i = Street.PIECES[piece]
		var steps: Array = [-2, -1, 0, 1, 2] if piece in ["stars", "dusk", "houses_far", "houses_near", "ground"] else [0]
		for x: int in steps:
			for y: int in ([0, 1] if piece == "stars" else [0]):
				out.blend_rect(image, Rect2i(Vector2i.ZERO, place.size), place.position + Vector2i(x * place.size.x, y * place.size.y) + Vector2i(size.x / 2 - 240, size.y - 270))
	out.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_NEAREST)
	out.save_png(args[1])
	print("STREET_PREVIEW_DONE")
	quit()
