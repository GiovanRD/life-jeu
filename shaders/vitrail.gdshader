// Vitraux lumineux : cellules de verre (orange et or au centre, violet et rose vers les bords) serties de plomb.
// mode 0 = aile de papillon (le bord intérieur de l'aile est en UV.x = 0, le haut en UV.y = 0) ;
// mode 1 = rosace (disque) ; mode 2 = fenêtre rectangulaire (pas de découpe).
shader_type spatial;
render_mode cull_disabled;

uniform int mode = 0;
uniform float energie = 2.2;
uniform float cellules = 9.0;
uniform vec3 plomb : source_color = vec3(0.17, 0.11, 0.08);
uniform vec3 c_centre : source_color = vec3(1.0, 0.74, 0.28);
uniform vec3 c_milieu : source_color = vec3(1.0, 0.46, 0.24);
uniform vec3 c_bord : source_color = vec3(0.56, 0.30, 0.88);
uniform vec3 c_rose : source_color = vec3(0.96, 0.52, 0.86);

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// Distance « normalisée » à une ellipse tournée : < 1 à l'intérieur.
float ellipse(vec2 p, vec2 c, vec2 r, float a) {
	p -= c;
	float s = sin(a);
	float co = cos(a);
	p = vec2(co * p.x + s * p.y, -s * p.x + co * p.y);
	return length(p / r);
}

void fragment() {
	vec2 p;
	float forme;
	float r;
	if (mode == 0) {
		p = vec2(UV.x, 0.55 - UV.y);
		float haut = ellipse(p, vec2(0.50, 0.20), vec2(0.50, 0.34), 0.45);
		float bas = ellipse(p, vec2(0.30, -0.22), vec2(0.30, 0.24), -0.5);
		forme = min(haut, bas);
		r = length(p);
	} else if (mode == 1) {
		p = UV - 0.5;
		forme = length(p) * 2.0;
		r = forme * 0.5;
	} else {
		p = UV;
		forme = 0.0;
		r = 1.0 - UV.y;
	}
	if (forme > 1.0) {
		discard;
	}

	// Cellules de verre (Voronoï) : l'écart entre les deux voisins les plus proches dessine le plomb.
	vec2 g = p * cellules;
	vec2 i = floor(g);
	vec2 f = fract(g);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 cellule = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = hash2(i + o);
			vec2 v = o + h - f;
			float d = dot(v, v);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				cellule = i + o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float arete = sqrt(d2) - sqrt(d1);
	float serti = 1.0 - smoothstep(0.03, 0.08, arete);

	float nervure = 0.0;
	float cadre = smoothstep(0.88, 0.95, forme);
	if (mode == 0) {
		float angle = atan(p.y, p.x);
		nervure = 1.0 - smoothstep(0.0, 0.02, abs(sin(angle * 6.0)) * length(p));
	} else if (mode == 1) {
		float angle = atan(p.y, p.x);
		nervure = max(1.0 - smoothstep(0.0, 0.015, abs(sin(angle * 6.0)) * length(p)),
				1.0 - smoothstep(0.0, 0.02, abs(length(p) - 0.22)));
	} else {
		cadre = 1.0 - smoothstep(0.03, 0.06, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	}

	float nuance = hash2(cellule).x;
	vec3 c = mix(c_centre, c_milieu, smoothstep(0.12, 0.45, r));
	c = mix(c, c_bord, smoothstep(0.42, 0.85, r) * 0.9);
	c = mix(c, c_rose, step(0.8, nuance) * 0.55);
	c *= 0.75 + 0.5 * nuance;
	if (mode == 0) {
		// Ocelles près du bord de l'aile.
		float ocelle = length(p - vec2(0.74, 0.36));
		c = mix(c, c_bord * 0.55, 1.0 - smoothstep(0.045, 0.065, ocelle));
		c = mix(c, c_centre, 1.0 - smoothstep(0.015, 0.03, ocelle));
	}

	float plombage = clamp(max(max(serti * 0.9, nervure * 0.9), cadre), 0.0, 1.0);
	ALBEDO = mix(c * 0.45, plomb, plombage);
	METALLIC = plombage * 0.7;
	ROUGHNESS = mix(0.12, 0.45, plombage);
	EMISSION = c * energie * (1.0 - plombage);
}
