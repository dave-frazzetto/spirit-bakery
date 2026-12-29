// What lies round the boss room's platform: the pale fog, and the dark abyss closing in round the boss ([BossGloom]).
// Drawn on the inside of a big sphere, behind everything. Each sight line is taken to the ground it would meet below the
// floor, but never farther north than the dark's far side: there the height counts as distance too, so a low fight camera
// sees the dark stand round the boss, with a torn upper border.
shader_type spatial;
render_mode cull_front, unshaded, fog_disabled, shadows_disabled;

#include "res://features/dungeon/world/gloom.gdshaderinc"

uniform vec4 pale_color : source_color = vec4(0.77, 0.72, 0.64, 1.0);
uniform vec4 dark_color : source_color = vec4(0.08, 0.06, 0.12, 1.0);
// The height the sight lines are taken to, and how far beyond the boss they stop.
uniform float depth = -3.0;
uniform float beyond = 7.0;
// How far the dark's upper border is torn, in metres.
uniform float torn = 7.0;

varying vec3 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = world_at - CAMERA_POSITION_WORLD;
	float ground = ray.y < -0.001 ? (depth - CAMERA_POSITION_WORLD.y) / ray.y : 1.0e6;
	float behind = ray.z < -0.001 ? (gloom_centre.y - beyond - CAMERA_POSITION_WORLD.z) / ray.z : 1.0e6;
	float far = min(ground, max(behind, 0.0));
	float level = 0.0;
	if (far < 1.0e5) {
		vec3 point = CAMERA_POSITION_WORLD + ray * far;
		if (behind < ground && gloom_radius > 0.0) {
			// Against the sky: no round dome, a shape torn in two sizes, higher here and lower there.
			float aside = point.x - gloom_centre.x;
			float up = max(point.y - depth, 0.0);
			vec2 at = vec2(aside, up);
			float tear = (gloom_noise(at * 0.28) - 0.5) + (gloom_noise(at * 0.9) - 0.5) * 0.45;
			float away = length(vec2(length(vec2(aside, up * 1.7)), beyond)) + tear * torn * smoothstep(0.0, 3.0, up);
			level = clamp(ceil((gloom_radius - away) / gloom_band), 0.0, gloom_steps) / gloom_steps;
		} else {
			level = gloom_level(point.xz);
		}
	}
	ALBEDO = mix(pale_color.rgb, dark_color.rgb, level);
}
