class_name GatherFxSettings
extends Resource
## Tunables of the gathering reactions (ADR gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit): one [GatherKindFx] per kind of spot,
## the poof of the last press, and the flight of the ingredient icons into the HUD's bag. Edit
## `data/dungeon/gather_fx_settings.tres`. The kind of a spot comes from its painted decoration ([method kind_of]).

const DEFAULT_PATH := "res://data/dungeon/gather_fx_settings.tres"

enum Kind { BUSH, TREE, BARREL }

@export var bush: GatherKindFx
@export var tree: GatherKindFx
@export var barrel: GatherKindFx
## The ingredient hidden in the tall grass, picked up by walking onto it: only the particles, the sound and
## [member GatherKindFx.grant_seconds] are used (Obi does nothing).
@export var tall_grass: GatherKindFx

@export_group("Poof")
## Particles of the poof when a spot vanishes (its last press).
@export_range(0, 30) var poof_particles: int = 10
@export_range(0.1, 2.0, 0.05) var poof_seconds: float = 0.45
## The puff, a [PixelStrip] at its true size, played once in its life.
@export var poof_strip: Texture2D

@export_group("Flight to the bag")
## Seconds of one icon's flight from the spot to the bag.
@export_range(0.1, 3.0, 0.01) var flight_seconds: float = 0.6
## Seconds between two icons leaving.
@export_range(0.0, 0.5, 0.01) var flight_stagger: float = 0.08
## Pixels the flight arc bulges above the straight line.
@export_range(0.0, 600.0, 1.0) var flight_arc: float = 180.0
## Pixels the icons pop out from the spot before flying.
@export_range(0.0, 200.0, 1.0) var flight_pop: float = 50.0
## At most this many icons fly for one ingredient (a big count is shared among them).
@export_range(1, 12) var flight_icons_per_ingredient: int = 3
## Sound of one icon landing in the bag.
@export var land_sound: AudioStream
@export_range(-40.0, 12.0, 0.5) var land_volume_db: float = -8.0

@export_group("Audio")
## Voices shared by every gathering sound.
@export_range(1, 16) var voices: int = 6
@export var bus: StringName = &"SFX"

static var _cached: GatherFxSettings


static func load_default() -> GatherFxSettings:
	if _cached == null:
		var loaded: GatherFxSettings = load(DEFAULT_PATH) as GatherFxSettings
		_cached = loaded if loaded != null else GatherFxSettings.new()
	return _cached


## The kind of a spot painted with [param decoration]: a tree, barrel hoops (a barrel), anything else a bush.
static func kind_of(decoration: PlaceholderPainter.Decoration) -> Kind:
	match decoration:
		PlaceholderPainter.Decoration.TREE:
			return Kind.TREE
		PlaceholderPainter.Decoration.BARREL_HOOPS:
			return Kind.BARREL
	return Kind.BUSH


## The reaction of [param kind] (a default one when the file leaves it empty).
func fx_for(kind: Kind) -> GatherKindFx:
	var fx: GatherKindFx = bush
	match kind:
		Kind.TREE:
			fx = tree
		Kind.BARREL:
			fx = barrel
	return fx if fx != null else GatherKindFx.new()
