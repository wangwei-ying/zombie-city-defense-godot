shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap, repeat_enable;
uniform float road_half = 21.5;
uniform bool is_runway = false;
uniform float uv_scale = 0.14;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * uv_scale;
	vec3 base = texture(albedo_tex, uv).rgb;
	vec3 nrm = texture(normal_tex, uv).rgb;
	float rgh = texture(roughness_tex, uv).r;

	float ax = abs(world_pos.x);
	float puddle_n = vnoise(world_pos.xz * 0.09) * 0.65 + vnoise(world_pos.xz * 0.22) * 0.35;
	float puddle = smoothstep(0.56, 0.78, puddle_n);

	if (is_runway) {
		base *= vec3(1.55, 1.58, 1.62);
		if (ax < 0.85 && step(0.38, fract(world_pos.z * 0.055)) > 0.5) {
			base = vec3(0.88, 0.90, 0.92);
			rgh = 0.52;
		}
		if (abs(ax - 24.5) < 0.45) {
			base = vec3(0.92, 0.70, 0.14);
			rgh = 0.50;
		}
		if (abs(world_pos.z - 28.0) < 4.5 && ax > 3.0 && ax < 22.0 && fract(world_pos.x * 0.35) > 0.42) {
			base = vec3(0.84, 0.86, 0.88);
		}
	} else {
		if (ax > road_half) {
			float tile = max(step(0.95, fract(world_pos.z * 0.35)), step(0.95, fract(world_pos.x * 0.35)));
			base = mix(base * 2.1, base * 1.15, tile);
			if (ax < road_half + 0.85) {
				base = vec3(0.42, 0.45, 0.49);
			}
			puddle *= 0.25;
		} else {
			if ((ax > 0.22 && ax < 0.48) || (ax > 0.68 && ax < 0.94)) {
				base = vec3(0.88, 0.64, 0.12);
				rgh = 0.55;
			}
			if (step(0.45, fract(world_pos.z * 0.09)) > 0.5 && (abs(ax - 7.2) < 0.18 || abs(ax - 14.4) < 0.18)) {
				base = vec3(0.82, 0.86, 0.90);
				rgh = 0.58;
			}
			if ((abs(world_pos.z + 12.0) < 2.2 || abs(world_pos.z - 32.0) < 2.2) && ax > 1.5 && ax < 20.5 && fract(world_pos.x * 0.42) > 0.45) {
				base = vec3(0.76, 0.80, 0.84);
			}
		}
	}

	// Wet rain puddles darken asphalt and create crisp mirror sky reflections!
	ALBEDO = base * mix(1.0, 0.55, puddle);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), puddle * 0.88);
	NORMAL_MAP_DEPTH = 1.25;
	ROUGHNESS = mix(rgh, 0.08, puddle);
	METALLIC = mix(0.04, 0.18, puddle);
	SPECULAR = mix(0.45, 0.90, puddle);
}
