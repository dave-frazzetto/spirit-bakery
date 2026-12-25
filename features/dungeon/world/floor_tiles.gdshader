// Drawn floor tiles on the world's 1 m grid: `cells` holds, per square from `origin`, which layer of `tiles` it
// shows. Used by FloorDressing in place of the flagstone shader once a base tile is drawn.
shader_type spatial;
render_mode cull_back;

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D cells : filter_nearest, repeat_disable;
// World x/z of the north-west corner of the first texel of `cells`.
uniform vec2 origin = vec2(0.0);
uniform vec4 tint : source_color = vec4(1.0);
// Share of the drawing shown in its own colours whatever the room's light, so a tile keeps its hue.
uniform float own_light = 0.0;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ivec2 cell = clamp(ivec2(floor(world_xz - origin)), ivec2(0), textureSize(cells, 0) - ivec2(1));
	float layer = floor(texelFetch(cells, cell, 0).r * 255.0 + 0.5);
	// The gradients of the unwrapped position: fract() would jump at every tile edge and pick the smallest mip.
	vec3 drawn = textureGrad(tiles, vec3(fract(world_xz), layer), dFdx(world_xz), dFdy(world_xz)).rgb * tint.rgb;
	ALBEDO = drawn * (1.0 - own_light);
	EMISSION = drawn * own_light;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
