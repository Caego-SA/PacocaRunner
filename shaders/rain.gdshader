shader_type canvas_item;
// Chuva na tela (calçadão com chuva): pingos finos e inclinados caindo em
// três camadas (perto, meio e longe), mais um véu cinza leve.
// Funciona no Mobile e no Compatibility.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 0.5625; // largura / altura da tela
uniform float slant = 0.12; // inclinação dos pingos (vento)
uniform float speed = 1.6; // telas por segundo da camada da frente
uniform float columns = 70.0; // colunas de pingos da camada da frente
uniform vec4 drop_color : source_color = vec4(0.86, 0.9, 0.97, 0.7);
uniform vec4 veil_color : source_color = vec4(0.55, 0.6, 0.68, 0.12);

float hash(float n) {
	return fract(sin(n * 127.1 + 11.7) * 43758.5453);
}

// Uma camada de pingos: scale encolhe os pingos e deixa a camada mais lenta.
float drops(vec2 uv, float scale, float seed) {
	vec2 p = vec2(uv.x * aspect + uv.y * slant, uv.y);
	float cols = columns / scale;
	float col = floor(p.x * cols);
	float local = fract(p.x * cols);
	float h = hash(col + seed);
	float len = mix(0.05, 0.11, hash(col + seed + 3.1)) * scale;
	float fall = fract(p.y - TIME * speed * scale * (0.8 + 0.4 * h) - h * 9.0);
	// duas gotas por coluna, desencontradas
	float streak = smoothstep(0.0, len * 0.2, fall) * (1.0 - smoothstep(len * 0.6, len, fall));
	float fall2 = fract(fall + 0.5);
	streak += smoothstep(0.0, len * 0.2, fall2) * (1.0 - smoothstep(len * 0.6, len, fall2)) * step(0.5, hash(col + seed + 5.7));
	float thin = 1.0 - smoothstep(0.0, 0.12, abs(local - 0.5));
	return streak * thin * step(0.35, hash(col + seed + 1.3));
}

void fragment() {
	float d = drops(UV, 1.0, 0.0) + drops(UV, 0.6, 17.0) * 0.7 + drops(UV, 0.35, 41.0) * 0.45;
	vec4 veil = vec4(veil_color.rgb, veil_color.a * intensity);
	vec4 rain = vec4(drop_color.rgb, clamp(d, 0.0, 1.0) * drop_color.a * intensity);
	COLOR = mix(veil, rain, rain.a);
	COLOR.a = max(veil.a, rain.a);
}
