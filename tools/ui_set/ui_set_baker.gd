@tool
class_name UiSetBaker
extends RefCounted
## Bakes the pixel-art UI set (assets/art/ui/set, assets/art/ui/icons) into the project theme, next to the fonts and sizes of
## [TextStyleBaker]: that one owns every font and size of data/ui/base_theme.tres, this one every style box, icon, colour and
## constant. Each leaves the other's alone, so they can be baked in any order.
## [method bake_atlas] enlarges the pieces to [constant PIXEL] screen pixels per pixel and packs them in one picture per set of
## colours; [method bake_themes] (after an import) writes what points into it. Run both with tools/ui_set/bake.sh.

const Ownership := preload("res://tools/art/art_ownership.gd")
const Palette := preload("res://tools/art/art_palette.gd")

## Screen pixels (of the 1920x1080 view) per drawn pixel. The same for every piece of the UI.
const PIXEL := 4
const SET_FOLDER := "res://assets/art/ui/set"
const ICON_FOLDER := "res://assets/art/ui/icons"
const ATLAS_FOLDER := "res://assets/art/ui/atlas"
const OUT_FOLDER := "res://data/ui/ui_set"
const THEME_PATH := "res://data/ui/base_theme.tres"
## The spell book's own theme: the ink of its text on paper and on the night sky. Its fonts come from [TextStyleBaker].
const BOOK_PATH := "res://features/bakery/grimoire/grimoire_theme.tres"
const BAKERY := "bakery"
const BAKERY_RAMP := "Bakery warm"
## Width of the atlas in drawn pixels; it grows downwards.
const ATLAS_WIDTH := 128
## Pieces that are a card of the familiar: their white takes [member FamiliarColours.card_ramp].
const CARD_PIECES: Array[String] = ["pile_discard"]
const CARD_RAMP := "Witch white"
## Loose drawings of the fight, as icons of a theme type: type -> icon name -> piece.
const FIGHT_ICONS: Dictionary[String, Dictionary] = {
	"FightBall": {"rim": "ball_rim", "gloss": "ball_gloss", "mark": "ball_mark", "lost": "ball_lost", "health": "ball_health",
		"health_light": "ball_health_light", "mana": "ball_mana", "mana_light": "ball_mana_light"},
	"FightPile": {"deck": "pile_deck", "discard": "pile_discard"},
}

## Piece -> its nine-patch margins in drawn pixels (left, top, right, bottom). Pieces not named here are icons.
const MARGINS: Dictionary[String, Vector4i] = {
	"panel": Vector4i(3, 3, 3, 3), "page": Vector4i(2, 2, 2, 2), "slot": Vector4i(2, 2, 2, 2), "slot_selected": Vector4i(2, 2, 2, 2),
	"page_slot": Vector4i(1, 1, 1, 1), "page_row": Vector4i(0, 0, 0, 1),
	"night": Vector4i(2, 2, 2, 2), "bubble": Vector4i(3, 3, 3, 3), "highlight": Vector4i(4, 4, 4, 4), "plate": Vector4i(1, 1, 1, 1),
	"focus": Vector4i(1, 1, 1, 1), "ring": Vector4i(1, 1, 1, 1), "button": Vector4i(2, 2, 2, 2), "bar": Vector4i(1, 1, 1, 1), "fill": Vector4i(1, 2, 1, 2),
	"tab": Vector4i(2, 2, 2, 1), "scroll_grabber": Vector4i(2, 2, 2, 2), "stick": Vector4i.ZERO, "separator": Vector4i.ZERO,
}
## Style boxes other tools load by path (Dialogic takes files, not theme types): file -> [piece, space inside].
const BOX_FILES: Dictionary[String, Array] = {
	# The speaker's name stands in the space on top, in a box of its own without a drawing.
	"dialogue": ["panel", Vector4(36, 64, 36, 24)],
	"dialogue_name": ["", Vector4.ZERO],
	"choice": ["button", Vector4(28, 12, 28, 12)],
	"choice_hover": ["button_hover", Vector4(28, 12, 28, 12)],
	"choice_pressed": ["button_pressed", Vector4(28, 16, 28, 8)],
	"choice_disabled": ["button_disabled", Vector4(28, 12, 28, 12)],
	"choice_focus": ["focus", Vector4(28, 12, 28, 12)],
}

## Kind of text in the spell book -> the palette colour of its ink.
const BOOK_INKS: Dictionary[String, String] = {
	"Label": "Bakery warm dark", "GrimoireInk": "Bakery warm dark", "GrimoireHeading": "Bakery warm dark",
	"GrimoireHeadingLarge": "Bakery warm dark", "GrimoireSpellName": "Bakery warm dark", "GrimoireTitle": "Bakery warm dark",
	"GrimoirePopupTitle": "Bakery warm dark", "GrimoireNote": "Bakery warm shadow", "GrimoireWarning": "Parasite red shadow",
	"GrimoireRibbonText": "Witch white light", "TooltipLabel": "Bakery warm light",
	"StageTitle": "Moonlight yellow light", "StageHeading": "Moonlight yellow light", "StageHeadingLarge": "Moonlight yellow light",
	"StageArrow": "Moonlight yellow light", "StageText": "Bakery warm light", "StageNote": "Bakery warm light",
	"StageNoteLarge": "Bakery warm light", "StageWarning": "Parasite red light",
}

## Space inside a box, in screen pixels: left, top, right, bottom.
const PANEL_SPACE := Vector4(28, 24, 28, 24)
const LARGE_SPACE := Vector4(56, 40, 56, 44)
const SMALL_SPACE := Vector4(20, 16, 20, 16)
const CELL_SPACE := Vector4(8, 8, 8, 8)
const ROW_SPACE := Vector4(8, 8, 8, 12)
const BUBBLE_SPACE := Vector4(12, 8, 12, 12)
const TIGHT_SPACE := Vector4(12, 16, 12, 16)
const BADGE_SPACE := Vector4(8, 4, 8, 4)
const BUTTON_SPACE := Vector4(16, 8, 16, 8)
## Tabs are as high as the other buttons.
const TAB_SPACE := Vector4(28, 20, 28, 16)
const FULL_SPACE := Vector4(4, 4, 4, 4)
const PLATE_ALPHA := 0.75
const STICK_ALPHA := 0.6

var _palette := Palette.new()
## Set of colours -> its CanvasTexture, which is what keeps the pixels hard whatever the filter of the control (its text stays smooth).
var _atlas: Dictionary[String, CanvasTexture] = {}
var _places: Dictionary[String, Rect2i] = {}
var _made: Dictionary[String, Resource] = {}


#region Atlas
## Draws the atlas of the bakery and of every familiar. Returns true when a picture changed and needs an import.
func bake_atlas() -> bool:
	var pieces: Dictionary[String, Image] = _pieces()
	var places: Dictionary[String, Rect2i] = _pack(pieces)
	var changed: bool = false
	for colours: String in sets():
		var atlas: Image = Image.create_empty(ATLAS_WIDTH, _height(places), false, Image.FORMAT_RGBA8)
		for piece: String in pieces:
			var image: Image = recoloured(pieces[piece], ramp_of(colours))
			if colours != BAKERY and piece in CARD_PIECES:
				image = recoloured(image, _familiar(colours).card_ramp, CARD_RAMP)
			atlas.blit_rect(image, Rect2i(Vector2i.ZERO, pieces[piece].get_size()), places[piece].position)
		atlas.resize(atlas.get_width() * PIXEL, atlas.get_height() * PIXEL, Image.INTERPOLATE_NEAREST)
		var path: String = _atlas_path(colours)
		var old: String = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ATLAS_FOLDER))
		if Ownership.new().save_png(atlas, path) != OK:
			push_error("UiSetBaker: cannot write %s (it is generated: never draw in it)" % path)
		changed = changed or FileAccess.get_sha256(path) != old or not FileAccess.file_exists(path + ".import")
	return changed


## Every set of colours: the bakery's, then one per file of [constant FamiliarColours.FOLDER].
static func sets() -> PackedStringArray:
	var out: PackedStringArray = [BAKERY]
	for file: String in DirAccess.get_files_at(FamiliarColours.FOLDER):
		if file.get_extension() == "tres":
			out.append(file.get_basename())
	return out


func ramp_of(colours: String) -> String:
	return BAKERY_RAMP if colours == BAKERY else _familiar(colours).ramp


## [param image] with the four bakery browns (or the shades of [param from]) swapped for the same shades of [param ramp].
func recoloured(image: Image, ramp: String, from: String = BAKERY_RAMP) -> Image:
	var out: Image = image.duplicate()
	if ramp == from:
		return out
	var swap: Dictionary[int, Color] = {}
	for shade: String in Palette.SHADES:
		swap[_palette.named("%s %s" % [from, shade]).to_rgba32()] = _palette.named("%s %s" % [ramp, shade])
	for y: int in out.get_height():
		for x: int in out.get_width():
			var pixel: int = out.get_pixel(x, y).to_rgba32()
			if swap.has(pixel):
				out.set_pixel(x, y, swap[pixel])
	return out


static func _familiar(id: String) -> FamiliarColours:
	return load("%s/%s.tres" % [FamiliarColours.FOLDER, id]) as FamiliarColours


static func _atlas_path(colours: String) -> String:
	return "%s/%s.png" % [ATLAS_FOLDER, colours]


## Every drawn piece and icon ("icons/<name>") at its true size.
static func _pieces() -> Dictionary[String, Image]:
	var out: Dictionary[String, Image] = {}
	for folder: String in [SET_FOLDER, ICON_FOLDER]:
		var files: PackedStringArray = DirAccess.get_files_at(folder)
		files.sort()
		for file: String in files:
			if file.get_extension() != "png":
				continue
			var image: Image = Image.load_from_file(ProjectSettings.globalize_path(folder.path_join(file)))
			image.convert(Image.FORMAT_RGBA8)
			out[("icons/" if folder == ICON_FOLDER else "") + file.get_basename()] = image
	return out


## Shelves from tall to low, one clear pixel between pieces. The same pieces always get the same places.
static func _pack(pieces: Dictionary[String, Image]) -> Dictionary[String, Rect2i]:
	var names: Array[String] = pieces.keys()
	names.sort_custom(func(a: String, b: String) -> bool:
		var by_height: int = pieces[a].get_height() - pieces[b].get_height()
		return by_height > 0 if by_height != 0 else a < b)
	var out: Dictionary[String, Rect2i] = {}
	var at := Vector2i.ZERO
	var shelf: int = 0
	for piece: String in names:
		var size: Vector2i = pieces[piece].get_size()
		if at.x + size.x > ATLAS_WIDTH:
			at = Vector2i(0, at.y + shelf + 1)
			shelf = 0
		out[piece] = Rect2i(at, size)
		shelf = maxi(shelf, size.y)
		at.x += size.x + 1
	return out


static func _height(places: Dictionary[String, Rect2i]) -> int:
	var height: int = 1
	for place: Rect2i in places.values():
		height = maxi(height, place.end.y)
	return height
#endregion


#region Themes
## Writes the project theme's looks, one theme per familiar, the icons and the box files. Needs the imported atlas.
func bake_themes() -> Error:
	for folder: String in [OUT_FOLDER + "/icons", OUT_FOLDER + "/boxes", FamiliarColours.THEME_FOLDER]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	_load_atlas(true)
	var saves: Dictionary[String, Resource] = {}
	var theme: Theme = load(THEME_PATH)
	apply_to_theme(theme)
	saves[THEME_PATH] = theme
	var book: Theme = load(BOOK_PATH)
	apply_to_book(book)
	saves[BOOK_PATH] = book
	for colours: String in sets():
		if colours != BAKERY:
			saves["%s/%s.tres" % [FamiliarColours.THEME_FOLDER, colours]] = familiar_theme(colours)
	for piece: String in _places:
		if piece.begins_with("icons/"):
			saves["%s/%s.tres" % [OUT_FOLDER, piece]] = _icon(piece)
	for file: String in BOX_FILES:
		saves["%s/boxes/%s.tres" % [OUT_FOLDER, file]] = _box(BOX_FILES[file][0] as String, BOX_FILES[file][1] as Vector4) if BOX_FILES[file][0] != "" else StyleBoxEmpty.new()
	for path: String in saves:
		var error: Error = ResourceSaver.save(saves[path], path)
		if error != OK:
			push_error("UiSetBaker: cannot save %s (%s)" % [path, error_string(error)])
			return error
	return OK


## Writes every look of the set into [param theme]. Its fonts and sizes ([TextStyle]) are left alone.
func apply_to_theme(theme: Theme) -> void:
	_load_atlas(false)
	_clear(theme)
	_panels(theme)
	_buttons(theme)
	_bars(theme)
	_inputs(theme)
	_apply_familiar(theme, FamiliarColours.DEFAULT_ID)
	# For what scripts draw: [PixelBatch] reads the palette by name from here.
	for colour: String in _palette.names():
		theme.set_color(colour.to_lower().replace(" ", "_"), PixelBatch.PALETTE_TYPE, _palette.named(colour))


## Writes the colours of the spell book's text into its theme. Its frames and buttons are the set's.
func apply_to_book(theme: Theme) -> void:
	for type: String in BOOK_INKS:
		theme.set_color(&"font_color", type, _palette.named(BOOK_INKS[type]))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
		theme.set_color(state, &"GrimoireTabButton", _palette.named("Witch white light"))


## The kinds that wear the colours of the familiar [param id].
func familiar_theme(id: String) -> Theme:
	_load_atlas(false)
	var theme := Theme.new()
	# A theme type falls back to its own theme's default font, so the button kinds bring their fonts along.
	TextStyle.current().apply_familiar_buttons(theme)
	_apply_familiar(theme, id)
	return theme


func _apply_familiar(theme: Theme, id: String) -> void:
	_kind(theme, "PanelFamiliar", &"PanelContainer", _box("panel", PANEL_SPACE, id))
	_kind(theme, "PanelSmallFamiliar", &"PanelContainer", _box("panel", SMALL_SPACE, id))
	_kind(theme, "PanelTightFamiliar", &"PanelContainer", _box("panel", TIGHT_SPACE, id))
	_kind(theme, "PanelSlotFamiliar", &"PanelContainer", _box("slot", FULL_SPACE * 3.0, id))
	_kind(theme, "PanelSlotSelectedFamiliar", &"PanelContainer", _box("slot_selected", FULL_SPACE * 3.0, id))
	_bar(theme, "BarFamiliar", "fill_plain", id)
	for type: String in FIGHT_ICONS:
		for icon: String in FIGHT_ICONS[type]:
			theme.set_icon(icon, type, _icon(FIGHT_ICONS[type][icon] as String, id))
	theme.set_color(&"card_number", &"FightPile", _palette.named(_familiar(id).card_number))
	var text: Color = _palette.named(_familiar(id).button_text)
	for type: String in _button_types("Familiar"):
		_button(theme, type, "button", text, id)


func _panels(theme: Theme) -> void:
	for type: StringName in [&"Panel", &"PanelContainer", &"PopupPanel"]:
		theme.set_stylebox(&"panel", type, _box("panel", PANEL_SPACE))
	_kind(theme, "PanelSmall", &"PanelContainer", _box("panel", SMALL_SPACE))
	_kind(theme, "PanelPage", &"PanelContainer", _box("page", PANEL_SPACE))
	_kind(theme, "PanelPageSlot", &"PanelContainer", _box("page_slot", SMALL_SPACE))
	_kind(theme, "PanelPageSlotSelected", &"PanelContainer", _box("page_slot_selected", SMALL_SPACE))
	_kind(theme, "PanelPageRow", &"PanelContainer", _box("page_row", ROW_SPACE))
	_kind(theme, "PanelPageRowSelected", &"PanelContainer", _box("page_slot_selected", ROW_SPACE))
	_kind(theme, "PanelNight", &"PanelContainer", _box("night", PANEL_SPACE))
	_kind(theme, "PanelCell", &"PanelContainer", _empty(8.0))
	_kind(theme, "PanelCellSelected", &"PanelContainer", _box("slot_selected", CELL_SPACE))
	_kind(theme, "PanelCellShort", &"PanelContainer", _box("slot_short", CELL_SPACE))
	_kind(theme, "PanelBubble", &"PanelContainer", _box("bubble", BUBBLE_SPACE))
	_kind(theme, "PanelBubbleHappy", &"PanelContainer", _box("bubble_happy", BUBBLE_SPACE))
	_kind(theme, "PanelBubbleSad", &"PanelContainer", _box("bubble_sad", BUBBLE_SPACE))
	_kind(theme, "PanelSlot", &"PanelContainer", _box("slot", FULL_SPACE * 3.0))
	_kind(theme, "PanelSlotSelected", &"PanelContainer", _box("slot_selected", FULL_SPACE * 3.0))
	_kind(theme, "PanelLarge", &"PanelContainer", _box("panel", LARGE_SPACE))
	_kind(theme, "PanelPlate", &"PanelContainer", _faded(_box("plate", FULL_SPACE * 2.0), PLATE_ALPHA))
	_kind(theme, "PanelBadge", &"PanelContainer", _faded(_box("plate", BADGE_SPACE), PLATE_ALPHA))
	_kind(theme, "PanelBadgeSolid", &"PanelContainer", _box("plate", BADGE_SPACE))
	_kind(theme, "PanelRing", &"PanelContainer", _box("ring", FULL_SPACE))
	_kind(theme, "PanelHighlight", &"PanelContainer", _box("highlight", FULL_SPACE * 4.0))
	theme.set_stylebox(&"panel", &"TooltipPanel", _box("panel", SMALL_SPACE))
	theme.set_color(&"font_color", &"TooltipLabel", _brown("light"))
	theme.set_color(&"font_color", &"Label", _brown("light"))
	theme.set_color(&"default_color", &"RichTextLabel", _brown("light"))


func _buttons(theme: Theme) -> void:
	var white: Color = _palette.named("Witch white light")
	for type: String in _button_types("") + PackedStringArray(["MenuButton", "OptionButton"]):
		_button(theme, type, "button", white)
	for type: String in _button_types("Warning"):
		_button(theme, type, "button_warning", white)
	for type: String in _button_types("Go"):
		_button(theme, type, "button_go", white)
	theme.set_icon(&"arrow", &"OptionButton", _icon("arrow_down"))
	theme.set_constant(&"arrow_margin", &"OptionButton", 16)
	for type: StringName in [&"CheckBox", &"CheckButton"]:
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			theme.set_stylebox(state, type, _empty(12.0))
		theme.set_stylebox(&"focus", type, _box("focus", FULL_SPACE))
		theme.set_constant(&"h_separation", type, 16)
		theme.set_color(&"font_color", type, _brown("light"))
		for state: StringName in [&"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_focus_color"]:
			theme.set_color(state, type, white)
		theme.set_color(&"font_disabled_color", type, _brown("base"))
	for state: String in ["", "_disabled"]:
		theme.set_icon("checked" + state, &"CheckBox", _icon("check_on"))
		theme.set_icon("unchecked" + state, &"CheckBox", _icon("check_off"))
		theme.set_icon("radio_checked" + state, &"CheckBox", _icon("radio_on"))
		theme.set_icon("radio_unchecked" + state, &"CheckBox", _icon("radio_off"))
		theme.set_icon("checked" + state, &"CheckButton", _icon("switch_on"))
		theme.set_icon("unchecked" + state, &"CheckButton", _icon("switch_off"))


## Nothing to see, but the same room as a box: round the words of a check box, round an item that may light up.
func _empty(space: float) -> StyleBox:
	var box := StyleBoxEmpty.new()
	box.set_content_margin_all(space)
	return _named(box, "empty" if space == 12.0 else "empty_%d" % roundi(space))


func _bars(theme: Theme) -> void:
	_bar(theme, "ProgressBar", "fill_gold")
	for kind: String in ["Health", "Exp", "Popularity", "Good", "Mana"]:
		_bar(theme, "Bar" + kind, "fill_" + kind.to_lower())


func _inputs(theme: Theme) -> void:
	var white: Color = _palette.named("Witch white light")
	for type: StringName in [&"TabBar", &"TabContainer"]:
		theme.set_stylebox(&"tab_unselected", type, _box("tab", TAB_SPACE))
		theme.set_stylebox(&"tab_hovered", type, _box("tab_hover", TAB_SPACE))
		theme.set_stylebox(&"tab_disabled", type, _faded(_box("tab", TAB_SPACE), 0.5))
		theme.set_stylebox(&"tab_selected", type, _box("tab_selected", TAB_SPACE))
		theme.set_stylebox(&"tab_focus", type, _box("focus", FULL_SPACE))
		theme.set_color(&"font_selected_color", type, _brown("light"))
		theme.set_color(&"font_unselected_color", type, white)
		theme.set_color(&"font_hovered_color", type, white)
		theme.set_color(&"font_disabled_color", type, _brown("base"))
	theme.set_stylebox(&"panel", &"TabContainer", _box("panel", SMALL_SPACE))
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		# Half of the bar's width on each side of its middle: that is what makes it as wide as the drawing.
		theme.set_stylebox(&"scroll", type, _box("bar", Vector4(10, 10, 10, 10)))
		theme.set_stylebox(&"scroll_focus", type, _box("bar", Vector4(10, 10, 10, 10)))
		theme.set_stylebox(&"grabber", type, _box("scroll_grabber", Vector4(8, 12, 8, 12)))
		theme.set_stylebox(&"grabber_highlight", type, _box("scroll_grabber_hover", Vector4(8, 12, 8, 12)))
		theme.set_stylebox(&"grabber_pressed", type, _box("scroll_grabber_hover", Vector4(8, 12, 8, 12)))
	for type: StringName in [&"HSlider", &"VSlider"]:
		theme.set_stylebox(&"slider", type, _box("bar", Vector4(10, 10, 10, 10)))
		theme.set_stylebox(&"grabber_area", type, _box("fill_gold", Vector4(10, 10, 10, 10)))
		theme.set_stylebox(&"grabber_area_highlight", type, _box("fill_gold", Vector4(10, 10, 10, 10)))
		theme.set_icon(&"grabber", type, _icon("slider_grabber"))
		theme.set_icon(&"grabber_highlight", type, _icon("slider_grabber_hover"))
		theme.set_icon(&"grabber_disabled", type, _icon("slider_grabber"))
	for type: StringName in [&"LineEdit", &"TextEdit"]:
		theme.set_stylebox(&"normal", type, _box("slot", Vector4(16, 8, 16, 8)))
		theme.set_stylebox(&"read_only", type, _box("slot", Vector4(16, 8, 16, 8)))
		theme.set_stylebox(&"focus", type, _box("focus", FULL_SPACE))
		theme.set_color(&"font_color", type, _brown("light"))
		theme.set_color(&"font_placeholder_color", type, _brown("base"))
	theme.set_icon(&"updown", &"SpinBox", _icon("updown"))
	for icon: StringName in [&"up", &"up_hover", &"up_pressed", &"up_disabled", &"down", &"down_hover", &"down_pressed", &"down_disabled"]:
		# One drawing for both arrows, so the engine's own small ones stay out.
		theme.set_icon(icon, &"SpinBox", _named(PlaceholderTexture2D.new(), "no_icon"))
	theme.set_stylebox(&"panel", &"ItemList", _box("slot", FULL_SPACE * 3.0))
	theme.set_stylebox(&"focus", &"ItemList", _box("focus", FULL_SPACE))
	for state: StringName in [&"selected", &"selected_focus", &"hovered_selected", &"hovered_selected_focus"]:
		theme.set_stylebox(state, &"ItemList", _box("button", FULL_SPACE))
	theme.set_color(&"font_color", &"ItemList", _brown("light"))
	theme.set_stylebox(&"panel", &"PopupMenu", _box("panel", SMALL_SPACE))
	theme.set_stylebox(&"hover", &"PopupMenu", _box("button", FULL_SPACE))
	theme.set_stylebox(&"separator", &"PopupMenu", _box("separator", Vector4.ZERO))
	theme.set_color(&"font_color", &"PopupMenu", _brown("light"))
	theme.set_color(&"font_hover_color", &"PopupMenu", white)
	theme.set_constant(&"v_separation", &"PopupMenu", 12)
	for icon: String in ["check", "radio"]:
		var title: String = "checked" if icon == "check" else "radio_checked"
		theme.set_icon(title, &"PopupMenu", _icon(icon + "_on"))
		theme.set_icon(title.replace("checked", "unchecked"), &"PopupMenu", _icon(icon + "_off"))
	for type: StringName in [&"HSeparator", &"VSeparator"]:
		theme.set_stylebox(&"separator", type, _box("separator", Vector4.ZERO))
		theme.set_constant(&"separation", type, PIXEL)
	theme.set_stylebox(&"normal_joystick", &"VirtualJoystick", _faded(_box("stick", Vector4.ZERO), STICK_ALPHA))
	theme.set_stylebox(&"pressed_joystick", &"VirtualJoystick", _faded(_box("stick", Vector4.ZERO), 0.85))
	theme.set_stylebox(&"normal_tip", &"VirtualJoystick", _faded(_box("stick_tip", Vector4.ZERO), 0.8))
	theme.set_stylebox(&"pressed_tip", &"VirtualJoystick", _box("stick_tip", Vector4.ZERO))


## The button types of one kind ("" the calm one): one per text role, upright and italic, and the plain name.
static func _button_types(kind: String) -> PackedStringArray:
	var out: PackedStringArray = ["Button" + kind]
	for role: String in TextStyle.ROLE_NAMES:
		out.append("Button" + role + kind)
		if kind.is_empty():
			out.append("Button%sItalic" % role)
	return out


func _button(theme: Theme, type: String, piece: String, text: Color, colours: String = BAKERY) -> void:
	# The text sinks by one drawn pixel with the pressed button.
	var pressed: StyleBox = _box(piece + "_pressed", BUTTON_SPACE + Vector4(0, PIXEL, 0, -PIXEL), colours)
	theme.set_stylebox(&"normal", type, _box(piece, BUTTON_SPACE, colours))
	theme.set_stylebox(&"hover", type, _box(piece + "_hover", BUTTON_SPACE, colours))
	theme.set_stylebox(&"pressed", type, pressed)
	theme.set_stylebox(&"hover_pressed", type, pressed)
	theme.set_stylebox(&"disabled", type, _box("button_disabled", BUTTON_SPACE, colours))
	theme.set_stylebox(&"focus", type, _box("focus", BUTTON_SPACE, colours))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		theme.set_color(state, type, text)
	theme.set_color(&"font_disabled_color", type, _palette.named(ramp_of(colours) + " base"))
	theme.set_constant(&"h_separation", type, 12)


func _bar(theme: Theme, type: String, fill: String, colours: String = BAKERY) -> void:
	if type != "ProgressBar":
		theme.set_type_variation(type, &"ProgressBar")
	theme.set_stylebox(&"background", type, _box("bar", FULL_SPACE, colours))
	theme.set_stylebox(&"fill", type, _box(fill, FULL_SPACE, colours))


func _kind(theme: Theme, type: String, base: StringName, box: StyleBox) -> void:
	theme.set_type_variation(type, base)
	theme.set_stylebox(&"panel", type, box)


## Takes out everything this baker may have written before, so a kind that is gone leaves nothing behind.
func _clear(theme: Theme) -> void:
	for type: String in theme.get_stylebox_type_list():
		for item: String in theme.get_stylebox_list(type):
			theme.clear_stylebox(item, type)
	for type: String in theme.get_icon_type_list():
		for item: String in theme.get_icon_list(type):
			theme.clear_icon(item, type)
	for type: String in theme.get_color_type_list():
		for item: String in theme.get_color_list(type):
			theme.clear_color(item, type)
	for type: String in theme.get_constant_type_list():
		for item: String in theme.get_constant_list(type):
			theme.clear_constant(item, type)
	for type: String in theme.get_type_list():
		if type.begins_with("Panel") or type.begins_with("Bar"):
			if theme.get_type_variation_base(type) != &"":
				theme.clear_type_variation(type)


func _brown(shade: String) -> Color:
	return _palette.named("%s %s" % [BAKERY_RAMP, shade])


func _load_atlas(save: bool) -> void:
	if _places.is_empty():
		_places = _pack(_pieces())
	for colours: String in sets():
		var path: String = "%s/%s_atlas.tres" % [OUT_FOLDER, colours]
		if save:
			var texture := CanvasTexture.new()
			texture.diffuse_texture = load(_atlas_path(colours))
			texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ResourceSaver.save(texture, path)
			texture.take_over_path(path)
			_atlas[colours] = texture
		elif not _atlas.has(colours):
			_atlas[colours] = load(path)


func _region(piece: String) -> Rect2:
	var place: Rect2i = _places[piece]
	return Rect2(place.position * PIXEL, place.size * PIXEL)


func _box(piece: String, space: Vector4, colours: String = BAKERY) -> StyleBoxTexture:
	var key: String = piece
	while not MARGINS.has(key):
		key = key.substr(0, key.rfind("_"))
	var margins: Vector4i = MARGINS[key] * PIXEL
	var box := StyleBoxTexture.new()
	box.texture = _atlas[colours]
	box.region_rect = _region(piece)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, margins[side])
		box.set_content_margin(side, space[side])
	return _named(box, "%s_%s_%d_%d_%d_%d" % [colours, piece, space.x, space.y, space.z, space.w])


## A see-through copy of [param box], which stays as it is: other kinds may use it.
func _faded(box: StyleBoxTexture, alpha: float) -> StyleBoxTexture:
	var copy := box.duplicate() as StyleBoxTexture
	copy.modulate_color = Color(1, 1, 1, alpha)
	return _named(copy, "%s_%d" % [box.resource_scene_unique_id, roundi(alpha * 100)])


## Two boxes with the same values are one, under a fixed name: baking twice writes the same file.
func _named(resource: Resource, title: String) -> Resource:
	if _made.has(title):
		return _made[title]
	resource.resource_scene_unique_id = title
	_made[title] = resource
	return resource


func _icon(piece: String, colours: String = BAKERY) -> Texture2D:
	var icon := AtlasTexture.new()
	icon.atlas = _atlas[colours]
	icon.region = _region(piece)
	return _named(icon, ("" if colours == BAKERY else colours + "_") + piece.replace("/", "_"))
#endregion
