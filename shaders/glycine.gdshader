// Glycines de la Grande Place, en « cartes » (quads instanciés dans un MultiMesh) :
//   mode 0 = touffe du feuillage (feuilles vertes et fleurs mauves), dont la normale suit la couronne
//            (INSTANCE_CUSTOM.xyz = direction vers l'extérieur de la couronne) pour un éclairage doux ;
//   mode 1 = grappe pendante (UV.y = 0 en haut, 1 à la pointe), en fleurettes serrées, du lilas pâle au violet
//            profond, qui se balance au vent.
// `floraison` : 0 = boutons verts et grappes courtes (place endormie), 1 = pleine floraison.
// INSTANCE_CUSTOM.w = valeur au hasard de l'instance.
shader_type spatial;
render_mode cull_disabled;

uniform int mode = 0;
uniform float floraison : hint_range(0.0, 1.0) = 1.0;
uniform vec3 lilas : source_color = vec3(0.80, 0.62, 0.95);
uniform vec3 mauve : source_color = vec3(0.58, 0.36, 0.86);
uniform vec3 violet : source_color = vec3(0.36, 0.18, 0.62);
uniform vec3 feuille : source_color = vec3(0.30, 0.46, 0.22);
uniform vec3 feuille_claire : source_color = vec3(0.52, 0.62, 0.30);
uniform vec3 bouton : source_color = vec3(0.56, 0.60, 0.42);
uniform float vent = 1.0;

varying float hasard;
varying vec3 normale_couronne;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void vertex() {
	hasard = INSTANCE_CUSTOM.w;
	vec3 base = MODEL_MATRIX[3].xyz;
	float t = TIME * vent;
	if (mode == 1) {
		// Grappe : la pointe se balance, le haut reste accroché. Longueur selon la floraison.
		float bas = clamp(-VERTEX.y + 0.5, 0.0, 1.0);   // 0 en haut, 1 en bas (quad centré)
		float longueur = mix(0.32, 1.0, floraison);
		VERTEX.y = 0.5 - bas * longueur;
		VERTEX.x *= mix(0.7, 1.0, floraison) * (1.0 - bas * 0.35);
		float balance = sin(t * 1.3 + hasard * 6.28 + base.x * 0.3) * 0.12 + sin(t * 2.7 + hasard * 3.0) * 0.04;
		VERTEX.x += balance * bas * bas;
		VERTEX.z += cos(t * 1.1 + hasard * 5.0 + base.z * 0.3) * 0.08 * bas * bas;
		normale_couronne = vec3(0.0, 0.0, 1.0);
	} else {
		normale_couronne = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0);
		float frisson = sin(t * 1.7 + base.x * 0.7 + base.z * 0.5 + hasard * 6.0) * 0.05;
		VERTEX += vec3(frisson, frisson * 0.4, -frisson * 0.6) * (VERTEX.y + 0.5);
	}
}

void fragment() {
	vec2 uv = UV;
	vec3 c;
	float alpha;
	if (mode == 1) {
		// Fleurettes en quinconce le long de la grappe, plus petites vers la pointe.
		float y = uv.y;
		float largeur = mix(0.46, 0.12, y);
		float rangees = 14.0;
		vec2 g = vec2(uv.x * 4.0, y * rangees);
		g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.5;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5;
		f += (hash2(id + hasard * 13.0) - 0.5) * 0.35;
		float fleur = 1.0 - smoothstep(0.32, 0.46, length(f * vec2(1.0, 1.25)));
		float dans = 1.0 - smoothstep(largeur - 0.08, largeur, abs(uv.x - 0.5));
		alpha = fleur * dans * smoothstep(0.0, 0.04, y) * (1.0 - smoothstep(0.93, 1.0, y));
		float n = hash(id + hasard * 7.0);
		c = mix(lilas, mauve, smoothstep(0.1, 0.6, y) + n * 0.25);
		c = mix(c, violet, smoothstep(0.55, 1.0, y));
		c *= 0.8 + 0.4 * (1.0 - length(f) * 1.6);              // relief de chaque fleurette
		c = mix(bouton * (0.8 + 0.3 * n), c, smoothstep(0.15, 0.85, floraison));
		ROUGHNESS = 0.7;
		BACKLIGHT = c * 0.45;
	} else {
		// Touffe : petites taches (feuilles et fleurs) dans un disque aux bords déchiquetés.
		vec2 p = uv - 0.5;
		float r = length(p) * 2.0;
		float bord = 0.78 + 0.22 * hash(vec2(floor((atan(p.y, p.x) + 3.1416) * 4.0), hasard * 11.0));
		vec2 g = uv * 11.0;
		vec2 id = floor(g);
		vec2 f = fract(g) - 0.5 + (hash2(id + hasard * 3.0) - 0.5) * 0.5;
		float tache = 1.0 - smoothstep(0.32, 0.52, length(f * vec2(1.0, 0.7 + 0.6 * hash(id + 4.0))));
		alpha = tache * (1.0 - smoothstep(bord - 0.25, bord, r));
		float n = hash(id + hasard * 5.0);
		float est_fleur = step(0.38 - 0.25 * floraison, n) * floraison;
		vec3 vert = mix(feuille, feuille_claire, hash(id + 2.0) * 0.7);
		vec3 fleur = mix(mauve, lilas, hash(id + 9.0));
		c = mix(vert, fleur, est_fleur);
		c *= 0.75 + 0.35 * (1.0 - length(f) * 1.8);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(normale_couronne, 0.0)).xyz, 0.75));
		ROUGHNESS = 0.75;
		BACKLIGHT = c * 0.55;
	}
	if (alpha < 0.5) {
		discard;
	}
	ALBEDO = c;
	SPECULAR = 0.3;
}
