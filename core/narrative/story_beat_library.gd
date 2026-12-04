class_name StoryBeatLibrary
extends RefCounted
## Loads the story beats: every [StoryBeat] saved in `data/story` (content is data: a new beat is a new `.tres`,
## no list to keep). Scans the folder like the grimoire scans `data/cards` (ADR
## `grimoire-lists-every-card-by-scanning-data-cards`): [method ResourceLoader.list_directory] also lists
## remapped resources in exported builds.

const DEFAULT_DIR := "res://data/story"


## Every [StoryBeat] in [param dir] and its subfolders, sorted by id.
static func load_beats(dir: String = DEFAULT_DIR) -> Array[StoryBeat]:
	var out: Array[StoryBeat] = []
	_scan(dir, out)
	out.sort_custom(func(a: StoryBeat, b: StoryBeat) -> bool: return String(a.id) < String(b.id))
	return out


static func _scan(dir: String, out: Array[StoryBeat]) -> void:
	for file: String in ResourceLoader.list_directory(dir):
		if file.ends_with("/"):
			_scan(dir.path_join(file.trim_suffix("/")), out)
			continue
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue
		var res: Resource = load(dir.path_join(file))
		if res is StoryBeat:
			out.append(res as StoryBeat)
