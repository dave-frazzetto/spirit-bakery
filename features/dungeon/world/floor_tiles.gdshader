// The drawn floor, unlit: everything on the ground in one surface, cut on its own pixel grid (32 px a metre). `cells`
// holds, per 1 m square from `origin`, which layer of `tiles` is its ground (r), its first and second patch ground
// (g, b) and the drawing lying over it (a; layer + 1, 0 none). `mask` says where the patches lie (r, g), coarsely: a
// patch is where it passes a half, with ragged borders. Light shafts are blended over it all. Used by FloorDressing.
shader_type spatial;
render_mode cull_back, unshaded;

#include "res://features/dungeon/world/gloom.gdshaderinc"
// What the deepest dark multiplies the drawing by.
uniform vec3 gloom_tint = vec3(1.0);

uniform sampler2DArray tiles : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D cells : filter_nearest, repeat_disable;
uniform sampler2D mask : filter_linear, repeat_disable;
// World x/z of the north-west corner of the first texel of `cells` and of `mask`, and the metres both cover.
uniform vec2 origin = vec2(0.0);
uniform vec2 extent = vec2(1.0);
uniform float brightness = 1.0;
uniform float ragged = 0.45;
// Layers of the shaft's left border, middle and right border (-1: no shafts).
uniform int shaft_layer = -1;
uniform float shaft_spacing = 7.0;
uniform float shaft_width = 2.0;
uniform float shaft_slant = -0.7;
uniform float shaft_share = 0.8;
uniform float shaft_offset = 0.0;

// The ragged lip past the floor's border (FloorEdge): UV = metres out from the border and along this step, UV2 = this
// step's width and the one before, COLOR.r = the one after. Its edge is outlined dark with a lighter rim inside.
uniform bool lip = false;

const float PIXEL = 1.0 / 32.0;
const float LIP_STEP = 0.125;

varying vec2 world_xz;
varying float v_next;

void vertex() {
	v_next = COLOR.r;
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Value noise, 0..1.
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}

void fragment() {
	ivec2 cell = clamp(ivec2(floor(world_xz - origin)), ivec2(0), textureSize(cells, 0) - ivec2(1));
	ivec4 layers = ivec4(floor(texelFetch(cells, cell, 0) * 255.0 + 0.5));
	// The gradients of the unwrapped position: fract() would jump at every tile edge and pick the smallest mip.
	vec2 dx = dFdx(world_xz);
	vec2 dy = dFdy(world_xz);
	vec2 uv = fract(world_xz);
	vec3 drawn = textureGrad(tiles, vec3(uv, float(layers.r)), dx, dy).rgb;

	// The middle of the ground pixel this fragment lies on.
	vec2 snapped = (floor(world_xz * 32.0) + 0.5) / 32.0;
	float jitter = ((noise(snapped * 3.0) - 0.5) + (noise(snapped * 11.0) - 0.5) * 0.5) * ragged;
	vec2 patches = texture(mask, (snapped - origin) / extent).rg;
	if (patches.r > 0.01 && patches.r + jitter > 0.5) {
		drawn = textureGrad(tiles, vec3(uv, float(layers.g)), dx, dy).rgb;
	}
	if (patches.g > 0.01 && patches.g + jitter > 0.5) {
		drawn = textureGrad(tiles, vec3(uv, float(layers.b)), dx, dy).rgb;
	}
	if (layers.a > 0) {
		vec4 over = textureGrad(tiles, vec3(uv, float(layers.a - 1)), dx, dy);
		if (over.a >= 0.5) {
			drawn = over.rgb;
		}
	}
	if (shaft_layer >= 0) {
		float along = snapped.x + snapped.y * shaft_slant + shaft_offset;
		float band = floor(along / shaft_spacing);
		float local = along - band * shaft_spacing;
		if (local < shaft_width && hash(vec2(band, shaft_offset)) < shaft_share) {
			int piece = local < 1.0 ? 0 : (local >= shaft_width - 1.0 ? 2 : 1);
			vec4 light = textureLod(tiles, vec3(fract(local), fract(snapped.y), float(shaft_layer + piece)), 0.0);
			drawn = mix(drawn, light.rgb, light.a);
		}
	}
	if (lip) {
		float out_by = (floor(UV.x * 32.0) + 0.5) * PIXEL;
		// Where a neighbouring step is narrower, the side of this one is edge too.
		float from_edge = UV2.x - out_by;
		if (UV.y < PIXEL) {
			from_edge = min(from_edge, UV2.y - out_by + PIXEL);
		}
		if (UV.y > LIP_STEP - PIXEL) {
			from_edge = min(from_edge, v_next - out_by + PIXEL);
		}
		if (from_edge < PIXEL) {
			drawn *= 0.3;
		} else if (from_edge < PIXEL * 3.0) {
			drawn = min(drawn * 1.35, vec3(1.0));
		}
	}
	ALBEDO = drawn * brightness * mix(vec3(1.0), gloom_tint, gloom_level(world_xz));
}
