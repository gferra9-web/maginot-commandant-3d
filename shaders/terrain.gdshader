shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D ground_tex : filter_linear, repeat_disable;
uniform sampler2D overlay_tex : filter_linear, repeat_disable;
uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;
uniform float overlay_on = 0.0;
uniform float world_half = 240.0;
uniform float water_y = 0.6;
uniform float use_ground = 1.0;

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = (wpos.xz + world_half) / (2.0 * world_half);
	vec4 g = texture(ground_tex, uv) * use_ground;
	float n1 = texture(detail_noise, wpos.xz * 0.004).r;
	float n2 = texture(detail_noise, wpos.xz * 0.05).r;
	float n3 = texture(detail_noise, wpos.xz * 0.3).r;
	vec3 grass = mix(vec3(0.28, 0.40, 0.16), vec3(0.44, 0.52, 0.22), n1);
	grass *= 0.82 + 0.25 * n2 + 0.12 * n3;
	vec3 col = grass;
	// parcelles de champs
	vec2 fid = floor(vec2(wpos.x / 46.0, wpos.z / 34.0) + vec2(n1 * 0.6, n1 * 0.4));
	float fh = hash(fid);
	if (fh > 0.52) {
		vec3 c = fh > 0.86 ? vec3(0.66, 0.58, 0.30) : (fh > 0.70 ? vec3(0.46, 0.37, 0.24) : vec3(0.52, 0.58, 0.26));
		float stripes = 0.92 + 0.08 * sin(wpos.x * 1.7 + fh * 20.0);
		col = c * stripes * (0.88 + 0.2 * n2 + 0.08 * n3);
	}
	// sous-bois
	col = mix(col, vec3(0.17, 0.22, 0.10) * (0.8 + 0.4 * n3), g.g);
	// pentes rocheuses
	float slope = 1.0 - wnorm.y;
	col = mix(col, vec3(0.47, 0.44, 0.38) * (0.75 + 0.4 * n3), smoothstep(0.22, 0.42, slope));
	// berges
	col = mix(col, vec3(0.42, 0.38, 0.27) * (0.8 + 0.3 * n3), 1.0 - smoothstep(water_y + 0.2, water_y + 1.6, wpos.y));
	// routes et chemins
	col = mix(col, vec3(0.58, 0.51, 0.39) * (0.85 + 0.25 * n3), g.r);
	if (overlay_on > 0.5) {
		vec4 o = texture(overlay_tex, uv);
		col = mix(col * 0.85, o.rgb, o.a);
		vec2 gl = abs(fract(wpos.xz / 25.0) - 0.5);
		float line = smoothstep(0.47, 0.49, max(gl.x, gl.y));
		col = mix(col, vec3(1.0), line * 0.18);
	}
	ALBEDO = pow(col, vec3(2.2));
	ROUGHNESS = 0.95;
}
