shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
stencil_mode write, compare_always, 1;
// Drawn over a sprite that no glow may tint: adds nothing to the picture, only marks the sprite's visible pixels in the
// stencil buffer. A GlowSprite skips the marked pixels.

uniform sampler2D art : source_color, filter_nearest;

void fragment() {
	if (texture(art, UV).a < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
