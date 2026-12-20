// Sombreamento cel shading: luz em faixas + brilho de borda (rim light).
// Um único material para todo o jogo; muda só a cor ou a textura.
shader_type spatial;

uniform vec4 albedo : source_color = vec4(0.8, 0.56, 0.33, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, hint_default_white;
uniform int bands : hint_range(2, 5) = 3;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.5;
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.35;
uniform float rim_width : hint_range(0.0, 1.0) = 0.3;

void fragment() {
	ALBEDO = albedo.rgb * texture(albedo_texture, UV).rgb;
}

void light() {
	float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float stepped = floor(ndotl * float(bands)) / float(bands - 1);
	float lit = mix(1.0 - shadow_strength, 1.0, clamp(stepped, 0.0, 1.0));
	DIFFUSE_LIGHT += lit * LIGHT_COLOR / PI;

	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim_mask = step(1.0 - rim_width, rim) * step(0.01, ndotl);
	SPECULAR_LIGHT += rim_mask * rim_amount * rim_color.rgb * LIGHT_COLOR / PI;
}
