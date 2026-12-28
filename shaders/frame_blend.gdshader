shader_type canvas_item;
// Plays a sheet of pictures and fades between two of them, so movement looks smooth.
// For a Sprite2D that stays on frame 0. Set grid to its columns and rows.

uniform vec2 grid = vec2(1.0, 1.0);
instance uniform float frame_a = 0.0;
instance uniform float frame_b = 0.0;
instance uniform float blend : hint_range(0.0, 1.0) = 0.0;

vec2 cell(vec2 uv, vec2 pixel, float frame) {
	vec2 corner = vec2(mod(frame, grid.x), floor(frame / grid.x)) / grid;
	// Stay half a pixel inside the cell, so the next picture never shows at the edge.
	return corner + clamp(uv, pixel * 0.5, 1.0 / grid - pixel * 0.5);
}

void fragment() {
	vec4 a = texture(TEXTURE, cell(UV, TEXTURE_PIXEL_SIZE, frame_a));
	vec4 b = texture(TEXTURE, cell(UV, TEXTURE_PIXEL_SIZE, frame_b));
	COLOR = mix(a, b, blend);
}
