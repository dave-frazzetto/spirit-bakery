// The fog a dungeon room's edges sink into ([EdgeFog]): the void's colour, thickest on the border, thinning out over the
// floor and melting away over the pit, its border pushed in and out by drifting wisps. The same mesh is drawn as several
// layers one above the other, each with wisps of its own, so the fog has depth when the camera moves.
// UV = metres to the nearest fogged border, metres off the floor. Per layer (MultiMesh custom data): x = which one, y = how much less it reaches
// in metres, z = how thick it is.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://features/dungeon/world/gloom.gdshaderinc"

// The colour of the dark round the boss, which the fog takes there.
uniform vec4 gloom_color : source_color = vec4(0.08, 0.06, 0.12, 1.0);
uniform vec4 void_color : source_color = vec4(0.035, 0.02, 0.06, 1.0);
uniform vec4 wisp_color : source_color = vec4(0.13, 0.1, 0.22, 1.0);
uniform float wisp_light = 0.5;
// Metres it is solid, metres it then fades: over the floor and over the pit; and how far off the floor the second holds.
uniform vec2 floor_reach = vec2(0.4, 1.3);
uniform vec2 pit_reach = vec2(0.8, 3.2);
uniform float turn = 1.5;
uniform float wisp_amount = 0.9;
uniform float wisp_metres = 3.0;
uniform float drift_speed = 0.18;
uniform sampler2D noise : repeat_enable, filter_linear;

// One repeat of the noise is this many wisps wide.
const float WISPS = 4.0;

varying vec3 v_layer;
varying vec2 v_world;

void vertex() {
	v_layer = INSTANCE_CUSTOM.xyz;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 reach = mix(floor_reach, pit_reach, smoothstep(0.0, turn, UV.y));
	float away = (UV.x + v_layer.y - reach.x) / reach.y;
	// Farther out than the thickest wisp brings the fog.
	if (away - 0.5 * wisp_amount >= 1.0) {
		discard;
	}
	// In the art's pixels, 32 to a metre.
	vec2 at = (floor(v_world * 32.0) + 0.5) / 32.0 / (wisp_metres * WISPS);
	float drift = TIME * drift_speed / (wisp_metres * WISPS);
	vec2 own = vec2(0.37, 0.61) * v_layer.x;
	float slow = texture(noise, at + own + vec2(drift, drift * 0.35)).r;
	float quick = texture(noise, at * 2.7 - own + vec2(-drift * 1.9, drift * 1.3) + slow * 0.12).r;
	float wisps = slow * 0.65 + quick * 0.35;

	away += (0.5 - wisps) * wisp_amount * smoothstep(-0.2, 0.3, away);
	float thick = 1.0 - smoothstep(0.0, 1.0, away);

	vec3 colour = mix(void_color.rgb, wisp_color.rgb, wisp_light * smoothstep(0.45, 0.8, wisps));
	ALBEDO = mix(colour, gloom_color.rgb, gloom_level_soft(v_world));
	// The upper layers are torn, only their thick wisps show, and they rise beyond the floor (EdgeFog gives them no mesh over it): over it they would cut a
	// straight line across everything standing there.
	float torn = v_layer.x < 0.5 ? 1.0 : smoothstep(0.3, 0.65, wisps) * smoothstep(0.0, 0.8, UV.y);
	ALPHA = clamp(thick * thick * torn * v_layer.z, 0.0, 1.0);
}
