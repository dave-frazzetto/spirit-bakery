// The cave's rock (cliffs under the floor, spires, far walls), from world coordinates: vertical strata and cracks,
// lighter near the floor's level and sinking to the abyss colour with depth, so the pit has no visible bottom.
shader_type spatial;
render_mode cull_back;

uniform vec4 rock_color : source_color = vec4(0.20, 0.16, 0.26, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.02, 0.06, 1.0);
uniform vec4 rim_color : source_color = vec4(0.45, 0.14, 0.30, 1.0);
// World height where the rock is lightest (the floor's level) and how far down it fades to deep_color.
uniform float top_height = 0.0;
uniform float fade_depth : hint_range(0.5, 60.0) = 9.0;
// Glow of the rim light on faces turned toward the viewer's side.
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;

varying vec3 world_pos;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 15731.7431);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), u.x),
			mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float strata = value_noise(vec2((world_pos.x + world_pos.z) * 1.3, world_pos.y * 5.0));
	float streak = value_noise(vec2((world_pos.x - world_pos.z) * 4.0, world_pos.y * 0.6));
	float crack = smoothstep(0.78, 0.9, streak);
	vec3 col = rock_color.rgb * (0.7 + 0.5 * strata) * (1.0 - crack * 0.6);
	float depth = clamp((top_height - world_pos.y) / fade_depth, 0.0, 1.0);
	col = mix(col, deep_color.rgb, smoothstep(0.0, 1.0, depth));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col;
	EMISSION = rim_color.rgb * rim * rim_strength * (1.0 - depth);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
