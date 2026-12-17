shader_type canvas_item;
// The fog inside the crystal ball (PRD level-up-crystal-ball-reveal), on a square quad, cut to the ball's circle:
// two layers of noise that drift across each other. LevelReveal tweens `thickness` (1 = the ball is full, 0 = gone)
// and moves `drift` itself, so the fog stands still under the pause menu (TIME would not).

uniform sampler2D noise : repeat_enable, filter_linear;
uniform float thickness : hint_range(0.0, 1.0) = 1.0;
uniform float drift = 0.0;
uniform vec4 dark : source_color = vec4(0.2, 0.15, 0.38, 1.0);
uniform vec4 light : source_color = vec4(0.78, 0.74, 0.95, 1.0);
// Width of the fog's torn edge while it clears.
uniform float softness : hint_range(0.01, 1.0) = 0.35;
// Where the fog ends: the rest of the radius is the clear glass wall.
uniform float shell : hint_range(0.5, 1.0) = 0.938;

void fragment() {
	float fade = COLOR.a;
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// The middle of the ball bulges towards the viewer.
	vec2 uv = p * (0.55 + 0.25 * r * r);
	float a = texture(noise, uv * 0.8 + vec2(drift * 0.021, drift * 0.008)).r;
	float b = texture(noise, uv * 1.7 + vec2(-drift * 0.017, drift * 0.026) + a * 0.12).r;
	float n = clamp(a * 0.6 + b * 0.4, 0.0, 1.0);
	// It clears from the middle out: the edge of the ball stays foggy longest.
	float level = thickness * (1.0 + 2.0 * softness) - softness + (r - 0.5) * 0.25 * (1.0 - abs(thickness * 2.0 - 1.0));
	float amount = smoothstep(-softness, softness, level - (1.0 - n));
	amount = mix(amount, 1.0, smoothstep(0.85, 1.0, thickness)) * smoothstep(0.0, 0.06, thickness);
	vec3 colour = mix(dark.rgb, light.rgb, smoothstep(0.25, 0.8, n));
	COLOR = vec4(colour, amount * fade * (1.0 - smoothstep(shell - 0.006, shell, r)));
}
