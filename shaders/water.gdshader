shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;

uniform vec3 deep : source_color = vec3(0.08, 0.20, 0.24);
uniform vec3 light : source_color = vec3(0.28, 0.44, 0.44);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float w1 = sin(wpos.x * 0.9 + TIME * 1.4 + sin(wpos.z * 0.3));
	float w2 = sin(wpos.z * 1.3 - TIME * 1.1 + wpos.x * 0.25);
	float w = (w1 + w2) * 0.5;
	ALBEDO = mix(deep, light, 0.35 + 0.15 * w);
	NORMAL_MAP = normalize(vec3(0.5 + 0.06 * w1, 0.5 + 0.06 * w2, 1.0));
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
	ALPHA = 0.82;
}
