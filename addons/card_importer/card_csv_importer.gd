@tool
class_name CardCsvImporter
extends RefCounted
## Turns a designer CSV of cards into `CardData` `.tres` files (repo tooling, not game code). Used by the editor
## window (Project > Tools > Import Cards from CSV), the command line ([code]import_cards.gd[/code]) and the
## [code]import-cards[/code] Claude skill.
##
## Editor note: resources loaded from disk with non-tool scripts are placeholders in the editor, so this class only
## reads and writes their properties and calls methods (describe, rules text) on live copies ([method rules_preview]).
##
## Two steps so nothing is written by surprise:
## 1. [method plan] parses the CSV and compares every row with the cards already in [member cards_dir]. Each row gets a
##    status: [code]new[/code], [code]unchanged[/code], [code]update[/code] (the card exists and the CSV changes it: an
##    overwrite that needs approval) or [code]error[/code] (unknown effect, bad value, name clash...). Nothing is saved.
## 2. [method apply] saves the [code]new[/code] rows and only the [code]update[/code] rows whose id was approved.
##
## The effect vocabulary is not hard-coded: every non-abstract global class extending [CardEffect] outside tests and
## addons is an effect, named by its class without the "Effect" suffix in snake_case ([code]GainSugarEffect[/code] ->
## [code]gain_sugar[/code]), with its exported properties as parameters. A new effect script is importable as soon as
## the class cache is refreshed. [method catalog] lists the vocabulary.
##
## CSV columns (header row, any order, case-insensitive): [code]name[/code], [code]kind[/code], [code]cost[/code],
## [code]effects[/code] (required for a new card), [code]id[/code] (file name, default: snake_case of the name),
## [code]rarity[/code], [code]target[/code], [code]description[/code], [code]rules_text[/code], [code]color[/code],
## [code]school[/code] (none, lullaby, sleepwalk, lucid), [code]wildcard[/code] (yes / no), [code]sweep[/code] (yes / no: the
## card hits every enemy; cards otherwise hit the front enemy, so use [code]target[/code] only for opponent_front or self).
## For an existing card an empty cell keeps the current value. Delimiter: comma, semicolon or tab (from the header).
##
## Effects cell: [code]damage(7, target=opponent_all); gain_sugar(1)[/code]. Positional values fill the effect's
## parameters in declaration order (target excluded); [code]key=value[/code] names one. Enums take their names
## (case-insensitive, spaces or underscores), statuses take a status id or file name from [member statuses_dir].

const STATUS_NEW := "new"
const STATUS_UNCHANGED := "unchanged"
const STATUS_UPDATE := "update"
const STATUS_ERROR := "error"

const KNOWN_COLUMNS: PackedStringArray = [
	"id", "name", "kind", "rarity", "cost", "target", "effects", "description", "rules_text", "color", "school", "wildcard", "sweep",
]
const REQUIRED_FOR_NEW: PackedStringArray = ["name", "kind", "cost", "effects"]
## Card fields compared (and shown in diffs), in display order.
const CARD_FIELDS: PackedStringArray = [
	"display_name", "kind", "school", "wildcard", "sweep", "rarity", "cost", "target_rule", "description", "rules_text", "placeholder_color", "effects",
]
const EXCLUDED_EFFECT_ROOTS: PackedStringArray = ["res://tests/", "res://addons/"]

var cards_dir: String = "res://data/cards"
var statuses_dir: String = "res://data/statuses"

var _effects: Dictionary[String, Dictionary] = {}
var _statuses: Dictionary[String, StatusEffect] = {}


func _init() -> void:
	_effects = _discover_effects()


# --- Catalog ----------------------------------------------------------------------------------------------------


## Everything a CSV may use: effects with their parameters, kinds, rarities, targets and statuses.
func catalog() -> Dictionary:
	var effects: Array[Dictionary] = []
	for effect_name: String in _effects:
		var info: Dictionary = _effects[effect_name]
		var params: Array[Dictionary] = []
		for p: Dictionary in info["params"]:
			params.append({
				"name": p["name"], "type": _param_type_text(p), "default": _value_text(p, p["default"]),
			})
		effects.append({"name": effect_name, "class": info["class"], "path": info["path"], "params": params})
	_load_statuses()
	var statuses: Array[Dictionary] = []
	var listed: Array[StatusEffect] = []
	for status_id: String in _statuses:
		var s: StatusEffect = _statuses[status_id]
		if s in listed:
			continue
		listed.append(s)
		statuses.append({"id": status_id, "name": s.display_name, "duration": s.duration, "description": s.description})
	return {
		"effects": effects,
		"kinds": _enum_names(CardData.Kind.keys()),
		"rarities": _enum_names(CardData.Rarity.keys()),
		"schools": _enum_names(CardData.School.keys()),
		"targets": _enum_names(Targeting.Rule.keys()),
		"statuses": statuses,
		"columns": KNOWN_COLUMNS,
		"required_for_new": REQUIRED_FOR_NEW,
	}


## The effects of an existing card in the CSV effect syntax (for reports and round trips).
func effects_to_text(effects: Array[CardEffect]) -> String:
	var parts: PackedStringArray = []
	for effect: CardEffect in effects:
		parts.append(_effect_to_text(effect))
	return "; ".join(parts)


# --- Plan -------------------------------------------------------------------------------------------------------


## Parses [param csv_text] and compares each row with the existing cards. Saves nothing. Each row is a Dictionary:
## [code]line, id, path, name, status, errors[{code, message}], warnings[], changes[{field, old, new}], card[/code].
func plan(csv_text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var table: Array[PackedStringArray] = parse_csv(csv_text)
	if table.is_empty():
		out.append(_file_error("empty", "The CSV has no header row."))
		return out
	var header: PackedStringArray = []
	for h: String in table[0]:
		header.append(h.strip_edges().to_lower().replace(" ", "_"))
	var header_warnings: PackedStringArray = []
	for h: String in header:
		if not h.is_empty() and h not in KNOWN_COLUMNS:
			header_warnings.append("Column '%s' is not a card field and is ignored." % h)
	if "name" not in header and "id" not in header:
		out.append(_file_error("missing_column", "The CSV needs a 'name' (or 'id') column."))
		return out
	var existing: Dictionary[String, CardData] = _load_existing_cards()
	var name_owner: Dictionary[String, String] = {}
	for existing_id: String in existing:
		name_owner[existing[existing_id].display_name.to_lower()] = existing_id
	var lines_by_id: Dictionary[String, PackedInt32Array] = {}
	var lines_by_name: Dictionary[String, PackedInt32Array] = {}
	for i: int in range(1, table.size()):
		var cells: Dictionary[String, String] = {}
		for c: int in header.size():
			cells[header[c]] = table[i][c].strip_edges() if c < table[i].size() else ""
		var row: Dictionary = _plan_row(i + 1, cells, existing, name_owner)
		if i == 1:
			(row["warnings"] as PackedStringArray).append_array(header_warnings)
		var id: String = row["id"]
		var lower_name: String = String(row["name"]).to_lower()
		if row["card"] != null or row["status"] == STATUS_ERROR:  # Skip blank lines.
			if not id.is_empty():
				if not lines_by_id.has(id):
					lines_by_id[id] = PackedInt32Array()
				lines_by_id[id].append(row["line"])
			if not lower_name.is_empty():
				if not lines_by_name.has(lower_name):
					lines_by_name[lower_name] = PackedInt32Array()
				lines_by_name[lower_name].append(row["line"])
		out.append(row)
	# A card listed twice is ambiguous: every copy is a problem until the designer keeps one.
	for row: Dictionary in out:
		var same_id: PackedInt32Array = lines_by_id.get(row["id"], PackedInt32Array())
		var same_name: PackedInt32Array = lines_by_name.get(String(row["name"]).to_lower(), PackedInt32Array())
		if same_id.size() > 1:
			_add_error(row, "duplicate_id", "Card '%s' is listed more than once in the CSV (lines %s); keep one row." % [row["id"], ", ".join(Array(same_id).map(func(n: int) -> String: return str(n)))])
		elif same_name.size() > 1:
			_add_error(row, "duplicate_name", "Name '%s' is used more than once in the CSV (lines %s); keep one row." % [row["name"], ", ".join(Array(same_name).map(func(n: int) -> String: return str(n)))])
	return out


func _plan_row(line: int, cells: Dictionary[String, String], existing: Dictionary[String, CardData], name_owner: Dictionary[String, String]) -> Dictionary:
	var name: String = cells.get("name", "")
	var id: String = cells.get("id", "")
	if id.is_empty():
		id = make_id(name)
	var row: Dictionary = {
		"line": line, "id": id, "name": name, "path": cards_dir.path_join(id + ".tres"), "status": STATUS_NEW,
		"errors": [] as Array[Dictionary], "warnings": PackedStringArray(), "changes": [] as Array[Dictionary], "card": null,
	}
	if cells.values().all(func(v: String) -> bool: return v.is_empty()):
		row["status"] = STATUS_UNCHANGED
		(row["warnings"] as PackedStringArray).append("Empty line skipped.")
		return row
	if id.is_empty() or not id.is_valid_ascii_identifier() or id != id.to_lower():
		_add_error(row, "bad_value", "Id '%s' must be snake_case letters, digits and underscores." % id)
		return row
	var old: CardData = existing.get(id, null)
	if old == null and FileAccess.file_exists(row["path"]):
		_add_error(row, "unreadable_existing", "%s already exists but cannot be read as a card (broken file or merge conflict?). Fix or remove it first; it is never overwritten." % row["path"])
		return row
	if old == null:
		for column: String in REQUIRED_FOR_NEW:
			if cells.get(column, "").is_empty():
				_add_error(row, "missing_field", "A new card needs '%s'." % column)
		if not name.is_empty() and name_owner.has(name.to_lower()):
			_add_error(row, "name_taken", "Name '%s' is already used by data/cards/%s.tres; set that id to update it, or rename." % [name, name_owner[name.to_lower()]])
	elif not name.is_empty() and name_owner.get(name.to_lower(), id) != id:
		_add_error(row, "name_taken", "Name '%s' is already used by data/cards/%s.tres." % [name, name_owner[name.to_lower()]])
	if row["name"] == "" and old != null:
		row["name"] = old.display_name
	var card: CardData = CardData.new() if old == null else old.duplicate(true) as CardData
	_fill_card(row, card, cells)
	if not (row["errors"] as Array).is_empty():
		row["status"] = STATUS_ERROR
		return row
	row["card"] = card
	if old != null:
		for field: String in CARD_FIELDS:
			var before: String = _field_text(old, field)
			var after: String = _field_text(card, field)
			if before != after:
				(row["changes"] as Array[Dictionary]).append({"field": field, "old": before, "new": after})
		row["status"] = STATUS_UPDATE if not (row["changes"] as Array).is_empty() else STATUS_UNCHANGED
	return row


func _fill_card(row: Dictionary, card: CardData, cells: Dictionary[String, String]) -> void:
	if not cells.get("name", "").is_empty():
		card.display_name = cells["name"]
	if not cells.get("kind", "").is_empty():
		var kind: int = _enum_value(CardData.Kind.keys(), cells["kind"])
		if kind < 0:
			_add_error(row, "bad_value", "Kind '%s' is not one of %s." % [cells["kind"], ", ".join(_enum_names(CardData.Kind.keys()))])
		else:
			card.kind = kind as CardData.Kind
	if not cells.get("school", "").is_empty():
		var school: int = _enum_value(CardData.School.keys(), cells["school"])
		if school < 0:
			_add_error(row, "bad_value", "School '%s' is not one of %s." % [cells["school"], ", ".join(_enum_names(CardData.School.keys()))])
		else:
			card.school = school as CardData.School
	if not cells.get("wildcard", "").is_empty():
		var w: String = cells["wildcard"].strip_edges().to_lower()
		if w in ["true", "yes", "1", "y", "wildcard"]:
			card.wildcard = true
		elif w in ["false", "no", "0", "n"]:
			card.wildcard = false
		else:
			_add_error(row, "bad_value", "Wildcard '%s' must be yes or no." % cells["wildcard"])
	if not cells.get("sweep", "").is_empty():
		var sw: String = cells["sweep"].strip_edges().to_lower()
		if sw in ["true", "yes", "1", "y", "sweep"]:
			card.sweep = true
		elif sw in ["false", "no", "0", "n"]:
			card.sweep = false
		else:
			_add_error(row, "bad_value", "Sweep '%s' must be yes or no." % cells["sweep"])
	if not cells.get("rarity", "").is_empty():
		# "medium" is the old name of uncommon and stays accepted.
		var rarity_text: String = "uncommon" if cells["rarity"].strip_edges().to_lower() == "medium" else cells["rarity"]
		var rarity: int = _enum_value(CardData.Rarity.keys(), rarity_text)
		if rarity < 0:
			_add_error(row, "bad_value", "Rarity '%s' is not one of %s." % [cells["rarity"], ", ".join(_enum_names(CardData.Rarity.keys()))])
		else:
			card.rarity = rarity as CardData.Rarity
	if not cells.get("cost", "").is_empty():
		var cost_text: String = cells["cost"]
		if not cost_text.is_valid_int() or int(cost_text) < 0 or int(cost_text) > 9:
			_add_error(row, "bad_value", "Cost '%s' must be a whole number from 0 to 9." % cost_text)
		else:
			card.cost = int(cost_text)
	if not cells.get("target", "").is_empty():
		var rule: int = _enum_value(Targeting.Rule.keys(), cells["target"])
		if rule < 0 or rule == Targeting.Rule.INHERIT:
			_add_error(row, "bad_value", "Target '%s' is not a card target (%s)." % [cells["target"], ", ".join(_enum_names(Targeting.Rule.keys()).slice(1))])
		else:
			card.target_rule = rule as Targeting.Rule
	if not cells.get("description", "").is_empty():
		card.description = cells["description"]
	if not cells.get("rules_text", "").is_empty():
		card.rules_text = cells["rules_text"]
	if not cells.get("color", "").is_empty():
		if not Color.html_is_valid(cells["color"]):
			_add_error(row, "bad_value", "Color '%s' is not an html colour like #f0c070." % cells["color"])
		else:
			card.placeholder_color = Color.html(cells["color"])
	if not cells.get("effects", "").is_empty():
		var effects: Array[CardEffect] = _parse_effects(row, cells["effects"])
		if effects.is_empty() and (row["errors"] as Array).is_empty():
			_add_error(row, "bad_value", "The effects cell has no effect.")
		card.effects = effects


# --- Apply ------------------------------------------------------------------------------------------------------


## Saves the planned rows: every [code]new[/code] row, and the [code]update[/code] rows whose id is in
## [param approved_updates] (or all of them when it contains [code]"all"[/code]). Ids in [param skip_ids] are left
## out. An update writes into the existing (cached) resource so its uid, art and open editors stay coherent.
## Returns one result per row: [code]{id, path, action: "created"|"updated"|"skipped"|"failed", reason}[/code].
func apply(planned: Array[Dictionary], approved_updates: PackedStringArray, skip_ids: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	DirAccess.make_dir_recursive_absolute(cards_dir)
	for row: Dictionary in planned:
		var result: Dictionary = {"id": row["id"], "path": row["path"], "action": "skipped", "reason": ""}
		var id: String = row["id"]
		if id in skip_ids:
			result["reason"] = "not selected"
		else:
			match row["status"]:
				STATUS_ERROR:
					result["reason"] = "has problems"
				STATUS_UNCHANGED:
					result["reason"] = "unchanged"
				STATUS_UPDATE:
					if "all" in approved_updates or id in approved_updates:
						result["action"] = "updated"
					else:
						result["reason"] = "overwrite not approved"
				STATUS_NEW:
					if FileAccess.file_exists(row["path"]):
						# The file appeared after the plan (or was unreadable): never overwrite it as "new".
						result["action"] = "failed"
						result["reason"] = "file already exists; check again"
					else:
						result["action"] = "created"
		var card: CardData = row["card"]
		if result["action"] == "updated":
			var target: Resource = load(row["path"])
			for field: String in CARD_FIELDS:
				target.set(field, card.get(field))
			card = target as CardData
		if result["action"] == "created" or result["action"] == "updated":
			var err: Error = ResourceSaver.save(card, row["path"])
			if err != OK:
				result["action"] = "failed"
				result["reason"] = error_string(err)
		results.append(result)
	return results


## Rules text the card will show (explicit text, else the effects' descriptions), computed on live copies.
func rules_preview(card: CardData) -> String:
	if not card.rules_text.is_empty():
		return ("Wildcard. " if card.wildcard else "") + ("Sweep. " if card.sweep else "") + card.rules_text
	var parts: PackedStringArray = []
	if card.wildcard:
		parts.append("Wildcard")
	if card.sweep:
		parts.append("Sweep")
	for effect: CardEffect in card.effects:
		if effect == null:
			continue
		var text: String = String(_live_copy(effect).call("rules_text"))
		if not text.is_empty():
			parts.append(text)
	return ". ".join(parts)


## A starter CSV with the header and two example rows.
func template_csv() -> String:
	var lines: PackedStringArray = [",".join(KNOWN_COLUMNS)]
	lines.append(',Example Strike,attack,common,1,opponent_front,"damage(5)",A plain hit.,,')
	lines.append(',Example Guard,defense,common,2,,"block(4); draw(1)",,,#4f8ff0')
	return "\n".join(lines) + "\n"


## A real (non-placeholder) instance of [param res]'s script with the same stored properties, recursively.
static func _live_copy(res: Resource) -> Resource:
	var script: Script = res.get_script() as Script
	if script == null:
		return res
	var copy: Resource = script.new() as Resource
	for prop: Dictionary in script.get_script_property_list():
		if not (int(prop["usage"]) & PROPERTY_USAGE_STORAGE):
			continue
		var value: Variant = res.get(prop["name"])
		if value is Resource and (value as Resource).get_script() != null:
			value = _live_copy(value as Resource)
		copy.set(prop["name"], value)
	return copy


# --- Effects ----------------------------------------------------------------------------------------------------


func _parse_effects(row: Dictionary, text: String) -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	for raw: String in text.split(";", false):
		var part: String = raw.strip_edges()
		if part.is_empty():
			continue
		var effect_name: String = part
		var args_text: String = ""
		var open: int = part.find("(")
		if open >= 0:
			if not part.ends_with(")"):
				_add_error(row, "parse_error", "Effect '%s' is missing its closing ')'." % part)
				continue
			effect_name = part.substr(0, open).strip_edges()
			args_text = part.substr(open + 1, part.length() - open - 2).strip_edges()
		var key: String = _effect_key(effect_name)
		if not _effects.has(key):
			_add_error(row, "unknown_effect", "Effect '%s' does not exist (known: %s)." % [effect_name, ", ".join(PackedStringArray(_effects.keys()))])
			continue
		var effect: CardEffect = _build_effect(row, key, args_text)
		if effect != null:
			effects.append(effect)
	return effects


func _build_effect(row: Dictionary, key: String, args_text: String) -> CardEffect:
	var info: Dictionary = _effects[key]
	var effect: CardEffect = (load(info["path"]) as Script).new() as CardEffect
	var params: Array[Dictionary] = []
	params.assign(info["params"])
	var positional: Array[Dictionary] = params.filter(func(p: Dictionary) -> bool: return p["name"] != "target")
	var next_positional: int = 0
	var ok: bool = true
	if args_text.is_empty():
		return effect
	for raw_arg: String in args_text.split(",", false):
		var arg: String = raw_arg.strip_edges()
		var param: Dictionary = {}
		var value_text: String = arg
		var eq: int = arg.find("=")
		if eq >= 0:
			var pname: String = arg.substr(0, eq).strip_edges().to_lower()
			value_text = arg.substr(eq + 1).strip_edges()
			for p: Dictionary in params:
				if p["name"] == pname:
					param = p
			if param.is_empty():
				_add_error(row, "unknown_param", "Effect '%s' has no parameter '%s' (it has: %s)." % [key, pname, ", ".join(params.map(func(p: Dictionary) -> String: return p["name"]))])
				ok = false
				continue
		else:
			if next_positional >= positional.size():
				_add_error(row, "unknown_param", "Effect '%s' takes %d positional value(s); '%s' is extra." % [key, positional.size(), arg])
				ok = false
				continue
			param = positional[next_positional]
			next_positional += 1
		var parsed: Array = _parse_value(param, value_text)
		if parsed.size() != 1:
			_add_error(row, "unknown_status" if param.get("resource_type", "") == "StatusEffect" else "bad_value",
				"Effect '%s', %s = '%s': %s." % [key, param["name"], value_text, _param_type_text(param)])
			ok = false
			continue
		effect.set(param["name"], parsed[0])
	return effect if ok else null


## Returns [value] on success, [] on failure.
func _parse_value(param: Dictionary, text: String) -> Array:
	var type: int = param["type"]
	if not (param["enum"] as PackedStringArray).is_empty():
		var v: int = _enum_value(param["enum"], text)
		if v < 0:
			return []
		return [v]
	match type:
		TYPE_INT:
			if not text.is_valid_int():
				return []
			var n: int = int(text)
			if param.has("min") and (n < param["min"] or n > param["max"]):
				return []
			return [n]
		TYPE_FLOAT:
			return [float(text)] if text.is_valid_float() else []
		TYPE_BOOL:
			var t: String = text.to_lower()
			if t in ["true", "yes", "1", "y"]:
				return [true]
			if t in ["false", "no", "0", "n"]:
				return [false]
			return []
		TYPE_STRING:
			return [text]
		TYPE_STRING_NAME:
			return [StringName(text)]
		TYPE_OBJECT:
			if param.get("resource_type", "") == "StatusEffect":
				_load_statuses()
				var status: StatusEffect = _statuses.get(text.to_lower(), null)
				return [status] if status != null else []
	return []


func _effect_to_text(effect: CardEffect) -> String:
	if effect == null:
		return "<empty>"
	var key: String = ""
	for k: String in _effects:
		if _effects[k]["path"] == (effect.get_script() as Script).resource_path:
			key = k
	if key.is_empty():
		return (effect.get_script() as Script).resource_path.get_file().get_basename()
	# The first parameter (the main number or status) is always shown positionally, the others only when not default.
	var args: PackedStringArray = []
	var first: bool = true
	for p: Dictionary in _effects[key]["params"]:
		var value: Variant = effect.get(p["name"])
		if first and p["name"] != "target":
			args.append(_value_text(p, value))
		elif value != p["default"]:
			args.append("%s=%s" % [p["name"], _value_text(p, value)])
		first = false
	return key if args.is_empty() else "%s(%s)" % [key, ", ".join(args)]


func _discover_effects() -> Dictionary[String, Dictionary]:
	var by_class: Dictionary[String, Dictionary] = {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		by_class[String(entry["class"])] = entry
	var found: Dictionary[String, Dictionary] = {}
	for cls: String in by_class:
		var entry: Dictionary = by_class[cls]
		var path: String = entry["path"]
		if Array(EXCLUDED_EFFECT_ROOTS).any(func(root: String) -> bool: return path.begins_with(root)):
			continue
		if not _extends_card_effect(cls, by_class):
			continue
		var script: Script = load(path) as Script
		if script == null or script.is_abstract():
			continue
		found[_effect_key(cls)] = {"class": cls, "path": path, "params": _effect_params(script)}
	var keys: Array[String] = found.keys()
	keys.sort()
	var sorted: Dictionary[String, Dictionary] = {}
	for k: String in keys:
		sorted[k] = found[k]
	return sorted


static func _extends_card_effect(cls: String, by_class: Dictionary[String, Dictionary]) -> bool:
	var current: String = cls
	for _guard: int in 32:
		if not by_class.has(current):
			return false
		current = String(by_class[current]["base"])
		if current == "CardEffect":
			return true
	return false


func _effect_params(script: Script) -> Array[Dictionary]:
	var instance: Object = script.new()
	var params: Array[Dictionary] = []
	for prop: Dictionary in script.get_script_property_list():
		var usage: int = prop["usage"]
		if not (usage & PROPERTY_USAGE_EDITOR) or not (usage & PROPERTY_USAGE_STORAGE):
			continue
		var p: Dictionary = {"name": String(prop["name"]), "type": int(prop["type"]), "enum": PackedStringArray()}
		var hint: int = prop["hint"]
		var hint_string: String = prop["hint_string"]
		if hint == PROPERTY_HINT_ENUM:
			for option: String in hint_string.split(","):
				p["enum"].append(option.get_slice(":", 0).strip_edges().to_lower().replace(" ", "_"))
		elif hint == PROPERTY_HINT_RANGE and p["type"] == TYPE_INT:
			p["min"] = int(hint_string.get_slice(",", 0))
			p["max"] = int(hint_string.get_slice(",", 1))
		elif hint == PROPERTY_HINT_RESOURCE_TYPE:
			p["resource_type"] = hint_string
		p["default"] = instance.get(p["name"])
		params.append(p)
	# Own parameters first, the inherited target last.
	params.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["name"] != "target" and b["name"] == "target")
	return params


static func _effect_key(effect_name: String) -> String:
	var n: String = effect_name.strip_edges()
	if n.ends_with("Effect") and n.length() > 6:
		n = n.substr(0, n.length() - 6)
	return n.to_snake_case().to_lower()


# --- Helpers ----------------------------------------------------------------------------------------------------


## File name for a card name: "Obi's Lullaby" -> "obis_lullaby".
static func make_id(display_name: String) -> String:
	var s: String = display_name.to_lower().replace("'", "").replace("’", "")
	var out: String = ""
	for ch: String in s:
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.trim_prefix("_").trim_suffix("_")


## RFC 4180 CSV (quoted cells may hold delimiters, quotes as "" and newlines). The delimiter (comma, semicolon or tab)
## is the most frequent one outside quotes in the header line.
static func parse_csv(text: String) -> Array[PackedStringArray]:
	text = text.trim_prefix("﻿")
	var delimiter: String = _detect_delimiter(text)
	var rows: Array[PackedStringArray] = []
	var row: PackedStringArray = []
	var field: String = ""
	var in_quotes: bool = false
	var i: int = 0
	while i < text.length():
		var ch: String = text[i]
		if in_quotes:
			if ch == "\"":
				if i + 1 < text.length() and text[i + 1] == "\"":
					field += "\""
					i += 1
				else:
					in_quotes = false
			else:
				field += ch
		elif ch == "\"":
			in_quotes = true
		elif ch == delimiter:
			row.append(field)
			field = ""
		elif ch == "\n" or ch == "\r":
			if ch == "\r" and i + 1 < text.length() and text[i + 1] == "\n":
				i += 1
			row.append(field)
			field = ""
			if not (row.size() == 1 and row[0].strip_edges().is_empty()):
				rows.append(row)
			row = PackedStringArray()
		else:
			field += ch
		i += 1
	row.append(field)
	if not (row.size() == 1 and row[0].strip_edges().is_empty()):
		rows.append(row)
	return rows


static func _detect_delimiter(text: String) -> String:
	var counts: Dictionary[String, int] = {",": 0, ";": 0, "\t": 0}
	var in_quotes: bool = false
	for ch: String in text:
		if ch == "\"":
			in_quotes = not in_quotes
		elif not in_quotes and (ch == "\n" or ch == "\r"):
			break
		elif not in_quotes and counts.has(ch):
			counts[ch] += 1
	var best: String = ","
	for d: String in counts:
		if counts[d] > counts[best]:
			best = d
	return best


static func _enum_names(keys: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: Variant in keys:
		out.append(String(k).to_lower())
	return out


## Index of [param text] among [param names] (case-insensitive, spaces/hyphens = underscores), or -1.
static func _enum_value(names: Array, text: String) -> int:
	var wanted: String = text.strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	for i: int in names.size():
		if String(names[i]).to_lower().replace(" ", "_") == wanted:
			return i
	if wanted.is_valid_int() and int(wanted) >= 0 and int(wanted) < names.size():
		return int(wanted)
	return -1


func _field_text(card: CardData, field: String) -> String:
	match field:
		"kind":
			return String(CardData.Kind.keys()[card.kind]).to_lower()
		"rarity":
			return String(CardData.Rarity.keys()[card.rarity]).to_lower()
		"school":
			return String(CardData.School.keys()[card.school]).to_lower()
		"target_rule":
			return String(Targeting.Rule.keys()[card.target_rule]).to_lower()
		"placeholder_color":
			return "#" + card.placeholder_color.to_html(false)
		"effects":
			return effects_to_text(card.effects)
	return str(card.get(field))


func _value_text(param: Dictionary, value: Variant) -> String:
	var names: PackedStringArray = param["enum"]
	if not names.is_empty() and typeof(value) == TYPE_INT and value >= 0 and value < names.size():
		return names[value].to_lower()
	if value is StatusEffect:
		return String((value as StatusEffect).id)
	if value == null:
		return "none"
	return str(value)


func _param_type_text(param: Dictionary) -> String:
	if param["name"] == "target":
		return "a target; inherit = the card's target"
	var names: PackedStringArray = param["enum"]
	if not names.is_empty():
		return "one of " + "|".join(_enum_names(Array(names)))
	if param.get("resource_type", "") == "StatusEffect":
		_load_statuses()
		return "status id (%s)" % "|".join(PackedStringArray(_statuses.keys()))
	if param.has("min"):
		return "int %d..%d" % [param["min"], param["max"]]
	return type_string(param["type"]).to_lower()


func _load_existing_cards() -> Dictionary[String, CardData]:
	var out: Dictionary[String, CardData] = {}
	for f: String in _list_tres(cards_dir):
		var card: CardData = load(cards_dir.path_join(f)) as CardData
		if card != null:
			out[f.get_basename()] = card
	return out


func _load_statuses() -> void:
	if not _statuses.is_empty():
		return
	for f: String in _list_tres(statuses_dir):
		var status: StatusEffect = load(statuses_dir.path_join(f)) as StatusEffect
		if status != null:
			_statuses[String(status.id).to_lower()] = status
			_statuses[f.get_basename().to_lower()] = status


static func _list_tres(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".tres"):
			out.append(f)
	out.sort()
	return out


static func _add_error(row: Dictionary, code: String, message: String) -> void:
	(row["errors"] as Array[Dictionary]).append({"code": code, "message": message})
	row["status"] = STATUS_ERROR


static func _file_error(code: String, message: String) -> Dictionary:
	return {
		"line": 1, "id": "", "name": "", "path": "", "status": STATUS_ERROR,
		"errors": [{"code": code, "message": message}] as Array[Dictionary], "warnings": PackedStringArray(),
		"changes": [] as Array[Dictionary], "card": null,
	}
