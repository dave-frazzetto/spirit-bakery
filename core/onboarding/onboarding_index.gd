class_name OnboardingIndex
extends RefCounted
## Node-free index of every onboarding and the mechanics it teaches (ADR
## `onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue`): the story beats of `data/story` (their
## `teaches`, or `story_only`), every [TourSteps] file under `data/` (found by scanning, no list to keep) and the code
## onboardings of the catalogue ([OnboardingEntry], marked in code by [constant MARKER] + id). Used by
## `test_onboarding_catalogue` and `tools/onboarding/report.gd`.

const CATALOGUE_PATH := "res://data/onboarding/catalogue.tres"
## Root scanned for [TourSteps] files.
const DATA_DIR := "res://data"
## Folders whose scripts may carry onboarding markers.
const CODE_DIRS: Array[String] = ["res://core", "res://features"]
## The marker comment a code onboarding's script carries, followed by its id ("# Onboarding: <id>").
const MARKER := "Onboarding: "

const KIND_BEAT := &"beat"
const KIND_TOUR := &"tour"
const KIND_CODE := &"code"


## One onboarding, whatever its kind.
class Item:
	extends RefCounted
	var id: StringName
	## [constant KIND_BEAT], [constant KIND_TOUR] or [constant KIND_CODE].
	var kind: StringName
	var teaches: Array[StringName] = []
	## Beats only: a pure story beat that teaches nothing.
	var story_only: bool = false
	## The resource it comes from.
	var path: String


static func load_catalogue(path: String = CATALOGUE_PATH) -> OnboardingCatalogue:
	return load(path) as OnboardingCatalogue


## Every onboarding: beats (by id), then tours (by file name), then the catalogue's code onboardings.
static func items(catalogue: OnboardingCatalogue = null) -> Array[Item]:
	var cat: OnboardingCatalogue = catalogue if catalogue != null else load_catalogue()
	var out: Array[Item] = []
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		var item := Item.new()
		item.id = beat.id
		item.kind = KIND_BEAT
		item.teaches = beat.teaches.duplicate()
		item.story_only = beat.story_only
		item.path = beat.resource_path
		out.append(item)
	for path: String in tour_paths():
		var tour: TourSteps = load(path) as TourSteps
		if tour == null:
			continue
		var item := Item.new()
		item.id = StringName(path.get_file().get_basename())
		item.kind = KIND_TOUR
		item.teaches = tour.teaches.duplicate()
		item.path = path
		out.append(item)
	if cat != null:
		for entry: OnboardingEntry in cat.onboardings:
			if entry == null:
				continue
			var item := Item.new()
			item.id = entry.id
			item.kind = KIND_CODE
			item.teaches = entry.teaches.duplicate()
			item.path = CATALOGUE_PATH
			out.append(item)
	return out


## Mechanic id -> the onboardings that teach it, in catalogue order (mechanics nobody teaches map to an empty list).
## A tag that is not in the catalogue gets its own key at the end, so a report shows it.
static func by_mechanic(catalogue: OnboardingCatalogue = null) -> Dictionary[StringName, Array]:
	var cat: OnboardingCatalogue = catalogue if catalogue != null else load_catalogue()
	var out: Dictionary[StringName, Array] = {}
	if cat != null:
		for id: StringName in cat.mechanic_ids():
			out[id] = []
	for item: Item in items(cat):
		for tag: StringName in item.teaches:
			if not out.has(tag):
				out[tag] = []
			out[tag].append(item)
	return out


## Every [TourSteps] `.tres` under [param dir], sorted. Read by the header line, so nothing else is loaded.
static func tour_paths(dir: String = DATA_DIR) -> Array[String]:
	var out: Array[String] = []
	_scan_tours(dir, out)
	out.sort()
	return out


static func _scan_tours(dir: String, out: Array[String]) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".tres"):
			continue
		var path: String = dir.path_join(file)
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f != null and f.get_line().contains("script_class=\"TourSteps\""):
			out.append(path)
	for sub: String in DirAccess.get_directories_at(dir):
		_scan_tours(dir.path_join(sub), out)


## Marker id -> the scripts (under [constant CODE_DIRS]) whose text carries "[constant MARKER]<id>".
static func code_markers(dirs: Array[String] = CODE_DIRS) -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = {}
	var regex := RegEx.create_from_string(MARKER + "([a-z0-9_]+)")
	for dir: String in dirs:
		_scan_markers(dir, regex, out)
	return out


static func _scan_markers(dir: String, regex: RegEx, out: Dictionary[StringName, Array]) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".gd"):
			continue
		var path: String = dir.path_join(file)
		for m: RegExMatch in regex.search_all(FileAccess.get_file_as_string(path)):
			var id := StringName(m.get_string(1))
			if not out.has(id):
				out[id] = []
			if not out[id].has(path):
				out[id].append(path)
	for sub: String in DirAccess.get_directories_at(dir):
		_scan_markers(dir.path_join(sub), regex, out)


## True when [param path] (a file, or a folder ending in "/") exists.
static func path_exists(path: String) -> bool:
	if path.ends_with("/"):
		return DirAccess.dir_exists_absolute(path)
	return FileAccess.file_exists(path)
