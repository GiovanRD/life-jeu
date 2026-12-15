// Voûte étoilée au-dessus du lustre : nuit violette, voiles de lumière, étoiles qui scintillent.
// `constellation` : 0 = rien, 1 = les étoiles dessinent un grand papillon (quand on réveille celui de l'alcôve).
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://shaders/lieux/casino_motifs.gdshaderinc"

uniform float constellation = 0.0;

varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

float etoiles(vec2 p, float seuil, float t) {
	vec2 i = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = casino_hash(i);
	vec2 o = (vec2(casino_hash(i + 3.0), casino_hash(i + 8.0)) - 0.5) * 0.7;
	float eclat = 0.6 + 0.4 * sin(t * (1.0 + h * 2.0) + h * 40.0);
	return step(seuil, h) * eclat * smoothstep(0.16, 0.0, length(f - o));
}

void fragment() {
	vec2 p = pos.xz;                  // repère centré sous le dôme, en mètres
	float r = length(p) / 11.4;
	float voile = casino_bruit(p * 0.28 + 4.0) * 0.6 + casino_bruit(p * 0.75) * 0.4;
	vec3 c = mix(vec3(0.010, 0.012, 0.060), vec3(0.055, 0.022, 0.150), voile);
	float traine = smoothstep(0.17, 0.0, abs(casino_bruit(p * 0.22 + vec2(TIME * 0.01, 0.0)) - 0.5));
	c += vec3(0.22, 0.06, 0.50) * traine * voile * 0.55;
	float e = etoiles(p * 2.2, 0.55, TIME) * 1.3 + etoiles(p * 4.5 + 11.0, 0.60, TIME) * 0.7;
	c += mix(vec3(0.75, 0.80, 1.0), vec3(1.0, 0.82, 0.55), casino_hash(floor(p * 2.2) + 2.0)) * e * 1.4;
	if (constellation > 0.001) {
		vec3 m = casino_papillon(vec2(p.x, -p.y) / 8.5, 0.01);
		float point = etoiles(p * 5.0, 0.15, TIME * 2.0);
		c += vec3(1.0, 0.70, 0.30) * (m.x * 0.8 + m.x * point * 4.0 + m.y * 0.08) * constellation * smoothstep(1.1, 0.6, length(p) / 8.5 / max(constellation, 0.01));
	}
	c += vec3(1.0, 0.52, 0.18) * smoothstep(0.90, 1.02, r) * 0.16;      // lueur de la couronne d'ampoules
	ALBEDO = c;
}
