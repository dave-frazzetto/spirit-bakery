shader_type canvas_item;
render_mode blend_add;
// The glow round a revealed card, in whole drawn pixels and three hard steps. It takes the same parameters as
// core/ui/juice/edge_glow.gdshader (the rect sits `margin` px inside this node), so GlowFx drives it.

uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform float intensity = 1.0;
uniform float margin = 26.0;
uniform vec2 size_px = vec2(300.0, 760.0);
uniform float pulse_speed = 3.0;

const float PIXEL = 4.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = (floor((at - size_px * 0.5) / PIXEL) + 0.5) * PIXEL + size_px * 0.5;
	vec2 d = max(vec2(margin) - p, p - (size_px - vec2(margin)));
	// The pulse moves the edges of the steps, a whole pixel at a time.
	float reach = margin * (0.62 + 0.14 * sin(TIME * pulse_speed));
	float edge = (length(max(d, 0.0)) + min(max(d.x, d.y), 0.0)) / reach;
	if (edge < -0.2 || edge > 1.0) {
		discard;
	}
	float strength = edge < 0.3 ? 0.6 : edge < 0.62 ? 0.32 : 0.14;
	COLOR = vec4(glow_color.rgb, glow_color.a * strength * intensity);
}
