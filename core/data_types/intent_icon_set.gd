class_name IntentIconSet
extends Resource
## The art of enemy intent icons and trait badges by kind (SDD 6 FR-30). A kind with no texture falls back to the
## placeholder shapes drawn by the combat view, tinted with [member placeholder_colors].
## A status brings its own art ([member StatusEffect.icon]); its id is only the kind of the badge, with [constant BUFF]
## / [constant DEBUFF] as the fallback kind.

const ATTACK: StringName = &"attack"
const BLOCK: StringName = &"block"
const HEAL: StringName = &"heal"
const BUFF: StringName = &"buff"
const DEBUFF: StringName = &"debuff"
const SPORES: StringName = &"spores"
const ADD_CARDS: StringName = &"add_cards"
const WAKE: StringName = &"wake"
const SHIELD: StringName = &"shield"
const ON_DEATH: StringName = &"on_death"
const SPAWN: StringName = &"spawn"
## Not an action: the enemy is stunned and shows this in place of its intent.
const STUNNED: StringName = &"stunned"
const UNKNOWN: StringName = &"unknown"

## Icon texture per kind (attack, block, heal, buff, debuff, spores, add_cards, wake, shield, on_death, spawn, stunned, unknown, or a status id).
## A kind left out (or set to no texture) draws its placeholder shape.
@export var textures: Dictionary[StringName, Texture2D] = {}
## Placeholder tint per kind, used when the kind has no texture.
@export var placeholder_colors: Dictionary[StringName, Color] = {}


## The texture for [param kind], else for [param fallback_kind], else null (draw the placeholder).
func texture_for(kind: StringName, fallback_kind: StringName = &"") -> Texture2D:
	var tex: Texture2D = textures.get(kind) as Texture2D
	if tex == null and fallback_kind != &"":
		tex = textures.get(fallback_kind) as Texture2D
	return tex


## The placeholder colour for [param kind], else for [param fallback_kind], else [param default_color].
func color_for(kind: StringName, fallback_kind: StringName = &"", default_color: Color = Color(0.6, 0.6, 0.6)) -> Color:
	if placeholder_colors.has(kind):
		return placeholder_colors[kind]
	if fallback_kind != &"" and placeholder_colors.has(fallback_kind):
		return placeholder_colors[fallback_kind]
	return default_color
