shader_type canvas_item;
// The face of a card (CardView): metal frame by rarity, the body in the card's colours, the cost gem, the name banner,
// procedural art and the text panel, then the foil of its rarity and the glare under the pointer (after the holographic
// cards of pokemon-cards-css, ported from the holo-cards prototype). The labels are drawn over this face, so the foil
// plays around the text and never over it. Every number comes from CardFaceLook (data/ui/card_face_look.tres) and
// HexedLook through CardView. Works in pixels of the card's own rect; colours are mixed in sRGB like CSS blend modes.

uniform vec2 rect_size = vec2(252.0, 350.0);
uniform float radius_px = 12.0;
uniform float frame_px = 7.0;
// Body: one colour, or two solid halves side by side (two_tone).
uniform vec4 color_a : source_color = vec4(0.36, 0.1, 0.1, 1.0);
uniform vec4 color_b : source_color = vec4(0.12, 0.22, 0.38, 1.0);
uniform bool two_tone = false;
uniform float body_stars = 0.35;
// The frame's metal (from the rarity) and its legendary iridescence.
uniform vec4 frame_color : source_color = vec4(0.56, 0.47, 0.38, 1.0);
uniform bool iridescent_frame = false;
// Hexed: the frame's purple and gold flow round the card with a light sweep (HexedLook).
uniform bool hexed = false;
uniform vec4 hex_purple : source_color = vec4(0.55, 0.22, 0.95, 1.0);
uniform vec4 hex_gold : source_color = vec4(1.0, 0.8, 0.28, 1.0);
uniform vec4 hex_highlight : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform float hex_flow_speed = 0.12;
uniform float hex_flow_cycles = 2.0;
uniform float hex_sweep_period = 4.0;
uniform float hex_sweep_width = 0.14;
uniform float hex_sweep_strength = 0.9;
// Selected in a picker.
uniform bool selected = false;
uniform vec4 selected_color : source_color = vec4(0.3, 1.0, 0.5, 1.0);
// Layout, in pixels of the card (x, y, width, height): where CardView's labels sit.
uniform vec4 name_rect = vec4(8.0, 8.0, 236.0, 36.0);
uniform vec4 art_rect = vec4(8.0, 48.0, 236.0, 86.0);
uniform vec4 text_rect = vec4(8.0, 138.0, 236.0, 204.0);
// The line between the rules text and the kind name, in pixels from the top (0 = none).
uniform float divider_y = 0.0;
// The cost gem: centre and radius in pixels (radius 0 = no gem, a Wildcard).
uniform vec3 cost_gem = vec3(32.0, 26.0, 21.0);
uniform vec4 gem_color : source_color = vec4(0.1, 0.12, 0.3, 1.0);
uniform float banner_darkness = 0.4;
uniform float text_panel_darkness = 0.45;
// Art: a texture when the card has one, else a night sky with an emblem by role
// (CardKindPalette.Role: 0 attack, 1 defense, 2 both, 3 spender, 4 link, 5 utility, 6 curse, 7 attack + utility,
// 8 defense + utility: the halves with utility keep their attack or defense emblem).
uniform sampler2D art_texture : filter_linear_mipmap;
uniform bool has_art = false;
uniform int role = 0;
uniform float seed = 0.0;
uniform vec4 sky_color : source_color = vec4(0.04, 0.05, 0.16, 1.0);
uniform vec4 emblem_color : source_color = vec4(1.0, 0.96, 0.86, 1.0);
uniform vec4 moon_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
// Foil: 0 common (none), 1 uncommon (rainbow over the art), 2 rare (rainbow on frame and body), 3 legendary (cosmos).
uniform int foil = 0;
uniform float foil_strength = 0.0;
uniform float glitter_strength = 1.0;
// Pointer over the card in UV (0..1) and how hovered it is (0..1, eased by CardView).
uniform vec2 pointer = vec2(0.5);
uniform float hover = 0.0;
uniform float glare_strength = 0.5;
uniform float idle_drift = 0.18;
uniform float idle_speed = 0.35;

// The fragment's position in the card's own pixels (VERTEX is local to the CardView).
varying vec2 local_pos;

// ---------------------------------------------------------------------------
// Utilities

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += amp * value_noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return sum;
}

float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

// Distance to a rect given as (x, y, w, h) in pixels, with rounded corners.
float sd_rect(vec2 p, vec4 rect, float r) {
	return sd_round_box(p - (rect.xy + rect.zw * 0.5), rect.zw * 0.5, r);
}

// Five-pointed star (Inigo Quilez), pointing up in y-down coordinates.
float sd_star5(vec2 p_in, float r, float rf) {
	vec2 k1 = vec2(0.809016994375, -0.587785252292);
	vec2 k2 = vec2(-k1.x, k1.y);
	vec2 p = vec2(abs(p_in.x), -p_in.y);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = rf * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

// A four-pointed sparkle: thin at the tips, round in the middle.
float sd_sparkle(vec2 p, float r) {
	p = abs(p);
	return pow(pow(p.x, 0.5) + pow(p.y, 0.5), 2.0) - r;
}

float fill(float d, float aa) {
	return clamp(0.5 - d / aa, 0.0, 1.0);
}

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

// The "sunpillar" rainbow of pokemon-cards-css as a smooth repeating ramp.
vec3 sunpillar(float t) {
	float x = fract(t) * 6.0;
	vec3 c0 = vec3(1.000, 0.478, 0.460);
	vec3 c1 = vec3(1.000, 0.928, 0.380);
	vec3 c2 = vec3(0.659, 1.000, 0.380);
	vec3 c3 = vec3(0.520, 1.000, 0.968);
	vec3 c4 = vec3(0.480, 0.584, 1.000);
	vec3 c5 = vec3(0.847, 0.460, 1.000);
	float f = smoothstep(0.0, 1.0, fract(x));
	if (x < 1.0) return mix(c0, c1, f);
	if (x < 2.0) return mix(c1, c2, f);
	if (x < 3.0) return mix(c2, c3, f);
	if (x < 4.0) return mix(c3, c4, f);
	if (x < 5.0) return mix(c4, c5, f);
	return mix(c5, c0, f);
}

vec3 color_dodge(vec3 b, vec3 s) {
	return min(b / max(vec3(1.0) - s, vec3(0.001)), vec3(1.0));
}

vec3 overlay(vec3 b, vec3 s) {
	vec3 lo = 2.0 * b * s;
	vec3 hi = vec3(1.0) - 2.0 * (vec3(1.0) - b) * (vec3(1.0) - s);
	return mix(lo, hi, step(vec3(0.5), b));
}

vec3 screen(vec3 b, vec3 s) {
	return vec3(1.0) - (vec3(1.0) - b) * (vec3(1.0) - s);
}

// ---------------------------------------------------------------------------
// The art

// The emblem of a role, as a distance in art units (the art window's height is 2).
float emblem_distance(vec2 p) {
	if (role == 0 || role == 7) {
		// Attack: a burst of eight points.
		float a = atan(p.y, p.x);
		float spikes = 0.32 + 0.22 * pow(abs(cos(a * 4.0)), 6.0) + 0.1 * pow(abs(cos(a * 4.0 + 0.785)), 8.0);
		return length(p) - spikes;
	}
	if (role == 1 || role == 2 || role == 8) {
		// Defense: a shield, flat on top, curved sides meeting in a point below (two circles' overlap).
		vec2 q = p + vec2(0.0, 0.08);
		float sides = max(length(q - vec2(0.32, -0.38)) - 0.72, length(q + vec2(0.32, 0.38)) - 0.72);
		float shield = max(sides, -0.42 - q.y);
		if (role == 2) {
			// Both: the shield with a burst cut into it.
			float a = atan(q.y + 0.1, q.x);
			float burst = length(q + vec2(0.0, 0.1)) - (0.08 + 0.1 * pow(abs(cos(a * 4.0)), 6.0));
			shield = max(shield, -burst);
		}
		return shield;
	}
	if (role == 3) {
		// Spender: a big crescent moon.
		float outer = length(p) - 0.46;
		float inner = length(p - vec2(0.2, -0.12)) - 0.38;
		return max(outer, -inner);
	}
	if (role == 4) {
		// Link: two interlocked rings.
		float r1 = abs(length(p - vec2(-0.17, 0.0)) - 0.25) - 0.065;
		float r2 = abs(length(p - vec2(0.17, 0.0)) - 0.25) - 0.065;
		return min(r1, r2);
	}
	if (role == 6) {
		// Curse: a cluster of spores.
		float d = length(p) - 0.24;
		d = min(d, length(p - vec2(0.3, -0.2)) - 0.12);
		d = min(d, length(p - vec2(-0.28, 0.16)) - 0.14);
		return min(d, length(p - vec2(0.2, 0.28)) - 0.09);
	}
	// Utility: a sparkle with a small star beside it.
	return min(sd_sparkle(p, 0.42), sd_star5(p - vec2(0.34, -0.3), 0.1, 0.45));
}

// The night scene in the art window: sky, stars, moon, clouds and the glowing emblem. q is in art units:
// x from -aspect to +aspect, y from -1 (top) to +1 (bottom); look shifts the layers for parallax.
vec3 night_art(vec2 q, float aspect, vec2 look, vec3 tint, float aa) {
	float t = TIME;
	// Sky: night at the top, the card's colour at the horizon.
	vec2 ps = q + look * 0.12;
	vec3 c = mix(sky_color.rgb, mix(sky_color.rgb, tint, 0.85), smoothstep(-1.1, 0.9, ps.y));
	// Stars.
	vec2 sg = ps * 7.0 + seed * 13.0;
	vec2 cell = floor(sg);
	vec2 h = hash22(cell);
	if (h.x < 0.4) {
		vec2 f = fract(sg) - 0.5 - (h - 0.5) * 0.6;
		float twinkle = 0.55 + 0.45 * sin(t * (1.0 + h.y * 2.5) + h.x * 40.0);
		c += vec3(1.0, 0.97, 0.9) * smoothstep(0.09, 0.0, length(f)) * twinkle * (1.0 - smoothstep(-0.2, 0.8, q.y));
	}
	// The moon, somewhere in the upper sky.
	vec2 moon_pos = vec2((hash21(vec2(seed, 1.7)) * 2.0 - 1.0) * aspect * 0.7, -0.5 + hash21(vec2(seed, 4.1)) * 0.2);
	vec2 pm = q + look * 0.08 - moon_pos;
	float moon_d = length(pm) - 0.2;
	float moon_cut = length(pm - vec2(0.09, -0.05)) - 0.17;
	// A spender's emblem is the moon itself: no second one in its sky.
	if (role != 3) {
		c += moon_color.rgb * 0.22 * exp(-max(length(pm) - 0.2, 0.0) * 6.0);
		c = mix(c, moon_color.rgb, fill(max(moon_d, -moon_cut), aa));
	}
	// Clouds along the bottom, two depths.
	vec2 pc = q + look * 0.05;
	float far_cloud = 0.45 + 0.12 * sin(pc.x * 3.1 + seed * 5.0) + 0.06 * sin(pc.x * 7.3 + seed * 9.0 + t * 0.15);
	c = mix(c, mix(tint, sky_color.rgb, 0.35) * 1.1, fill(far_cloud - pc.y, aa * 2.0) * 0.8);
	vec2 pn = q + look * 0.02;
	float near_cloud = 0.72 + 0.1 * sin(pn.x * 4.2 + seed * 3.0 + t * 0.2) + 0.05 * sin(pn.x * 9.1 + seed);
	c = mix(c, mix(tint, vec3(1.0), 0.18) * 0.75, fill(near_cloud - pn.y, aa * 2.0));
	// The emblem, nearest, moving against the background, with a soft halo.
	vec2 pe = (q - look * 0.04 - vec2(0.0, 0.02)) * 0.78;
	float d = emblem_distance(pe);
	c += mix(tint, emblem_color.rgb, 0.5) * 0.55 * exp(-max(d, 0.0) * 7.0);
	vec3 face = mix(emblem_color.rgb, mix(tint, vec3(1.0), 0.55), smoothstep(-0.4, 0.4, pe.y + pe.x * 0.3));
	c = mix(c, face, fill(d, aa));
	c = mix(c, mix(tint, vec3(0.05), 0.6), fill(abs(d) - 0.012, aa) * 0.8);
	return c;
}

// ---------------------------------------------------------------------------
// Foil layers

// Glitter flakes, each catching the light when the view lines up with its random facet.
vec3 glitter(vec2 p, vec2 look, float density, float coverage) {
	vec2 g = p * density;
	vec2 cell = floor(g);
	vec2 h = hash22(cell + seed * 7.0);
	if (hash21(cell * 1.31 + 4.2) > coverage) {
		return vec3(0.0);
	}
	vec2 facet = (h - 0.5) * 1.3;
	float catchlight = smoothstep(0.18, 0.0, distance(look * 1.6, facet));
	vec2 f = fract(g) - 0.5 - (hash22(cell + 9.1) - 0.5) * 0.5;
	float star = max(0.0, 1.0 - length(f) * 4.0) + max(0.0, 1.0 - abs(f.x) * 14.0 - abs(f.y) * 2.5) * 0.6
			+ max(0.0, 1.0 - abs(f.y) * 14.0 - abs(f.x) * 2.5) * 0.6;
	return sunpillar(h.x * 2.0 + look.x) * star * catchlight;
}

float star_layer(vec2 p, float size) {
	vec2 cell = floor(p);
	vec2 h = hash22(cell);
	if (h.x > 0.35) {
		return 0.0;
	}
	vec2 f = fract(p) - 0.5 - (h - 0.5) * 0.6;
	float twinkle = 0.6 + 0.4 * sin(TIME * (1.0 + h.y * 3.0) + h.x * 40.0);
	return smoothstep(size, 0.0, length(f)) * twinkle;
}

// ---------------------------------------------------------------------------

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 p = local_pos;
	vec2 uv = p / rect_size;
	float aa = clamp(length(fwidth(p)), 0.35, 4.0);
	vec2 centre = rect_size * 0.5;

	// Where the foil looks from: the pointer while hovered, a slow drift at rest.
	vec2 drift = vec2(sin(TIME * idle_speed + seed * 6.28), cos(TIME * idle_speed * 0.77 + seed * 3.1)) * idle_drift;
	vec2 look = mix(drift, (pointer - 0.5) * 0.9, hover);
	float off_center = clamp(length(look) * 2.6, 0.0, 1.0);
	float diag = dot(uv - 0.5, vec2(0.707)) + look.x * 0.9 + look.y * 0.5;
	float shine = smoothstep(0.38, 0.0, abs(diag));

	// The card's outline.
	float d_card = sd_round_box(p - centre, centre, radius_px);
	float alpha = fill(d_card + 0.5, aa);

	// Body: the card's colour (or two halves), lit from the top, with a vignette and faint printed stars.
	vec3 body = (two_tone && uv.x >= 0.5) ? color_b.rgb : color_a.rgb;
	body *= mix(1.22, 0.78, smoothstep(0.0, 1.0, uv.y));
	body *= 1.0 - 0.35 * smoothstep(0.35, 0.85, length((uv - 0.5) * vec2(1.0, 0.8)));
	vec2 sp = p / 22.0;
	vec2 scell = floor(sp);
	vec2 sh = hash22(scell + 3.0);
	if (sh.x < 0.3) {
		float sd = sd_sparkle(fract(sp) - 0.5 - (sh - 0.5) * 0.5, 0.06 + sh.y * 0.06);
		body = mix(body, body * 1.6 + 0.05, fill(sd * 22.0, aa) * body_stars);
	}
	body *= 0.97 + 0.06 * value_noise(p * 0.7);
	vec3 col = body;

	// Name banner.
	float d_banner = sd_rect(p, name_rect + vec4(-2.0, -1.0, 4.0, 2.0), 8.0);
	float banner = fill(d_banner, aa);
	col = mix(col, col * (1.0 - banner_darkness), banner);
	col = mix(col, frame_color.rgb * 0.9, fill(abs(d_banner) - 0.6, aa) * 0.5);

	// Text panel and the line above the kind name.
	float d_text = sd_rect(p, text_rect + vec4(-1.0, -2.0, 2.0, 2.0), 9.0);
	float text_panel = fill(d_text, aa);
	vec3 panel = mix(col * (1.0 - text_panel_darkness), vec3(0.06, 0.05, 0.1), text_panel_darkness * 0.35);
	col = mix(col, panel, text_panel);
	col = mix(col, frame_color.rgb * 0.85, fill(abs(d_text) - 0.6, aa) * 0.45);
	if (divider_y > 0.0) {
		float x_in = smoothstep(text_rect.x + 18.0, text_rect.x + 50.0, p.x) * smoothstep(text_rect.x + text_rect.z - 18.0, text_rect.x + text_rect.z - 50.0, p.x);
		col = mix(col, frame_color.rgb, fill(abs(p.y - divider_y) - 0.6, aa) * x_in * 0.6);
	}

	// Art window and its metal inner frame.
	float d_art = sd_rect(p, art_rect, 6.0);
	float art_in = fill(d_art, aa);
	float art_rim = fill(abs(d_art) - 1.6, aa);
	// The art texture covers the window, keeping its aspect; sampled before any branch so its mip level comes from
	// smooth derivatives.
	vec2 au = (p - art_rect.xy) / art_rect.zw;
	vec2 tex_size = vec2(textureSize(art_texture, 0));
	float win_aspect = art_rect.z / max(art_rect.w, 1.0);
	float tex_aspect = tex_size.x / max(tex_size.y, 1.0);
	vec2 tuv = au;
	if (tex_aspect > win_aspect) {
		tuv.x = 0.5 + (au.x - 0.5) * win_aspect / tex_aspect;
	} else {
		tuv.y = 0.5 + (au.y - 0.5) * tex_aspect / win_aspect;
	}
	vec3 art_sample = texture(art_texture, tuv + look * 0.01).rgb;
	if (art_in > 0.0) {
		vec3 art_col;
		if (has_art) {
			art_col = art_sample;
		} else {
			float aspect = art_rect.z / art_rect.w;
			vec2 q = vec2((au.x * 2.0 - 1.0) * aspect, au.y * 2.0 - 1.0);
			vec3 tint = (two_tone && au.x >= 0.5) ? color_b.rgb : color_a.rgb;
			tint = clamp(tint * 2.2, 0.0, 1.0);
			art_col = night_art(q, aspect, look, tint, 2.0 * aa / art_rect.w);
		}
		// Inner shadow along the window's edge.
		art_col *= mix(0.6, 1.0, smoothstep(0.0, 6.0, -d_art));
		col = mix(col, art_col, art_in);
	}
	vec3 metal = frame_color.rgb * (0.85 + 0.3 * (0.5 + 0.5 * sin(p.x * 0.05 + p.y * 0.03 + look.x * 4.0)));
	col = mix(col, metal, art_rim);

	// Cost gem: a night-blue stone in a metal rim, lit from the top left.
	if (cost_gem.z > 0.0) {
		vec2 pg = p - cost_gem.xy;
		float d_gem = length(pg) - cost_gem.z;
		float gem_in = fill(d_gem, aa);
		vec3 stone = mix(gem_color.rgb * 1.9, gem_color.rgb * 0.6, smoothstep(-cost_gem.z, cost_gem.z, pg.y + pg.x * 0.4));
		stone += vec3(0.9) * exp(-pow(length(pg / cost_gem.z - vec2(-0.38, -0.42)) * 3.2, 2.0)) * 0.35;
		col = mix(col, vec3(0.0), fill(d_gem - 3.5, aa * 3.0) * 0.4);
		col = mix(col, stone, gem_in);
		float rim = fill(abs(d_gem) - 1.8, aa);
		col = mix(col, frame_color.rgb * (1.1 - 0.4 * smoothstep(-cost_gem.z, cost_gem.z, pg.y)), rim);
	}

	// The outer frame: metal with a bevel, iridescent on a Legendary, flowing purple and gold when hexed.
	float frame_in = fill(d_card + frame_px, aa);
	float frame_mask = alpha * (1.0 - frame_in);
	float depth = clamp(-d_card / max(frame_px, 0.001), 0.0, 1.0);
	vec3 fc = frame_color.rgb;
	if (iridescent_frame) {
		fc = mix(fc, sunpillar(uv.x * 0.8 + uv.y * 1.2 + look.x * 1.5 + look.y), 0.45);
	}
	if (hexed) {
		float turn = atan(p.y - centre.y, p.x - centre.x) / 6.28318 + TIME * hex_flow_speed;
		fc = mix(hex_purple.rgb, hex_gold.rgb, 0.5 + 0.5 * sin(turn * 6.28318 * hex_flow_cycles));
		float diagonal = dot(uv, vec2(0.7071)) / 1.4142;
		float phase = fract(TIME / max(hex_sweep_period, 0.01));
		float band = exp(-pow((diagonal - (phase * (1.0 + 2.0 * hex_sweep_width) - hex_sweep_width)) / max(hex_sweep_width, 0.001), 2.0));
		fc = mix(fc, hex_highlight.rgb, clamp(band * hex_sweep_strength, 0.0, 1.0));
	}
	if (selected) {
		fc = selected_color.rgb;
	}
	float bevel = 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.35, depth)) - 0.35 * smoothstep(0.55, 1.0, depth);
	vec3 frame_col = fc * bevel * (1.08 - 0.2 * uv.y);
	frame_col += vec3(1.0) * pow(shine, 3.0) * 0.18;
	col = mix(col, frame_col, frame_mask);
	if (selected) {
		col = mix(col, selected_color.rgb, exp(-max(-d_card - frame_px, 0.0) / 6.0) * 0.45 * frame_in);
	}
	// A thin dark edge round the frame's inside, so the body reads as set into it.
	col = mix(col, vec3(0.0), fill(abs(d_card + frame_px) - 0.5, aa) * 0.5);

	// Foil.
	vec3 sparkle = vec3(0.0);
	float body_mask = alpha * frame_in * (1.0 - art_in) * (1.0 - 0.75 * text_panel);
	if (foil == 1) {
		// Uncommon: rainbow pillars and glitter over the art.
		float tt = uv.x * 1.4 - uv.y * 0.35 + look.x * 2.5 + look.y * 0.8;
		vec3 f = sunpillar(tt * 2.0) * mix(0.55, 1.0, 0.5 + 0.5 * sin((uv.x + look.x * 0.6) * 55.0));
		float strength = art_in * foil_strength * (0.35 + 0.65 * off_center) * (0.6 + 0.4 * shine);
		col = mix(col, color_dodge(col, f * 0.5), strength);
		col = mix(col, overlay(col, f), strength * 0.35);
		sparkle = glitter(p / 100.0, look, 22.0, 0.35) * art_in * 0.8;
	} else if (foil == 2) {
		// Rare: rainbow foil on the frame and the body, not on the art.
		float mask = (frame_mask + body_mask) * foil_strength;
		float tt = (uv.x + uv.y) * 1.1 + look.x * 2.2 - look.y * 1.2;
		vec3 f = sunpillar(tt * 1.6);
		col = mix(col, mix(col, vec3(luma(col)) * vec3(0.92, 0.95, 1.0), 0.4), mask * 0.5);
		col = mix(col, color_dodge(col, f * (0.3 + 0.35 * shine)), mask * (0.4 + 0.6 * off_center));
		sparkle = glitter(p / 100.0, look, 30.0, 0.5) * min(mask, 1.0);
	} else if (foil == 3) {
		// Legendary: a nebula and parallax stars in the art, a pastel rainbow over everything else.
		float mask = alpha * (1.0 - 0.7 * text_panel) * foil_strength;
		vec2 pa = (p - centre) / 100.0;
		float n1 = fbm(pa * 1.6 + look * 0.4 + seed);
		float n2 = fbm(pa * 2.7 - seed + TIME * 0.03);
		vec3 nebula = mix(vec3(0.35, 0.10, 0.60), vec3(0.10, 0.55, 0.90), n2);
		nebula = mix(nebula, vec3(1.0, 0.45, 0.75), smoothstep(0.55, 0.8, n1));
		nebula *= smoothstep(0.3, 0.75, n1 + n2 * 0.3);
		float stars = star_layer(pa * 9.0 + look * 1.5, 0.16) + star_layer(pa * 16.0 + look * 4.0 + 3.0, 0.14) * 0.8;
		col = mix(col, screen(col, nebula + vec3(stars)), mask * art_in * (0.55 + 0.45 * off_center));
		float tt = (uv.x * 0.8 + uv.y * 1.2) * 1.3 + look.x * 2.0 + look.y * 1.5;
		vec3 f = sunpillar(tt);
		col = mix(col, color_dodge(col, f * 0.4), mask * (1.0 - art_in) * (0.45 + 0.4 * off_center));
		sparkle = (glitter(p / 100.0, look, 26.0, 0.6) * 1.2 + vec3(stars) * art_in * 0.5) * min(mask, 1.0);
	}
	col += sparkle * glitter_strength;

	// Glare: a soft light under the pointer while hovered (overlay blend, as in CSS).
	float gd = length((uv - pointer) * rect_size) / (rect_size.y * 0.7);
	vec3 glare = mix(vec3(1.0), vec3(0.4), smoothstep(0.05, 0.9, gd));
	col = mix(col, overlay(col, glare), glare_strength * hover * alpha);
	// The overlay barely lifts a dark body: add a soft light of its own.
	col += vec3(1.0, 0.97, 0.9) * 0.35 * exp(-gd * gd * 10.0) * glare_strength * hover;

	COLOR = vec4(clamp(col, 0.0, 1.0), alpha) * COLOR;
}
