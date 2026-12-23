// Piso da fase secreta: placa escura com linhas de neon que mudam de cor ao
// longo da pista. UV = (metros à direita do meio, metros desde a chegada);
// UV2.x = face (0 em cima, 1 embaixo, 2 lateral acesa), UV2.y = beira de vão.
// Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 deck_color : source_color = vec4(0.075, 0.04, 0.2, 1.0);
uniform vec4 deck_color_far : source_color = vec4(0.13, 0.06, 0.32, 1.0);
uniform vec4 warning_color : source_color = vec4(1.0, 0.42, 0.1, 1.0);
uniform float lane_width = 2.5;
uniform float cell_length = 5.0; // metros entre as linhas atravessadas
uniform float color_length = 220.0; // metros para dar a volta nas cores
uniform float energy = 1.5;
uniform float pulse_speed = 0.9; // pulsos de luz que correm para a frente

// Ciano, rosa, laranja e verde-limão, uma emendando na outra.
vec3 neon(float t) {
	t = fract(t) * 4.0;
	vec3 a = vec3(0.02, 0.78, 1.0);
	vec3 b = vec3(1.0, 0.05, 0.6);
	vec3 c = vec3(1.0, 0.45, 0.03);
	vec3 d = vec3(0.35, 1.0, 0.05);
	vec3 color = mix(a, b, smoothstep(0.0, 1.0, t));
	color = mix(color, c, smoothstep(1.0, 2.0, t));
	color = mix(color, d, smoothstep(2.0, 3.0, t));
	return mix(color, a, smoothstep(3.0, 4.0, t));
}

// Linha de meia largura `width` na distância d, sem serrilhado.
float line(float d, float width) {
	float blur = max(fwidth(d), 0.001);
	return 1.0 - smoothstep(width, width + blur * 1.5, d);
}

void fragment() {
	vec3 glow = neon(UV.y / color_length);
	vec3 color;
	if (UV2.x > 1.5) {
		color = mix(glow, warning_color.rgb, UV2.y) * energy;
	} else {
		float lane = UV.x / lane_width + 0.5;
		float divider = abs(fract(lane + 0.5) - 0.5) * lane_width; // até a divisa mais próxima
		float cross_line = abs(fract(UV.y / cell_length + 0.5) - 0.5) * cell_length;
		float lines = line(divider, 0.045);
		float halo = exp(-divider * 5.0) * 0.35 + exp(-cross_line * 6.0) * 0.12;
		lines = max(lines, line(cross_line, 0.03) * 0.55);
		float checker = mod(floor(lane) + floor(UV.y / cell_length), 2.0);
		color = mix(deck_color.rgb, deck_color_far.rgb, checker);
		float wave = fract(TIME * pulse_speed - UV.y / 40.0);
		float pulse = pow(1.0 - wave, 6.0) * smoothstep(0.0, 0.05, wave);
		color += glow * (halo + lines * energy + pulse * 0.16);
		if (UV2.x > 0.5) {
			color *= 0.6; // a parte de baixo é mais apagada
		}
		float hazard = step(0.5, fract((UV.x + UV.y) * 1.2));
		color = mix(color, warning_color.rgb * mix(0.35, energy, hazard), UV2.y);
	}
	ALBEDO = color;
}
