extends SceneTree
## The fingerprints of the drawings Claude made (see art_ownership.gd).
##   $GODOT --headless --path . -s tools/art/claude_art.gd -- begin    <file> ...   before drawing over or making a file
##   $GODOT --headless --path . -s tools/art/claude_art.gd -- register <file> ...   after drawing it
##   $GODOT --headless --path . -s tools/art/claude_art.gd -- status   <file> ...   whose it is
## `--owner-asked`: only when the owner asked for that file, it takes over a drawing of theirs.
## Good only when it ends with CLAUDE_ART_DONE. Files from the project root, res:// or absolute.

const Ownership := preload("res://tools/art/art_ownership.gd")


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var owner_asked: bool = "--owner-asked" in args
	var files: PackedStringArray = []
	var art := Ownership.new()
	for i: int in range(1, args.size()):
		if args[i] != "--owner-asked":
			files.append(art.relative(args[i]))
	var command: String = args[0] if not args.is_empty() else ""
	var refused: PackedStringArray = []
	match command:
		"begin":
			refused = art.begin(files, owner_asked)
		"register":
			refused = art.register(files, owner_asked)
		"status":
			for file: String in files:
				print("%s: %s" % [file, Ownership.Owner.keys()[art.owner_of(file)]])
		_:
			files.clear()
	if files.is_empty():
		printerr("CLAUDE_ART_REFUSED: begin|register|status and at least one file under assets/art")
		quit(1)
		return
	for file: String in refused:
		printerr("CLAUDE_ART_REFUSED: %s is the owner's (or missing, or an LFS pointer)" % file)
	if refused.is_empty():
		print("CLAUDE_ART_DONE")
	quit(0 if refused.is_empty() else 1)
