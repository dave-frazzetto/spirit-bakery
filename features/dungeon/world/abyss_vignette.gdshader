// The dark edge of the dungeon's view: a soft oval that darkens and tints the screen's corners.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.03, 0.01, 0.06, 1.0);
// How dark the corners get (0 = no vignette).
uniform float strength : hint_range(0.0, 1.0) = 0.6;
// Where the darkening starts (0 = centre, 1 = the screen's edge).
uniform float inner : hint_range(0.0, 1.5) = 0.55;
uniform float outer : hint_range(0.1, 2.0) = 1.25;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.x *= 0.85;
	float d = length(p);
	float a = smoothstep(inner, outer, d) * strength;
	COLOR = vec4(tint.rgb, a);
}
