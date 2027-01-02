class_name RunSave
extends RefCounted
## A dungeon run as saved data: the value of `scene.data` of the dungeon entry in the save (PRD save-game FR-13, ADR
## dungeon-resume-is-room-level-and-fights-restart-from-turn-1). Node-free and static; the dungeon host feeds it what
## it knows and applies what [method decode] returns.
##
## Shape:
## [codeblock]
## { "map_seed": int,            # the seed the dungeon map was generated from (MapBuilder), so the map is rebuilt, not stored
##   "map_settings": int,        # fingerprint of the map generation settings: a changed rule or number drops the run
##   "library": int,              # version of the room sections the map's recipes use (0: none): a stitched room only
##                                # comes back the same while it matches; a mismatch drops the run
##   "run": RunState.to_dict(),
##   "room": {"spots": {path in the layout: presses left}, "defeated": [enemy names]},   # the current room only
##   "announced": bool,           # the room's arrival lines finished (false: replay them on resume)
##   "offer": [card ref],         # the Obi card offer on screen, [] when none
##   "fight": {"enemy": name, "seed": int} | null,   # the fight-start checkpoint (the fight restarts from turn 1)
##   "story_records": [key],      # once-per-run story lines already told
##   "pending_discoveries": [ingredient id],   # first-time ingredient reveals still owed (PRD ingredient-discovery);
##                                # optional and lenient: missing = none, an unknown id is ignored on resume
##   "before": GameState.to_dict() }   # the state before the run, which Abandon run brings back ([RunUndo])
## [/codeblock]
## Strict where a wrong value would corrupt the run (types, ids of the map, cards, the fight), lenient where a
## designer's layout edit can legitimately move things (unknown room entries, story keys, an offer count above the
## current Obi levels): those are ignored, never a reason to refuse.

## Fight seeds are `randi()`: 32 bits.
const MAX_SEED := 4294967295


## The whole save dictionary for the live run, or `{}` when it cannot be saved (no run, ended, no HP, a card without a
## path or recipe): the caller then redirects Continue to the bakery ([constant SaveScenes.KEY_CONTINUE_AS]), it never
## stores `{}`. [param room] is [code]RoomWorld.snapshot_state()[/code]. A non-empty [param checkpoint] (see
## [method checkpoint]) replaces the live run, room and fight (a save during a fight restarts it) and the offer. [param before]:
## the state Abandon run brings back ([method RunUndo.snapshot]); without it the save cannot be resumed.
static func encode(run: RunState, map_seed: int, map_settings: MapGenerationSettings, room: Dictionary, offer: Array[CardData],
		story_records: Array[StringName], announced: bool, checkpoint: Dictionary = {},
		pending_discoveries: Array[StringName] = [], before: Dictionary = {}) -> Dictionary:
	if run == null or run.ended or run.health < 1 or map_seed < 0 or map_settings == null or run.current_node_id == &"":
		return {}
	var run_block: Dictionary = checkpoint["run"] if not checkpoint.is_empty() else run.to_dict()
	if run_block.is_empty():
		return {}
	var offer_refs: Array = []
	if checkpoint.is_empty():
		for card: CardData in offer:
			var ref: Variant = CardRefs.encode(card)
			if ref == null:
				return {}
			offer_refs.append(ref)
	var records: Array[String] = []
	for key: StringName in story_records:
		records.append(String(key))
	var discoveries: Array[String] = []
	for id: StringName in pending_discoveries:
		discoveries.append(String(id))
	return {
		"map_seed": map_seed,
		"map_settings": map_settings.fingerprint(),
		"library": run.map.library_version() if run.map != null else 0,
		"run": run_block,
		"room": checkpoint["room"] if not checkpoint.is_empty() else room,
		"announced": announced,
		"offer": offer_refs,
		"fight": checkpoint["fight"] if not checkpoint.is_empty() else null,
		"story_records": records,
		"pending_discoveries": discoveries,
		"before": before,
	}


## The state at the start of a fight, kept in memory while the fight lasts: [param run] and [param room] already
## encoded (so later changes do not leak in), the enemy and the seed of its combat. `{}` when the run cannot be saved.
static func checkpoint(run: RunState, room: Dictionary, enemy_id: StringName, fight_seed: int) -> Dictionary:
	var run_block: Dictionary = run.to_dict()
	if run_block.is_empty():
		return {}
	return {
		"run": run_block,
		"room": room.duplicate(true),
		"fight": {"enemy": String(enemy_id), "seed": fight_seed},
	}


## Reads a saved dungeon dictionary (never modified, nothing in the result aliases it). Returns `{"error": String, ...}`;
## when the error is "" the rest is set: `map` (DungeonMapData), `map_seed`, `run` (RunState, max HP from the stars
## lit now), `raw_run` and `raw_room` (copies of the saved blocks, to write the same bytes again), `room`
## (`{"spots": {String: int}, "defeated": Array[StringName], "hidden_taken": bool}`), `announced`, `offer` (Array[CardData]), `fight` (`{}`
## or `{"enemy": StringName, "seed": int}`), `story_records` (Array[StringName]) and `pending_discoveries`
## (Array[StringName]: the reveals still owed; missing or malformed entries are skipped, never a reason to refuse) and
## `before` (the state Abandon run brings back).
## The map is rebuilt from `map_seed` with [param settings]; [param map_override] stands in for it (tests build one in
## memory), the seed and the settings fingerprint are still read and checked.
static func decode(data: Dictionary, settings: MapGenerationSettings, map_override: DungeonMapData = null) -> Dictionary:
	var r := SaveReader.new(data)
	var map_seed: int = r.integer("map_seed", 0)
	var saved_settings: int = r.integer("map_settings", 0)
	var announced: bool = r.boolean("announced")
	var offer: Array[CardData] = r.cards("offer")
	var records: Array[StringName] = r.ids("story_records")
	var raw_run: Dictionary = r.dictionary("run").duplicate(true)
	var raw_room: Dictionary = r.dictionary("room").duplicate(true)
	var room: Dictionary = _room(raw_room, r)
	var fight: Dictionary = _fight(data.get("fight"), r)
	if r.error.is_empty() and not fight.is_empty() and not offer.is_empty():
		r.fail("a fight and an offer on screen together")
	var before: Dictionary = r.dictionary("before").duplicate(true)
	if r.error.is_empty():
		var problem: String = GameStateCodec.problem_of(before)
		if not problem.is_empty():
			r.fail("before: " + problem)
	var map: DungeonMapData = null
	if r.error.is_empty() and settings != null and saved_settings != settings.fingerprint():
		r.fail("the map settings changed")
	if r.error.is_empty():
		map = map_override if map_override != null else _build_map(map_seed, settings, r)
	if r.error.is_empty() and map != null:
		var saved_library: int = int(data.get("library", 0))
		if saved_library != map.library_version():
			r.fail("the room sections changed (saved with version %d, now %d)" % [saved_library, map.library_version()])
	var run: RunState = null
	if r.error.is_empty():
		var parsed: Dictionary = RunState.parse(raw_run, map, FamiliarModifiers.current())
		if not String(parsed["error"]).is_empty():
			r.fail("run: " + String(parsed["error"]))
		else:
			run = parsed["run"]
	if not r.error.is_empty():
		return {"error": r.error}
	return {
		"error": "", "map": map, "map_seed": map_seed, "run": run, "raw_run": raw_run, "raw_room": raw_room,
		"room": room, "announced": announced, "offer": offer, "fight": fight, "story_records": records,
		"pending_discoveries": _discoveries(data.get("pending_discoveries", [])), "before": before,
	}


## Lenient: a missing key or a non-string entry is skipped.
static func _discoveries(raw: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for raw_id: Variant in raw:
		if typeof(raw_id) == TYPE_STRING and not String(raw_id).is_empty():
			out.append(RenamedIds.current(StringName(raw_id)))
	return out


## The hook [method SaveScenes.validate_resume] calls at launch: why the saved run cannot be resumed, or "".
static func validate_resume(data: Dictionary) -> String:
	return String(decode(data, load(MapGenerationSettings.DEFAULT_PATH) as MapGenerationSettings)["error"])


## The room block: spots (path -> presses left) and defeated enemy names. Types are strict, the names are not checked
## against the layout (a moved bush or a renamed enemy is ignored when applied).
static func _room(raw_room: Dictionary, r: SaveReader) -> Dictionary:
	var reader := SaveReader.new(raw_room)
	var raw_spots: Dictionary = reader.dictionary("spots")
	var spots: Dictionary = {}
	for key: Variant in raw_spots:
		var presses: Variant = raw_spots[key]
		if typeof(key) != TYPE_STRING or not SaveReader.is_whole_number(presses) or int(presses) < 0:
			reader.fail("spots has a bad entry")
			break
		spots[String(key)] = int(presses)
	var defeated: Array[StringName] = reader.ids("defeated")
	if not reader.error.is_empty():
		r.fail("room: " + reader.error)
	# Added after SAVE_VERSION 9: missing (an older save) means the ingredient in the tall grass is still there.
	return {"spots": spots, "defeated": defeated, "hidden_taken": raw_room.get("hidden_taken") is bool and raw_room["hidden_taken"]}


## `{}` for no fight; else `{"enemy": StringName, "seed": int}` (a non-empty name, a 32-bit seed).
static func _fight(raw: Variant, r: SaveReader) -> Dictionary:
	if raw == null:
		return {}
	if typeof(raw) != TYPE_DICTIONARY:
		r.fail("fight is not a dictionary")
		return {}
	var reader := SaveReader.new(raw)
	var enemy: String = reader.text("enemy")
	var fight_seed: int = reader.integer("seed", 0)
	if reader.error.is_empty() and (enemy.is_empty() or fight_seed > MAX_SEED):
		reader.fail("enemy or seed out of range")
	if not reader.error.is_empty():
		r.fail("fight: " + reader.error)
		return {}
	return {"enemy": StringName(enemy), "seed": fight_seed}


static func _build_map(map_seed: int, settings: MapGenerationSettings, r: SaveReader) -> DungeonMapData:
	if settings == null:
		r.fail("no map settings")
		return null
	var built: MapBuilder.Built = MapBuilder.build(settings, map_seed)
	if built == null:
		r.fail("no map for seed %d" % map_seed)
		return null
	return built.map
