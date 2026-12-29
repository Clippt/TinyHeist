shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// What the giant can see, drawn on the floor.

uniform vec3 color = vec3(1.0, 0.78, 0.2);
uniform float strength = 0.4;

void fragment() {
	float edge = smoothstep(0.0, 0.10, UV.y) * smoothstep(1.0, 0.90, UV.y);
	ALBEDO = color;
	ALPHA = strength * mix(0.55, 1.0, edge) * smoothstep(0.0, 0.05, UV.x) * (1.0 - 0.45 * UV.x);
}
