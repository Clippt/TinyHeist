shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// The shadow of a hand, darker and sharper as the hand comes down.

uniform float near : hint_range(0.0, 1.0) = 0.0;

float finger(vec2 p, vec2 a, vec2 b, float r) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// Fingers point up in this picture. It is a right hand, seen from above: the thumb is on the left.
	float d = length(p * vec2(1.0, 0.92) - vec2(0.02, 0.16)) - 0.30;
	d = min(d, finger(p, vec2(-0.20, 0.0), vec2(-0.30, -0.52), 0.085));
	d = min(d, finger(p, vec2(-0.05, -0.05), vec2(-0.08, -0.66), 0.088));
	d = min(d, finger(p, vec2(0.10, -0.03), vec2(0.13, -0.60), 0.085));
	d = min(d, finger(p, vec2(0.23, 0.05), vec2(0.33, -0.42), 0.075));
	d = min(d, finger(p, vec2(-0.18, 0.28), vec2(-0.55, -0.02), 0.09));
	float soft = mix(0.30, 0.05, near);
	ALBEDO = vec3(0.10, 0.02, 0.10);
	ALPHA = (1.0 - smoothstep(-soft * 0.4, soft, d)) * mix(0.25, 0.72, near);
}
