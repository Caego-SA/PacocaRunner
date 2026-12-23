// Pedras da fase secreta: rocha pintada com borda de neon. Com `heat`, vira
// meteoro: rachaduras de lava acesas. A luz é própria (sem sol), para a pedra
// aparecer igual de qualquer lado. Funciona no mobile e no gl_compatibility.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 light_color : source_color = vec4(0.62, 0.5, 0.95, 1.0);
uniform vec4 dark_color : source_color = vec4(0.2, 0.12, 0.42, 1.0);
uniform vec4 rim_color : source_color = vec4(0.95, 0.35, 0.95, 1.0);
uniform vec4 lava_color : source_color = vec4(1.0, 0.45, 0.08, 1.0);
uniform float heat : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local;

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

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	// luz de cima e da esquerda da tela
	float lit = smoothstep(-0.3, 0.7, dot(NORMAL, normalize(vec3(-0.4, 0.8, 0.45))));
	vec3 color = mix(dark_color.rgb, light_color.rgb, lit);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	color += rim_color.rgb * rim * 0.7;
	float crack = 1.0 - smoothstep(0.0, 0.13, abs(noise3(v_local * 4.5) - 0.5));
	color = mix(color, lava_color.rgb * 1.9, crack * heat);
	ALBEDO = color;
}
