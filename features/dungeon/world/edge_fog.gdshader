shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://features/dungeon/world/gloom.gdshaderinc"
// The colour of the dark round the boss, which the fog takes there.
uniform vec4 gloom_color : source_color = vec4(0.08, 0.06, 0.12, 1.0);
// The dark fog over a dungeon wall: the pit's colour, solid over the wall and fading out over the floor with a
// drifting ragged edge. Per instance (MultiMesh custom data): x, y = half size of the solid part in metres,
// z, w = its centre measured from the sheet's own centre.

uniform vec4 void_color : source_color = vec4(0.035, 0.02, 0.06, 1.0);
uniform float density = 1.0;
uniform float reach = 1.1;
uniform float wisp_amount = 0.45;
uniform float wisp_metres = 1.6;
uniform float drift_speed = 0.08;

varying vec4 v_custom;
varying vec2 v_world;
varying vec2 v_local;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	v_custom = INSTANCE_CUSTOM;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	v_local = v_world - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz - INSTANCE_CUSTOM.zw;
}

void fragment() {
	vec2 core = v_custom.xy;
	float away = length(max(abs(v_local) - core, 0.0)) / max(reach, 0.001);
	vec2 p = v_world / wisp_metres;
	float n = noise(p + vec2(TIME * drift_speed, 0.0)) * 0.6 + noise(p * 2.3 - vec2(0.0, TIME * drift_speed * 1.7)) * 0.4;
	away += (n - 0.5) * wisp_amount * smoothstep(0.0, 0.3, away);
	float a = 1.0 - smoothstep(0.0, 1.0, away);
	ALBEDO = mix(void_color.rgb, gloom_color.rgb, gloom_level(v_world));
	ALPHA = clamp(a * a * density, 0.0, 1.0);
}
