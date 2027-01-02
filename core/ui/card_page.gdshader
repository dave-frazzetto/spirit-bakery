shader_type canvas_item;
// The spell page face of a card (CardView; CardPageLook; ADR dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind):
// pixel art layers of 126x175 at 2 screen pixels per pixel, and the light that runs over the metal border in hard steps.
// The labels are drawn over it. Pixels stay even at any card scale: see sharp().

const vec2 PAGE = vec2(126.0, 175.0);
const float PX = 2.0;
// Where the smaller drawings lie, in page pixels (x, y, width, height).
const vec4 ART = vec4(16.0, 31.0, 94.0, 66.0);
const vec4 GEM = vec4(2.0, 2.0, 29.0, 29.0);
const vec4 KIND = vec4(7.0, 34.0, 19.0, 19.0);
const vec4 RIBBON = vec4(6.0, 1.0, 21.0, 60.0);
// A double kind's second colour starts here.
const float RIBBON_SPLIT = 16.0;
// The way once round the border, in page pixels.
const float ROUND = 602.0;

uniform sampler2D page : filter_linear_mipmap, repeat_disable;
uniform sampler2D border : filter_linear_mipmap, repeat_disable;
uniform sampler2D art : filter_linear_mipmap, repeat_disable;
uniform sampler2D gem : filter_linear_mipmap, repeat_disable;
uniform sampler2D kind : filter_linear_mipmap, repeat_disable;
uniform sampler2D studs : filter_linear_mipmap, repeat_disable;
// The inside of the page's ribbon, drawn in white; the kind's colours (left and right half) are laid over it.
uniform sampler2D ribbon : filter_linear_mipmap, repeat_disable;
uniform vec4 ribbon_left : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 ribbon_right : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform bool has_gem = true;
uniform bool has_kind = true;
uniform bool has_studs = false;
uniform vec4 metal_base : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 metal_light : source_color = vec4(0.7, 0.7, 0.7, 1.0);
// Four shades that flow round the border (legendary, hexed): this many steps a second, this many bands round it.
uniform bool flows = false;
uniform vec4 flow[4] : source_color;
uniform float flow_speed = 5.0;
uniform float flow_bands = 24.0;
// Light that runs round the border: how many at once (0 none), every how many seconds, how far per step.
uniform int glints = 0;
uniform float glint_period = 4.5;
uniform float glint_step = 8.0;
uniform vec4 glint_color : source_color = vec4(1.0);
uniform vec4 trail_color : source_color = vec4(1.0);
uniform bool selected = false;
uniform vec4 selected_color : source_color = vec4(0.3, 1.0, 0.5, 1.0);

// The fragment's position on the page, in page pixels (VERTEX is local to the CardView).
varying vec2 at;

void vertex() {
	at = VERTEX / PX;
}

// A pixel art texture at any scale: even pixels with a one screen pixel soft seam, mipmaps when it is shrunk.
vec4 sharp(sampler2D tex, vec2 p) {
	vec2 size = vec2(textureSize(tex, 0));
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec2 width = clamp(abs(dx) + abs(dy), vec2(0.0001), vec2(1.0));
	vec2 seam = floor(p + 0.5);
	vec2 q = seam + clamp((p - seam) / width, vec2(-0.5), vec2(0.5));
	return textureGrad(tex, q / size, dx / size, dy / size);
}

vec4 sharp_in(sampler2D tex, vec4 rect, vec2 p) {
	vec4 c = sharp(tex, p - rect.xy);
	vec2 q = p - rect.xy;
	return (q.x < 0.0 || q.y < 0.0 || q.x > rect.z || q.y > rect.w) ? vec4(0.0) : c;
}

vec4 over(vec4 under, vec4 top) {
	float a = top.a + under.a * (1.0 - top.a);
	return vec4((top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / max(a, 0.0001), a);
}

void fragment() {
	// The art covers its window, whatever its size, and keeps its aspect.
	vec2 art_size = vec2(textureSize(art, 0));
	float zoom = max(ART.z / art_size.x, ART.w / art_size.y);
	vec2 art_at = (at - ART.xy - ART.zw * 0.5) / zoom + art_size * 0.5;
	vec4 picture = sharp(art, art_at);
	vec2 inside = at - ART.xy;
	bool in_art = inside.x >= 0.0 && inside.y >= 0.0 && inside.x <= ART.z && inside.y <= ART.w;
	vec4 col = in_art ? picture : vec4(0.0);
	col = over(col, sharp(page, at));
	float cloth = sharp_in(ribbon, RIBBON, at).a;
	col = over(col, vec4(at.x < RIBBON_SPLIT ? ribbon_left.rgb : ribbon_right.rgb, cloth));

	// The metal border.
	vec4 metal = sharp(border, at);
	vec2 cell = clamp(floor(at), vec2(0.0), PAGE - 1.0);
	vec2 far = PAGE - 1.0 - cell;
	float inset = min(min(cell.x, far.x), min(cell.y, far.y));
	// How far round the border this pixel lies, clockwise from the top left.
	float way = inset == cell.y ? cell.x : inset == far.x ? PAGE.x + cell.y
			: inset == far.y ? PAGE.x + PAGE.y + far.x : 2.0 * PAGE.x + PAGE.y + far.y;
	vec3 shade = mix(metal_base.rgb, metal_light.rgb, smoothstep(0.52, 0.65, metal.r));
	if (flows) {
		float moved = floor(TIME * flow_speed) * 3.0;
		shade = flow[int(floor(mod(way + moved, ROUND) / ROUND * flow_bands)) % 4].rgb;
	}
	float run = mod(TIME, glint_period) / 1.4;
	if (run < 1.0) {
		for (int i = 0; i < glints; i++) {
			// A lone glint starts at the other corner every second time.
			float start = glints > 1 ? float(i) * 200.0 : mod(floor(TIME / glint_period), 2.0) * 301.0;
			float head = start + floor(run * 40.0) * glint_step;
			float behind = mod(head - way, ROUND);
			if (behind < 5.0 || behind > ROUND - 2.0) {
				shade = glint_color.rgb;
			} else if (behind < 12.0 && inset < 3.0) {
				shade = trail_color.rgb;
			}
		}
	}
	col = over(col, vec4(shade, metal.a));
	// A picked card's border is thicker as well as another colour.
	if (selected && inset >= 1.0 && inset <= 4.0 && col.a > 0.5) {
		col.rgb = selected_color.rgb;
	}

	if (has_studs) {
		col = over(col, sharp(studs, at));
	}
	if (has_gem) {
		col = over(col, sharp_in(gem, GEM, at));
	}
	if (has_kind) {
		col = over(col, sharp_in(kind, KIND, at));
	}
	COLOR = col * COLOR;
}
