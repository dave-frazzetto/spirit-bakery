extends SceneTree
## Command line for [CardCsvImporter]. Dry run by default: nothing is written without --apply.
##
##   godot --headless --path . -s addons/card_importer/import_cards.gd -- cards.csv            # check, print the plan
##   godot --headless --path . -s addons/card_importer/import_cards.gd -- cards.csv --json=plan.json
##   godot --headless --path . -s addons/card_importer/import_cards.gd -- cards.csv --apply [--overwrite=id1,id2|all] [--skip=id3]
##   godot --headless --path . -s addons/card_importer/import_cards.gd -- --catalog [--json=catalog.json]
##   godot --headless --path . -s addons/card_importer/import_cards.gd -- --template=cards.csv
##   godot --headless --path . -s addons/card_importer/import_cards.gd -- --export=cards.json     # every card, for the Card Lab
##
## With --apply, --results=results.json also writes what happened to each row.
##
## Exit code: 0 done, 1 usage or file error, 2 the plan has problems (dry run) or some rows were not written (apply).
## Keep CSV files outside the project folder: Godot imports .csv files under res:// as translations.

const DONE_MARKER := "CARD_IMPORT_DONE"


func _init() -> void:
	var result: Variant = _run(OS.get_cmdline_user_args())
	var code: int = result if result is int else 1  # null when the run hit a script error
	print("%s exit=%d" % [DONE_MARKER, code])
	quit(code)


func _run(args: PackedStringArray) -> int:
	var opts: Dictionary[String, String] = {}
	var positional: PackedStringArray = []
	for a: String in args:
		if a.begins_with("--"):
			var eq: int = a.find("=")
			opts[a.substr(2, eq - 2) if eq >= 0 else a.substr(2)] = a.substr(eq + 1) if eq >= 0 else "true"
		else:
			positional.append(a)
	var importer: CardCsvImporter = CardCsvImporter.new()
	if opts.has("cards-dir"):
		importer.cards_dir = opts["cards-dir"]
	if opts.has("template"):
		return _write(opts["template"], importer.template_csv())
	if opts.has("export"):
		return _write(opts["export"], JSON.stringify({"cards": importer.export_rows()}, "  "))
	if opts.has("catalog"):
		var cat: Dictionary = importer.catalog()
		if opts.has("json"):
			return _write(opts["json"], JSON.stringify(cat, "  "))
		_print_catalog(cat)
		return 0
	if positional.is_empty():
		printerr("Usage: import_cards.gd -- <cards.csv> [--apply] [--overwrite=id,...|all] [--skip=id,...] [--json=out.json] | --catalog | --template=out.csv")
		return 1
	var csv_path: String = positional[0]
	if not FileAccess.file_exists(csv_path):
		printerr("CSV not found: %s" % csv_path)
		return 1
	var rows: Array[Dictionary] = importer.plan(FileAccess.get_file_as_string(csv_path))
	_print_plan(rows, importer)
	if opts.has("json"):
		var plain: Array[Dictionary] = []
		for row: Dictionary in rows:
			var r: Dictionary = row.duplicate()
			r.erase("card")
			if row["card"] != null:
				r["rules_preview"] = importer.rules_preview(row["card"])
			plain.append(r)
		_write(opts["json"], JSON.stringify(plain, "  "))
	var has_errors: bool = rows.any(func(r: Dictionary) -> bool: return r["status"] == CardCsvImporter.STATUS_ERROR)
	if not opts.has("apply"):
		print("\nDry run: nothing written. Add --apply (and --overwrite=<ids> for updates) to write.")
		return 2 if has_errors else 0
	var overwrite: PackedStringArray = opts.get("overwrite", "").split(",", false)
	var skip: PackedStringArray = opts.get("skip", "").split(",", false)
	var results: Array[Dictionary] = importer.apply(rows, overwrite, skip)
	if opts.has("results"):
		_write(opts["results"], JSON.stringify(results, "  "))
	print("\nResults:")
	var all_written: bool = true
	for r: Dictionary in results:
		print("  %-9s %s%s" % [r["action"], r["path"], "" if String(r["reason"]).is_empty() else "  (%s)" % r["reason"]])
		if r["action"] == "failed" or (r["action"] == "skipped" and r["reason"] != "unchanged"):
			all_written = false
	return 0 if all_written else 2


func _print_plan(rows: Array[Dictionary], importer: CardCsvImporter) -> void:
	var counts: Dictionary[String, int] = {}
	for row: Dictionary in rows:
		var status: String = row["status"]
		counts[status] = counts.get(status, 0) + 1
		print("\n[%s] line %d  %s  (%s)" % [status.to_upper(), row["line"], row["name"], row["path"]])
		for e: Dictionary in row["errors"]:
			print("    ERROR %s: %s" % [e["code"], e["message"]])
		for w: String in row["warnings"]:
			print("    warning: %s" % w)
		for c: Dictionary in row["changes"]:
			print("    change %s: %s  ->  %s" % [c["field"], c["old"], c["new"]])
		if row["card"] != null and status in [CardCsvImporter.STATUS_NEW, CardCsvImporter.STATUS_UPDATE]:
			print("    rules: %s" % importer.rules_preview(row["card"]))
	print("\nSummary: %d new, %d update (needs approval), %d unchanged, %d with problems" % [
		counts.get("new", 0), counts.get("update", 0), counts.get("unchanged", 0), counts.get("error", 0)])


func _print_catalog(cat: Dictionary) -> void:
	print("Columns: %s (required for a new card: %s)" % [", ".join(cat["columns"]), ", ".join(cat["required_for_new"])])
	print("Kinds: %s" % ", ".join(cat["kinds"]))
	print("Rarities: %s" % ", ".join(cat["rarities"]))
	print("Targets: %s" % ", ".join(cat["targets"]))
	print("Effects:")
	for e: Dictionary in cat["effects"]:
		var params: PackedStringArray = []
		for p: Dictionary in e["params"]:
			params.append("%s: %s = %s" % [p["name"], p["type"], p["default"]])
		print("  %s(%s)   [%s]" % [e["name"], ", ".join(params), e["path"]])
	print("Statuses:")
	for s: Dictionary in cat["statuses"]:
		print("  %s: %s. %s" % [s["id"], s["name"], s["description"]])


func _write(path: String, text: String) -> int:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("Cannot write %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return 1
	f.store_string(text)
	f.close()
	print("Wrote %s" % path)
	return 0
