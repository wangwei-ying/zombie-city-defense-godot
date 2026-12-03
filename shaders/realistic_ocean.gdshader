shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.015, 0.06, 0.11);
uniform vec3 shallow_color : source_color = vec3(0.04, 0.16, 0.24);
uniform vec3 foam_color : source_color = vec3(0.76, 0.85, 0.90);
uniform float wave_speed = 0.85;
uniform float wave_scale = 0.16;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float wave_height(vec2 xz, float t) {
	float h = 0.0;
	h += sin(xz.x * 0.12 + t * 1.4 + xz.y * 0.05) * 0.55;
	h += cos(xz.y * 0.16 - t * 1.15 - xz.x * 0.08) * 0.42;
	h += (vnoise(xz * wave_scale + vec2(t * 0.55, t * 0.35)) - 0.5) * 0.65;
	h += (vnoise(xz * wave_scale * 2.4 - vec2(t * 0.9, -t * 0.6)) - 0.5) * 0.28;
	return h;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave_height(wp.xz, TIME * wave_speed);
	VERTEX.y += h * 0.55;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	float e = 0.25;
	float h0 = wave_height(world_pos.xz, t);
	float hx = wave_height(world_pos.xz + vec2(e, 0.0), t);
	float hz = wave_height(world_pos.xz + vec2(0.0, e), t);
	vec3 wnorm = normalize(vec3(h0 - hx, e * 1.6, h0 - hz));
	NORMAL = normalize((VIEW_MATRIX * vec4(wnorm, 0.0)).xyz);

	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
	float crest = smoothstep(0.65, 1.05, h0);
	vec3 col = mix(deep_color, shallow_color, clamp(fresnel * 0.8 + crest * 0.35, 0.0, 1.0));
	col = mix(col, foam_color, crest * 0.42);

	ALBEDO = col;
	METALLIC = 0.18;
	ROUGHNESS = mix(0.06, 0.28, crest);
	SPECULAR = 0.85;
}
