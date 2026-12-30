class_name SectionLibrary
extends Resource
## The room sections the generator may use (`data/dungeon/sections/section_library.tres`). An explicit list, not a
## directory scan: a web export cannot list `res://`. Bump [member version] whenever a section is added, removed or
## edited in a way that moves things, or when the generator's own rules change what a seed gives: a saved run stores it and
## is dropped when it no longer matches (the room would regenerate differently).

@export var version: int = 1
@export var sections: Array[PackedScene] = []

var _infos: Array[SectionInfo] = []
var _built: bool = false


## A library of ready-made [SectionInfo]s (tests build sections by hand instead of from scenes).
static func from_infos(infos: Array[SectionInfo]) -> SectionLibrary:
	var library := SectionLibrary.new()
	library._infos = infos
	library._built = true
	return library


## What the generator needs to know about every section (read once from the scenes, then cached on this instance: derived
## data, not designer state, so the "never mutate a shared Resource" rule is not touched; restart to see a scene edit).
func get_infos() -> Array[SectionInfo]:
	if not _built:
		_built = true
		for scene: PackedScene in sections:
			var info: SectionInfo = SectionInfo.from_scene(scene)
			if info != null:
				_infos.append(info)
	return _infos
