shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform float shown : hint_range(0.0, 1.0) = 1.0;
varying vec3 place;

void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(CAMERA_POSITION_WORLD - place);
	float edge = pow(1.0 - abs(dot(n, v)), 2.2);
	vec3 r = reflect(-v, n);
	float light = smoothstep(0.55, 0.95, sin(r.x * 5.0 + 1.0) * r.y * 1.4) * 0.5;
	ALBEDO = vec3(0.75, 0.92, 1.0) * (0.45 + 0.55 * edge) + light;
	ALPHA = clamp(0.07 + edge * 0.75 + light, 0.0, 1.0) * shown;
}
