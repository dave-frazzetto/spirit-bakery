class_name CastSettings
extends Resource
## How Obi casts the witch's cards (playtest 13/12: card play animations come from Obi). Durations, colours and
## sizes of the three spells (Attack bolt, Defense ward, Utility sparkles) and of the sequence-length escalation.
## Edit `data/combat/cast_settings.tres`. Read by [WorldCombatStage] (3D, metres) and the Combat Test's 2D cast
## (pixels). Tiers follow the sequence VFX: 0 none, 1 glow, 2 fire, 3 fireworks.

const DEFAULT_PATH := "res://data/combat/cast_settings.tres"

@export_group("Timing")
## Seconds one cast lasts at speed 1 (divided by the playback speed).
@export_range(0.05, 2.0, 0.01) var duration: float = 0.3

@export_group("Attack")
## Colour of the star bolt.
@export var bolt_color: Color = Color(1.0, 0.86, 0.45)
## Bolt size in metres (3D); the Combat Test multiplies by [member pixels_per_metre].
@export_range(0.05, 1.0, 0.01) var bolt_size: float = 0.3
## When the bolt leaves Obi and how long it flies, as fractions of [member duration]. The hit lands with the
## damage event, so keep launch + travel short.
@export_range(0.0, 1.0, 0.01) var bolt_launch: float = 0.1
@export_range(0.05, 1.0, 0.01) var bolt_travel: float = 0.3
## Obi bobs this far (metres) towards the target and back.
@export_range(0.0, 1.5, 0.01) var bob_distance: float = 0.4
## Particles of the impact flash (per bolt).
@export_range(0, 30) var impact_particles: int = 10

@export_group("Defense")
@export var ward_color: Color = Color(0.5, 0.8, 1.0)
## Final radius of the rune ward ring around the witch, metres.
@export_range(0.2, 3.0, 0.05) var ward_radius: float = 1.0
@export_range(0, 30) var ward_particles: int = 16

@export_group("Utility")
@export var sparkle_color: Color = Color(0.8, 0.62, 1.0)
## How far (metres) Obi rises.
@export_range(0.0, 1.0, 0.01) var rise_height: float = 0.3
@export_range(0, 30) var sparkle_particles: int = 24
## How high the sparkles spiral, metres.
@export_range(0.2, 3.0, 0.05) var sparkle_height: float = 1.4

@export_group("Tiers")
## Glow colour behind Obi per tier (none, glow, fire, fireworks).
@export var tier_colors: Array[Color] = [
	Color(0.85, 0.9, 1.0), Color(1.0, 0.82, 0.4), Color(1.0, 0.5, 0.15), Color(1.0, 0.4, 0.85)]
## Glow size per tier, metres.
@export var tier_glow_sizes: Array[float] = [0.9, 1.2, 1.5, 1.8]
## Bolt / ward / sparkle size multiplier per tier.
@export var tier_scales: Array[float] = [1.0, 1.15, 1.3, 1.5]
## Flame particles (tier 2 and up) and firework spark particles (tier 3) per cast.
@export_range(0, 30) var fire_particles: int = 18
@export_range(0, 30) var firework_particles: int = 28

@export_group("Combat Test (2D)")
## Pixels per metre when the cast is drawn on the standalone battlefield.
@export_range(10.0, 400.0, 1.0) var pixels_per_metre: float = 110.0

static var _ring: GradientTexture2D


static func load_default() -> CastSettings:
	var loaded: CastSettings = load(DEFAULT_PATH) as CastSettings
	return loaded if loaded != null else CastSettings.new()


func tier_color(tier: int) -> Color:
	return tier_colors[clampi(tier, 0, tier_colors.size() - 1)] if not tier_colors.is_empty() else Color.WHITE


func tier_glow_size(tier: int) -> float:
	return tier_glow_sizes[clampi(tier, 0, tier_glow_sizes.size() - 1)] if not tier_glow_sizes.is_empty() else 1.0


func tier_scale(tier: int) -> float:
	return tier_scales[clampi(tier, 0, tier_scales.size() - 1)] if not tier_scales.is_empty() else 1.0


## The spell colour of a [enum CardData.Kind].
func kind_color(kind: int) -> Color:
	if kind == CardData.Kind.DEFENSE:
		return ward_color
	if kind == CardData.Kind.UTILITY:
		return sparkle_color
	return bolt_color


## A soft ring (transparent centre) shared by the 2D and 3D ward.
static func ring_texture() -> GradientTexture2D:
	if _ring == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.62, 0.84, 0.94, 1.0])
		gradient.colors = PackedColorArray([
			Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
		_ring = GradientTexture2D.new()
		_ring.gradient = gradient
		_ring.width = 128
		_ring.height = 128
		_ring.fill = GradientTexture2D.FILL_RADIAL
		_ring.fill_from = Vector2(0.5, 0.5)
		_ring.fill_to = Vector2(1.0, 0.5)
	return _ring
