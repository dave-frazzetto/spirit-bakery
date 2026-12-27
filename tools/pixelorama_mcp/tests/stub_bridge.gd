extends SceneTree
## The real listener (extension/Main.gd: guard, command table, path rules) with a stub instead of Pixelorama, for
## security_check.mjs. Run by it: $GODOT --headless --path <empty project> -s <this file> -- <extension folder> <settings>


class StubCommands:
	extends RefCounted

	## Every command that got through is printed, so the check also sees what should never arrive here.
	func run(command: String, _params: Dictionary) -> Dictionary:
		print("STUB_RAN %s" % command)
		return {"stub": true}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var bridge: Node = (load(args[0].path_join("Main.gd")) as GDScript).new()
	bridge.set("commands", StubCommands.new())
	bridge.set("config_path", args[1])
	root.add_child(bridge)
