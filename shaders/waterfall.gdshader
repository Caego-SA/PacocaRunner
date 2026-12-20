shader_type spatial;
// Água da cachoeira do Piraí: faixas claras descendo, mais espuma embaixo.
// Sem luz (a água brilha por conta própria) e sem textura: funciona no
// renderizador mobile e no gl_compatibility.
render_mode unshaded, cull_disabled;

uniform vec4 water_color : source_color = vec4(0.62, 0.84, 0.92, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float speed = 0.35; // quanto a água desce por segundo (em UV)
uniform float stripes = 9.0; // faixas na largura
uniform float foam_start = 0.82; // a partir de onde (UV.y) vira espuma

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float column = floor(uv.x * stripes);
	float offset = hash(vec2(column, 1.0));
	float flow = fract(uv.y * 3.0 - TIME * speed * (0.8 + offset * 0.5) + offset);
	float streak = smoothstep(0.55, 0.75, flow) * (1.0 - smoothstep(0.75, 0.95, flow));
	float foam = smoothstep(foam_start, 1.0, uv.y);
	vec3 color = mix(water_color.rgb, foam_color.rgb, clamp(streak * 0.7 + foam, 0.0, 1.0));
	// bordas um pouco mais escuras, como a pedra molhada atrás
	float edge = smoothstep(0.0, 0.12, uv.x) * smoothstep(0.0, 0.12, 1.0 - uv.x);
	ALBEDO = mix(water_color.rgb * 0.75, color, edge);
}
