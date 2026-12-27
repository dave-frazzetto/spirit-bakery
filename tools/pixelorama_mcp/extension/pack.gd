extends SceneTree
## Packs this folder into the extension file Pixelorama loads. Run by build_extension.sh:
##   $GODOT --headless --path <game repo> -s <this file> -- <this folder> <output .pck>

const FILES: PackedStringArray = ["extension.json", "Main.tscn", "Main.gd", "bridge_config.gd", "request_guard.gd",
	"art_paths.gd", "palette.gd", "command_table.gd", "commands.json", "pxo_check.gd", "draw_commands.gd"]
## Pixelorama looks for an extension in a folder named after its .pck.
const INSIDE := "res://src/Extensions/SpiritBakeryBridge/"


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var packer := PCKPacker.new()
	var failed: bool = packer.pck_start(args[1]) != OK
	for file: String in FILES:
		failed = packer.add_file(INSIDE + file, args[0].path_join(file)) != OK or failed
	failed = packer.flush() != OK or failed
	print("EXTENSION_FAILED" if failed else "EXTENSION_PACKED %s" % args[1])
	quit(1 if failed else 0)
