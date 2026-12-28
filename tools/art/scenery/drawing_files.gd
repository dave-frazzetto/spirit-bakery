extends RefCounted
## Finds the drawings a scenery tool was asked for.

const Ownership := preload("res://tools/art/art_ownership.gd")


## Every PNG named by [param paths] (files, or folders with all below them), sorted by name in each folder, so an infected
## drawing follows its clean one.
static func pngs(paths: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for path: String in paths:
		var at: String = absolute(path)
		if FileAccess.file_exists(at) and at.get_extension() == "png":
			out.append(at)
		elif DirAccess.dir_exists_absolute(at):
			var names: PackedStringArray = DirAccess.get_files_at(at)
			names.sort()
			for name: String in names:
				if name.get_extension() == "png":
					out.append(at.path_join(name))
			for folder: String in DirAccess.get_directories_at(at):
				if folder != Ownership.DRAFTS:
					out.append_array(pngs([at.path_join(folder)]))
	return out


static func absolute(path: String) -> String:
	return ProjectSettings.globalize_path(path if path.is_absolute_path() else "res://" + path)
