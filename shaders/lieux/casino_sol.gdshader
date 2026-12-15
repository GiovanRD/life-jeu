// Sol du Casino LIFE : grandes dalles de marbre noir veinées d'or, papillons incrustés, rosace sous le lustre.
// Les reflets sont calculés à la main (pas de miroir ni de seconde caméra) : le rayon réfléchi est comparé aux
// grandes lumières de la salle, à la couronne dorée et au plafond étoilé. Positions : les mêmes que casino.gd.
shader_type spatial;
render_mode ambient_light_disabled;

#include "res://shaders/lieux/casino_motifs.gdshaderinc"

uniform vec2 joueur = vec2(9999.0);       // position du joueur (monde) : les papillons s'allument sous ses pas
uniform float feu = 1.0;                  // force des lumières de la salle
uniform float fete = 0.0;                 // 1 = les papillons du sol passent au violet
uniform vec3 couleur_or : source_color = vec3(1.0, 0.66, 0.25);

const vec2 CENTRE = vec2(20.0, -157.0);
const vec2 DOME = vec2(0.0, -1.0);
const float PLAFOND = 8.8;
const float RAYON = 11.4;

// Lumières reflétées : position (repère du casino) et largeur ; puis couleur.
const int NB = 11;
const vec4 FEUX[11] = vec4[](
	vec4(0.0, 6.9, -1.0, 2.1), vec4(16.0, 1.0, 4.5, 2.2), vec4(17.2, 5.2, 4.5, 2.4), vec4(20.6, 2.4, 4.5, 1.6),
	vec4(-15.5, 3.4, -11.5, 2.0), vec4(0.0, 4.4, -17.0, 1.7), vec4(8.2, 1.8, -12.6, 1.3), vec4(11.6, 1.8, -9.4, 1.3),
	vec4(0.0, 6.2, -12.9, 1.8), vec4(-20.8, 3.6, 4.0, 1.0), vec4(-8.5, 1.1, 3.0, 1.0));
const vec3 TEINTES[11] = vec3[](
	vec3(1.9, 1.15, 0.45), vec3(1.5, 0.72, 0.22), vec3(0.9, 0.50, 0.18), vec3(1.0, 0.62, 0.30),
	vec3(0.55, 0.38, 1.35), vec3(1.2, 0.66, 0.24), vec3(0.75, 0.22, 1.1), vec3(0.95, 0.30, 0.85),
	vec3(0.95, 0.55, 0.20), vec3(0.9, 0.5, 0.18), vec3(0.30, 0.20, 0.08));

// Papillons incrustés : x, z, taille, angle.
const vec4 PAPILLONS[7] = vec4[](
	vec4(4.3, 6.0, 1.15, 0.25), vec4(9.4, 3.2, 0.95, -0.5), vec4(6.2, -5.2, 1.05, 0.5), vec4(-4.6, -7.4, 1.0, -0.3),
	vec4(-13.4, 10.6, 1.05, 0.2), vec4(-16.6, -2.2, 0.95, -0.4), vec4(11.4, 11.4, 0.95, -0.2));

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float trait(float d, float demi) {
	float l = fwidth(d) + 0.002;
	return 1.0 - smoothstep(demi, demi + l, abs(d));
}

void fragment() {
	vec2 p = pos_monde.xz - CENTRE;
	vec2 d = p - DOME;
	float r = length(d);

	// Dalles en diagonale, rosace sous le dôme.
	vec2 q = vec2(p.x + p.y, p.x - p.y) * 0.7071 / 2.1;
	vec2 id = floor(q);
	vec2 f = abs(fract(q) - 0.5);
	float joint = trait(0.5 - max(f.x, f.y), 0.004);
	float nuance = casino_hash(id + 40.0);
	float nuage = casino_bruit(p * 0.55 + nuance * 9.0);
	float px = max(fwidth(p.x), fwidth(p.y));
	float veine = casino_veines(p + nuance * 3.0, px);

	vec3 c = mix(vec3(0.008, 0.007, 0.013), vec3(0.036, 0.027, 0.046), nuage * 0.7 + nuance * 0.3);
	float dore = max(joint * 0.35, veine * 0.75);
	float angle = atan(d.y, d.x);
	float rosace = max(trait(r - 10.9, 0.05), trait(r - 10.55, 0.02));
	rosace = max(rosace, max(trait(r - 4.6, 0.045), trait(r - 4.3, 0.018)));
	float etoile = abs(sin(angle * 4.0)) * r;
	rosace = max(rosace, trait(etoile, 0.03) * step(4.6, r) * step(r, 10.55));
	rosace = max(rosace, trait(r - 4.3 * (0.62 + 0.30 * abs(cos(angle * 4.0))), 0.025) * step(r, 4.3));
	dore = max(dore, rosace * 0.9);

	// Papillons d'or : ils s'allument quand on marche dessus.
	float papillon = 0.0;
	float allume = 0.0;
	px = min(px * 1.2, 0.2);
	for (int i = 0; i < 7; i++) {
		vec2 e = p - PAPILLONS[i].xy;
		float t = PAPILLONS[i].z;
		if (dot(e, e) < t * t * 2.0) {
			float a = PAPILLONS[i].w;
			e = vec2(cos(a) * e.x - sin(a) * e.y, sin(a) * e.x + cos(a) * e.y) / t;
			vec3 m = casino_papillon(vec2(e.x, -e.y), px);
			float pres = 1.0 - smoothstep(0.8, 3.2, distance(joueur, PAPILLONS[i].xy + CENTRE));
			papillon = max(papillon, m.x);
			allume = max(allume, (m.x * (0.85 + 2.6 * pres) + m.y * 0.10 * (0.4 + pres * 2.0) + m.z * 0.05 * (1.0 + pres * 3.0)));
		}
	}
	dore = max(dore, papillon);

	// Reflets.
	vec3 vue = normalize(pos_monde - CAMERA_POSITION_WORLD);
	vec2 onde = (vec2(casino_hash(id), casino_hash(id + 5.0)) - 0.5) * 0.018
			+ (vec2(casino_bruit(p * 2.3), casino_bruit(p * 2.3 + 31.0)) - 0.5) * 0.02;
	vec3 reflet = normalize(vec3(vue.x + onde.x, max(-vue.y, 0.01), vue.z + onde.y));
	vec3 lumiere = vec3(0.0);
	vec2 rh = normalize(reflet.xz);
	for (int i = 0; i < NB; i++) {
		vec3 v = FEUX[i].xyz - vec3(p.x, 0.0, p.y);
		float l = length(v);
		vec2 vh = normalize(v.xz + vec2(0.0001));
		float demi = FEUX[i].w / l;
		float cote = (rh.x * vh.y - rh.y * vh.x) / demi;
		float haut = (reflet.y - v.y / l) / (demi * 2.2 + 0.10);
		lumiere += TEINTES[i] * step(0.0, dot(rh, vh)) * exp(-cote * cote * 1.6 - haut * haut * 1.2);
	}
	lumiere *= feu;
	// Plafond : couronne d'ampoules et ciel étoilé ; au-delà de la salle, les murs et leurs filets d'or.
	vec2 plafond = p + reflet.xz * (PLAFOND / reflet.y);
	float rp = length(plafond - DOME);
	float dans = step(abs(plafond.x), 21.2) * step(-17.2, plafond.y) * step(plafond.y, 15.2);
	lumiere += dans * feu * vec3(1.0, 0.58, 0.22) * (exp(-pow((rp - RAYON) / 0.55, 2.0)) * 0.9 + exp(-pow((rp - 12.4) / 0.3, 2.0)) * 0.5);
	float ciel = dans * (1.0 - smoothstep(RAYON - 1.5, RAYON, rp));
	lumiere += ciel * mix(vec3(0.05, 0.04, 0.20), vec3(0.34, 0.12, 0.55), smoothstep(0.45, 0.8, casino_bruit(plafond * 0.35)));
	float mur = (1.0 - dans) * (0.35 + 0.65 * step(0.75, fract(atan(rh.y, rh.x) * 7.0)));
	lumiere += mur * vec3(0.20, 0.11, 0.05) * feu;

	float rasant = 1.0 - clamp(-vue.y, 0.0, 1.0);
	float poli = (0.20 + 0.80 * rasant * rasant * rasant) * (0.75 + 0.25 * nuance) * (1.0 - joint * 0.5);

	ALBEDO = mix(c, couleur_or * 0.8, dore);
	METALLIC = dore * 0.8;
	ROUGHNESS = mix(0.14, 0.3, dore);
	SPECULAR = 0.5;
	vec3 teinte = mix(couleur_or, vec3(0.80, 0.36, 1.0), fete);
	EMISSION = lumiere * poli * 0.62 + couleur_or * (rosace * 0.22 + veine * 0.05 + joint * 0.015) + teinte * allume * 0.9;
}
