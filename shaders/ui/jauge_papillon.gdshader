// Jauge d'énergie de la démo : un papillon de vitrail dont les ailes se remplissent de lumière
// depuis le corps jusqu'au bout des ailes. Les 5 paliers sont marqués par des encoches dorées.
shader_type canvas_item;

uniform float remplissage : hint_range(0.0, 1.0) = 0.0;
uniform float eclat : hint_range(0.0, 1.0) = 0.0;     // flash blanc quand un palier est atteint
uniform float rapport = 2.6;                          // largeur / hauteur du rectangle
uniform float paliers[5];                              // positions des encoches (0..1)
uniform int paliers_atteints = 0;
uniform vec4 couleur_or : source_color = vec4(0.91, 0.71, 0.30, 1.0);

float ellipse(vec2 p, vec2 c, vec2 r, float angle) {
	p -= c;
	float s = sin(angle);
	float co = cos(angle);
	p = vec2(co * p.x + s * p.y, -s * p.x + co * p.y);
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

float union_douce(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

// Distance signée à une aile (côté droit), en unités de la hauteur.
float aile(vec2 p) {
	float haute = ellipse(p, vec2(0.62, -0.16), vec2(0.62, 0.27), -0.32);
	float basse = ellipse(p, vec2(0.40, 0.2), vec2(0.36, 0.2), 0.42);
	return union_douce(haute, basse, 0.05);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(rapport, 1.0) * 1.2 + vec2(0.0, 0.04);
	vec2 q = vec2(abs(p.x), p.y);
	float bout = 1.22;                      // abscisse du bout des ailes
	float x = clamp((q.x - 0.06) / (bout - 0.06), 0.0, 1.0);
	float d = aile(q);
	float aa = fwidth(d) * 1.2;

	// Remplissage : depuis le corps jusqu'au bout des ailes, avec un front lumineux.
	float allume = smoothstep(remplissage + 0.012, remplissage - 0.012, x) * step(0.001, remplissage);
	float front = exp(-abs(x - remplissage) * 55.0) * step(0.001, remplissage) * step(remplissage, 0.999);

	// Vitrail : nervures qui rayonnent depuis le corps, cellules concentriques.
	float angle = atan(p.y, q.x);
	float rayon = length(q);
	float nervures = smoothstep(0.86, 0.99, abs(sin(angle * 5.0 + 0.6)));
	float cellules = smoothstep(0.9, 1.0, abs(sin(rayon * 13.0)));
	float plomb = max(nervures, cellules * 0.8);

	vec3 chaud = mix(vec3(1.0, 0.9, 0.5), vec3(1.0, 0.55, 0.2), smoothstep(0.1, 0.7, x));
	chaud = mix(chaud, vec3(1.0, 0.42, 0.62), smoothstep(0.65, 1.0, x));
	float scintille = 0.85 + 0.25 * sin(TIME * 3.0 - rayon * 9.0 + p.y * 4.0);
	vec3 lumiere = chaud * scintille * (1.0 - plomb * 0.45);
	vec3 eteint = mix(vec3(0.16, 0.07, 0.24), vec3(0.26, 0.14, 0.34), 1.0 - plomb);

	vec3 interieur = mix(eteint, lumiere, allume);
	interieur += vec3(1.0, 0.95, 0.8) * front * 1.4;
	float alpha_interieur = mix(0.82, 1.0, allume);

	// Encoches des paliers.
	for (int i = 0; i < 5; i++) {
		float e = paliers[i];
		if (e <= 0.0 || e >= 0.999) continue;
		float ligne = 1.0 - smoothstep(0.0, 0.006 + aa, abs(x - e) * (bout - 0.06));
		vec3 c = i < paliers_atteints ? vec3(1.0, 0.97, 0.85) : couleur_or.rgb * 0.8;
		interieur = mix(interieur, c, ligne * 0.85);
	}

	float dedans = 1.0 - smoothstep(-aa, aa, d);
	float bordure = 1.0 - smoothstep(0.012, 0.012 + aa, abs(d));
	vec3 or_bord = mix(couleur_or.rgb, vec3(1.0, 0.93, 0.7), allume * 0.6);

	vec4 couleur = vec4(interieur, alpha_interieur * dedans);
	couleur = mix(couleur, vec4(or_bord, 1.0), bordure);

	// Halo doré autour des parties allumées.
	float halo = exp(-max(d, 0.0) * 22.0) * (1.0 - dedans) * (0.15 + 0.6 * allume + 0.8 * eclat);
	couleur.rgb = mix(couleur.rgb, vec3(1.0, 0.8, 0.4), halo * (1.0 - couleur.a));
	couleur.a = max(couleur.a, halo * 0.7);

	// Corps et antennes.
	float corps = ellipse(p, vec2(0.0, 0.03), vec2(0.045, 0.3), 0.0);
	float tete = length(p - vec2(0.0, -0.3)) - 0.055;
	float ant = 1e3;
	for (int s = -1; s <= 1; s += 2) {
		vec2 a = vec2(0.0, -0.33);
		vec2 b = vec2(0.13 * float(s), -0.48);
		vec2 pa = p - a;
		vec2 ba = b - a;
		float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
		ant = min(ant, length(pa - ba * h) - 0.012);
	}
	float c_corps = min(min(corps, tete), ant);
	float dans_corps = 1.0 - smoothstep(-aa, aa, c_corps);
	vec3 teinte_corps = mix(couleur_or.rgb * 0.9, vec3(1.0, 0.95, 0.75), allume);
	couleur = mix(couleur, vec4(teinte_corps, 1.0), dans_corps);

	couleur.rgb += vec3(eclat) * couleur.a;
	COLOR = couleur;
}
