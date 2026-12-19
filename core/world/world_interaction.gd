class_name WorldInteraction
extends RefCounted
## What the witch can do (or read) where she stands in a walkable room (the shop front, the bakery): a floating prompt
## hung at [member at], the touch interact button's [member verb] and the [member action] the interact key runs.
## A reading has no verb and no action: only its text shows. The room collects the ones in reach and uses the nearest.

## The touch interact button's words ("" for a reading: no button).
var verb: String = ""
## The floating prompt's text.
var text: String = ""
## What the interact action does (invalid for a reading).
var action: Callable
## Where the prompt hangs, in world space.
var at: Vector3
## Ground distance from the witch (the nearest option wins).
var distance: float = INF


static func make(verb_text: String, prompt: String, do: Callable, where: Vector3, ground_distance: float) \
		-> WorldInteraction:
	var option := WorldInteraction.new()
	option.verb = verb_text
	option.text = prompt
	option.action = do
	option.at = where
	option.distance = ground_distance
	return option
