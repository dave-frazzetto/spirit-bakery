extends "res://tools/art/scenery/scenery_builder.gd"
## The sunken forest's scenery (rooms 1-3): roots, thorns, dead wood.
##   $GODOT --headless --path . -s tools/art/scenery/forest.gd -- <folder> [part of a name]


func _draw_all() -> void:
	piece("walls/forest_low_wall_1", Vector2i(52, 34), _low_wall_1)


## Two humps of one thick root, three thorns behind it and the ends of thinner roots under it.
func _low_wall_1(c: Canvas) -> void:
	c.form(c.thorn(Vector2(12.5, 24), Vector2(8, 7), 8.0, 0.5), "Earth", 1, 3)
	c.form(c.thorn(Vector2(28, 28), Vector2(33, 1.5), 11.0, -1.0), "Earth", 2, 5)
	c.form(c.thorn(Vector2(43, 26), Vector2(47.5, 11), 7.0, -0.5), "Earth", 1, 3)
	c.form(c.limb([Vector2(17, 24), Vector2(16, 34)], [3.0, 3.5]), "Earth", 1, 3, -1)
	c.form(c.limb([Vector2(36, 24), Vector2(39, 34)], [3.0, 3.5]), "Earth", 1, 3, -1)
	c.form(c.limb([Vector2(3.5, 36), Vector2(8.5, 26), Vector2(16, 20.5), Vector2(26, 26.5), Vector2(36, 19.5),
			Vector2(43.5, 26), Vector2(48.5, 36)], [4.0, 4.6, 4.8, 4.6, 5.0, 4.6, 4.0]), "Earth", 2, 3)
