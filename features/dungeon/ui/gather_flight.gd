class_name GatherFlight
extends Control
## The gathered ingredients, shown: when a press is granted its ingredient icons ([ItemIcon]) pop out of the spot's
## screen position and fly in arcs into the HUD's bag. Every icon that lands emits [signal icon_landed] with the units
## it carries (the HUD counts them in, [method DungeonHud.land_ingredients]) and plays the bag's sound. Presents only:
## the ingredients are already in [GameState]. Tunables in [GatherFxSettings].

## One icon reached the bag carrying [param units] ingredient units.
signal icon_landed(units: int)

const ITEM_ICON: PackedScene = preload("res://core/ui/item_icon.tscn")

var settings: GatherFxSettings

var _in_flight: int = 0
var _player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if settings == null:
		settings = GatherFxSettings.load_default()
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	_player.bus = settings.bus if AudioServer.get_bus_index(settings.bus) >= 0 else &"Master"
	_player.max_polyphony = 4
	add_child(_player)


func is_flying() -> bool:
	return _in_flight > 0


## Flies [param items] (ingredient id -> count) from [param from] to [param target] (screen positions);
## [param lookup] maps an ingredient id to its [IngredientData] for the icon. With [param instant] every icon lands at
## once, silently.
func fly(items: Dictionary[StringName, int], lookup: Dictionary[StringName, IngredientData], from: Vector2,
		target: Vector2, instant: bool = false) -> void:
	var index: int = 0
	for id: StringName in items:
		var units: int = items[id]
		if units <= 0:
			continue
		var icons: int = clampi(units, 1, settings.flight_icons_per_ingredient)
		for i: int in icons:
			var share: int = units / icons + (1 if i < units % icons else 0)
			if instant or lookup.get(id) == null:
				icon_landed.emit(share)
				continue
			_launch(lookup[id], from, target, index * settings.flight_stagger, share)
			index += 1


func _launch(ingredient: IngredientData, from: Vector2, target: Vector2, delay: float, units: int) -> void:
	var icon: ItemIcon = ITEM_ICON.instantiate() as ItemIcon
	icon.icon_size = ItemIcon.IconSize.MEDIUM
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	icon.set_item(ingredient)
	var edge: float = ItemIcon.EDGES[ItemIcon.IconSize.MEDIUM]
	icon.size = Vector2(edge, edge)
	icon.pivot_offset = icon.size * 0.5
	icon.position = from - icon.size * 0.5
	icon.scale = Vector2.ZERO
	_in_flight += 1
	var scatter: Vector2 = from + Vector2.from_angle(_rng.randf_range(-PI * 0.9, -PI * 0.1)) * settings.flight_pop
	var tween: Tween = icon.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.set_parallel(true)
	tween.tween_property(icon, ^"scale", Vector2.ONE * 1.3, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(icon, ^"position", scatter - icon.size * 0.5, 0.16).set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	tween.tween_method(_fly_step.bind(icon, scatter, target), 0.0, 1.0, settings.flight_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(_land.bind(icon, units))


func _fly_step(t: float, icon: ItemIcon, from: Vector2, to: Vector2) -> void:
	var control: Vector2 = (from + to) * 0.5 + Vector2(0, -settings.flight_arc)
	var p: Vector2 = from.lerp(control, t).lerp(control.lerp(to, t), t)
	icon.position = p - icon.size * 0.5
	icon.scale = Vector2.ONE * lerpf(1.3, 0.6, t)


func _land(icon: ItemIcon, units: int) -> void:
	icon.queue_free()
	_in_flight -= 1
	if settings.land_sound != null:
		_player.stream = settings.land_sound
		_player.volume_db = settings.land_volume_db
		_player.pitch_scale = 1.0 + _rng.randf_range(-0.06, 0.06)
		_player.play()
	icon_landed.emit(units)
