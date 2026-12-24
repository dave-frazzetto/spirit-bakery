class_name CombatSfxSet
extends Resource
## The combat ability sounds and how they are played (designer data: `data/combat/combat_sfx.tres`).
## Placeholder WAVs come from `tools/sfx/generate_combat_sfx.py`; drop in real sounds any time.

## Attack cards and enemy attacks / debuffs.
@export var attack: AudioStream
## Defense cards and enemy defend actions (block).
@export var block: AudioStream
## Utility cards and enemy buffs / heals.
@export var utility: AudioStream
## The Moonlight meter locks a spender's payment: a dull clunk (none = silent).
@export var lock: AudioStream
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db: float = -4.0
## Random pitch spread per play (0.05 = +-5%), so repeats do not sound robotic.
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.05
## Pitch rise per position in the sequence replay, in semitones: long sequences climb like a cascade.
@export_range(0.0, 4.0, 0.25) var semitones_per_step: float = 1.0
## The rise stops after this many steps.
@export_range(0, 24) var max_pitch_steps: int = 8
