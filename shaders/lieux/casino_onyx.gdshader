// Façade lumineuse du bar : onyx doré éclairé par-derrière, plus vif au ras du sol et sous le plateau.
// UV.x = longueur en mètres, UV.y = hauteur (0 en bas, 1 en haut).
shader_type spatial;

#include "res://shaders/lieux/casino_motifs.gdshaderinc"

uniform vec3 ambre : source_color = vec3(1.0, 0.56, 0.20);
uniform vec3 creme : source_color = vec3(1.0, 0.84, 0.62);
uniform float energie = 1.0;

void fragment() {
	vec2 p = vec2(UV.x, UV.y * 1.1);
	float v = casino_bruit(p * vec2(1.6, 3.0) + casino_bruit(p * 2.3) * 2.0);
	float veine = 1.0 - smoothstep(0.0, 0.07, abs(v - 0.5));
	float bords = exp(-UV.y * 5.0) + exp(-(1.0 - UV.y) * 7.0);
	vec3 c = mix(ambre * 0.55, creme * 0.7, v);
	c = mix(c, vec3(0.25, 0.10, 0.04), veine * 0.55);
	float panneau = smoothstep(0.0, 0.02, abs(fract(UV.x / 1.05) - 0.5) - 0.02);
	ALBEDO = c * 0.5 * panneau;
	ROUGHNESS = 0.18;
	EMISSION = c * energie * (0.28 + bords * 0.85) * panneau;
}
