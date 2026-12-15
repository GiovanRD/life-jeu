// Tapis rouge du Casino LIFE : bordures d'or, treillis brodé, grands papillons dorés.
// UV.x = largeur (0 à 1), UV.y = longueur en mètres depuis l'alcôve (le papillon regarde vers le fond de la salle).
shader_type spatial;

#include "res://shaders/lieux/casino_motifs.gdshaderinc"

uniform vec3 rouge : source_color = vec3(0.50, 0.045, 0.045);
uniform vec3 sombre : source_color = vec3(0.24, 0.015, 0.03);
uniform vec3 couleur_or : source_color = vec3(1.0, 0.62, 0.20);
uniform float largeur = 4.4;
uniform float pas_papillon = 6.4;
uniform float lueur = 0.55;

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * largeur, UV.y);
	float bord = largeur * 0.5 - abs(p.x);
	float px = max(fwidth(p.x), fwidth(p.y));
	float fin = smoothstep(0.09, 0.02, px);        // au loin, la broderie fine s'efface sans scintiller

	// Bordures.
	float d = 1.0 - smoothstep(0.05, 0.05 + px, abs(bord - 0.07));
	d = max(d, 1.0 - smoothstep(0.018, 0.018 + px, abs(bord - 0.52)));
	d = max(d, 1.0 - smoothstep(0.012, 0.012 + px, abs(bord - 0.20)));
	// Frise entre les deux filets : losanges.
	float frise = step(0.22, bord) * step(bord, 0.50);
	vec2 l = vec2((bord - 0.36) / 0.13, (fract(p.y / 0.34) - 0.5) * 2.0);
	d = max(d, frise * (1.0 - smoothstep(0.10, 0.22, abs(abs(l.x) + abs(l.y) - 0.8))) * fin);
	d = max(d, frise * step(abs(l.x) + abs(l.y), 0.25) * fin);

	// Champ : treillis discret.
	float champ = step(0.54, bord);
	vec2 g = vec2(p.x + p.y, p.x - p.y) / 0.62;
	vec2 h = abs(fract(g) - 0.5);
	float treillis = (1.0 - smoothstep(0.015, 0.05, 0.5 - max(h.x, h.y))) + (1.0 - smoothstep(0.05, 0.09, length(h)));
	// Grands papillons.
	vec2 e = vec2(p.x, mod(p.y, pas_papillon) - pas_papillon * 0.5) / 1.25;
	vec3 m = casino_papillon(vec2(e.x, -e.y), px * 1.2);
	float loin = smoothstep(1.0, 1.25, length(e));
	d = max(d, champ * treillis * 0.28 * fin * loin);
	float motif = max(m.x, m.y * 0.22) * champ;
	d = max(d, motif);

	float trame = 0.88 + 0.12 * casino_bruit(p * 45.0) * fin;
	vec3 fond = mix(sombre, rouge, champ * 0.85 + 0.15) * trame;
	ALBEDO = mix(fond, couleur_or * 0.85, d);
	METALLIC = d * 0.45;
	ROUGHNESS = mix(0.95, 0.45, d);
	EMISSION = couleur_or * (m.x * champ * lueur + d * 0.06) + rouge * 0.03;
}
