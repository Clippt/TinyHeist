shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
// Furniture and walls wear the finished picture of the room, seen from the fixed camera.
// So thieves can walk behind things, and their shadows fall on them.

uniform sampler2D picture : filter_linear, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform vec3 shadow = vec3(0.36, 0.34, 0.52);

void fragment() {
	ALBEDO = vec3(1.0);
}

// The picture is looked up here instead of in fragment(): that runs once more for the shadows.
void light() {
	vec3 c = textureLod(picture, SCREEN_UV, 0.0).rgb;
	// Shown colours to light, because adding light works on light.
	vec3 color = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)) * tint;
	DIFFUSE_LIGHT += color * mix(shadow, vec3(1.0), ATTENUATION);
}
