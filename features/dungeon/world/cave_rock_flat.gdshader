// The cave's rock in a bright fog (AbyssLook.cave_haze 1): what cave_rock.gdshader draws with haze 1, without working out
// the light that adds nothing to it.
shader_type spatial;
render_mode cull_back, unshaded;
#include "res://features/dungeon/world/cave_rock.gdshaderinc"

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float gloom = gloom_level(world_pos.xz);
	if (rock_is_gone(gloom, length(VERTEX), CAMERA_POSITION_WORLD)) {
		discard;
	}
	ALBEDO = mix(rock_flat(rock_strata(), rock_depth()), gloom_color.rgb, gloom * 0.85);
}
