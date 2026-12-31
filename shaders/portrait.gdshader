shader_type canvas_item;
// A picture in a player card: fades between two frames, rounds the corners and
// changes the clothes and backdrop to the player's colour. For a Sprite2D that stays on frame 0.
//
// The alpha of the picture is not see-through. It says how much a pixel belongs to
// the clothes or backdrop, from 0.5 (skin, leather, metal) to 1.

/// The sheet frame_b is on. TEXTURE is the sheet of frame_a.
uniform sampler2D sheet_b : filter_linear;
uniform vec2 grid = vec2(8.0, 1.0);
uniform vec2 cell_size = vec2(400.0, 500.0);
uniform float corner_radius = 36.0;
instance uniform float frame_a = 0.0;
instance uniform float frame_b = 0.0;
instance uniform float blend : hint_range(0.0, 1.0) = 0.0;
// The hue it has, the hue it gets, then what to multiply saturation and brightness with.
instance uniform vec4 recolor = vec4(0.0, 0.0, 1.0, 1.0);
// Light shifts the hue a little. Keep only part of that, or yellow turns orange in the light.
const float KEEP_HUE_SHIFT = 0.35;

vec2 cell(vec2 uv, vec2 pixel, float frame) {
	vec2 corner = vec2(mod(frame, grid.x), floor(frame / grid.x)) / grid;
	return corner + clamp(uv, pixel * 0.5, 1.0 / grid - pixel * 0.5);
}

vec3 to_hsv(vec3 c) {
	vec4 p = mix(vec4(c.bg, -1.0, 2.0 / 3.0), vec4(c.gb, 0.0, -1.0 / 3.0), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 0.0001)), d / (q.x + 0.0001), q.x);
}

vec3 to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void fragment() {
	vec4 a = texture(TEXTURE, cell(UV, TEXTURE_PIXEL_SIZE, frame_a));
	vec4 b = texture(sheet_b, cell(UV, TEXTURE_PIXEL_SIZE, frame_b));
	vec4 both = mix(a, b, blend);
	vec3 picture = both.rgb;
	if (recolor.x != recolor.y) {
		vec3 hsv = to_hsv(picture);
		float shift = fract(hsv.x - recolor.x + 0.5) - 0.5;
		hsv = vec3(recolor.y + shift * KEEP_HUE_SHIFT, min(hsv.yz * recolor.zw, vec2(1.0)));
		picture = mix(picture, to_rgb(hsv), clamp(both.a * 2.0 - 1.0, 0.0, 1.0));
	}

	vec2 at = UV * grid * cell_size;
	vec2 past = abs(at - cell_size * 0.5) - cell_size * 0.5 + corner_radius;
	float outside = length(max(past, 0.0)) - corner_radius;
	float edge = max(fwidth(outside), 0.001);
	COLOR = vec4(picture, 1.0 - smoothstep(-edge, 0.0, outside));
}
