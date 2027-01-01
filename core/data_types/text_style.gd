@tool
class_name TextStyle
extends Resource
## Every font and text size of the game (ADR text-style-is-one-resource-baked-into-the-project-theme). The only instance
## is [constant PATH]; edit it by opening res://tools/text_style/text_style.tscn (live preview) and saving that scene,
## which bakes it into the project theme ([TextStyleBaker]).
## Scenes name a role, never a number: a Label gets the theme type variation "TextHeading" ("TextHeadingItalic",
## "TextBodyBold"), a Button "ButtonSmall", a RichTextLabel "RichSmall". Plain Labels are BODY, plain Buttons BUTTON.
## The look of buttons and panels is the UI set's (core/ui/UI_SET.md), baked into the same theme.
## Code that draws text itself asks [method px].

const PATH := "res://data/ui/text_style.tres"

enum Role { SMALL, BODY, BUTTON, HEADING, TITLE, BANNER, HUGE }
enum Face { DEFAULT, BOLD, ITALIC }

const ROLE_NAMES: Array[String] = ["Small", "Body", "Button", "Heading", "Title", "Banner", "Huge"]
const FACE_NAMES: Array[String] = ["", "Bold", "Italic"]
## Roles from this one up are bold by default.
const FIRST_BOLD_ROLE := Role.HEADING
## The kinds of button besides the calm one ([UiSetBaker] draws them): "ButtonWarning", "ButtonSmallWarning". A theme type must name
## its own font and size, or Godot takes the theme's default ones, so they are written here.
const BUTTON_KINDS: Array[String] = ["Warning", "Go", "Familiar"]

@export_group("Fonts")
## Font files of the project (.ttf or .otf). Saving the Text Style scene sets their import options.
@export var regular: Font
@export var italic: Font
@export var bold: Font
@export var bold_italic: Font

@export_group("Sizes")
## Multiplies every size below: fonts look bigger or smaller at the same size.
@export_range(0.5, 2.0, 0.01) var overall_scale: float = 1.0
## Card rules, notes, captions, badges.
@export_range(8, 200) var small: int = 22
## Normal text, card names, tooltips.
@export_range(8, 200) var body: int = 24
## Buttons, tabs, important lines.
@export_range(8, 200) var button: int = 28
## Section headings, dialogue text, card cost.
@export_range(8, 200) var heading: int = 34
## Screen and panel titles.
@export_range(8, 200) var title: int = 44
## Pause menu title, results, big numbers.
@export_range(8, 300) var banner: int = 64
## Victory / Defeat, LEVEL UP.
@export_range(8, 300) var huge: int = 120

@export_group("Special")
## Signs and prompts standing in the 3D rooms ([WorldText]); not multiplied by the overall scale.
@export_range(8, 200) var world: int = 56
## Extra factor of the touch tooltip and card inspector text on phones and tablets.
@export_range(1.0, 2.0, 0.05) var touch_scale: float = 1.3

static var _current: TextStyle


static func current() -> TextStyle:
	if _current == null:
		_current = load(PATH) as TextStyle
	return _current


## The size in pixels of [param role], overall scale included.
static func px(role: Role) -> int:
	return current().size_of(role)


## [method px] for the touch tooltip and inspector.
static func touch_px(role: Role) -> int:
	return roundi(px(role) * current().touch_scale)


## The theme type variation of a Label with [param role].
static func label_type(role: Role, face: Face = Face.DEFAULT) -> StringName:
	return StringName("Text" + ROLE_NAMES[role] + FACE_NAMES[face])


func size_of(role: Role) -> int:
	var sizes: Array[int] = [small, body, button, heading, title, banner, huge]
	return roundi(sizes[role] * overall_scale)


func font_of(role: Role, face: Face = Face.DEFAULT) -> Font:
	var heavy: bool = role >= FIRST_BOLD_ROLE
	match face:
		Face.ITALIC:
			return bold_italic if heavy else italic
		Face.BOLD:
			return bold
	return bold if heavy else regular


## Writes every font and size into [param theme]; its colours and style boxes are left alone.
func apply_to_theme(theme: Theme) -> void:
	theme.default_font = regular
	theme.default_font_size = size_of(Role.BODY)
	for type: StringName in [&"Button", &"CheckBox", &"CheckButton", &"OptionButton", &"MenuButton", &"TabContainer", &"TabBar"]:
		theme.set_font_size(&"font_size", type, size_of(Role.BUTTON))
	theme.set_font(&"font", &"Button", bold)
	for kind: String in BUTTON_KINDS:
		_apply_button(theme, StringName("Button" + kind), &"Button", Role.BUTTON)
	for role: Role in Role.values():
		for face: Face in Face.values():
			var type: StringName = label_type(role, face)
			theme.set_type_variation(type, &"Label")
			theme.set_font(&"font", type, font_of(role, face))
			theme.set_font_size(&"font_size", type, size_of(role))
		var button_type := StringName("Button" + ROLE_NAMES[role])
		_apply_button(theme, button_type, &"Button", role)
		for kind: String in BUTTON_KINDS:
			_apply_button(theme, StringName(button_type + kind), button_type, role)
		var italic_type := StringName(button_type + "Italic")
		theme.set_type_variation(italic_type, &"Button")
		theme.set_font(&"font", italic_type, italic)
		theme.set_font_size(&"font_size", italic_type, size_of(role))
	_apply_rich(theme, &"RichTextLabel", Role.BODY)
	theme.set_type_variation(&"RichSmall", &"RichTextLabel")
	_apply_rich(theme, &"RichSmall", Role.SMALL)


## The fonts and sizes of the buttons in a familiar's colours, for a theme that holds only those.
func apply_familiar_buttons(theme: Theme) -> void:
	_apply_button(theme, &"ButtonFamiliar", &"Button", Role.BUTTON)
	for role: Role in Role.values():
		var base := StringName("Button" + ROLE_NAMES[role])
		_apply_button(theme, StringName(base + "Familiar"), base, role)


## Writes the fonts and sizes of a screen's own theme (the spell book): every type in it based on a role type, such as
## GrimoireNote on "TextBodyItalic", gets that role's values. Godot would otherwise stop at the game theme's default font.
func apply_to_screen_theme(theme: Theme) -> void:
	var game := Theme.new()
	apply_to_theme(game)
	for type: String in theme.get_type_list():
		var role_type: StringName = theme.get_type_variation_base(type)
		if not game.has_font_size(&"font_size", role_type) or game.get_type_variation_base(role_type) == &"":
			continue
		theme.set_font_size(&"font_size", type, game.get_font_size(&"font_size", role_type))
		if theme_names_font(game, role_type):
			theme.set_font(&"font", type, game.get_font(&"font", role_type))


## True when [param theme] sets a font on [param type] itself ([method Theme.has_font] is also true for the default font).
static func theme_names_font(theme: Theme, type: StringName) -> bool:
	return theme.get_font_list(type).has("font")


## Buttons are bold: white on brown reads better that way.
func _apply_button(theme: Theme, type: StringName, base: StringName, role: Role) -> void:
	theme.set_type_variation(type, base)
	theme.set_font(&"font", type, bold)
	theme.set_font_size(&"font_size", type, size_of(role))


func _apply_rich(theme: Theme, type: StringName, role: Role) -> void:
	theme.set_font(&"normal_font", type, regular)
	theme.set_font(&"bold_font", type, bold)
	theme.set_font(&"italics_font", type, italic)
	theme.set_font(&"bold_italics_font", type, bold_italic)
	for item: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size"]:
		theme.set_font_size(item, type, size_of(role))
