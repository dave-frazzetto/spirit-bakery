class_name FightPlan
extends RefCounted
## The result of [method FightFormation.plan]: which formation a fight takes and where everyone stands.
## Ground offsets are Vector2(x, z), relative to [member centre].

var variant: int = FightFormation.Variant.NONE
## Ground centre (x, z) of the formation; [constant Vector2.INF] when [member variant] is NONE.
var centre: Vector2 = Vector2.INF
## One offset per slot (witch, Obi, enemies in encounter order).
var offsets: Array[Vector2] = []
## Factor the spacings were widened by to keep badges apart (1 = not widened).
var spacing_scale: float = 1.0
## Where a mid-fight spawn may stand (depth variants only), preference order, same centring as [member offsets].
var places: Array[Vector2] = []
## z offset (relative to [member centre]) between the front and the back enemy row.
var row_split_z: float = 0.0


## World positions (y = 0) of every slot; empty when nobody moves.
func targets() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if variant == FightFormation.Variant.NONE:
		return out
	for o: Vector2 in offsets:
		out.append(Vector3(centre.x + o.x, 0.0, centre.y + o.y))
	return out


## World positions (y = 0) of the spawn places.
func place_targets() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if variant == FightFormation.Variant.NONE:
		return out
	for o: Vector2 in places:
		out.append(Vector3(centre.x + o.x, 0.0, centre.y + o.y))
	return out


func is_depth() -> bool:
	return variant == FightFormation.Variant.DEPTH or variant == FightFormation.Variant.DEPTH_MIRRORED


## World z of the split between the front and the back row.
func world_row_split_z() -> float:
	return centre.y + row_split_z
