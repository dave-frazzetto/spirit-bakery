shader_type canvas_item;
// The level-up's whole background on one full-screen quad, so nothing lies under it: the night, the crystal ball with its
// rim, the thin mist and stars inside it, and the cushion. Drawn in whole pixels, see crystal_ball.gdshaderinc.
#include "crystal_ball.gdshaderinc"

uniform sampler2D stars : repeat_enable, filter_nearest;
// Where the stars have drifted to, in whole pixels.
uniform vec2 star_drift = vec2(0.0);

varying vec2 at;

void vertex() {
	at = VERTEX;
}

int index_at(vec2 p) {
	int cushion = cushion_at(p);
	if (cushion != NOTHING) {
		return cushion;
	}
	float far = length(p) - radius;
	if (far <= 0.0) {
		int glass = glass_at(p);
		return glass != NOTHING ? glass : mist_at(p) > 0.62 ? MIST_SHADOW : MIST_DARK;
	}
	// The rim is a little thicker on a larger ball.
	far /= clamp(radius / 128.0, 0.6, 1.25);
	if (far <= 8.0 || (far > 13.0 && far <= 18.0) || far > 32.0) {
		return NIGHT;
	}
	if (far > 18.0) {
		return MIST_DARK;
	}
	float lit = dot(normalize(p), vec2(-0.7071));
	return lit > 0.9 ? RIM_LIGHT : lit > 0.0 ? RIM_SHADOW : RIM_DARK;
}

void fragment() {
	vec2 p = pixel_at(at);
	int index = index_at(p);
	vec3 colour = colour_of(index);
	if (index == MIST_DARK && dot(p, p) < radius * radius * 0.85) {
		vec4 star = texelFetch(stars, ivec2(mod(floor(p + star_drift), vec2(textureSize(stars, 0)))), 0);
		colour = mix(colour, star.rgb, star.a);
	}
	COLOR = vec4(colour, COLOR.a);
}
