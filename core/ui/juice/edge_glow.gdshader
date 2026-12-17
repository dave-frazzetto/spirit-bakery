shader_type canvas_item;
render_mode blend_add;
// A soft glow hugging the border of a rect that sits `margin` px inside this node (so it spills outside it).

uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform float intensity = 1.0;
uniform float margin = 26.0;
uniform vec2 size_px = vec2(300.0, 760.0);
uniform float pulse_speed = 3.0;
// 1 = the glow reaches nothing before the node's own edge (wide glows would show it as a faint box); 0 = cut there.
uniform float soft_end : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * size_px;
	vec2 d = max(vec2(margin) - p, p - (size_px - vec2(margin)));
	float edge = abs(length(max(d, 0.0)) + min(max(d.x, d.y), 0.0));
	float g = exp(-edge / (margin * 0.4));
	g *= mix(1.0, 1.0 - smoothstep(0.35, 1.0, edge / margin), soft_end);
	float pulse = 0.72 + 0.28 * sin(TIME * pulse_speed);
	COLOR = vec4(glow_color.rgb, glow_color.a * g * intensity * pulse);
}
