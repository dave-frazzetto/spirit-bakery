shader_type spatial;
render_mode cull_disabled, unshaded;
// The blink of the parasite's eyes, laid over drawings whose eye is open (ParasiteEyes). While an eye is open its quad is
// shrunk to a point, so it costs four vertices and no pixels. The sheet's first column is the open eye, then halfway and
// closed; UV is on the halfway one. UV2: x = the eye's own number (0..1), y = brightness. COLOR: the drawing's shade.
// A half faded drawing does not blink: its own open eye fades with it.

uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float blink_seconds = 0.25;
uniform float closed_share = 0.4;
uniform vec2 every_seconds = vec2(4.0, 9.0);
uniform float fade = 1.0;
// Turned to the screen about the node's place, like a giant column (BILLBOARD_ENABLED).
uniform bool turned = false;

// Metres an eye's depth lies before its drawing: less than two neighbouring wall pieces are apart.
const float BEFORE = 0.004;

varying vec3 v_shade;

float by_chance(float n) {
	return fract(sin(n) * 43758.5453);
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	// Time in slots of the average length; the blink starts by chance in the part of its slot that keeps two blinks between
	// the shortest and the longest time apart.
	float slot = max((every_seconds.x + every_seconds.y) * 0.5, 0.001);
	float now = TIME + UV2.x * 97.0;
	float number = floor(now / slot);
	float start = by_chance(number * 12.9898 + UV2.x * 78.233) * (every_seconds.y - every_seconds.x) * 0.5;
	float along = (now - number * slot - start) / blink_seconds;
	if (along < 0.0 || along >= 1.0 || fade < 1.0) {
		VERTEX = vec3(0.0);
	} else if (abs(along - 0.5) < closed_share * 0.5) {
		UV.x += 1.0 / 3.0;
	}
	// Both are colours, as on the StandardMaterial3D or the sprite below: linear only where the renderer works so.
	v_shade = OUTPUT_IS_SRGB ? COLOR.rgb * UV2.y : to_linear(COLOR.rgb) * to_linear(vec3(UV2.y));
	if (turned) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
	// Only the depth comes nearer: an eye moved in space would slip against its drawing and bare a row of the open one.
	vec4 at = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 nearer = PROJECTION_MATRIX * (at + vec4(0.0, 0.0, BEFORE, 0.0));
	POSITION = PROJECTION_MATRIX * at;
	POSITION.z = nearer.z / nearer.w * POSITION.w;
}

void fragment() {
	vec4 tex = texture(sheet, UV);
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb * v_shade;
}
