// Page d'un grand livre ouvert : UV.x = 0 à la reliure, 1 au bord ; UV.y = 0 en haut de page.
// UV.x négatif : tranche du papier. Lignes d'écriture, papillon enluminé, lumière d'or qui sort de la reliure.
shader_type spatial;

uniform vec3 papier : source_color = vec3(0.93, 0.80, 0.56);
uniform vec3 encre : source_color = vec3(0.30, 0.15, 0.07);
uniform vec3 dorure : source_color = vec3(1.0, 0.68, 0.26);
uniform float lueur = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ellipse(vec2 p, vec2 c, vec2 r, float a) {
	p -= c;
	float s = sin(a);
	float co = cos(a);
	return length(vec2(co * p.x + s * p.y, -s * p.x + co * p.y) / r);
}

void fragment() {
	if (UV.x < 0.0) {
		float feuillet = 0.82 + 0.18 * sin(UV.y * 160.0);
		ALBEDO = papier * feuillet * 0.85;
		ROUGHNESS = 0.9;
		EMISSION = dorure * 0.06 * lueur;
	} else {
		float lignes = 17.0;
		float rang = floor(UV.y * lignes);
		float y = fract(UV.y * lignes);
		float mot = floor(UV.x * 26.0 + hash(vec2(rang, 1.0)) * 3.0);
		float marge = step(0.12, UV.x) * step(UV.x, 0.90) * step(2.0, rang) * step(rang, lignes - 3.0);
		float texte = step(0.35, y) * step(y, 0.62) * step(0.16, hash(vec2(mot, rang))) * marge;
		// Papillon enluminé au milieu de la page.
		vec2 p = vec2(abs(UV.x - 0.52) * 2.6, (0.42 - UV.y) * 3.0);
		float aile = min(ellipse(p, vec2(0.42, 0.26), vec2(0.42, 0.27), 0.5), ellipse(p, vec2(0.27, -0.26), vec2(0.27, 0.21), -0.6));
		float trait = step(aile, 1.0) * max(smoothstep(0.78, 0.86, aile), 1.0 - smoothstep(0.0, 0.06, abs(sin(atan(p.y, p.x) * 5.0)) * length(p)));
		texte *= step(1.35, aile);
		float pres = exp(-UV.x * 5.0);
		vec3 c = mix(papier, encre, texte * 0.75) * mix(1.0, 0.75, exp(-UV.x * 18.0));
		ALBEDO = mix(c, dorure, trait);
		ROUGHNESS = mix(0.85, 0.35, trait);
		METALLIC = trait * 0.5;
		EMISSION = dorure * lueur * (trait * 2.4 + pres * 1.5 * (0.85 + 0.15 * sin(TIME * 1.7)) + 0.10);
	}
}
