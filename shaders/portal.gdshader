// Espiral do portal da fase secreta: pequena e discreta na caçamba do centro,
// gigante na saída do espaço. Funciona no mobile e no gl_compatibility.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 dark_color : source_color = vec4(0.05, 0.02, 0.16, 1.0);
uniform vec4 inner_color : source_color = vec4(0.13, 0.9, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.85, 0.2, 1.0, 1.0);
uniform float energy = 1.0;
uniform float arms = 3.0;
uniform float twist = 5.0;
uniform float speed = 2.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float wave = sin(angle * arms + log(max(r, 0.02)) * twist * 1.4 + TIME * speed);
	float arm = smoothstep(-0.1, 0.7, wave) * smoothstep(1.0, 0.8, r);
	float core = smoothstep(0.28, 0.0, r);
	float border = smoothstep(0.82, 0.9, r) * smoothstep(1.0, 0.95, r);
	vec3 tint = mix(inner_color.rgb, outer_color.rgb, smoothstep(0.1, 0.85, r));
	ALBEDO = dark_color.rgb + tint * energy * (arm * 0.8 + core + border);
	ALPHA = smoothstep(1.0, 0.96, r);
}
