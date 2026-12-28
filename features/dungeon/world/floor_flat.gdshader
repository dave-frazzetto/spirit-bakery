// A flat drawing lying on the floor, unlit like the floor under it, cut out by alpha.
shader_type spatial;
render_mode cull_back, unshaded;

uniform sampler2D art : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec4 tex = texture(art, UV);
	if (tex.a < 0.5) {
		discard;
	}
	ALBEDO = tex.rgb * tint.rgb;
}
