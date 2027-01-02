shader_type spatial;
render_mode cull_back, unshaded;
// The floor's low clusters and tall grass ([ClusterField]): flat drawings that stand still until the witch touches them, then
// their tips sway and bend away from her. Each row of the
// drawing shifts by whole pixels, the higher the farther, so the pixels stay hard. The sheet holds a drawing three times
// side by side (clean, light, heavy infected), each with clear columns at its sides to shift into.
// Per instance (MultiMesh custom data): x = which of the three, y = phase, z = how much it moves (0 = a stone).

uniform sampler2D art : source_color, filter_nearest, repeat_disable;
uniform float fade = 1.0;
uniform float brightness = 1.0;
uniform float sway_pixels = 0.0;
uniform float sway_speed = 1.6;
uniform float push_pixels = 0.0;
uniform float push_radius = 1.0;
uniform vec3 witch_at = vec3(10000.0);
// 0 = she stands, 1 = she walks.
uniform float witch_motion = 0.0;

const int BAYER[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
// The clear columns at each side: the farthest a row can shift (ClusterField.PAD or TALL_PAD).
uniform float pad = 3.0;

varying flat float v_cell;
varying flat float v_shift;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float near = 1.0 - smoothstep(0.0, push_radius, distance(foot.xz, witch_at.xz));
	float wind = sin(TIME * sway_speed + INSTANCE_CUSTOM.y) * sway_pixels * near;
	float away = foot.x < witch_at.x ? -1.0 : 1.0;
	float rustle = sin(TIME * sway_speed * 7.0 + INSTANCE_CUSTOM.y) * 0.4 * witch_motion;
	v_shift = clamp(wind + (away + rustle) * push_pixels * near, -pad, pad) * INSTANCE_CUSTOM.z;
	v_cell = INSTANCE_CUSTOM.x;
}

void fragment() {
	int cell = (int(FRAGCOORD.x) % 4) + (int(FRAGCOORD.y) % 4) * 4;
	if (fade < (float(BAYER[cell]) + 0.5) / 16.0) {
		discard;
	}
	vec2 sheet = vec2(textureSize(art, 0));
	float width = sheet.x / 3.0;
	float row = floor(UV.y * sheet.y);
	float up = 1.0 - (row + 1.0) / sheet.y;
	float x = floor(UV.x * width - floor(v_shift * up + 0.5));
	if (x < 0.0 || x >= width) {
		discard;
	}
	vec4 tex = texture(art, vec2((floor(v_cell + 0.5) * width + x + 0.5) / sheet.x, (row + 0.5) / sheet.y));
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb * brightness;
}
