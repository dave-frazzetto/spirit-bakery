class_name GatherKindFx
extends Resource
## How one kind of gathering spot (bush, tree, barrel) reacts to a press: Obi's move, the spot's shake, its
## particles and its sound. Part of [GatherFxSettings] (`data/dungeon/gather_fx_settings.tres`).
## Timeline of a press: Obi moves at once; the spot starts shaking [member impact_seconds] later (the bolt lands, or
## Obi stomps); its poof and vanish end at [member grant_seconds], when the ingredients are granted and fly to the bag.

enum ObiMove {
	## Obi hops where he stands and shoots a small bolt at the spot.
	HOP_BOLT,
	## Obi rises where he stands and shoots a bigger bolt.
	RISE_BOLT,
	## Obi hops over to the spot, stomps, and hops back to the witch.
	HOP_STOMP,
}

@export_group("Obi")
@export var obi_move: ObiMove = ObiMove.HOP_BOLT
## Metres Obi hops up or rises (the stomp's little jump for [constant HOP_STOMP]).
@export_range(0.0, 2.0, 0.01) var obi_lift: float = 0.35
## Seconds of Obi's hop or rise; for [constant HOP_STOMP] the seconds of each hop (there and back).
@export_range(0.05, 2.0, 0.01) var obi_seconds: float = 0.3
## Metres from the spot where Obi lands to stomp ([constant HOP_STOMP]).
@export_range(0.3, 3.0, 0.05) var stomp_distance: float = 0.9
## Seconds Obi stays at the spot before hopping back ([constant HOP_STOMP]).
@export_range(0.0, 2.0, 0.01) var stomp_seconds: float = 0.2
## Metres across the bolt's glow (bolt moves only).
@export_range(0.05, 1.5, 0.01) var bolt_size: float = 0.28
@export var bolt_color: Color = Color(0.75, 0.6, 1.0)
## Metres the bolt's path bulges upward.
@export_range(0.0, 3.0, 0.05) var bolt_arc: float = 0.5
## Obi's sound (the bolt, or the hop).
@export var obi_sound: AudioStream
@export_range(-40.0, 12.0, 0.5) var obi_volume_db: float = -8.0

@export_group("Timing")
## Seconds from the press to the spot's first shake (the bolt's flight, or Obi's hop over).
@export_range(0.0, 2.0, 0.01) var impact_seconds: float = 0.2
## Seconds from the press to the grant: the end of the reaction (shake, poof, vanish).
@export_range(0.1, 3.0, 0.01) var grant_seconds: float = 0.7
## Seconds of the shrink at the end of the reaction (the last press only; it ends at [member grant_seconds]).
@export_range(0.02, 1.0, 0.01) var vanish_seconds: float = 0.15

@export_group("Shake")
## Metres the spot slides side to side at the first swing (it decays).
@export_range(0.0, 0.5, 0.005) var shake_offset: float = 0.08
## Degrees the spot tilts at the first swing (it decays).
@export_range(0.0, 30.0, 0.5) var shake_tilt_degrees: float = 6.0
## Swings of the shake.
@export_range(1, 16) var shake_swings: int = 6

@export_group("Particles")
## Particles of the reaction (leaves, falling leaves, wood chips), tinted toward the yielded ingredient's colour.
@export_range(0, 30) var particles: int = 12
@export_range(0.1, 3.0, 0.05) var particle_seconds: float = 0.6
## Metres per second, lowest and highest.
@export var particle_speed: Vector2 = Vector2(1.0, 2.2)
@export var particle_gravity: Vector3 = Vector3(0, -4.0, 0)
## Degrees around straight up the particles spread in (180: every direction).
@export_range(0.0, 180.0, 1.0) var particle_spread: float = 70.0
## Metres across one particle.
@export_range(0.02, 0.5, 0.01) var particle_size: float = 0.12
## Share of the spot's height they start from (1: its top, for falling leaves).
@export_range(0.0, 1.2, 0.05) var particle_height: float = 0.5
## Half extents (metres) of the box they start in (a tree's crown is wide).
@export var particle_box: Vector3 = Vector3(0.3, 0.2, 0.1)
## The particles' own colour; [member tint_weight] mixes the ingredient's placeholder colour into it.
@export var particle_color: Color = Color(0.35, 0.7, 0.3)
@export_range(0.0, 1.0, 0.05) var tint_weight: float = 0.4

@export_group("Sound")
## The spot's sound, at the first shake.
@export var sound: AudioStream
@export_range(-40.0, 12.0, 0.5) var volume_db: float = -6.0
@export_range(0.25, 4.0, 0.01) var pitch: float = 1.0
## Random pitch change, up or down, per press.
@export_range(0.0, 0.5, 0.01) var pitch_jitter: float = 0.08


## Seconds from the press to the start of the vanish.
func vanish_start() -> float:
	return maxf(grant_seconds - vanish_seconds, impact_seconds)
