shader_type canvas_item;
// A picture in a player card: fades between two frames, rounds the corners,
// and turns dark blue while nobody has joined. For a Sprite2D that stays on frame 0.

uniform vec2 grid = vec2(8.0, 7.0);
uniform vec2 cell_size = vec2(400.0, 500.0);
uniform float corner_radius = 36.0;
uniform vec3 empty_color : source_color = vec3(0.29, 0.318, 0.565);
instance uniform float frame_a = 0.0;
instance uniform float frame_b = 0.0;
instance uniform float blend : hint_range(0.0, 1.0) = 0.0;
instance uniform float empty : hint_range(0.0, 1.0) = 1.0;

vec2 cell(vec2 uv, vec2 pixel, float frame) {
	vec2 corner = vec2(mod(frame, grid.x), floor(frame / grid.x)) / grid;
	return corner + clamp(uv, pixel * 0.5, 1.0 / grid - pixel * 0.5);
}

void fragment() {
	vec3 a = texture(TEXTURE, cell(UV, TEXTURE_PIXEL_SIZE, frame_a)).rgb;
	vec3 b = texture(TEXTURE, cell(UV, TEXTURE_PIXEL_SIZE, frame_b)).rgb;
	vec3 picture = mix(a, b, blend);
	float grey = dot(picture, vec3(0.3, 0.55, 0.15));
	picture = mix(picture, empty_color * (0.2 + 0.75 * grey), empty);

	vec2 at = UV * grid * cell_size;
	vec2 past = abs(at - cell_size * 0.5) - cell_size * 0.5 + corner_radius;
	float outside = length(max(past, 0.0)) - corner_radius;
	float edge = max(fwidth(outside), 0.001);
	COLOR = vec4(picture, 1.0 - smoothstep(-edge, 0.0, outside));
}
