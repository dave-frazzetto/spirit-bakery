// What the cave's lit rock (cave_rock.gdshader) and its flat one in a bright fog (cave_rock_flat.gdshader) share.
#include "res://features/dungeon/world/gloom.gdshaderinc"

uniform vec4 rock_color : source_color = vec4(0.20, 0.16, 0.26, 1.0);
uniform vec4 deep_color : source_color = vec4(0.03, 0.02, 0.06, 1.0);
// World height where the rock is lightest (the floor's level) and how far down it fades to deep_color.
uniform float top_height = 0.0;
uniform float fade_depth : hint_range(0.5, 60.0) = 9.0;
// The dark round the boss: the rock in it sinks towards this colour, and what the depth fog would pale is gone.
uniform vec4 gloom_color : source_color = vec4(0.08, 0.06, 0.12, 1.0);
// From this far off the camera, rock in the dark is not drawn (metres).
uniform float gloom_sight = 18.0;

varying vec3 world_pos;

// Sin-free hash (no precision loss far from the origin on mobile GPUs).
float hash1(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), u.x),
			mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), u.x), u.y);
}

float rock_strata() {
	return value_noise(vec2((world_pos.x + world_pos.z) * 1.3, world_pos.y * 5.0));
}

// 0 at the top, 1 where it has sunk to deep_color.
float rock_depth() {
	return clamp((top_height - world_pos.y) / fade_depth, 0.0, 1.0);
}

// The flat shape in a bright fog: rock_color sinking to deep_color with depth.
vec3 rock_flat(float strata, float depth) {
	return mix(rock_color.rgb * (0.94 + 0.12 * strata), deep_color.rgb, smoothstep(0.0, 1.0, depth));
}

// Rock far off in the dark, and pale rock outside it, which would stand as hard shapes before it.
bool rock_is_gone(float gloom, float metres_off, vec3 camera) {
	return (gloom > 0.0 && metres_off > gloom_sight) || (gloom_radius > 0.0 && gloom <= 0.0
			&& gloom_void_level(camera, world_pos - camera) > 0.0);
}
