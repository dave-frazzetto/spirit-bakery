@tool
class_name CosmeticProp
extends Resource
## One cosmetic prop of the spirit dungeon (`data/dungeon/props/*.tres`): a picture that a stitched room may put in a
## [CosmeticSlot] of one of its sections. No gathering, no state, never saved; a heavy one stops the witch and the enemies
## with a small box at its foot ([member foot]).
## The generator picks props by seed ([CosmeticPicker]), so a room keeps the same props on Continue.

enum Size { SMALL = 1, MEDIUM = 2, LARGE = 3 }

## Where a prop may stand: on the open floor, or against a wall (hung on it or leaning at its foot).
enum Placement { FLOOR = 1, WALL = 2 }

@export var id: StringName = &""
@export var display_name: String = ""
## Real art, with its infected variants; its feet sit on the ground at the slot and it is drawn at its own size
## (32 pixels per metre). Empty = the placeholder: a white box with a border and the prop's name written on it.
@export var art: SceneryArt
## Colour of the placeholder box (no [member art]); its name is written on it.
@export var color: Color = Color.WHITE
## The real light the prop gives, for the cave's rock round the room; energy 0 = none. A room shows at most
## [member AbyssLook.max_prop_lights] of them. What the player sees glowing is [member glow].
@export var light_color: Color = Color(1.0, 0.55, 0.3)
@export_range(0.0, 8.0, 0.05) var light_energy: float = 0.0
## Reach of the light in metres, and how high above the ground it shines from.
@export_range(0.5, 20.0, 0.25) var light_range: float = 4.5
@export_range(0.0, 4.0, 0.05) var light_height: float = 0.8
## How far right of the drawing's middle the bright thing hangs, in metres (a lantern on its pole).
@export_range(-2.0, 2.0, 0.01) var light_offset: float = 0.0
## A lit remain of the old paths: the slot nearest each exit takes one of these when it fits ([CosmeticPicker]).
@export var lights_exits: bool = false
## The glow round the prop and on the floor (flat sprites, no light), [member light_height] above the ground. Every prop
## with one glows, also past the cap on lights. Only for a real flame or lamp: any other glow looks usable. Empty = none.
@export var glow: GlowLook
## Width of the placeholder box in metres (real art keeps its own size).
@export_range(0.2, 3.0, 0.05) var width: float = 0.8
## Height of the placeholder box in metres.
@export_range(0.2, 3.0, 0.05) var height: float = 1.0
## The box at its foot that the witch and the enemies walk into, width and depth in metres; 0 = they walk through it.
## Keep it to what touches the ground, so nobody snags on the drawing.
@export var foot: Vector2 = Vector2.ZERO
## How far right of the drawing's middle that box stands, in metres (a post that is not in the middle).
@export_range(-2.0, 2.0, 0.01) var foot_offset: float = 0.0
## A solid prop tall enough to hide the witch from the enemies. A low one only stops their feet.
@export var blocks_sight: bool = false
## A slot takes props up to its own size.
@export var size: Size = Size.SMALL
@export_flags("Floor:1", "Wall:2") var placements: int = 1
## How likely it is next to the other props that fit (relative).
@export_range(0.0, 10.0, 0.05) var weight: float = 1.0
## The biomes it may stand in ([enum DungeonBiome.Kind]); tick at least one. The prologue is the sunken forest.
@export_flags("Sunken forest:1", "Caves:2", "Sunlit depths:4", "Boss room:8") var biomes: int = 0
## At most this many of it in one room (0 = no limit).
@export_range(0, 12) var max_per_room: int = 2


func is_solid() -> bool:
	return foot.x > 0.0 and foot.y > 0.0


## The box at its foot when it stands at [param at] (x, z); empty for a prop to walk through.
func foot_box(at: Vector2) -> Rect2:
	return Rect2(at + Vector2(foot_offset, 0.0) - foot * 0.5, foot) if is_solid() else Rect2(at, Vector2.ZERO)


func fits(placement: int, slot_size: int, biome: DungeonBiome.Kind) -> bool:
	return (placements & placement) != 0 and int(size) <= slot_size and (biomes & biome) != 0
