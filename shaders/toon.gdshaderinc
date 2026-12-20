// Corpo do sombreamento toon, usado por toon.gdshader e toon_far.gdshader.
#ifdef TOON_FAR
// Névoa do fundo distante (só no toon_far)
uniform vec4 haze_color : source_color = vec4(0.82, 0.91, 0.97, 1.0);
uniform float haze_amount : hint_range(0.0, 1.0) = 0.4;
uniform float haze_begin = 120.0;
uniform float haze_end = 480.0;
#endif

// Cor base
uniform vec4 albedo : source_color = vec4(0.89, 0.64, 0.39, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, hint_default_white;

// Luz e sombra
uniform vec4 shadow_tint : source_color = vec4(0.557, 0.549, 0.784, 1.0); // #8E8CC8
uniform float shadow_tint_amount : hint_range(0.0, 1.0) = 0.5;
uniform float shadow_brightness : hint_range(0.0, 1.0) = 0.42;
uniform float ramp_softness : hint_range(0.01, 1.0) = 0.3;
uniform vec4 sky_color : source_color = vec4(0.62, 0.78, 0.96, 1.0);
uniform vec4 ground_color : source_color = vec4(0.91, 0.79, 0.63, 1.0); // #E8C9A0
uniform float ambient_strength : hint_range(0.0, 1.0) = 0.3;
uniform vec4 rim_color : source_color = vec4(1.0, 0.914, 0.769, 1.0); // #FFE9C4
uniform float rim_amount : hint_range(0.0, 1.0) = 0.25;
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.12;
uniform float specular_size : hint_range(1.0, 256.0) = 40.0;

// Noite (centro da cidade): 0 de dia, 1 de noite. Global, o Backdrop muda
// com RenderingServer.global_shader_parameter_set na troca de cenário.
global uniform float night_amount;
uniform vec4 night_sky_color : source_color = vec4(0.36, 0.42, 0.78, 1.0);
uniform vec4 night_ground_color : source_color = vec4(0.42, 0.36, 0.5, 1.0);
uniform float night_ambient : hint_range(0.0, 1.0) = 0.75; // quanto da luz ambiente sobra à noite
// Chuva (calçadão molhado): 0 seco, 1 chovendo. Global, como o night_amount.
// O que olha para cima escurece um pouco e ganha um reflexo largo de chão molhado.
global uniform float rain_amount;
uniform float wet_darken : hint_range(0.0, 1.0) = 0.22;
uniform float wet_specular : hint_range(0.0, 1.0) = 0.35;
uniform float wet_specular_size : hint_range(1.0, 256.0) = 12.0;
// Brilho próprio (janelas, postes, letreiros): vem do alfa da cor dos
// vértices, invertido (alfa 1 = sem brilho), como o build_scenery.py pinta.
uniform float glow_strength : hint_range(0.0, 8.0) = 2.4;

// Textura pintada: leve variação de cor para não parecer plástico
uniform float paint_noise : hint_range(0.0, 0.3) = 0.05;
uniform float paint_scale = 2.5;

// Padrão procedural: 0 nenhum, 1 paralelepípedo, 2 tábuas, 3 enxaimel,
// 4 listras diagonais, 5 pata (moeda)
uniform int pattern : hint_range(0, 5) = 0;
uniform vec4 pattern_color : source_color = vec4(0.3, 0.2, 0.15, 1.0);
uniform float pattern_scale = 1.0;
uniform bool pattern_world_space = false;

varying vec3 v_local;
varying vec3 v_local_normal;
varying vec3 v_world;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Paralelepípedos em fileiras desencontradas. x: rejunte, y: variação da pedra.
vec2 cobble(vec2 p) {
	p *= pattern_scale * vec2(2.4, 3.2);
	float row = floor(p.y);
	p.x += mod(row, 2.0) * 0.5;
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	vec2 d = abs(f) - vec2(0.36, 0.33);
	float edge = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - 0.08;
	float mortar = smoothstep(-0.03, 0.04, edge);
	return vec2(mortar, hash21(cell) - 0.5);
}

// Tábuas de madeira na horizontal, com frestas escuras.
vec2 planks(vec2 p) {
	float v = p.y * pattern_scale * 4.0;
	float board = floor(v);
	float f = fract(v);
	float gap = 1.0 - smoothstep(0.0, 0.07, f) * smoothstep(1.0, 0.93, f);
	float grain = value_noise(vec2(p.x * 1.5, v * 6.0 + board * 7.0)) - 0.5;
	return vec2(gap, (hash21(vec2(board, 3.0)) - 0.5) * 0.8 + grain * 0.4);
}

// Vigas de enxaimel: montantes, frechais e diagonais em vãos alternados.
float timber(vec2 p) {
	float bay = 1.6 / pattern_scale;
	float beam = 0.09 / pattern_scale;
	float x = p.x / bay;
	float cell = floor(x);
	float fx = fract(x);
	float half_w = beam / bay * 0.5;
	float post = step(fx, half_w) + step(1.0 - half_w, fx);
	float y = p.y;
	float rails = step(abs(y - 0.95), beam * 0.5) + step(abs(y + 0.2), beam * 0.5) + step(abs(y + 1.15), beam * 0.6);
	float diag_y = mix(-0.2, 0.95, mod(cell, 2.0) < 1.0 ? fx : 1.0 - fx);
	float diag = step(abs(y - diag_y), beam * 0.6) * step(-0.2, y) * step(y, 0.95) * step(fx, 0.5);
	return clamp(rails + post * step(y, 1.0) + diag, 0.0, 1.0);
}

float stripes(vec2 p) {
	return step(0.5, fract((p.x + p.y) * pattern_scale * 1.25));
}

// Marca de pata no centro de um disco (eixo local Y).
float paw(vec2 p) {
	p /= max(pattern_scale, 0.001);
	float pad = 1.0 - smoothstep(0.085, 0.1, length((p - vec2(0.0, -0.05)) * vec2(1.0, 1.25)));
	float toes = 0.0;
	toes += 1.0 - smoothstep(0.035, 0.048, length(p - vec2(-0.105, 0.06)));
	toes += 1.0 - smoothstep(0.035, 0.048, length(p - vec2(-0.04, 0.125)));
	toes += 1.0 - smoothstep(0.035, 0.048, length(p - vec2(0.04, 0.125)));
	toes += 1.0 - smoothstep(0.035, 0.048, length(p - vec2(0.105, 0.06)));
	return clamp(pad + toes, 0.0, 1.0);
}

void vertex() {
	v_local = VERTEX;
	v_local_normal = NORMAL;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// COLOR vem branco quando a malha não tem cor nos vértices
	vec3 base = albedo.rgb * texture(albedo_texture, UV).rgb * COLOR.rgb;
	vec3 p = pattern_world_space ? v_world : v_local;

	if (pattern == 1) {
		vec2 c = cobble(p.xz);
		base *= 1.0 + c.y * 0.22;
		base = mix(base, pattern_color.rgb, c.x);
	} else if (pattern == 2) {
		// tábuas correm no eixo mais comprido da face
		vec2 uv = abs(v_local_normal.x) > 0.5 ? p.zy : p.xy;
		if (abs(v_local_normal.y) > 0.5) {
			uv = p.xz;
		}
		vec2 b = planks(uv);
		base *= 1.0 + b.y * 0.25;
		base = mix(base, pattern_color.rgb, b.x);
	} else if (pattern == 3) {
		vec2 uv = vec2(p.x + p.z, p.y);
		base = mix(base, pattern_color.rgb, timber(uv) * step(abs(v_local_normal.y), 0.5));
	} else if (pattern == 4) {
		base = mix(base, pattern_color.rgb, stripes(vec2(p.x + p.z, p.y)));
	} else if (pattern == 5) {
		base = mix(base, pattern_color.rgb, paw(p.xz) * step(0.5, abs(v_local_normal.y)));
	}

	float n = value_noise(v_world.xz * paint_scale + v_world.y * 1.7) + value_noise(v_world.zy * paint_scale * 2.3) * 0.5;
	base *= 1.0 + (n / 1.5 - 0.5) * paint_noise * 2.0;

#ifdef TOON_FAR
	// fundo distante: névoa própria, mais leve que a do ambiente, para a serra
	// continuar com cor e forma lá longe
	float far_t = smoothstep(haze_begin, haze_end, length(v_world - CAMERA_POSITION_WORLD));
	base = mix(base, haze_color.rgb, far_t * haze_amount);
#endif

	// molhado: só nas faces viradas para cima (rua, calçada, telhados)
	vec3 up_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float wet = rain_amount * smoothstep(0.5, 0.9, up_normal.y);
	base *= 1.0 - wet_darken * wet;

	ALBEDO = base;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;

	// luz do céu por cima, rebatida quente por baixo
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float hemi_t = world_normal.y * 0.5 + 0.5;
	vec3 hemi = mix(ground_color.rgb, sky_color.rgb, hemi_t);
	vec3 night_hemi = mix(night_ground_color.rgb, night_sky_color.rgb, hemi_t) * night_ambient;
	hemi = mix(hemi, night_hemi, night_amount);
	EMISSION = base * hemi * ambient_strength + base * (1.0 - COLOR.a) * glow_strength;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float ramp = smoothstep(-ramp_softness * 0.5, ramp_softness * 0.5, ndotl - 0.1);
	float lit = ramp * ATTENUATION;
	vec3 shade = mix(vec3(1.0), shadow_tint.rgb, shadow_tint_amount) * shadow_brightness;
	DIFFUSE_LIGHT += mix(shade, vec3(1.0), lit) * LIGHT_COLOR / PI;

	vec3 half_vector = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, half_vector), 0.0), specular_size);
	spec = smoothstep(0.3, 0.7, spec) * specular_amount * lit;
	// reflexo largo do chão molhado
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float wet_spec = pow(max(dot(NORMAL, half_vector), 0.0), wet_specular_size);
	spec += smoothstep(0.2, 0.8, wet_spec) * wet_specular * rain_amount * smoothstep(0.5, 0.9, up) * ATTENUATION;

	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_mask = smoothstep(1.0 - rim_width, 1.0, rim) * smoothstep(0.0, 0.4, ndotl + 0.2) * ATTENUATION;
	SPECULAR_LIGHT += (spec + rim_mask * rim_amount) * rim_color.rgb * LIGHT_COLOR / PI;
}
