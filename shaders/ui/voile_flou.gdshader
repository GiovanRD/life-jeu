// Voile derrière un panneau (résultats) : l'image du jeu floutée à peu de frais (niveau de mipmap de
// l'écran), assombrie et teintée de violet, avec un vignettage. `force` va de 0 (rien) à 1.
shader_type canvas_item;

uniform sampler2D ecran : hint_screen_texture, filter_linear_mipmap;
uniform float force : hint_range(0.0, 1.0) = 1.0;
uniform float flou = 3.0;
uniform vec4 teinte : source_color = vec4(0.12, 0.04, 0.2, 1.0);

void fragment() {
	vec3 image = textureLod(ecran, SCREEN_UV, flou * force).rgb;
	vec2 c = SCREEN_UV - 0.5;
	float vignette = smoothstep(0.25, 0.85, length(c * vec2(1.3, 1.0)));
	vec3 voile = mix(image, image * 0.55 + teinte.rgb * 0.35, 0.65);
	voile = mix(voile, teinte.rgb * 0.4, vignette * 0.7);
	COLOR = vec4(mix(image, voile, force), 1.0);
}
