shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
// A soft shadow under someone's feet.

void fragment() {
	ALBEDO = vec3(0.10, 0.03, 0.02);
	ALPHA = 0.55 * smoothstep(1.0, 0.15, length((UV - 0.5) * vec2(2.4, 3.2)));
}
