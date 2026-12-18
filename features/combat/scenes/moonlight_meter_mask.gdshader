shader_type canvas_item;
// Shows only what lies below edge_y (a canvas position): the Moonlight meter's reveal grows by lowering this edge.
uniform float edge_y = 0.0;
varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	if (world_y < edge_y) {
		discard;
	}
}
