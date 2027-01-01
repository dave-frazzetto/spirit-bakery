// The cave's rock (cliffs under the floor, spires, far walls), from world coordinates: vertical strata and cracks,
// lighter near the floor's level and sinking to the abyss colour with depth, so the pit has no visible bottom.
// With haze 1 CaveBackdrop uses cave_rock_flat.gdshader instead.
shader_type spatial;
render_mode cull_back;
#include "res://features/dungeon/world/cave_rock.gdshaderinc"

uniform vec4 rim_color : source_color = vec4(0.45, 0.14, 0.30, 1.0);
// Glow of the rim light on faces turned toward the viewer's side.
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;
// 0 = the lit rock as above; 1 = a flat shape in a bright fog: unlit, rock_color sinking to deep_color with depth.
uniform float haze : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float strata = rock_strata();
	float streak = value_noise(vec2((world_pos.x - world_pos.z) * 4.0, world_pos.y * 0.6));
	float crack = smoothstep(0.78, 0.9, streak);
	vec3 col = rock_color.rgb * (0.7 + 0.5 * strata) * (1.0 - crack * 0.6);
	float depth = rock_depth();
	col = mix(col, deep_color.rgb, smoothstep(0.0, 1.0, depth));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float gloom = gloom_level(world_pos.xz);
	if (rock_is_gone(gloom, length(VERTEX), CAMERA_POSITION_WORLD)) {
		discard;
	}
	gloom *= 0.85;
	ALBEDO = mix(col * (1.0 - haze), vec3(0.0), gloom);
	EMISSION = mix(mix(rim_color.rgb * rim * rim_strength * (1.0 - depth), rock_flat(strata, depth), haze),
			gloom_color.rgb, gloom);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1 * (1.0 - haze);
}
