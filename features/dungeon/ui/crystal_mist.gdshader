shader_type canvas_item;
// The mist in front of the cards, on a quad no larger than the ball. It thins out from the middle with a hard torn edge:
// `thickness` 1 = the ball is full, 0 = gone. Drawn in whole pixels, see crystal_ball.gdshaderinc.
#include "crystal_ball.gdshaderinc"

uniform float thickness : hint_range(0.0, 1.0) = 1.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = pixel_at(at);
	float far = length(p) / radius;
	if (far > 1.0 || cushion_at(p) != NOTHING) {
		discard;
	}
	float mist = mist_at(p);
	float edge = 1.0 - thickness * 1.1 + (0.5 - far) * 0.25 * (1.0 - abs(thickness * 2.0 - 1.0));
	if (mist < edge) {
		discard;
	}
	int index = glass_at(p);
	if (index == NOTHING) {
		// Towards its torn edge a cloud gets darker.
		float body = min(mist, 0.4 + (mist - edge) * 1.5);
		index = body > 0.68 ? MIST_LIGHT : body > 0.55 ? MIST_BASE : body > 0.36 ? MIST_SHADOW : MIST_DARK;
	}
	COLOR = vec4(colour_of(index), COLOR.a);
}
