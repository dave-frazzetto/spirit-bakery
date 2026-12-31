@tool
class_name SceneryPiece
extends PlaceholderBillboard
## A decoration placed by hand (`scenery_piece.tscn`): drag the scene into a section or a room and pick what it shows, in
## the editor too. It leaves in a fight like every decoration, and the room gives it its ground shadow, its brightness and
## its share of the parasite ([SceneryContext]). A [member prop] brings its glow, its light and the small box at its foot;
## an [member art] is only the drawing.

## How much of the parasite it shows. BY_PLACE: the room decides, more often the nearer the boss is.
enum Parasite { BY_PLACE, NONE, LIGHT, HEAVY }

## One of `data/dungeon/props/`.
@export var prop: CosmeticProp:
	set(value):
		prop = value
		_show()
## Any other standing drawing of the scenery (`data/dungeon/scenery/`), used while [member prop] is empty.
@export var art: SceneryArt:
	set(value):
		art = value
		_show()
## The version of the drawing. A drawing without infected versions, or of something the witch can use, never changes.
@export var parasite: Parasite = Parasite.BY_PLACE:
	set(value):
		parasite = value
		_show()


func _ready() -> void:
	super()
	_show()
	if prop != null:
		equip(self, prop, Node.INTERNAL_MODE_BACK)


## What it shows, or null.
func get_art() -> SceneryArt:
	return prop.art if prop != null else art


## The infection ([InfectionPick]) it shows where the room would give it [param by_place].
func infection_or(by_place: int) -> int:
	match parasite:
		Parasite.NONE:
			return InfectionPick.CLEAN
		Parasite.LIGHT:
			return InfectionPick.LIGHT
		Parasite.HEAVY:
			return InfectionPick.HEAVY
	return by_place


## Its look comes from [member prop] or [member art]: nothing of it is kept in the scene.
func _validate_property(property: Dictionary) -> void:
	if property.name in [&"texture", &"pixel_art", &"block_size", &"eyes", &"label_text", &"color", &"glow_proof"]:
		property.usage = PROPERTY_USAGE_NONE


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Pick a Prop or an Art to show."]) if get_art() == null else PackedStringArray()


func _show() -> void:
	if not is_node_ready():
		return
	update_configuration_warnings()
	eyes = false
	var shown: SceneryArt = get_art()
	if not Engine.is_editor_hint():
		SceneryLook.show_on(self, shown)
	elif shown != null:
		pixel_art = true
		block_size = shown.size_metres()
		texture = shown.texture_at(infection_or(InfectionPick.CLEAN))


## Gives [param billboard], which shows [param what], the box at its foot, the light and the glow of that prop.
static func equip(billboard: PlaceholderBillboard, what: CosmeticProp, mode: Node.InternalMode = Node.INTERNAL_MODE_DISABLED) -> void:
	if what.foot.x > 0.0 and what.foot.y > 0.0 and not Engine.is_editor_hint():
		var foot := SolidFoot.new()
		foot.name = "Foot"
		foot.prop = what
		# Never internal: the room looks for it.
		billboard.add_child(foot)
	if what.light_energy > 0.0:
		var light := OmniLight3D.new()
		light.name = "Light"
		light.light_color = what.light_color
		light.light_energy = what.light_energy
		light.omni_range = what.light_range
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		light.position = Vector3(what.light_offset, what.light_height, 0.3)
		light.add_to_group(RoomAssembler.PROP_LIGHT_GROUP, true)
		# Not internal either: the room counts its lights.
		billboard.add_child(light, false, mode if Engine.is_editor_hint() else Node.INTERNAL_MODE_DISABLED)
	if what.glow != null:
		var glow := GlowSprite.new()
		glow.name = "Glow"
		glow.look = what.glow
		glow.height = what.light_height
		glow.position.x = what.light_offset
		billboard.add_child(glow, false, mode)
