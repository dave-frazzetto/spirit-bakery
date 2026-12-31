// What lies round the boss room's platform: the pale fog, and the dark abyss closing in round the boss ([BossGloom]).
// Drawn on the inside of a big sphere, behind everything. Each sight line is taken to the ground it would meet below the
// floor, but never farther north than the dark's far side: there the height counts as distance too, so a low fight camera
// sees the dark stand round the boss, with a torn upper border.
shader_type spatial;
render_mode cull_front, unshaded, fog_disabled, shadows_disabled;

#include "res://features/dungeon/world/gloom.gdshaderinc"

uniform vec4 pale_color : source_color = vec4(0.77, 0.72, 0.64, 1.0);
uniform vec4 dark_color : source_color = vec4(0.08, 0.06, 0.12, 1.0);

varying vec3 world_at;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mix(pale_color.rgb, dark_color.rgb, gloom_void_level(CAMERA_POSITION_WORLD, world_at - CAMERA_POSITION_WORLD));
}
