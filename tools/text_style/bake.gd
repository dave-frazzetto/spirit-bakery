extends SceneTree
## Bakes data/ui/text_style.tres without the editor (same as saving text_style.tscn):
##   $GODOT --headless --path . -s res://tools/text_style/bake.gd


func _initialize() -> void:
	var fonts: PackedStringArray = TextStyleBaker.prepare_fonts(load(TextStyle.PATH) as TextStyle)
	if not fonts.is_empty():
		print("TEXT_STYLE: import options changed, run --import: %s" % ", ".join(fonts))
	var error: Error = TextStyleBaker.bake(load(TextStyle.PATH) as TextStyle)
	print("TEXT_STYLE: %s" % ("baked" if error == OK else error_string(error)))
	quit(error)
