// Motifs communs au Casino LIFE : bruit, veines du marbre, papillon dessiné au trait.

float casino_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float casino_bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(casino_hash(i), casino_hash(i + vec2(1.0, 0.0)), f.x),
			mix(casino_hash(i + vec2(0.0, 1.0)), casino_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Veines d'or du marbre noir : 0 à 1, en lignes brisées d'épaisseur régulière (`px` : taille d'un pixel, en mètres).
float casino_veines(vec2 p, float px) {
	vec2 q = p * 0.42 + vec2(casino_bruit(p * 0.9), casino_bruit(p * 0.9 + 19.0)) * 0.9;
	float n = abs(casino_bruit(q) + casino_bruit(q * 3.1) * 0.35 - 0.67);
	float pente = max(fwidth(n) / max(px, 0.0005), 0.12);
	float d = n / pente;
	return (1.0 - smoothstep(0.006, 0.020 + px, d)) * smoothstep(0.35, 0.65, casino_bruit(p * 0.5 + 7.0)) * smoothstep(0.10, 0.02, px);
}

// Papillon au trait, dans le carré [-1, 1] (tête en haut). x = trait, y = intérieur des ailes, z = halo autour.
vec3 casino_papillon(vec2 p, float finesse) {
	p.x = abs(p.x);
	float r = length(p);
	float a = atan(p.y, p.x + 0.0001);
	// Contour des ailes en polaire : l'aile du haut, l'aile du bas, légèrement festonnées.
	float haut = 1.04 * pow(max(cos(clamp((a - 0.70) * 1.72, -1.5708, 1.5708)), 0.0), 0.50);
	float bas = 0.84 * pow(max(cos(clamp((a + 0.86) * 1.85, -1.5708, 1.5708)), 0.0), 0.55);
	float bord = max(max(haut, bas) * (1.0 + 0.022 * cos(a * 26.0)), 0.10);
	float w = 0.034 + finesse;
	float d = (bord - r);
	float dedans = smoothstep(-finesse, finesse + 0.001, d);
	float t = 1.0 - smoothstep(w * 0.5, w, abs(d - 0.02));
	t = max(t, (1.0 - smoothstep(w * 0.2, w * 0.55, abs(r - bord * 0.74))) * 0.75 * step(0.14, r));
	t = max(t, (1.0 - smoothstep(0.006, 0.020 + finesse, abs(sin(a * 6.0 + 0.3)) * r * 0.17)) * dedans * smoothstep(0.10, 0.2, r) * 0.75);
	t = max(t, (1.0 - smoothstep(0.028, 0.042 + finesse, p.x)) * (1.0 - smoothstep(0.30, 0.34, abs(p.y + 0.02))));
	float antenne = abs(p.x - 0.75 * pow(max(p.y - 0.30, 0.0), 1.25) - 0.01);
	t = max(t, (1.0 - smoothstep(0.010, 0.024 + finesse, antenne)) * step(0.30, p.y) * step(p.y, 0.70));
	return vec3(clamp(t, 0.0, 1.0), dedans, exp(4.5 * min(d, 0.0)) * (1.0 - smoothstep(0.75, 1.0, max(p.x, abs(p.y)))));
}
