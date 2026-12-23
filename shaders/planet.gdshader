// Planeta do fundo da fase secreta: faixas pintadas, lado escuro lilás e borda
// acesa. Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 color_a : source_color = vec4(1.0, 0.55, 0.3, 1.0);
uniform vec4 color_b : source_color = vec4(0.95, 0.25, 0.55, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.7, 0.95, 1.0);
uniform vec4 shade_color : source_color = vec4(0.2, 0.12, 0.45, 1.0);
uniform vec3 light_direction = vec3(-0.6, 0.6, 0.5);
uniform float bands = 7.0;

varying vec3 v_local;
varying vec3 v_normal;

void vertex() {
	v_local = normalize(VERTEX);
	v_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float wave = v_local.y * bands + sin(v_local.x * 5.0) * 0.35 + sin(v_local.z * 7.0) * 0.2;
	vec3 base = mix(color_a.rgb, color_b.rgb, smoothstep(0.3, 0.7, sin(wave) * 0.5 + 0.5));
	float lit = smoothstep(-0.25, 0.45, dot(normalize(v_normal), normalize(light_direction)));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(base * shade_color.rgb, base, lit) + rim_color.rgb * rim * mix(0.35, 1.0, lit);
}
