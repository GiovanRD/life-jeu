// Ailes d'un papillon de lumière (démo) : un seul maillage pour les deux ailes (x < 0 à gauche, x > 0
// à droite, l'axe du corps le long de z). Le battement fait tourner chaque aile autour du corps ; l'angle
// varie un peu le long de l'aile (pointe en retard) pour qu'elle se courbe comme une vraie aile.
// Couleurs : cœur lumineux, bord plus chaud, nervures et liseré clairs, ocelle ; `irise` fait défiler un
// arc-en-ciel nacré. Valeurs > 1 : le halo lumineux (glow) les fait rayonner.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;

uniform vec3 coeur : source_color = vec3(1.0, 0.86, 0.46);
uniform vec3 bord : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 lisere : source_color = vec3(1.0, 0.97, 0.86);
uniform vec3 ocelle : source_color = vec3(0.45, 0.2, 0.75);
uniform float energie = 2.6;
uniform float irise = 0.0;

instance uniform float battement = 0.4;   // angle des ailes (rad) : 0 = à plat, ~1,4 = refermées en haut
instance uniform float eclat = 0.0;       // flash blanc (apparition, coup)
instance uniform float opacite = 1.0;
instance uniform float phase = 0.0;

varying vec2 aile;

void vertex() {
	float s = sign(VERTEX.x);
	aile = UV;
	// La pointe suit avec un léger retard, l'arrière de l'aile un peu moins levé : aile souple.
	float a = s * battement * (0.82 + 0.3 * UV.x) - s * 0.12 * battement * (UV.y - 0.35);
	float c = cos(a);
	float sn = sin(a);
	vec3 p = VERTEX;
	VERTEX = vec3(p.x * c - p.y * sn, p.x * sn + p.y * c, p.z);
}

void fragment() {
	vec2 q = aile;
	float avant = length((q - vec2(0.50, 0.30 - 0.12 * q.x)) / vec2(0.52, 0.29));
	float arriere = length((q - vec2(0.36, 0.72)) / vec2(0.37, 0.27));
	float forme = min(avant, arriere);
	float corps = length((q - vec2(0.0, 0.47)) / vec2(0.075, 0.44));
	float m_aile = 1.0 - smoothstep(0.92, 1.0, forme);
	float m_corps = 1.0 - smoothstep(0.75, 1.0, corps);
	if (max(m_aile, m_corps) < 0.01) {
		discard;
	}
	float d = length(vec2(q.x, (q.y - 0.45) * 0.8));
	vec3 c = mix(coeur * 1.3, bord, smoothstep(0.12, 0.85, d));

	// Irisation : nacre qui défile (palette cosinus), plus vive sur le bord.
	float teinte = fract(TIME * 0.32 + d * 1.4 + q.y * 0.5 + phase);
	vec3 arc = 0.55 + 0.45 * cos(6.28318 * (vec3(0.0, 0.33, 0.67) + teinte));
	c = mix(c, arc * 1.35 + vec3(0.15), irise);

	// Nervures qui rayonnent depuis l'attache.
	float angle = atan(q.y - 0.45, q.x + 0.03);
	float nervure = smoothstep(0.9, 1.0, abs(sin(angle * 8.0))) * smoothstep(0.1, 0.35, d) * m_aile;
	c = mix(c, bord * 0.35, nervure * 0.85);   // nervures plus sombres : l'aile se lit mieux

	// Ocelle sur l'aile arrière.
	float e = length(q - vec2(0.44, 0.74));
	c = mix(c, lisere * 1.6, (1.0 - smoothstep(0.07, 0.085, e)) * (1.0 - irise * 0.5));
	c = mix(c, ocelle * 1.4, 1.0 - smoothstep(0.035, 0.05, e));

	// Liseré lumineux, reflets qui ondulent.
	float lis = smoothstep(0.8, 0.95, forme) * m_aile;
	c = mix(c, lisere * 1.6, lis * 0.6);
	c *= 0.86 + 0.28 * sin(TIME * 2.6 + q.x * 7.0 + q.y * 3.0 + phase * 6.2831);

	// Corps : un trait clair et chaud.
	c = mix(c, lisere * 1.3, m_corps * (1.0 - m_aile * 0.4));

	c = mix(c, vec3(1.6), eclat * 0.6);
	ALBEDO = c * energie * (1.0 + eclat * 1.5);
	float alpha = m_aile * (0.78 + 0.22 * lis + 0.2 * (1.0 - smoothstep(0.0, 0.6, d)));
	ALPHA = clamp(max(alpha, m_corps), 0.0, 1.0) * opacite;
}
