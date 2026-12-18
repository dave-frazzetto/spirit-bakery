@tool
class_name CardImportPanel
extends VBoxContainer
## Designer UI for [CardCsvImporter]: pick a CSV, review every card (new / already in the game / changes an existing
## card / has a problem), tick what to import and confirm overwrites. Opened by the plugin from
## Project > Tools > Import Cards from CSV; also runs on its own (F6) for a quick look.

const COLOR_NEW := Color(0.48, 0.85, 0.56)
const COLOR_UPDATE := Color(1.0, 0.7, 0.28)
const COLOR_ERROR := Color(1.0, 0.42, 0.42)
const COLOR_UNCHANGED := Color(0.62, 0.62, 0.62)

const STATUS_LABELS: Dictionary[String, String] = {
	CardCsvImporter.STATUS_NEW: "New card",
	CardCsvImporter.STATUS_UPDATE: "Overwrites card",
	CardCsvImporter.STATUS_UNCHANGED: "No change",
	CardCsvImporter.STATUS_ERROR: "Problem",
}

enum Col { IMPORT, STATUS, CARD, COST, EFFECTS }

@onready var _path_edit: LineEdit = %PathEdit
@onready var _choose_button: Button = %ChooseButton
@onready var _recheck_button: Button = %RecheckButton
@onready var _template_button: Button = %TemplateButton
@onready var _help_button: Button = %HelpButton
@onready var _summary: RichTextLabel = %Summary
@onready var _tree: Tree = %RowsTree
@onready var _details: RichTextLabel = %Details
@onready var _result: RichTextLabel = %Result
@onready var _import_button: Button = %ImportButton
@onready var _open_dialog: FileDialog = %OpenDialog
@onready var _save_dialog: FileDialog = %SaveDialog
@onready var _confirm_dialog: ConfirmationDialog = %ConfirmDialog
@onready var _help_dialog: AcceptDialog = %HelpDialog
@onready var _help_text: RichTextLabel = %HelpText

var _importer: CardCsvImporter
var _rows: Array[Dictionary] = []
var _csv_path: String = ""
## CSV text the current review was made from (Import re-checks it).
var _csv_text: String = ""


func _ready() -> void:
	_importer = CardCsvImporter.new()
	_choose_button.pressed.connect(_open_dialog.popup_centered_ratio.bind(0.6))
	_recheck_button.pressed.connect(_recheck)
	_template_button.pressed.connect(_save_dialog.popup_centered_ratio.bind(0.6))
	_help_button.pressed.connect(_show_help)
	_import_button.pressed.connect(_on_import_pressed)
	_open_dialog.file_selected.connect(load_csv)
	_save_dialog.file_selected.connect(_save_template)
	_confirm_dialog.confirmed.connect(_do_import)
	_tree.item_selected.connect(_show_selected)
	_tree.item_edited.connect(_update_import_button)
	_tree.set_column_title(Col.IMPORT, "Import?")
	_tree.set_column_title(Col.STATUS, "Status")
	_tree.set_column_title(Col.CARD, "Card")
	_tree.set_column_title(Col.COST, "Cost")
	_tree.set_column_title(Col.EFFECTS, "Effects")
	_tree.set_column_expand(Col.IMPORT, false)
	_tree.set_column_custom_minimum_width(Col.IMPORT, 70)
	_tree.set_column_expand(Col.STATUS, false)
	_tree.set_column_custom_minimum_width(Col.STATUS, 230)
	_tree.set_column_expand(Col.COST, false)
	_tree.set_column_custom_minimum_width(Col.COST, 50)
	_tree.set_column_expand_ratio(Col.CARD, 1)
	_tree.set_column_expand_ratio(Col.EFFECTS, 2)
	_reset()


## Reads and checks [param path]. Nothing is written until Import is pressed.
func load_csv(path: String) -> void:
	_csv_path = path
	_path_edit.text = path
	_result.text = ""
	_recheck()


func _reset() -> void:
	_rows.clear()
	_tree.clear()
	_recheck_button.disabled = true
	_import_button.disabled = true
	_summary.text = "Choose a CSV file with the cards to add. Nothing is changed until you press [b]Import[/b]."
	_details.text = _intro_text()


func _recheck() -> void:
	if _csv_path.is_empty():
		_reset()
		return
	if not FileAccess.file_exists(_csv_path):
		_reset()
		_summary.text = "[color=%s]The file %s cannot be found.[/color]" % [COLOR_ERROR.to_html(), _csv_path]
		return
	_importer = CardCsvImporter.new()  # Picks up effects and cards added since the last check.
	_csv_text = FileAccess.get_file_as_string(_csv_path)
	_rows = _importer.plan(_csv_text)
	_recheck_button.disabled = false
	_fill_tree()
	_update_summary()


func _fill_tree() -> void:
	_tree.clear()
	var root: TreeItem = _tree.create_item()
	var first_problem: TreeItem = null
	for i: int in _rows.size():
		var row: Dictionary = _rows[i]
		var status: String = row["status"]
		var item: TreeItem = _tree.create_item(root)
		item.set_metadata(0, i)
		item.set_cell_mode(Col.IMPORT, TreeItem.CELL_MODE_CHECK)
		var importable: bool = status == CardCsvImporter.STATUS_NEW or status == CardCsvImporter.STATUS_UPDATE
		item.set_editable(Col.IMPORT, importable)
		# New cards are ticked; overwriting an existing card must be ticked on purpose.
		item.set_checked(Col.IMPORT, status == CardCsvImporter.STATUS_NEW)
		item.set_text(Col.STATUS, STATUS_LABELS[status])
		item.set_custom_color(Col.STATUS, _status_color(status))
		item.set_text(Col.CARD, String(row["name"]) if not String(row["name"]).is_empty() else "(line %d)" % row["line"])
		var card: CardData = row["card"]
		if card != null and status != CardCsvImporter.STATUS_ERROR:
			item.set_text(Col.COST, str(card.cost))
			item.set_text(Col.EFFECTS, _importer.rules_preview(card))
		elif not (row["errors"] as Array).is_empty():
			item.set_text(Col.EFFECTS, (row["errors"] as Array[Dictionary])[0]["message"])
			item.set_custom_color(Col.EFFECTS, COLOR_ERROR)
		item.set_tooltip_text(Col.STATUS, _status_help(status))
		if first_problem == null and status in [CardCsvImporter.STATUS_ERROR, CardCsvImporter.STATUS_UPDATE]:
			first_problem = item
	var to_select: TreeItem = first_problem if first_problem != null else root.get_first_child()
	if to_select != null:
		to_select.select(Col.CARD)
		_show_selected()
	_update_import_button()


func _update_summary() -> void:
	var counts: Dictionary[String, int] = {}
	for row: Dictionary in _rows:
		counts[row["status"]] = counts.get(row["status"], 0) + 1
	var parts: PackedStringArray = []
	parts.append("[b]%d card(s) in the file[/b]" % _rows.size())
	for status: String in [CardCsvImporter.STATUS_NEW, CardCsvImporter.STATUS_UPDATE, CardCsvImporter.STATUS_UNCHANGED, CardCsvImporter.STATUS_ERROR]:
		if counts.get(status, 0) > 0:
			parts.append("[color=%s]%d %s[/color]" % [_status_color(status).to_html(), counts[status], STATUS_LABELS[status].to_lower()])
	var text: String = ",  ".join(parts)
	if counts.get(CardCsvImporter.STATUS_ERROR, 0) > 0:
		text += "\nCards with a problem are not imported. Click one to see what to fix in the CSV, then press [b]Check again[/b]."
	if counts.get(CardCsvImporter.STATUS_UPDATE, 0) > 0:
		text += "\nCards that change an existing card are only imported if you tick them."
	_summary.text = text


func _show_selected() -> void:
	var item: TreeItem = _tree.get_selected()
	if item == null:
		return
	var row: Dictionary = _rows[int(item.get_metadata(0))]
	var status: String = row["status"]
	var t: String = "[b][u]%s[/u][/b]\n" % (row["name"] if not String(row["name"]).is_empty() else "Line %d" % row["line"])
	t += "[color=%s]%s[/color]: %s\n" % [_status_color(status).to_html(), STATUS_LABELS[status], _status_help(status)]
	t += "[color=#9a9a9a]CSV line %d, file %s[/color]\n" % [row["line"], row["path"]]
	var errors: Array[Dictionary] = row["errors"]
	if not errors.is_empty():
		t += "\n[b]What to fix[/b]\n"
		for e: Dictionary in errors:
			t += "[color=%s]•[/color] %s\n" % [COLOR_ERROR.to_html(), e["message"]]
			if e["code"] == "unknown_effect":
				t += "   [i]This ability does not exist in the game yet. Use one from [b]Help[/b], or ask a programmer to add it (one new script in features/combat/effects/).[/i]\n"
	var warnings: PackedStringArray = row["warnings"]
	if not warnings.is_empty():
		t += "\n[b]Warnings[/b]\n"
		for w: String in warnings:
			t += "[color=%s]•[/color] %s\n" % [COLOR_UPDATE.to_html(), w]
	var changes: Array[Dictionary] = row["changes"]
	if not changes.is_empty():
		t += "\n[b]What would change[/b]\n[table=3]"
		for c: Dictionary in changes:
			t += "[cell]%s  [/cell][cell][color=#9a9a9a]%s[/color]  [/cell][cell][color=%s]→ %s[/color][/cell]" % [
				String(c["field"]).capitalize(), c["old"], COLOR_UPDATE.to_html(), c["new"]]
		t += "[/table]\n"
	var card: CardData = row["card"]
	if card != null and status in [CardCsvImporter.STATUS_NEW, CardCsvImporter.STATUS_UPDATE]:
		t += "\n[b]Card preview[/b]\n"
		t += "%s, %s, cost %d, targets %s\n" % [
			String(CardData.Kind.keys()[card.kind]).capitalize(), String(CardData.Rarity.keys()[card.rarity]).capitalize(),
			card.cost, String(Targeting.Rule.keys()[card.target_rule]).capitalize().to_lower()]
		t += "[i]%s[/i]\n" % _importer.rules_preview(card)
		if not card.description.is_empty():
			t += "[color=#9a9a9a]%s[/color]\n" % card.description
	_details.text = t


func _update_import_button(_unused: Variant = null) -> void:
	var ticked: int = _ticked_rows().size()
	_import_button.disabled = ticked == 0
	_import_button.text = "Import %d card(s)" % ticked if ticked > 0 else "Import"


func _ticked_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var root: TreeItem = _tree.get_root()
	if root == null:
		return out
	for item: TreeItem in root.get_children():
		if item.is_checked(Col.IMPORT) and item.is_editable(Col.IMPORT):
			out.append(_rows[int(item.get_metadata(0))])
	return out


func _on_import_pressed() -> void:
	var overwrites: PackedStringArray = []
	for row: Dictionary in _ticked_rows():
		if row["status"] == CardCsvImporter.STATUS_UPDATE:
			overwrites.append("• %s (%s)" % [row["name"], row["path"]])
	if overwrites.is_empty():
		_do_import()
		return
	_confirm_dialog.dialog_text = "These existing cards will be replaced:\n\n%s\n\nUndo is only possible through version control (git). Continue?" % "\n".join(overwrites)
	_confirm_dialog.popup_centered()


func _do_import() -> void:
	# The CSV or the cards may have changed since the review (edits, git pull): never apply a stale plan.
	var fresh_text: String = FileAccess.get_file_as_string(_csv_path)
	var fresh: Array[Dictionary] = CardCsvImporter.new().plan(fresh_text)
	var changed: bool = fresh_text != _csv_text or fresh.size() != _rows.size()
	for i: int in mini(fresh.size(), _rows.size()):
		if fresh[i]["status"] != _rows[i]["status"] or fresh[i]["id"] != _rows[i]["id"] or fresh[i]["changes"] != _rows[i]["changes"]:
			changed = true
	if changed:
		_recheck()
		_result.text = "[color=%s]The CSV or the cards changed since you reviewed them, so nothing was imported. Review the list again and press Import.[/color]" % COLOR_UPDATE.to_html()
		return
	# Only the ticked rows go to the importer; ticking an overwrite is its approval.
	var ticked: Array[Dictionary] = _ticked_rows()
	var approved: PackedStringArray = []
	for row: Dictionary in ticked:
		approved.append(row["id"])
	var results: Array[Dictionary] = _importer.apply(ticked, approved)
	var created: PackedStringArray = []
	var updated: PackedStringArray = []
	var failed: PackedStringArray = []
	for r: Dictionary in results:
		match r["action"]:
			"created":
				created.append(r["id"])
			"updated":
				updated.append(r["id"])
			"failed":
				failed.append("%s (%s)" % [r["id"], r["reason"]])
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_recheck()
	var msg: PackedStringArray = []
	if not created.is_empty():
		msg.append("[color=%s]Created %d: %s[/color]" % [COLOR_NEW.to_html(), created.size(), ", ".join(created)])
	if not updated.is_empty():
		msg.append("[color=%s]Updated %d: %s[/color]" % [COLOR_UPDATE.to_html(), updated.size(), ", ".join(updated)])
	if not failed.is_empty():
		msg.append("[color=%s]Failed: %s[/color]" % [COLOR_ERROR.to_html(), ", ".join(failed)])
	msg.append("Cards are in %s. Add them to the reward pool or a deck in the Inspector to use them in game." % _importer.cards_dir)
	_result.text = "\n".join(msg)


func _save_template(path: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_result.text = "[color=%s]Cannot write %s.[/color]" % [COLOR_ERROR.to_html(), path]
		return
	f.store_string(_importer.template_csv())
	f.close()
	_result.text = "Template saved to %s. Open it in a spreadsheet, add one row per card, save as CSV and choose it here." % path


func _show_help() -> void:
	var cat: Dictionary = _importer.catalog()
	var t: String = "[b]One row per card.[/b] Columns (any order, first row is the header):\n"
	t += "[b]name, kind, cost, effects[/b] are needed for a new card. Optional: id (file name, made from the name), active (yes / no, empty = yes: an inactive card never reaches players), rarity, target, description, rules_text (replaces the generated text), color (like #f0c070).\n"
	t += "To change an existing card, use its name (or id) and fill only the cells you want to change.\n\n"
	t += "[b]kind[/b]: %s\n[b]rarity[/b]: %s\n[b]target[/b] (default target of the card): %s\n\n" % [
		", ".join(cat["kinds"]), ", ".join(cat["rarities"]), ", ".join(PackedStringArray(Array(cat["targets"]).slice(1)))]
	t += "[b]effects[/b]: abilities separated by ;  for example  [code]damage(6, target=opponent_all); gain_sugar(1)[/code]\n"
	t += "The first value is the main number; other settings are written name=value.\n\n[b]Abilities[/b]\n"
	for e: Dictionary in cat["effects"]:
		var params: PackedStringArray = []
		for p: Dictionary in e["params"]:
			params.append("%s = %s  [color=#9a9a9a](%s)[/color]" % [p["name"], p["default"], p["type"]])
		t += "[b]%s[/b]\n    %s\n" % [e["name"], "\n    ".join(params)]
	t += "\n[b]Statuses[/b] (for apply_status)\n"
	for s: Dictionary in cat["statuses"]:
		t += "[b]%s[/b]: %s. %s\n" % [s["id"], s["name"], s["description"]]
	_help_text.text = t
	_help_dialog.popup_centered_ratio(0.7)


func _intro_text() -> String:
	return ("[b]How it works[/b]\n1. Press [b]Save template…[/b] for an example file, or [b]Help[/b] for the list of abilities.\n"
		+ "2. Fill one row per card in a spreadsheet and save it as CSV (keep it outside the project folder).\n"
		+ "3. Press [b]Choose CSV…[/b]. Every card is checked: green = new, orange = changes an existing card, red = a problem to fix.\n"
		+ "4. Tick the cards to import and press [b]Import[/b]. Existing cards are only replaced if you tick them and confirm.")


func _status_color(status: String) -> Color:
	match status:
		CardCsvImporter.STATUS_NEW:
			return COLOR_NEW
		CardCsvImporter.STATUS_UPDATE:
			return COLOR_UPDATE
		CardCsvImporter.STATUS_ERROR:
			return COLOR_ERROR
	return COLOR_UNCHANGED


func _status_help(status: String) -> String:
	match status:
		CardCsvImporter.STATUS_NEW:
			return "this card is not in the game yet and will be created."
		CardCsvImporter.STATUS_UPDATE:
			return "a card with this name already exists and the CSV changes it. Tick it only if you want to replace it."
		CardCsvImporter.STATUS_ERROR:
			return "this row cannot be imported until it is fixed in the CSV."
	return "the game already has this card exactly like this; nothing to do."
