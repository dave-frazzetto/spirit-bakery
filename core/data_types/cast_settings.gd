class_name CastSettings
extends Resource
## How Obi casts the witch's cards (playtest 13/12: card play animations come from Obi). Obi's body language (bob,
## spin, rise), the Defense ward and the sequence-length escalation. The card itself flies as a [CardFlightLayer]
## flight ([CardFlightSettings]), which replaced the star bolt and the sparkle spiral.
## Edit `data/combat/cast_settings.tres`. Read by [WorldCombatStage] (3D, metres) and the Combat Test's 2D cast
## (pixels). Tiers follow the sequence VFX: 0 none, 1 glow, 2 fire, 3 fireworks.

const DEFAULT_PATH := "res://data/combat/cast_settings.tres"

@export_group("Timing")
## Seconds one cast lasts at speed 1 (divided by the playback speed).
@export_range(0.05, 2.0, 0.01) var duration: float = 0.3

@export_group("Attack")
## Obi bobs this far (metres) towards the target and back.
@export_range(0.0, 1.5, 0.01) var bob_distance: float = 0.4

@export_group("Defense")
## The ring around the witch in the world, a [PixelStrip]: frame k of n is k + 1 n-ths as wide as its square, so the ring
## grows from frame to frame. Empty: no ring.
@export var ward_strip: Texture2D
## The sparks that rise from the ring in the world, a [PixelStrip].
@export var ward_spark_strip: Texture2D
## Colour of the Combat Test's ward.
@export var ward_color: Color = Color(0.5, 0.8, 1.0)
## Final radius of the rune ward ring around the witch, metres.
@export_range(0.2, 3.0, 0.05) var ward_radius: float = 1.0
@export_range(0, 30) var ward_particles: int = 16

@export_group("Utility")
## How far (metres) Obi rises.
@export_range(0.0, 1.0, 0.01) var rise_height: float = 0.3

@export_group("Tiers")
## Glow at Obi per tier in the world (none, glow, fire, fireworks), each drawn at its true size (32 px per metre).
@export var tier_glow_textures: Array[Texture2D] = []
## The flames (tier 2 and up) in the world, a [PixelStrip].
@export var flame_strip: Texture2D
## The firework sparks (tier 3) in the world, one [PixelStrip] per colour; each cast picks one.
@export var firework_strips: Array[Texture2D] = []
## Glow colour per tier in the Combat Test.
@export var tier_colors: Array[Color] = [
	Color(0.85, 0.9, 1.0), Color(1.0, 0.82, 0.4), Color(1.0, 0.5, 0.15), Color(1.0, 0.4, 0.85)]
## Glow size per tier in the Combat Test, metres.
@export var tier_glow_sizes: Array[float] = [0.9, 1.2, 1.5, 1.8]
## Ward size multiplier per tier.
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


## The drawing of the glow in the world; null when none is set.
func tier_glow(tier: int) -> Texture2D:
	return tier_glow_textures[clampi(tier, 0, tier_glow_textures.size() - 1)] if not tier_glow_textures.is_empty() else null


func tier_scale(tier: int) -> float:
	return tier_scales[clampi(tier, 0, tier_scales.size() - 1)] if not tier_scales.is_empty() else 1.0


## The Combat Test's ward: a soft ring with a transparent centre.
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
