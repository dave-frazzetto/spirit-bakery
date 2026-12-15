shader_type canvas_item;
// The border of a hexed card (PRD hexed-cards): a ring along the card's edge whose purple and gold flow around it,
// with a light that sweeps across every few seconds. Draws only the ring; the card face and text stay untouched.
// Parameters come from HexedLook (data/ui/hexed_card_look.tres) through CardView.

uniform vec2 rect_size = vec2(252.0, 350.0);
uniform float radius_px = 10.0;
uniform float border_px = 5.0;
uniform vec4 purple : source_color = vec4(0.55, 0.22, 0.95, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.8, 0.28, 1.0);
uniform vec4 highlight : source_color = vec4(1.0, 0.97, 0.85, 1.0);
uniform float flow_speed = 0.12;
uniform float flow_cycles = 2.0;
uniform float sweep_period = 4.0;
uniform float sweep_width = 0.14;
uniform float sweep_strength = 0.9;

float round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * rect_size;
	float d = round_box(p, rect_size * 0.5, radius_px);
	float outer = 1.0 - smoothstep(-0.75, 0.75, d);
	float inner = smoothstep(-border_px - 0.75, -border_px + 0.75, d);
	float ring = outer * inner;
	float turn = atan(p.y, p.x) / 6.28318 + TIME * flow_speed;
	float mix_amount = 0.5 + 0.5 * sin(turn * 6.28318 * flow_cycles);
	vec3 col = mix(purple.rgb, gold.rgb, mix_amount);
	// Light sweep: a diagonal band travelling from the top-left to the bottom-right once per period.
	float diagonal = dot(UV, vec2(0.7071)) / 1.4142;
	float phase = fract(TIME / max(sweep_period, 0.01));
	float band = exp(-pow((diagonal - (phase * (1.0 + 2.0 * sweep_width) - sweep_width)) / max(sweep_width, 0.001), 2.0));
	col = mix(col, highlight.rgb, clamp(band * sweep_strength, 0.0, 1.0));
	COLOR = vec4(col, ring);
}
