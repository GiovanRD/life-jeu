// Tenue d'un personnage jouable : or qui brille comme du métal, satin et velours au reflet doux, gemmes,
// paillettes et léger liseré. Remplace le matériau du modèle (aucun passage de rendu en plus).
//
// `masque` (outils/preparer_tenues.py) dit où est quoi : rouge = métal, vert = tissu, bleu = gemme.
// `coutures` est la distance à la couture néon, qui suit le bord des galons et des broderies (0,5 = dessus).
// Masque noir = peau, visage, cheveux : on sort exactement les valeurs du modèle, sans rien ajouter.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D couleur : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D matiere : hint_default_white, filter_linear_mipmap, repeat_enable;      // vert = rugosité, bleu = métal
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D masque : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D coutures : hint_default_white, filter_linear_mipmap, repeat_enable;

// Réglages du modèle d'origine.
uniform float rugosite = 1.0;
uniform float metal = 1.0;
uniform float force_relief = 1.0;

// Métal.
uniform vec3 or_teinte : source_color = vec3(1.0, 0.78, 0.42);
uniform float or_plein = 0.16;               // luminosité (linéaire) d'un fil d'or bien éclairé dans la texture
uniform float or_rugosite = 0.30;
// Tissu.
uniform vec3 reflet : source_color = vec3(0.35, 0.75, 0.55);      // couleur du tissu vu de biais
uniform float reflet_force = 0.16;
uniform float tissu_gain = 1.15;
uniform float tissu_rugosite = 0.52;         // velours : haut ; satin : bas
uniform float clair_rugosite = 0.42;         // soie et lin clairs
uniform float tissu_lustre = 0.26;           // reflet des lumières sur un tissu sombre (trop fort, le noir devient gris)
// Gemmes, paillettes et liseré.
uniform float feu_gemme = 1.0;
uniform vec3 paillette_teinte : source_color = vec3(1.0, 0.9, 0.7);
uniform float paillettes = 1.0;              // 0 = aucune (elles ne sont alors pas calculées)
uniform float lisere_force = 0.05;
// Coutures néon, comme les filets de la Grande Roue et du Casino : deux couleurs qui ondulent le long du corps.
uniform vec3 neon_a : source_color = vec3(1.0, 0.54, 0.12);
uniform vec3 neon_b : source_color = vec3(1.0, 0.25, 0.71);
uniform float neon = 3.0;                    // 0 = éteint
uniform float neon_trait = 0.0022;           // demi-épaisseur du trait, en mètres
const float PORTEE = 0.016;                  // la même valeur que dans outils/preparer_tenues.py

varying vec3 corps;

// Les paillettes sont des points posés au hasard dans une grille de la texture. La grille suit la taille à
// l'écran : un point fait toujours un à deux pixels, jamais moins, donc rien ne grésille de loin.
const float GRILLE_FINE = 420.0;
const float GRILLE_LARGE = 80.0;

vec3 hasard(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

float couche(vec2 uv, float grille, float pixel, vec3 n, float temps) {
	vec2 g = uv * grille;
	vec3 h = hasard(floor(g));
	float case_px = 1.0 / (grille * pixel);
	float d = length(fract(g) - 0.5 - (h.xy - 0.5) * 0.5) * case_px;
	float point = 1.0 - smoothstep(0.7, 1.7, d);
	// Chaque paillette est un petit miroir penché au hasard : elle s'allume quand il renvoie la lumière vers l'œil.
	vec3 pente = (h.zxy - 0.5) * 1.5 + 0.10 * sin(temps * 1.3 + h * 40.0);
	float eclat = pow(max(dot(normalize(n + pente), vec3(-0.228, 0.380, 0.896)), 0.0), 120.0);
	return point * eclat * (0.25 + 0.75 * h.z * h.z) * smoothstep(2.0, 4.5, case_px);
}

void vertex() {
	corps = VERTEX;
}

void fragment() {
	vec3 base = texture(couleur, UV).rgb;
	vec3 mat = texture(matiere, UV).rgb;
	vec3 creux = texture(relief, UV).rgb;
	vec3 m = texture(masque, UV).rgb;
	float metre = min(length(dFdx(VERTEX)), length(dFdy(VERTEX)));      // taille d'un pixel sur le tissu
	vec2 pas = max(abs(dFdx(UV)), abs(dFdy(UV)));

	ALBEDO = base;
	METALLIC = mat.b * metal;
	ROUGHNESS = mat.g * rugosite;
	NORMAL_MAP = creux;
	NORMAL_MAP_DEPTH = force_relief;

	float tenue = m.r + m.g + m.b;
	if (tenue > 0.02) {
		vec2 pente = (creux.xy * 2.0 - 1.0) * force_relief;
		vec3 n = normalize(TANGENT * pente.x + BINORMAL * pente.y + NORMAL * sqrt(max(0.0, 1.0 - dot(pente, pente))));
		float face = clamp(dot(n, VIEW), 0.0, 1.0);
		float biais = 1.0 - face;
		float bord = biais * biais * biais;
		float pixel = max(max(pas.x, pas.y), 0.00001);      // part de texture couverte par un pixel
		float loin = smoothstep(0.0015, 0.006, pixel);
		float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
		float clair = smoothstep(0.12, 0.4, lum);

		// Tissu : plus jamais métallique, il s'éclaire quand on le voit de biais, comme les poils du velours.
		vec3 c_tissu = base * mix(tissu_gain, 1.0, clair) + mix(reflet, base * 0.5, clair) * (reflet_force * bord);
		float r_tissu = mix(tissu_rugosite, clair_rugosite, clair) + 0.10 * loin;

		// Or : la teinte du métal, l'ombre des points de broderie.
		float fil = smoothstep(0.0, or_plein, lum);
		vec3 c_or = mix(or_teinte, min(base / max(lum, 0.02) * 0.5, vec3(1.0)), 0.4) * mix(0.2, 0.95, fil);
		float r_or = or_rugosite + 0.22 * (1.0 - fil) + 0.16 * loin;

		// Gemme : surface de verre, lumière qui semble venir du cœur.
		vec3 c_gemme = base * 1.2;

		vec3 c = c_tissu * m.g + c_or * m.r + c_gemme * m.b;
		float part = clamp(tenue, 0.0, 1.0);
		ALBEDO = clamp(base * (1.0 - part) + c, 0.0, 1.0);
		METALLIC = mix(METALLIC, 0.0, clamp(m.g + m.b, 0.0, 1.0)) * (1.0 - m.r) + 0.92 * m.r;
		ROUGHNESS = ROUGHNESS * (1.0 - part) + r_tissu * m.g + r_or * m.r + 0.08 * m.b;
		SPECULAR = 0.5 * (1.0 - m.g) + mix(tissu_lustre, 0.5, clair) * m.g + 0.4 * m.b;

		vec3 lueur = (or_teinte * m.r + reflet * m.g) * (lisere_force * bord);
		lueur += c_or * (0.035 * m.r);
		lueur += base * (m.b * feu_gemme * (0.25 + 1.3 * face * face * face * face));

		// Paillettes : deux grilles fondues l'une dans l'autre quand on s'approche ou s'éloigne.
		float zone = smoothstep(0.5, 0.9, m.g) * 0.75 + m.r;
		if (paillettes > 0.0 && zone > 0.05 && pixel * GRILLE_LARGE < 0.5) {
			float niveau = log2(clamp(0.11 / pixel, GRILLE_LARGE, GRILLE_FINE));
			float bas = floor(niveau);
			float f = niveau - bas;
			float p = couche(UV, exp2(bas), pixel, n, TIME) * (1.0 - f) + couche(UV + 0.37, exp2(bas + 1.0), pixel, n, TIME) * f;
			lueur += paillette_teinte * (p * zone * paillettes * 4.0);
		}

		// Couture néon : un trait vif et sa lueur sur le tissu. De loin, le trait garde un pixel de large.
		float ecart = abs(texture(coutures, UV).r - 0.5) * 2.0 * PORTEE;
		float large = max(neon_trait, metre * 0.8);
		float trait = (1.0 - smoothstep(large * 0.5, large * 1.4, ecart)) * mix(0.55, 1.0, neon_trait / large);
		float halo = max(1.0 - ecart / PORTEE, 0.0);
		halo *= halo * halo;
		vec3 teinte = mix(neon_a, neon_b, 0.5 + 0.5 * sin(corps.y * 3.2 + corps.x * 1.6 - TIME * 0.8));
		float onde = 0.5 + 0.5 * sin(corps.y * 5.0 - TIME * 2.2);
		float souffle = 0.85 + 0.45 * onde * onde * onde * onde;
		lueur += teinte * (neon * souffle * part * (trait + 0.14 * halo)) + vec3(0.16 * neon * trait * part);
		EMISSION = lueur;
	}
}
