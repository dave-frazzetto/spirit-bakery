extends SceneTree
## Draws the pixel-art UI set at its true size, one PNG per piece, into assets/art/ui/set (frames, buttons, bars) and
## assets/art/ui/icons (small icons), from the rows below: one letter per pixel, its colour in [constant KEY].
## The bakery's four browns are the ones a familiar swaps for its own ramp ([FamiliarColours]), so a piece that should wear
## a familiar's colours uses only them and neutrals. A drawing the owner changed is left alone (tools/art/README.md).
## Run: tools/ui_set/bake.sh (this, then the atlas and the themes).

const Ownership := preload("res://tools/art/art_ownership.gd")
const Palette := preload("res://tools/art/art_palette.gd")

const KEY: Dictionary[String, String] = {
	"k": "Neutral dark", "K": "Neutral shadow", "g": "Neutral light", "w": "Witch white light", "N": "Earth dark",
	"B": "Bakery warm dark", "b": "Bakery warm shadow", "m": "Bakery warm base", "c": "Bakery warm light",
	"D": "Parasite red dark", "R": "Parasite red shadow", "r": "Parasite red base", "o": "Parasite red light",
	"E": "Green dark", "G": "Green shadow", "e": "Green base", "h": "Green light",
	"Y": "Moonlight yellow shadow", "y": "Moonlight yellow base", "l": "Moonlight yellow light",
	"V": "Witch purple shadow", "P": "Witch purple base", "p": "Witch purple light",
	"Q": "Link pink shadow", "q": "Link pink base", "z": "Link pink light",
	"v": "Obi blue shadow", "U": "Obi blue base", "u": "Obi blue light",
	"H": "Neutral base",
}

const PANEL: Array[String] = [
	"...kkk...",
	".kkmmmkk.",
	".kmcccmk.",
	"kmcBBBbmk",
	"kmcBBBbmk",
	"kmcBBBbmk",
	".kmbbbmk.",
	".kkmmmkk.",
	"...kkk...",
]
const PAGE: Array[String] = [
	".kkkkkk.",
	"kcccccmk",
	"kcccccmk",
	"kcccccmk",
	"kmmmmmmk",
	".kkkkkk.",
]
const SLOT: Array[String] = [
	".kkkkk.",
	"kkkkkbk",
	"kkNNNbk",
	"kkNNNbk",
	"kkNNNbk",
	"kbbbbbk",
	".kkkkk.",
]
const PAGE_SLOT: Array[String] = ["mmmmm", "m...m", "m...m", "m...m", "mmmmm"]
## The ring round something a tour points at; clear in the middle.
const HIGHLIGHT: Array[String] = [
	".kkkkkkk.",
	"klllllllk",
	"klyyyyyYk",
	"klykkkyYk",
	"klyk.kyYk",
	"klykkkyYk",
	"klyyyyyYk",
	"kYYYYYYYk",
	".kkkkkkk.",
]
const PLATE: Array[String] = ["kkk", "kkk", "kkk"]
const BUTTON: Array[String] = [
	".kkkkk.",
	"kmmmmmk",
	"kmbbbbk",
	"kmbbbbk",
	"kmbbbbk",
	"kmbbbbk",
	".kkkkk.",
]
const BUTTON_PRESSED: Array[String] = [
	".kkkkk.",
	"kBBBBBk",
	"kBbbbbk",
	"kBbbbbk",
	"kBbbbbk",
	"kBbbbbk",
	".kkkkk.",
]
const BUTTON_DISABLED: Array[String] = [
	".kkkkk.",
	"kbbbbbk",
	"kbBBBBk",
	"kbBBBBk",
	"kbBBBBk",
	"kbBBBBk",
	".kkkkk.",
]
const FOCUS: Array[String] = [".ccccc.", "c.....c", "c.....c", "c.....c", "c.....c", "c.....c", ".ccccc."]
const BAR: Array[String] = [".kkk.", "kkkkk", "kkkkk", "kkkkk", ".kkk."]
const BAR_FILL: Array[String] = [".....", ".lll.", ".yyy.", ".YYY.", "....."]
const TAB: Array[String] = [
	".kkkkkk.",
	"kmmmmmmk",
	"kmbbbbBk",
	"kmbbbbBk",
	"kmbbbbBk",
	"kmbbbbBk",
]
const TAB_SELECTED: Array[String] = [
	".kkkkkk.",
	"kcccccck",
	"kcBBBBbk",
	"kcBBBBbk",
	"kcBBBBbk",
	"kcBBBBbk",
]
const SCROLL_GRABBER: Array[String] = [".....", ".mmm.", ".mbb.", ".mbb.", ".mbb.", "....."]
const SLIDER_GRABBER: Array[String] = [
	".kkkkk.",
	"kmmmmmk",
	"kmbbbBk",
	"kmbBbBk",
	"kmbBbBk",
	"kmbBbBk",
	"kmbbbBk",
	"kBBBBBk",
	".kkkkk.",
]
const SEPARATOR: Array[String] = ["bbb"]
const CHECK_OFF: Array[String] = [
	".kkkkkkkkk.",
	"kmmmmmmmmbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kbbbbbbbbbk",
	".kkkkkkkkk.",
]
const CHECK_ON: Array[String] = [
	".kkkkkkkkk.",
	"kmmmmmmmmbk",
	"kmNNNNNNNbk",
	"kmNNNNNccbk",
	"kmNNNNcccbk",
	"kmccNcccNbk",
	"kmcccccNNbk",
	"kmNcccNNNbk",
	"kmNNcNNNNbk",
	"kbbbbbbbbbk",
	".kkkkkkkkk.",
]
const RADIO_OFF: Array[String] = [
	"...kkkkk...",
	".kkmmmmmkk.",
	".kmNNNNNbk.",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	"kmNNNNNNNbk",
	".kmNNNNNbk.",
	".kkbbbbbkk.",
	"...kkkkk...",
]
const RADIO_ON: Array[String] = [
	"...kkkkk...",
	".kkmmmmmkk.",
	".kmNNNNNbk.",
	"kmNNcccNNbk",
	"kmNcccccNbk",
	"kmNcccccNbk",
	"kmNcccccNbk",
	"kmNNcccNNbk",
	".kmNNNNNbk.",
	".kkbbbbbkk.",
	"...kkkkk...",
]
const SWITCH_OFF: Array[String] = [
	".kkkkkkkkkkkkkkkk.",
	"kmmmmmmmkkkkkkkkkk",
	"kmbbbbbBkNNNNNNNNk",
	"kmbbbbbBkNNNNNNNNk",
	"kmbBbBbBkNNNNNNNNk",
	"kmbBbBbBkNNNNNNNNk",
	"kmbBbBbBkNNNNNNNNk",
	"kmbbbbbBkNNNNNNNNk",
	"kmbbbbbBkNNNNNNNNk",
	"kBBBBBBBkNNNNNNNNk",
	".kkkkkkkkkkkkkkkk.",
]
const SWITCH_ON: Array[String] = [
	".kkkkkkkkkkkkkkkk.",
	"kEEEEEEEEkccccccbk",
	"kEGGGGGGGkcmmmmmbk",
	"kEGGGGGGGkcmmmmmbk",
	"kEGGGGGGGkcmbmbmbk",
	"kEGGGGGGGkcmbmbmbk",
	"kEGGGGGGGkcmbmbmbk",
	"kEGGGGGGGkcmmmmmbk",
	"kEGGGGGGGkcmmmmmbk",
	"kEGGGGGGGkbbbbbbbk",
	".kkkkkkkkkkkkkkkk.",
]
const ARROW_DOWN: Array[String] = ["kkkkkkkkk", "kccccccck", ".kcccmck.", "..kcmck..", "...kck...", "....k...."]
const UPDOWN: Array[String] = [
	"...kkk...",
	"..kcmmk..",
	".kcccmmk.",
	"kcccccmmk",
	"kkkkkkkkk",
	".........",
	"kkkkkkkkk",
	"kcccccmmk",
	".kcccmmk.",
	"..kcmmk..",
	"...kkk...",
]

const ICONS: Dictionary[String, Array] = {
	"more": ARROW_DOWN,
	"pause": ["ccc..ccc", "ccc..ccc", "ccc..ccc", "ccc..ccc", "ccc..ccc", "ccc..ccc", "ccc..ccc", "ccc..ccc"],
	"heart": ["..kkk.kkk..", ".krrrkrrrk.", "krorrrrrrRk", "krorrrrrrRk", "krrrrrrrrRk", ".krrrrrrRk.", "..krrrrRk..", "...krrRk...", "....kRk....", ".....k....."],
	"ankh": ["...kkkkk...", "..kpppPPk..", "..kpk.kPk..", "..kpk.kPk..", "..kpppPPk..", "kkkkpPkkkk.", "kpppppPPPk.", "kkkkpPkkkk.", "...kpPk....", "...kpPk....", "...kkkk...."],
	"bone": ["........kk.", ".......kwwk", ".......kwwwk", "......kwwwgk", ".....kwwgkk.", "....kwwgk...", ".kkkwwgk....", "kwwwwgk.....", "kwwwgk......", ".kwwgk......", "..kkk......."],
	"bag": [
		"......kkkk......",
		".....kmkkmk.....",
		".....kk..kk.....",
		"...kkkkkkkkkk...",
		"..kcccccccccck..",
		".kkcmmmmmmmmbkk.",
		"kmkcmmmmmmmmbkmk",
		"kmkcmmmmmmmmbkmk",
		"kmkkkkkkkkkkkkmk",
		"kmkcmmmkkmmmbkmk",
		"kmkcmmkyykmmbkmk",
		"kmkcmmkYYkmmbkmk",
		"kkkcmmmkkmmmbkkk",
		"..kcmmmmmmmmbk..",
		"..kbbbbbbbbbbk..",
		"...kkkkkkkkkk...",
	],
	"coin": ["..kkkkk..", ".klyyyYk.", "klykkkyYk", "kykyyyYYk", "kykyyyYYk", "kykyyyYYk", "kyykkkYYk", ".kYYYYYk.", "..kkkkk.."],
	"moon": ["...kkkk..", ".kkllk...", ".klyk....", "klyk.....", "klyk.....", "klyyk..kk", ".klyykkyk", ".kkyyyYk.", "...kkkk.."],
	"clock": ["..kkkkk..", ".kwwkwwk.", "kwwwkwwwk", "kwwwkwwwk", "kwwwkkkwk", "kwwwwwwgk", "kwwwwwggk", ".kwwggwk.", "..kkkkk.."],
	"sequence": ["kkkkkkkkk..................", "kwwwwwwwkkkkkkkkkk.........", "kwwwwwwwkkwwwwwwwkkkkkkkkkk", "kwwwkwwwkkwwwwwwwkkwwwwwwwk", "kwwkkwwwkkwwkkwwwkkwwwwwwwk", "kwwwkwwwkkwwwwkwwkkwwwwwwwk", "kwwwkwwwkkwwwkwwwkkwwwwwwwk", "kwwkkkwwkkwwkwwwwkkwwwwwwwk", "kwwwwwwwkkwwkkkwwkkwkwkwkwk", "kwwwwwwwkkwwwwwwwkkwwwwwwwk", "kgggggggkkwwwwwwwkkwwwwwwwk", "kkkkkkkkkkgggggggkkwwwwwwwk", ".........kkkkkkkkkkgggggggk", "..................kkkkkkkkk"],
	"blood_drop": ["...k...", "..krk..", "..krk..", ".korRk.", "korrrRk", "korrrRk", "krrrrRk", ".kRRRk.", "..kkk.."],
	"room_start": [
		"........................",
		".......kkkkkkkkk........",
		".....kkggggKHHHHkk......",
		"....kggggggKHHHHHHk.....",
		"...kgggggggKHHHHHHHk....",
		"...kggggggggHHHHHHHHk...",
		"..kggggggkkkkkkHHHHHHk..",
		"..kgggggkkkkkkkkHHHHHk..",
		".kgggggkkkkVVkkkkHHHHHk.",
		".kHHHHkkkVVVVVVkkkHHHHk.",
		".kHHHHkkVVVVVVVVkkHHHHk.",
		".kHHHHkkVVVVVVVVkkHKKKk.",
		".kggHkkVVVVVVVVVVkkKKKk.",
		".kggHkkVVVVVVVVVVkkKKKk.",
		".kggHkkVVVVVVVVVVkkKKKk.",
		".kggHkkVVPPPPPPVVkkKKKk.",
		".kKKKkkVVPPPPPPVVkKKKKk.",
		".kggHkkVVPPPPPPVVkkKKKk.",
		".kggHkkVVPppppPVVkkKKKk.",
		".kggHkkVVPppppPVVkkKKKk.",
		".kKKKkkVVPppppPVVkKKKKk.",
		".kggHkkVVPppppPVVkkKKKk.",
		".kggHkkVVPppppPVVkkKKKk.",
		"..kkkkkkkkkkkkkkkkkkkk..",
	],
	"room_cauldron": [
		"...............k........",
		".......kkk....kek.......",
		"......keeek..kehek......",
		"......kheek..keeek......",
		"......keeek...kek.......",
		"...kkkkeeekkkkkkkkkkk...",
		"..kGehhhheeeeeeeGGGGGk..",
		".kkGGGGGGGGGGGGGGGGGGkk.",
		"kggggggggggggggggggHHHHk",
		"kHHHHHHHHHHHHHHHHHHHHHHk",
		"kHHHHHHHHHHHHHHHHHHHHHHk",
		".kkkkkkkkkkkkkkkkkkkkkk.",
		"..kKHHHKKKKKKKKKKKKKKk..",
		"..kHHHHKKKKKKKKKKKKKKk..",
		".kKKHHHKKKKKKKKKKKKKKKk.",
		"..kKHHHKKKKKKKKKKKKKKk..",
		"..kKHHKKKKKKKKKKKKKKKk..",
		"..kKKHKKKKKKKKKKKKKKKk..",
		"...kKKKKKKKKKKKKKKKKk...",
		"....kKKKKKKKKKKKKKKk....",
		"....kkKKKKKKKKKKKKkk....",
		"...kKKKKKKKKKKKKKKKKk...",
		"...kKKKkkkkkkkkkkKKKk...",
		"....kkk..........kkk....",
	],
	"room_campfire": [
		"............k...........",
		"...........krk..........",
		"..........krrrk.........",
		"..........krrrrk........",
		".........krrrrrrk.......",
		"........krrrYrrrrk......",
		"........krrrYYrrrk......",
		"........krrYYYYrrrk.....",
		"......k.krrYYYYYrrk.....",
		".....krkkrYYyYYYrrrk....",
		"....krrrrrYyyyYYYrrk....",
		"...krrrrrYyyyyYYYrrrk...",
		"..krrrrrYYyyyyyYYYrrk...",
		"...krYYYYyyylyyYYYrrk...",
		"...krrYYyyyllyyYYYrrk...",
		"....krYYyyllllyYYYrk....",
		"....krrYyyllllyYYrrk....",
		"..kkkkrYyyllllyYYrrkkk..",
		".kmmmmmmkkkkkkkkmmmmmmk.",
		".kbbbbbbmmmmmmmmbbbbbbk.",
		".kbbmmmmmmbbbbbbbbbbbbk.",
		"kccmbbbbbbbbbbbbbbbbmcck",
		"kccbbbbbbbkkkkbbbbbbbcck",
		".kbbkkkkkk....kkkkkkbbk.",
	],
	"room_altar": [
		"...........k............",
		"..........kyk...........",
		"....k.....kyk......k....",
		"...kyk....kYk.....kyk...",
		"...kyk...kccmk....kyk...",
		"...kYk...kccmk....kYk...",
		"..kccmk..kccmk...kccmk..",
		"..kccmk..kccmk...kccmk..",
		"..kccmk..kccmk...kccmk..",
		".kkccmkkkkccmkkkkkccmkk.",
		"kgggggggpPPPPPPVggggggHk",
		"kHHHHHHHpPPPPPPVHHHHHHHk",
		"kHHHHHHHpPPPPPPVHHHHHHHk",
		"kKKKKKKKpPPPPPPVKKKKKKKk",
		".kkkggHHpPPPPPPVHKKKkkk.",
		"...kggHHpPPPPPPVHKKKk...",
		"...kggHHpVVVVVVVHKKKk...",
		"...kggHHVVVVVVVVHKKKk...",
		"...kggHHVHHVVHHVHKKKk...",
		"...kggHHHHHHHHHHHKKKk...",
		"...kggHHHHHHHHHHHKKKk...",
		"...kggHHHHHHHHHHHKKKk...",
		"...kggHHHHHHHHHHHKKKk...",
		"....kkkkkkkkkkkkkkkk....",
	],
	"room_shop": [
		".kk.................kk..",
		"kHHk.....kkkkkk....kHHk.",
		"kHHk...kkwwwwwwkk..kHHk.",
		"kkk...kwwwwwwwwwgk..kkk.",
		"HHk..kwwwwwwwwwwggk.kHHk",
		"HHk..kwwwwwwwwwwggk.kHHk",
		"kk..kwwwwwwwwwwwgggk.kk.",
		"...kccccccccccccccck....",
		"...kccccccccccccccck....",
		"...kccccccccccccccck....",
		"...kmmmmmmmmmmmmmmcckk..",
		"....kwwwwwwwwwwwggccmmk.",
		".....kwwwwwwwwwwggccmmk.",
		".....kwwwwKKKKwwggccmmk.",
		"......kwwwwwwwwwgkccmmk.",
		"......kccwwwwwwccckkmmk.",
		".....kccccccccccccckkk..",
		"....kccccccccccmmmmk....",
		"....kccccccccccmmmmmk...",
		"...kcccccccccccmmmmmck..",
		"..kccccccccccccmmmmmmk..",
		"..kccccccccccccmmmmmmmk.",
		".kcccccccccccccmmmmmmmmk",
		"..kkkkkkkkkkkkkkkkkkkkk.",
	],
	"room_miniboss": [
		"........................",
		"........................",
		"........kkkkkkkk........",
		".......kwwwwwwwwk.......",
		"......kwwwwwwwwwwk......",
		".....kwwwwwwwwwwwgk.....",
		"....kwwwwwwwwwwwwggk....",
		"....kwwwwwwwwwwwwggk....",
		"...kwwwwwwwwwwwwwgggk...",
		"...kwwwkkkwwwwkkkgggk...",
		"...kwwkkkkkwwkkkkkggk...",
		"...kwwkkkkkwwkkkkkggk...",
		"...kwwkkkkkwwkkkkkggk...",
		"....kwwkkkwwwwkkkggk....",
		"....kwwwwwwkkwwwwggk....",
		".....kwwwwwkkwggggk.....",
		"......kwwwwwwwgggk......",
		"......kwwwwwwwgggk......",
		"......kwkwwkwwkggk......",
		"......kwkwwkwwkggk......",
		"......kwkwwkwwkggk......",
		".......kkkkkkkkkk.......",
		"........................",
		"........................",
	],
	"room_final": [
		"...kk..............kk...",
		"..krrk............kRRk..",
		".kkrrk..kkkkkkkk..kRRkk.",
		"krrrk..kwwwwwwwwk..kRRRk",
		"krrrk.kwwwwwwwwwwk.kRRRk",
		"krrrkkwwwwwwwwwwwgkkRRRk",
		"krrrkwwwwwwwwwwwwggkRRRk",
		"rrrrkwwwwwwwwwwwwggkRRRR",
		"krrrwwwwwwwwwwwwwgggRRRk",
		".krrwwwkkkwwwwkkkgggRRk.",
		"krrrwwkkkkkwwkkkkkggRRRk",
		".krrwwkorkkwwkorkkggRRk.",
		"..krwwkrrkkwwkrrkkggRk..",
		"...kkwwkkkwwwwkkkggkk...",
		"....kwwwwwwkkwwwwggk....",
		".....kwwwwwkkwggggk.....",
		"......kwwwwwwwgggk......",
		"......kwwwwwwwgggk......",
		"......kwkwwkwwkggk......",
		"......kwkwwkwwkggk......",
		"......kwkwwkwwkggk......",
		".......kkkkkkkkkk.......",
		"........................",
		"........................",
	],
}

var _ownership := Ownership.new()
var _palette := Palette.new()
var _failed: bool = false


func _initialize() -> void:
	_piece("panel", PANEL)
	_piece("page", PAGE)
	_piece("slot", SLOT)
	_piece("slot_selected", _swap(SLOT, {"b": "c"}))
	_piece("page_slot", PAGE_SLOT)
	_piece("highlight", HIGHLIGHT)
	_piece("plate", PLATE)
	_piece("focus", FOCUS)
	_piece("button_disabled", BUTTON_DISABLED)
	_button("button", {})
	_button("button_warning", {"m": "r", "b": "R", "B": "D", "c": "o"})
	_button("button_go", {"m": "e", "b": "G", "B": "E", "c": "h"})
	_piece("bar", BAR)
	_piece("fill_gold", BAR_FILL)
	_piece("fill_health", _swap(BAR_FILL, {"l": "o", "y": "r", "Y": "R"}))
	_piece("fill_exp", _swap(BAR_FILL, {"l": "p", "y": "P", "Y": "V"}))
	_piece("fill_popularity", _swap(BAR_FILL, {"l": "z", "y": "q", "Y": "Q"}))
	_piece("fill_good", _swap(BAR_FILL, {"l": "h", "y": "e", "Y": "G"}))
	_piece("fill_mana", _swap(BAR_FILL, {"l": "u", "y": "U", "Y": "v"}))
	_piece("fill_plain", _swap(BAR_FILL, {"l": "c", "y": "m", "Y": "b"}))
	_piece("tab", TAB)
	_piece("tab_hover", _swap(TAB, {"m": "c"}))
	_piece("tab_selected", TAB_SELECTED)
	_piece("scroll_grabber", SCROLL_GRABBER)
	_piece("scroll_grabber_hover", _swap(SCROLL_GRABBER, {"m": "c", "b": "m"}))
	_piece("slider_grabber", SLIDER_GRABBER)
	_piece("slider_grabber_hover", _swap(SLIDER_GRABBER, {"m": "c"}))
	_piece("separator", SEPARATOR)
	_piece("check_off", CHECK_OFF)
	_piece("check_on", CHECK_ON)
	_piece("radio_off", RADIO_OFF)
	_piece("radio_on", RADIO_ON)
	_piece("switch_off", SWITCH_OFF)
	_piece("switch_on", SWITCH_ON)
	_piece("arrow_down", ARROW_DOWN)
	_piece("updown", UPDOWN)
	_piece("stick", _disc(65, ["k", "m", "k"], "B"))
	_piece("stick_tip", _disc(27, ["k", "c", "m"], "b"))
	for icon: String in ICONS:
		var rows: Array[String] = []
		rows.assign(ICONS[icon])
		_save("res://assets/art/ui/icons/%s.png" % icon, rows)
	print("UI_SET_DRAWN" if not _failed else "UI_SET_FAILED")
	quit(1 if _failed else 0)


func _button(title: String, swap: Dictionary) -> void:
	_piece(title, _swap(BUTTON, swap))
	_piece(title + "_hover", _swap(_swap(BUTTON, {"m": "c"}), swap))
	_piece(title + "_pressed", _swap(BUTTON_PRESSED, swap))


func _piece(title: String, rows: Array[String]) -> void:
	_save("res://assets/art/ui/set/%s.png" % title, rows)


func _save(path: String, rows: Array[String]) -> void:
	var width: int = 0
	for row: String in rows:
		width = maxi(width, row.length())
	var image := Image.create_empty(width, rows.size(), false, Image.FORMAT_RGBA8)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] != ".":
				image.set_pixel(x, y, _palette.named(KEY[rows[y][x]]))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	if _ownership.owner_of(_ownership.relative(path)) == Ownership.Owner.OWNER:
		print("kept the owner's %s" % path)
		return
	_failed = _ownership.save_png(image, path) != OK or _failed


func _swap(rows: Array[String], letters: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for row: String in rows:
		var line: String = ""
		for letter: String in row:
			line += str(letters.get(letter, letter))
		out.append(line)
	return out


## A disc with one-pixel rings from the outside in.
func _disc(size: int, rings: Array[String], inside: String) -> Array[String]:
	var out: Array[String] = []
	var middle: float = (size - 1) * 0.5
	for y: int in size:
		var line: String = ""
		for x: int in size:
			var depth: int = floori(size * 0.5 - Vector2(x - middle, y - middle).length())
			line += "." if depth < 0 else rings[depth] if depth < rings.size() else inside
		out.append(line)
	return out
