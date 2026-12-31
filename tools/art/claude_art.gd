extends SceneTree
## The fingerprints of the drawings Claude made (see art_ownership.gd).
##   $GODOT --headless --path . -s tools/art/claude_art.gd -- install <finished> <place> [<finished> <place> ...]
##   $GODOT --headless --path . -s tools/art/claude_art.gd -- move    <old name> <new name> [<old name> <new name> ...]
##   $GODOT --headless --path . -s tools/art/claude_art.gd -- status  <file> ...
## `install` checks, copies and lists in one step, all or nothing; the finished drawing lies anywhere (the scratchpad,
## assets/art/_draft/). `--owner-asked`: only when the owner asked for that file, it takes over a drawing of theirs.
## `move`
## renames a drawing (each PNG and .pxo; move the `.import` yourself): it stays whose it is, also the owner's.
## Good only when it ends with CLAUDE_ART_DONE. Paths from the project root, res:// or absolute.

const Ownership := preload("res://tools/art/art_ownership.gd")


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var owner_asked: bool = "--owner-asked" in args
	var paths: PackedStringArray = []
	for i: int in range(1, args.size()):
		if args[i] != "--owner-asked":
			paths.append(args[i])
	var art := Ownership.new()
	var problems: PackedStringArray = []
	match args[0] if not args.is_empty() else "":
		"install":
			if paths.size() % 2 != 0 or paths.is_empty():
				problems.append("install takes pairs: <finished drawing> <its place>")
			else:
				var sources: PackedStringArray = []
				var targets: PackedStringArray = []
				for i: int in range(0, paths.size(), 2):
					sources.append(paths[i])
					targets.append(paths[i + 1])
				problems = art.install(sources, targets, owner_asked)
		"move":
			if paths.size() % 2 != 0 or paths.is_empty():
				problems.append("move takes pairs: <old name> <new name>")
			for i: int in range(0, paths.size() - 1, 2):
				problems.append_array(art.move(paths[i], paths[i + 1]))
		"status":
			for path: String in paths:
				var file: String = art.relative(path)
				if file.is_empty():
					problems.append("%s: not a .png or .pxo under assets/art" % path)
				else:
					print("%s: %s" % [file, Ownership.Owner.keys()[art.owner_of(file)]])
		_:
			problems.append("install, move or status")
	for problem: String in problems:
		printerr("CLAUDE_ART_REFUSED: " + problem)
	if problems.is_empty():
		print("CLAUDE_ART_DONE")
	quit(0 if problems.is_empty() else 1)
