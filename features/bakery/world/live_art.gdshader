shader_type spatial;
// Draws a transparent SubViewport on a flat sprite. A viewport stores its colours already multiplied by their alpha;
// dividing it back keeps soft glows bright instead of turning their edges into dark smoke.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D art : source_color, filter_linear;

void fragment() {
	vec4 texel = texture(art, UV);
	ALBEDO = texel.rgb / max(texel.a, 0.001);
	ALPHA = texel.a;
}
