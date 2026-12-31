shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
// The look of the thieves, the giant and the loot: the same cloth, skin, hair and
// metal as in the drawn pictures, but alive.

/// The clothes: the colour they were made in and the colour this player has.
uniform vec3 cloth_drawn = vec3(1.0);
uniform vec3 cloth = vec3(1.0);
uniform vec3 sun = vec3(0.72, 0.74, 0.95);
uniform vec3 shade_low = vec3(0.13, 0.10, 0.20);
uniform vec3 shade_high = vec3(0.22, 0.22, 0.40);
/// Lamps: position and reach, then colour.
uniform vec4 lamps[3];
uniform vec3 lamp_colors[3];
uniform float vignette = 0.55;

const vec3 SUN = vec3(-0.3933, 0.7429, 0.5419);

varying flat int kind;
varying vec3 paint;
varying float dressed;
varying vec3 rest;
varying vec3 place;
varying vec3 lit;
varying vec3 body;
varying vec3 bump;
varying vec4 surface; // roughness, shine, wrap, metal
varying vec3 glow;

float hash(vec3 p) { p = fract(p * vec3(0.1031, 0.11369, 0.13787)); p += dot(p, p.yzx + 19.19); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	kind = int(COLOR.a * 255.0 + 0.5);
	paint = COLOR.rgb * COLOR.rgb * 2.0;
	dressed = UV.x;
	rest = CUSTOM0.xyz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize(CAMERA_POSITION_WORLD - place);
	if (dot(n, v) < 0.0) { n = -n; }
	vec3 b = paint;
	if (dressed > 0.5) { b = cloth * dot(paint, vec3(1.0)) / dot(cloth_drawn, vec3(1.0)); }
	float rough = 0.75, shine = 0.12, wrap = 0.15, fuzz = 0.0, metal = 0.0;
	vec3 rp = rest;
	glow = vec3(0.0);
	if (kind == 1 || kind == 11 || kind == 7 || kind == 16 || kind == 17 || kind == 19) {
		fuzz = 0.55; b *= 0.86 + 0.28 * noise(rp * 90.0); shine = 0.05; wrap = 0.3;
	}
	if (kind == 11) { b = mix(vec3(0.93, 0.87, 0.74), b, smoothstep(-0.12, 0.12, sin(rp.z * 62.0))); }
	if (kind == 16) { float d = length(rp - vec3(0.0, 0.235 * sign(rp.y), 0.70)); b = mix(vec3(0.93, 0.87, 0.74), b, smoothstep(-0.12, 0.12, sin(d * 62.0 + 1.0))); }
	if (kind == 7) { float a = atan(rp.y, rp.x); b = mix(b, vec3(0.86, 0.89, 0.96), smoothstep(0.55, 0.72, abs(sin(a * 11.0))) * 0.9); }
	if (kind == 17) {
		float a;
		if (rp.z > 1.42 || abs(rp.y) > 0.85) {
			vec3 ax = normalize(vec3(0.05, 0.80 * sign(rp.y), -0.88)); vec3 q = rp - vec3(0.0, 0.62 * sign(rp.y), 2.5);
			q -= ax * dot(q, ax); vec3 e = cross(ax, vec3(1, 0, 0)); a = atan(dot(q, normalize(e)), q.x);
		} else { a = atan(rp.y - 0.35 * sign(rp.y), rp.x - 0.02); }
		b = mix(b, vec3(0.86, 0.89, 0.96), smoothstep(0.5, 0.72, abs(sin(a * 5.0))) * 0.9);
	}
	if (kind == 21) { fuzz = 0.6; b *= 0.82 + 0.30 * noise(rp * 34.0); shine = 0.03; wrap = 0.3; } // Terry cloth.
	if (kind >= 27 && kind <= 29) { // Check, knitted wool and denim, wrapped around the body, the arms and the legs.
		float a, z = rp.z, turns = 11.0;
		if (abs(rp.y) > 0.85 || rp.z < 1.2) {
			turns = 5.0;
			if (rp.z > 1.42 || abs(rp.y) > 0.85) {
				vec3 ax = normalize(vec3(0.05, 0.80 * sign(rp.y), -0.88)); vec3 q = rp - vec3(0.0, 0.62 * sign(rp.y), 2.5);
				z = dot(q, ax); q -= ax * z; vec3 e = cross(ax, vec3(1, 0, 0)); a = atan(dot(q, normalize(e)), q.x);
			} else { a = atan(rp.y - 0.35 * sign(rp.y), rp.x - 0.02); }
		} else { a = atan(rp.y, rp.x); }
		fuzz = 0.35; wrap = 0.25; shine = 0.05;
		if (kind == 27) { b = mix(vec3(0.90, 0.87, 0.78), b, 0.5 * smoothstep(-0.12, 0.12, sin(a * turns)) + 0.5 * smoothstep(-0.12, 0.12, sin(z * 16.0))); }
		if (kind == 28) {
			float u = fract(a * (turns < 6.0 ? 7.0 : 22.0) / PI * 2.0);
			b *= 0.62 + 0.5 * sqrt(abs(sin((z * 17.0 + abs(u - 0.5) * 1.5) * PI))) * (0.7 + 0.3 * smoothstep(0.0, 0.18, u * (1.0 - u) * 2.0));
		}
		if (kind == 29) { b *= 0.80 + 0.22 * noise(rp * vec3(30.0, 30.0, 90.0)) + 0.10 * sin(a * turns * 7.0 + z * 60.0); }
	}
	if (kind == 2) { b *= 0.62 + 0.62 * (noise(vec3(rp.xy * 46.0, rp.z * 9.0)) * 0.6 + noise(vec3(rp.xy * 100.0, rp.z * 16.0)) * 0.4); fuzz = 0.5; wrap = 0.4; }
	if (kind == 3) { wrap = 0.35; glow = vec3(0.55, 0.14, 0.08); shine = 0.22; rough = 0.48; }
	if (kind == 4) { shine = 1.0; rough = 0.12; }
	if (kind == 20) { b *= 0.72 + 0.5 * noise(vec3(rp.x * 1.2, rp.y * 9.0, rp.z * 9.0)); shine = 0.35; rough = 0.4; }
	if (kind == 22) { // The vase: a wavy band and two thin rings.
		shine = 1.0; rough = 0.12;
		float px = 0.012, band = abs(rp.z - 1.0) - 0.24;
		float wave = rp.z - 1.0 - 0.16 * sin(atan(rp.y, rp.x) * 8.0);
		float white = max(max(smoothstep(px, -px, abs(rp.z - 1.75) - 0.05), smoothstep(px, -px, abs(rp.z - 0.3) - 0.05)),
				smoothstep(px, -px, band) * smoothstep(-px, px, wave));
		b = mix(vec3(0.046, 0.28, 0.752), vec3(0.908, 0.883, 0.828), white);
	}
	if (kind == 5) { metal = 1.0; shine = 1.4; rough = 0.3; }
	if (kind == 12) { fuzz = 0.15; shine = 0.3; rough = 0.45; b *= 0.8 + 0.4 * noise(rp * 26.0); }
	if (kind == 14) { b *= 0.86 + 0.16 * sin(rp.y * 150.0) * sin(rp.z * 150.0); fuzz = 0.4; wrap = 0.25; }
	if (kind == 18) { fuzz = 0.4; b *= 0.72 + 0.28 * step(0.0, sin(rp.x * 26.0)) + 0.22 * step(0.0, sin(rp.y * 26.0)); }

	vec3 c = b * mix(shade_low, shade_high, n.y * 0.5 + 0.5) * (1.0 - 0.5 * metal);
	float e = 2.0 / (rough * rough * rough * rough + 0.002);
	for (int i = 0; i < 3; i++) {
		vec3 d = lamps[i].xyz - place;
		float r = length(d);
		d /= r;
		float at = pow(clamp(1.0 - r / max(lamps[i].w, 0.01), 0.0, 1.0), 2.0), q = dot(n, d);
		c += b * lamp_colors[i] * at * max((q + wrap) / (1.0 + wrap), 0.0);
		c += lamp_colors[i] * at * step(0.0, q) * pow(max(dot(n, normalize(d + v)), 0.0), e) * shine * (e + 8.0) / 160.0 * mix(vec3(1.0), b * 2.2, metal);
	}
	float rim = pow(1.0 - max(dot(n, v), 0.0), 3.0);
	c += (b * 0.7 + 0.08) * (shade_high * 1.6 + sun * 0.25) * rim * (fuzz * 1.3 + 0.22);
	vec3 mirror = reflect(-v, n);
	if (metal > 0.0) { c += b * (smoothstep(-0.2, 0.9, mirror.y) + 0.8 * smoothstep(0.75, 0.9, sin(mirror.x * 4.0 - mirror.z * 3.0))) * 0.75 * (shade_high * 2.0 + sun * 0.35); }
	if (kind == 4 || kind == 22) { c += vec3(0.35, 0.4, 0.5) * smoothstep(0.35, 0.9, mirror.y) * 0.35; }
	if (kind == 6 || kind == 15) { c = mix(c, b * 1.3, kind == 6 ? 1.0 : 0.75); }
	lit = c;
	body = b;
	bump = n;
	surface = vec4(rough, shine, wrap, metal);
	ALBEDO = vec3(1.0);
}

vec3 film(vec3 x) { return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }

void light() {
	float k = ATTENUATION, wrap = surface.z, metal = surface.w, rough = surface.x;
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float nl = dot(bump, SUN), d = max((nl + wrap) / (1.0 + wrap), 0.0);
	vec3 c = lit;
	if (kind != 6 && kind != 15) {
		c += body * sun * (vec3(d) * k + glow * max(0.0, (nl + 0.6) / 1.6 - d) * (0.35 + 0.65 * k)) * (1.0 - 0.6 * metal);
		float e = 2.0 / (rough * rough * rough * rough + 0.002);
		c += sun * k * step(0.0, nl) * pow(max(dot(bump, normalize(SUN + v)), 0.0), e) * surface.y * (e + 8.0) / 90.0 * mix(vec3(1.0), body * 2.2, metal) * 0.8;
	}
	// The same film look as the picture of the room.
	c = pow(film(c), vec3(1.0 / 2.2));
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, 1.1);
	vec2 q = SCREEN_UV - 0.5;
	c *= 1.0 - vignette * dot(q, q) * 1.3;
	c = clamp(c, 0.0, 1.0);
	DIFFUSE_LIGHT += mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}
