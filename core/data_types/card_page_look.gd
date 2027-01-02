@tool
class_name CardPageLook
extends Resource
## The spell page face of a school's cards ([CardView], [code]core/ui/card_page.gdshader[/code]; ADR
## dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind). A school with a look in [member CardFaceLook.pages]
## uses it; any other card keeps the older face. All drawings are pixel art of the whole card, 126x175, shown at 2 screen
## pixels per pixel, unless said otherwise. Where the texts stand is set in [code]core/ui/card_view.tscn[/code] (Page).

@export_group("Drawings")
## The page: paper, ribbon, line under the name, runes and text parchment, with a hole for the art.
@export var page: Texture2D
## The inside of the page's ribbon in white, 21x60; the kind's colours (Ribbon) are laid over it.
@export var ribbon: Texture2D
## The metal of the border in two greys (light and base); the rarity's metal is laid over it.
@export var border: Texture2D
## The art of a card without its own, one per kind, 94x66.
@export var placeholders: CardKindSymbols
## The mana gem, 29x29: the same on every card, a little wider than the ribbon.
@export var gem: Texture2D
## Studs at the bottom that count the rarity (a Common has none).
@export var studs_uncommon: Texture2D
@export var studs_rare: Texture2D
@export var studs_legendary: Texture2D

@export_group("Ribbon")
## The ribbon's colour for each kind, under the white symbol; a double kind has two. It repeats what the symbol says and
## never says it alone. Palette colours, never Parasite red.
@export var ribbon_attack: Color
@export var ribbon_defense: Color
@export var ribbon_utility: Color
@export var ribbon_spender: Color
@export var ribbon_linker: Color

@export_group("Border metal")
## Base and light shade of each rarity's metal.
@export var common_base: Color
@export var common_light: Color
@export var uncommon_base: Color
@export var uncommon_light: Color
@export var rare_base: Color
@export var rare_light: Color
## The shades that shimmer round a Legendary's border.
@export var legendary_flow: Array[Color] = []
## The shades that flow round a hexed card's border.
@export var hexed_flow: Array[Color] = []
@export var glint: Color = Color.WHITE
## The trail behind a glint.
@export var glint_trail: Color = Color.WHITE
## Seconds between two glints.
@export_range(0.5, 20.0, 0.1) var rare_glint_period: float = 4.5
@export_range(0.5, 20.0, 0.1) var legendary_glint_period: float = 3.2

@export_group("Texts")
@export var name_color: Color
@export var cost_color: Color
## The size of the cost in the gem; a long one ("X+1") gets smaller.
@export var cost_role: TextStyle.Role = TextStyle.Role.TITLE
## The dark edge round the cost, so it stands out from the gem.
@export var cost_outline_color: Color
@export_range(0, 20) var cost_outline: int = 10
@export var rules_color: Color
## A Moonlight clause the meter can pay (bold, with the filled moon) and one it cannot (plain, with the outline moon).
@export var spend_lit_color: Color
@export var spend_unlit_color: Color
@export var moon_filled: Texture2D
@export var moon_empty: Texture2D
## Height of the moon in the rules text, in pixels.
@export_range(12, 64) var moon_size: int = 22
## A rules text that does not fit: a normal card says it shorter ([member short_wording]) and keeps its letters; a
## cauldron card gets smaller letters step by step, then the short form too. Never below this size.
@export_range(12, 40) var smallest_rules: int = 20
@export var short_wording: CardShortWording
## A long name shrinks to this on one line, then takes two lines, never below the second value.
@export_range(12, 40) var smallest_name: int = 20
@export_range(10, 40) var smallest_name_two_lines: int = 15


@export_group("Small copies")
## The card as a strip of the sequence column and as a small card in flight: outline, edge, paper, dark frame, text
## panel. Their ribbon wears the kind's colours ([method ribbon_colors_of]).
@export var small_outline: Color
@export var small_edge: Color
@export var small_paper: Color
@export var small_frame: Color
@export var small_panel: Color
## A flying card's trail and burst.
@export var flight_colors: Array[Color] = []


## The studs of [param rarity] ([enum CardData.Rarity]), null for a Common.
func studs_of(rarity: int) -> Texture2D:
	return [null, studs_uncommon, studs_rare, studs_legendary][clampi(rarity, 0, 3)]


## Base and light shade of the metal of [param rarity] (a Legendary's flows, see [member legendary_flow]).
func metal_of(rarity: int) -> Array[Color]:
	match rarity:
		CardData.Rarity.UNCOMMON:
			return [uncommon_base, uncommon_light]
		CardData.Rarity.RARE:
			return [rare_base, rare_light]
	return [common_base, common_light]


## The one or two colours of the ribbon of [param role], left to right as its symbol shows them; a curse has no symbol and
## keeps the dark frame colour.
func ribbon_colors_of(role: CardKindPalette.Role) -> Array[Color]:
	match role:
		CardKindPalette.Role.ATTACK:
			return [ribbon_attack]
		CardKindPalette.Role.DEFENSE:
			return [ribbon_defense]
		CardKindPalette.Role.UTILITY:
			return [ribbon_utility]
		CardKindPalette.Role.SPENDER:
			return [ribbon_spender]
		CardKindPalette.Role.LINK:
			return [ribbon_linker]
		CardKindPalette.Role.ATTACK_DEFENSE:
			return [ribbon_defense, ribbon_attack]
		CardKindPalette.Role.ATTACK_UTILITY:
			return [ribbon_attack, ribbon_utility]
		CardKindPalette.Role.DEFENSE_UTILITY:
			return [ribbon_defense, ribbon_utility]
	return [small_frame]


## Draws [param rect] on [param canvas] as a small ribbon of [param role], split in the middle for a double kind.
func draw_ribbon(canvas: CanvasItem, rect: Rect2, role: CardKindPalette.Role) -> void:
	var colors: Array[Color] = ribbon_colors_of(role)
	canvas.draw_rect(rect, colors[0])
	if colors.size() > 1:
		var left: float = floorf(rect.size.x * 0.5)
		canvas.draw_rect(rect.grow_individual(-left, 0.0, 0.0, 0.0), colors[1])


## The placeholder art of [param role]; a kind without its own (a curse) borrows the utility one.
func placeholder_of(role: CardKindPalette.Role) -> Texture2D:
	var art: Texture2D = placeholders.symbol_of(role)
	return art if art != null else placeholders.utility
