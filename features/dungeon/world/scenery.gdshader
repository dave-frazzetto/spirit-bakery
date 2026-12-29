shader_type spatial;
render_mode cull_back, unshaded;
// Marks its pixels like glow_shield.gdshader: a gate's own glow shines round it and never washes it out.
stencil_mode write, compare_always, 1;

#include "res://features/dungeon/world/gloom.gdshaderinc"
uniform vec3 gloom_tint = vec3(1.0);
// A flat pixel art drawing of the dungeon's scenery, unlit: its own colours times `brightness`, whatever the room's
// light. It only gets darker (towards the pit's colour) with height and distance, never blurred. Per instance
// (MultiMesh custom data): x = how far behind the edge (0..1), y = hidden amount (0..1, a dithered fade). All 0 on a
// mesh. `fade` is the same dithered fade for the whole material (1 = as drawn, 0 = gone; a FightFader sets it).

uniform sampler2D art : source_color, filter_nearest, repeat_disable;
uniform vec4 void_color : source_color = vec4(0.035, 0.02, 0.06, 1.0);
uniform float top_darken = 0.0;
uniform float darken_height = 2.75;
uniform float far_darken = 0.0;
// The biome's and the room's brightness of the walls and gates (SceneryLook.set_brightness).
uniform float brightness = 1.0;
uniform float fade = 1.0;

const int BAYER[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);

varying float v_height;
varying vec2 v_world;
varying vec2 v_custom;

void vertex() {
	v_height = VERTEX.y;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	v_custom = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec4 tex = texture(art, UV);
	if (tex.a < 0.5) {
		discard;
	}
	int cell = (int(FRAGCOORD.x) % 4) + (int(FRAGCOORD.y) % 4) * 4;
	float threshold = (float(BAYER[cell]) + 0.5) / 16.0;
	if (v_custom.y > threshold || fade < threshold) {
		discard;
	}
	float dark = clamp(clamp(v_height / darken_height, 0.0, 1.0) * top_darken + v_custom.x * far_darken, 0.0, 1.0);
	ALBEDO = mix(tex.rgb, void_color.rgb, dark) * brightness * mix(vec3(1.0), gloom_tint, gloom_level(v_world));
}
