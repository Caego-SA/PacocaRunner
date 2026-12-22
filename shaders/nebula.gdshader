// Céu da fase secreta: nebulosas coloridas numa esfera em volta da câmera. A
// conta é feita nos vértices (a esfera tem muitos), então quase não pesa no
// celular. Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 deep_color : source_color = vec4(0.03, 0.015, 0.12, 1.0);
uniform vec4 violet_color : source_color = vec4(0.32, 0.08, 0.62, 1.0);
uniform vec4 pink_color : source_color = vec4(0.85, 0.13, 0.55, 1.0);
uniform vec4 cyan_color : source_color = vec4(0.04, 0.45, 0.72, 1.0);

varying vec3 v_color;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 e = vec2(0.0, 1.0);
	float a = mix(mix(hash31(i + e.xxx), hash31(i + e.yxx), f.x), mix(hash31(i + e.xyx), hash31(i + e.yyx), f.x), f.y);
	float b = mix(mix(hash31(i + e.xxy), hash31(i + e.yxy), f.x), mix(hash31(i + e.xyy), hash31(i + e.yyy), f.x), f.y);
	return mix(a, b, f.z);
}

float clouds(vec3 p) {
	return noise3(p) * 0.55 + noise3(p * 2.1 + 7.0) * 0.3 + noise3(p * 4.3 + 19.0) * 0.15;
}

void vertex() {
	vec3 d = normalize(VERTEX);
	float violet = smoothstep(0.35, 0.75, clouds(d * 1.8 + 3.0));
	float pink = smoothstep(0.5, 0.8, clouds(d * 2.4 + 21.0));
	float cyan = smoothstep(0.5, 0.82, clouds(d * 2.2 + 47.0));
	v_color = mix(deep_color.rgb, violet_color.rgb, violet * 0.75);
	v_color = mix(v_color, pink_color.rgb, pink * 0.6);
	v_color = mix(v_color, cyan_color.rgb, cyan * 0.6);
}

void fragment() {
	ALBEDO = v_color;
}
