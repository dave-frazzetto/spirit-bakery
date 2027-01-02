shader_type canvas_item;
render_mode blend_add;
// A ring of light in whole drawn pixels, a bright band between two faint ones; RevealRing opens it.

uniform vec4 ring_color : source_color = vec4(1.0);
// Outer radius in drawn pixels.
uniform float radius = 10.0;
uniform vec2 centre = vec2(0.0);

const float PIXEL = 4.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float inside = radius - length(floor((at - centre) / PIXEL) + 0.5);
	float band = max(2.0, floor(radius * 0.06));
	if (inside < 0.0 || inside > band * 3.0) {
		discard;
	}
	COLOR = vec4(ring_color.rgb, ring_color.a * COLOR.a * (inside >= band && inside <= band * 2.0 ? 0.9 : 0.35));
}
