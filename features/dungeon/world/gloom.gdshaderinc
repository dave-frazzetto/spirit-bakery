// The dark round the boss ([BossGloom]): hard steps of darkness inside a circle on the ground with a ragged border.
// radius 0 (every other room, and once he is beaten) = none.
uniform vec2 gloom_centre = vec2(0.0);
uniform float gloom_radius = 0.0;
// Metres a step is wide, and how many steps lead from the border to the full dark.
uniform float gloom_band = 1.5;
uniform float gloom_steps = 3.0;
// How far the border wanders, in metres.
uniform float gloom_ragged = 1.5;

float gloom_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float gloom_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(gloom_hash(i), gloom_hash(i + vec2(1.0, 0.0)), f.x),
			mix(gloom_hash(i + vec2(0.0, 1.0)), gloom_hash(i + vec2(1.0)), f.x), f.y);
}

// How deep in the dark a point of the ground (world x, z) is: 0 outside, 1 at its heart, in gloom_steps steps.
float gloom_level(vec2 at) {
	if (gloom_radius <= 0.0) {
		return 0.0;
	}
	vec2 snapped = (floor(at * 32.0) + 0.5) / 32.0;
	float away = distance(snapped, gloom_centre) + ((gloom_noise(snapped * 0.8) - 0.5)
			+ (gloom_noise(snapped * 3.0) - 0.5) * 0.35) * gloom_ragged;
	return clamp(ceil((gloom_radius - away) / gloom_band), 0.0, gloom_steps) / gloom_steps;
}
