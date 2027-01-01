// The dark round the boss ([BossGloom]): hard steps of darkness inside a circle on the ground with a ragged border.
// radius 0 (every other room, and once he is beaten) = none.
uniform vec2 gloom_centre = vec2(0.0);
uniform float gloom_radius = 0.0;
// Metres a step is wide, and how many steps lead from the border to the full dark.
uniform float gloom_band = 1.5;
uniform float gloom_steps = 3.0;
// How far the border wanders, in metres.
uniform float gloom_ragged = 1.5;
// Round the platform: the height the sight lines are taken to, how far beyond the boss they stop, and how far the dark's
// upper border is torn there, in metres.
uniform float gloom_depth = -3.0;
uniform float gloom_beyond = 7.0;
uniform float gloom_torn = 7.0;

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

// The same, without the noise where the border cannot wander to. For soft drawings (the edge fog): the GPU may round the
// noise another way in here, which moves a few pixels of a hard border.
float gloom_level_soft(vec2 at) {
	if (gloom_radius <= 0.0) {
		return 0.0;
	}
	// The most the noise moves the border either way: half of the weights of its two sizes.
	float wander = 0.675 * gloom_ragged;
	float away = distance((floor(at * 32.0) + 0.5) / 32.0, gloom_centre);
	if (away - wander >= gloom_radius) {
		return 0.0;
	}
	if (away + wander <= gloom_radius - gloom_band * gloom_steps) {
		return 1.0;
	}
	return gloom_level(at);
}

// How dark the void is in the direction ray (world) from camera: the sight line is taken to the ground it would meet below
// the floor, but never farther north than the dark's far side. There the height counts as distance too.
float gloom_void_level(vec3 camera, vec3 ray) {
	float ground = ray.y < -0.001 ? (gloom_depth - camera.y) / ray.y : 1.0e6;
	float behind = ray.z < -0.001 ? (gloom_centre.y - gloom_beyond - camera.z) / ray.z : 1.0e6;
	float far = min(ground, max(behind, 0.0));
	if (gloom_radius <= 0.0 || far >= 1.0e5) {
		return 0.0;
	}
	vec3 point = camera + ray * far;
	if (behind >= ground) {
		return gloom_level(point.xz);
	}
	// Against the sky: no round dome, a shape torn in two sizes, higher here and lower there.
	float aside = point.x - gloom_centre.x;
	float up = max(point.y - gloom_depth, 0.0);
	vec2 at = vec2(aside, up);
	float tear = (gloom_noise(at * 0.28) - 0.5) + (gloom_noise(at * 0.9) - 0.5) * 0.45;
	float away = length(vec2(length(vec2(aside, up * 1.7)), gloom_beyond)) + tear * gloom_torn * smoothstep(0.0, 3.0, up);
	return clamp(ceil((gloom_radius - away) / gloom_band), 0.0, gloom_steps) / gloom_steps;
}
