// Vitraux en éventail de la Grande Roue : ailes du monarque, pétales de l'étoile, toits et tympans de la gare.
// UV.x = position le long du contour (0 à 1), UV.y = du point d'attache (0) au bord (1) : les nervures
// rayonnent donc depuis l'attache, quelle que soit la forme du panneau.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 c_coeur : source_color = vec3(1.0, 0.86, 0.36);
uniform vec3 c_milieu : source_color = vec3(1.0, 0.52, 0.10);
uniform vec3 c_bord : source_color = vec3(0.90, 0.27, 0.04);
uniform vec3 plomb : source_color = vec3(0.10, 0.04, 0.02);
uniform float nervures = 9.0;
uniform float rangs = 3.0;        // cellules entre l'attache et le bord
uniform float trait = 0.012;      // épaisseur des nervures (fraction de la taille du panneau)
uniform float bordure = 0.0;      // largeur de la bande sombre du bord (0 = aucune)
uniform float energie = 2.0;
uniform float flamme = 0.0;       // 0 = au repos, 1 = embrasé

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float u = UV.x;
	float k = UV.y;
	// Nervures légèrement courbes, serrées près de l'attache.
	float n = u * nervures + 0.22 * sin(k * 3.2 + u * 8.0) * k;
	float colonne = floor(n);
	float ecart = (0.5 - abs(fract(n) - 0.5)) / nervures * max(k, 0.02) * 1.6;
	float serti = 1.0 - smoothstep(trait * 0.5, trait, ecart);
	// Traverses décalées d'une colonne à l'autre.
	float r = k * rangs + hash(vec2(colonne, 3.0)) * 0.7;
	float cellule = floor(r);
	float traverse = (0.5 - abs(fract(r) - 0.5)) / rangs;
	serti = max(serti, (1.0 - smoothstep(trait * 0.4, trait * 0.9, traverse)) * step(0.16, k));

	float nuance = hash(vec2(colonne, cellule));
	vec3 c = mix(c_coeur, c_milieu, smoothstep(0.10, 0.50, k));
	c = mix(c, c_bord, smoothstep(0.50, 0.95, k));
	c *= 0.78 + 0.44 * nuance;

	// Bande sombre du monarque, semée de points clairs sur deux rangs.
	float bande = 0.0;
	float points = 0.0;
	if (bordure > 0.0) {
		float b = (k - (1.0 - bordure)) / bordure;
		bande = smoothstep(-0.05, 0.12, b);
		vec2 g = vec2(u * nervures * 2.0 + 0.5 * step(0.5, b), b * 2.0);
		vec2 f = fract(g) - 0.5;
		points = (1.0 - smoothstep(0.20, 0.30, length(f * vec2(1.0, 1.25)))) * step(0.0, b) * step(b, 0.97);
	}
	float sombre = max(serti, bande);
	float vague = 0.90 + 0.10 * sin(TIME * 1.3 - k * 5.0 + u * 3.0);
	vec3 clair = vec3(1.0, 0.90, 0.70);
	float lumiere = energie * vague * (1.0 + flamme * 1.5 * (1.15 - 0.6 * k));
	ALBEDO = mix(mix(c * 0.5, plomb, sombre), clair, points);
	METALLIC = sombre * 0.5 * (1.0 - points);
	ROUGHNESS = mix(0.14, 0.42, sombre);
	EMISSION = c * lumiere * (1.0 - sombre) + clair * points * lumiere * 0.6;
}
