// Flagstone floor drawn from world coordinates (no texture, no visible repeat): irregular slabs from cell noise,
// dark joints, a shade per slab, and moss that creeps from the joints in wide patches. Used by GroundPatch (stone).
shader_type spatial;
render_mode cull_back;

uniform vec4 tint : source_color = vec4(0.30, 0.27, 0.36, 1.0);
uniform vec4 joint_color : source_color = vec4(0.06, 0.04, 0.08, 1.0);
uniform vec4 moss_color : source_color = vec4(0.42, 0.08, 0.14, 1.0);
// Share of the floor the moss patches cover (0 = none).
uniform float moss_amount : hint_range(0.0, 1.0) = 0.3;
// Size of a slab in metres.
uniform float slab_metres : hint_range(0.2, 4.0) = 0.9;
// Width of the joints between slabs (in slab units).
uniform float joint_width : hint_range(0.0, 0.3) = 0.035;
// How much each slab's shade differs from its neighbours.
uniform float slab_variation : hint_range(0.0, 1.0) = 0.3;

varying vec3 world_pos;

vec2 hash2(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Sin-free hash (no precision loss far from the origin on mobile GPUs).
float hash1(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), u.x),
			mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	return value_noise(p) * 0.6 + value_noise(p * 2.13 + 7.1) * 0.3 + value_noise(p * 4.7 + 3.3) * 0.1;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / slab_metres;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 nearest = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 point = o + 0.15 + hash2(cell + o) * 0.7;
			// Squared: the order is the same, and the root is taken once at the end.
			vec2 away = point - f;
			float d = dot(away, away);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				nearest = cell + o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	float joint = 1.0 - smoothstep(joint_width * 0.6, max(joint_width, 0.0001), edge);
	float shade = 1.0 - slab_variation * 0.5 + hash1(nearest) * slab_variation;
	// Two octaves and the middle of the third: the finest one would change the shade by 1%.
	vec2 g = world_pos.xz * 3.1;
	float grain = 0.88 + 0.24 * (value_noise(g) * 0.6 + value_noise(g * 2.13 + 7.1) * 0.3 + 0.05);
	vec3 stone = tint.rgb * shade * grain;
	// Worn slab edges are a little darker than their middles.
	stone *= mix(0.86, 1.0, smoothstep(0.0, 0.2, edge));
	vec3 col = mix(stone, joint_color.rgb, joint);
	float patches = fbm(world_pos.xz * 0.16 + 11.0);
	// fbm sits mostly between 0.25 and 0.75: the threshold walks that range so moss_amount reads as coverage.
	float start = mix(0.78, 0.22, moss_amount);
	float moss = smoothstep(start, start + 0.12, patches);
	// Most of the floor has no moss: its noise is worked out only inside a patch (phones feel it).
	if (moss > 0.0) {
		// Inside a patch the moss fills the joints first, then spreads over the slabs.
		float creep = max(joint, smoothstep(0.55, 0.9, fbm(world_pos.xz * 1.7)));
		moss *= mix(0.35, 1.0, creep);
		col = mix(col, moss_color.rgb * (0.7 + 0.5 * fbm(world_pos.xz * 4.0)), clamp(moss, 0.0, 1.0));
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
