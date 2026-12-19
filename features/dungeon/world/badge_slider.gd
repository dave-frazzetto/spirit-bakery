class_name BadgeSlider
extends RefCounted
## Keeps the eased badge offsets between frames (SDD 9, D8). Each frame the stage hands in the raw anchors;
## [BadgeSlide] decides where overlapping badges should go and this class eases the shown offsets towards
## those targets. Owned by the stage, so the combat scene never knows about it.

var _offsets: Dictionary[int, Vector2] = {}
var _targets: Dictionary[int, Vector2] = {}


## Final anchors (raw plus eased offset) per item id. [param delta] 0 or less moves nothing (a peek);
## [param snap] jumps straight to the targets (first placement, instant play).
func update(items: Array[BadgeSlide.Item], bounds: Rect2, gap: Vector2, max_shift: float, rate: float, delta: float, snap: bool = false,
		solids: Array[BadgeSlide.Solid] = []) -> Dictionary[int, Vector2]:
	var targets: Dictionary[int, Vector2] = BadgeSlide.resolve(items, bounds, gap, max_shift, _targets, _offsets, solids)
	var anchors: Dictionary[int, Vector2] = {}
	for item: BadgeSlide.Item in items:
		if not targets.has(item.id):
			anchors[item.id] = item.anchor
			continue
		var target: Vector2 = targets[item.id]
		var current: Vector2 = _offsets.get(item.id, Vector2.ZERO)
		var next: Vector2 = target if snap else BadgeSlide.ease_offset(current, target, delta, rate)
		_offsets[item.id] = next
		_targets[item.id] = target
		anchors[item.id] = item.anchor + next
	return anchors


func offset_of(id: int) -> Vector2:
	return _offsets.get(id, Vector2.ZERO)


func forget(id: int) -> void:
	_offsets.erase(id)
	_targets.erase(id)


func clear() -> void:
	_offsets.clear()
	_targets.clear()
