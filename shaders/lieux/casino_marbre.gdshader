// Marbre noir veiné d'or des murs et des meubles du Casino LIFE, projeté selon la face (coordonnées du monde).
shader_type spatial;

#include "res://shaders/lieux/casino_motifs.gdshaderinc"

uniform vec3 fonce : source_color = vec3(0.10, 0.07, 0.11);
uniform vec3 clair : source_color = vec3(0.24, 0.17, 0.23);
uniform vec3 couleur_or : source_color = vec3(1.0, 0.68, 0.28);

uniform float lavis = 1.0;        // lumière rasante des murs de la salle (0 dehors)

varying vec3 pos_monde;
varying vec3 normale_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 a = abs(normale_monde);
	vec2 p = a.y > 0.7 ? pos_monde.xz : vec2(a.x > a.z ? pos_monde.z : pos_monde.x, pos_monde.y);
	float nuage = casino_bruit(p * 0.9);
	float veine = casino_veines(p * 0.9 + 3.0, max(fwidth(p.x), fwidth(p.y)));
	ALBEDO = mix(mix(fonce, clair, nuage), couleur_or, veine * 0.8);
	METALLIC = veine * 0.8;
	ROUGHNESS = 0.2;
	SPECULAR = 0.5;
	// Lumière rasante des corniches et des plinthes (peinte : aucune lampe de plus).
	float rasante = exp(-max(8.2 - pos_monde.y, 0.0) * 0.75) * 0.17 + exp(-max(pos_monde.y, 0.0) * 1.1) * 0.10 + 0.012;
	EMISSION = couleur_or * veine * 0.12 + vec3(1.0, 0.46, 0.17) * rasante * (0.6 + 0.6 * nuage) * lavis;
}
