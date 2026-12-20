// Masonry for low walls, drawn from world coordinates: rows of blocks with staggered joints, a shade per block and
// a darker, worn top. Used by WallBlock (stone).
shader_type spatial;
render_mode cull_back;

uniform vec4 color : source_color = vec4(0.25, 0.21, 0.30, 1.0);
uniform vec4 joint_color : source_color = vec4(0.07, 0.05, 0.09, 1.0);
// Height of a row of blocks, and length of a block, in metres.
uniform float row_metres : hint_range(0.05, 2.0) = 0.24;
uniform float block_metres : hint_range(0.1, 3.0) = 0.55;
uniform float joint_width : hint_range(0.0, 0.3) = 0.08;
uniform float block_variation : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_pos;
varying vec3 world_normal;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec3 col;
	if (n.y > 0.6) {
		// The top: rough capstones along the wall.
		vec2 q = world_pos.xz / block_metres;
		float joint = 1.0 - smoothstep(0.0, max(joint_width, 0.0001), min(fract(q.x), fract(q.y)));
		float shade = 0.75 + block_variation * 0.5 * hash1(floor(q));
		col = mix(color.rgb * shade * 0.85, joint_color.rgb, joint * 0.6);
	} else {
		float along = n.x > n.z ? world_pos.z : world_pos.x;
		float row = floor(world_pos.y / row_metres);
		float u = along / block_metres + row * 0.5;
		vec2 f = vec2(fract(u), fract(world_pos.y / row_metres));
		float jx = 1.0 - smoothstep(0.0, max(joint_width, 0.0001), min(f.x, 1.0 - f.x));
		float jy = 1.0 - smoothstep(0.0, max(joint_width * 1.6, 0.0001), min(f.y, 1.0 - f.y));
		float joint = max(jx, jy);
		float shade = 1.0 - block_variation * 0.5 + block_variation * hash1(vec2(floor(u), row));
		float grain = 0.85 + 0.3 * value_noise(vec2(along, world_pos.y) * 9.0);
		// Darker at the foot, where the floor's damp reaches.
		float foot = mix(0.65, 1.0, smoothstep(0.0, 0.35, world_pos.y));
		col = mix(color.rgb * shade * grain * foot, joint_color.rgb, joint);
	}
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
