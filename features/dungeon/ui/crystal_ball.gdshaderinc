// The crystal ball of the level-up, drawn on a grid of whole pixels (one is 4 screen pixels) at any size: LevelReveal only
// sets `radius`, so it grows by whole pixels and never stretches one. Shared by the ball itself (crystal_ball.gdshader,
// behind the cards) and the mist in front of them (crystal_mist.gdshader). Lengths are in drawn pixels from the ball's centre.

// One pixel per colour, from the game's palette (tools/art/build_reveal_art.gd, BALL_COLOURS, same order).
uniform sampler2D colours : filter_nearest;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform float radius = 80.0;
uniform vec2 centre = vec2(960.0, 540.0);
// Where the two layers of mist have drifted to, in the noise (not in pixels: a growing ball must not move them).
uniform vec2 drift_a = vec2(0.0);
uniform vec2 drift_b = vec2(0.0);

const float PIXEL = 4.0;
const int NIGHT = 0;
const int MIST_DARK = 1;
const int MIST_SHADOW = 2;
const int MIST_BASE = 3;
const int MIST_LIGHT = 4;
const int RIM_DARK = 5;
const int RIM_SHADOW = 6;
const int RIM_LIGHT = 7;
const int BOUNCE = 8;
const int CLOTH = 9;
const int CLOTH_LIGHT = 10;
const int CORD_DARK = 11;
const int CORD_SHADOW = 12;
const int CORD_BASE = 13;
const int CORD_LIGHT = 14;
const int NOTHING = -1;

vec3 colour_of(int index) {
	return texelFetch(colours, ivec2(index, 0), 0).rgb;
}

// The middle of the drawn pixel that `at` (canvas pixels) lies in.
vec2 pixel_at(vec2 at) {
	return floor((at - centre) / PIXEL) + 0.5;
}

// The mist at a pixel inside the ball, 0..1, in clouds that grow with the ball; the middle bulges towards the viewer.
float mist_at(vec2 p) {
	vec2 u = p / radius;
	float bulge = 0.34 + 0.14 * dot(u, u);
	float a = texture(noise, u * bulge + drift_a).r;
	float b = texture(noise, u * bulge * 2.1 + drift_b + 0.37).r;
	return a * 0.66 + b * 0.34;
}

// The light on the glass: a hard highlight at the top left, a blue bounce at the lower right.
int glass_at(vec2 p) {
	float far = length(p) / radius;
	if (far < 0.8) {
		return NOTHING;
	}
	float angle = atan(p.y, p.x);
	if (far < 0.9 && angle > -2.65 && angle < -1.95) {
		return RIM_LIGHT;
	}
	return far > 0.93 && angle > 0.1 && angle < 1.3 ? BOUNCE : NOTHING;
}

int tassel_at(vec2 p) {
	vec2 q = vec2(abs(p.x), p.y) - vec2(1.46, 1.36) * radius;
	float knob = radius * 0.055;
	float far = length(q);
	if (far < knob + 1.0) {
		return far > knob ? NIGHT : p.x - sign(p.x) * 1.46 * radius + q.y < 0.0 ? CORD_LIGHT : CORD_BASE;
	}
	float wide = knob * (0.7 + q.y / (radius * 0.2));
	if (q.y > 0.0 && q.y < radius * 0.24 && abs(q.x) < wide + 1.0) {
		if (abs(q.x) > wide || q.y > radius * 0.24 - 1.0) {
			return NIGHT;
		}
		float thread = mod(floor(p.x), 3.0);
		return thread < 1.0 ? CORD_DARK : thread < 2.0 ? CORD_BASE : CORD_SHADOW;
	}
	return NOTHING;
}

// The cushion in front of the foot of the ball: dark pink with a twisted gold cord round it.
int cushion_at(vec2 p) {
	vec2 u = p / radius;
	if (u.y < 0.9 || u.y > 1.7 || abs(u.x) > 1.7) {
		return NOTHING;
	}
	float t = u.x / 1.5;
	float top = 0.94 + 0.13 * t * t;
	float bottom = 1.46 - 0.13 * t * t;
	// The sides are drawn in between pointed corners.
	float bend = (u.y - 1.2) / 0.2;
	float side = 1.44 + 0.06 * bend * bend;
	float deep = min(min(u.y - top, bottom - u.y), side - abs(u.x)) * radius;
	if (deep < 0.0) {
		return tassel_at(p);
	}
	if (deep < 1.0 || (deep >= 5.0 && deep < 6.0)) {
		return NIGHT;
	}
	bool lower = bottom - u.y < u.y - top;
	if (deep < 5.0) {
		float strand = mod(floor(p.x) + (lower ? -floor(deep) : floor(deep)), 6.0);
		if (strand < 1.0) {
			return CORD_DARK;
		}
		return deep < 2.5 && !lower ? CORD_LIGHT : strand < 4.0 && !lower ? CORD_BASE : CORD_SHADOW;
	}
	// Cloth: a light edge along the top left, folds that run out from under the ball, dark towards the lower right.
	if (!lower && deep < 8.0 && u.x < 0.75) {
		return CLOTH_LIGHT;
	}
	vec2 from_ball = vec2(u.x, (u.y - 0.55) * 1.3);
	float fold = abs(fract(atan(from_ball.y, from_ball.x) * 3.1) - 0.5);
	float reach = length(from_ball);
	if (fold < 0.05 && reach > 0.85 && reach < 1.2) {
		return u.x < 0.0 ? CLOTH_LIGHT : MIST_DARK;
	}
	return (bottom - u.y) * 1.2 + (side - u.x) * 0.1 < 0.2 ? MIST_DARK : CLOTH;
}
