// Eau du Lac des Papillons : la même que shaders/eau.gdshader (mêmes vagues, mêmes couleurs, pour se raccorder au
// ruisseau), avec en plus :
//   - les ronds dans l'eau (pas du joueur, nénuphars, gouttes) et le sillage des barques ;
//   - le reflet doré du papillon géant et des jets, brisé par les vagues (calculé, donc visible même sans
//     réflexions à l'écran) ;
//   - l'écume au pied des jets.
shader_type spatial;

uniform vec3 couleur_fond : source_color = vec3(0.086, 0.188, 0.235);
uniform vec3 couleur_ciel : source_color = vec3(0.97, 0.66, 0.72);
uniform float vitesse = 0.35;
uniform float echelle = 0.6;
uniform float agitation : hint_range(0.0, 1.0) = 0.45;

uniform float temps = 0.0;
uniform vec4 ronds[8];             // x, z, heure de naissance, force
uniform vec4 barques[3];           // x, z, direction (x, z) multipliée par l'allure (0 = arrêtée)
uniform vec4 jets[6];              // x, z, rayon d'écume, -
uniform vec3 papillon = vec3(162.0, 4.1, -26.0);
uniform vec2 face = vec2(-0.96, 0.28);     // vers où regarde le papillon
uniform float lueur = 1.0;
uniform vec3 c_reflet : source_color = vec3(1.0, 0.52, 0.16);

varying vec3 pos_monde;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float vagues(vec2 p, float t) {
	float v = bruit(p * 2.0 * echelle + vec2(t, t * 0.6)) + bruit(p * 3.7 * echelle - vec2(t * 1.3, -t)) * 0.5;
	return v * mix(0.15, 1.0, agitation);
}

// Tache douce en forme d'ellipse tournée (1 au centre, 0 dehors).
float tache(vec2 p, vec2 c, vec2 r, float a) {
	p -= c;
	float s = sin(a);
	float co = cos(a);
	p = vec2(co * p.x + s * p.y, -s * p.x + co * p.y) / r;
	return 1.0 - smoothstep(0.55, 1.15, length(p));
}

void fragment() {
	vec2 p = pos_monde.xz;
	float t = TIME * vitesse;
	float e = 0.05;
	float h0 = vagues(p, t);
	float hx = vagues(p + vec2(e, 0.0), t);
	float hz = vagues(p + vec2(0.0, e), t);
	vec2 pente = vec2(h0 - hx, h0 - hz) * 2.5;

	// Ronds dans l'eau : un train d'ondes qui s'élargit et s'éteint.
	float cerne = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = temps - ronds[i].z;
		if (age < 0.0 || age > 5.0 || ronds[i].w <= 0.0) {
			continue;
		}
		vec2 d = p - ronds[i].xy;
		float r = length(d);
		float q = r - age * 1.35;
		float k = ronds[i].w * exp(-age * 0.9) * exp(-q * q * 2.2) * smoothstep(0.0, 0.3, r);
		pente += d / max(r, 0.01) * cos(q * 9.0) * k * 0.6;
		cerne += max(0.0, sin(q * 9.0)) * k;
	}
	// Sillage : deux moustaches qui s'ouvrent derrière la barque.
	float mousse = 0.0;
	for (int i = 0; i < 3; i++) {
		float allure = length(barques[i].zw);
		if (allure < 0.02) {
			continue;
		}
		vec2 av = barques[i].zw / allure;
		vec2 d = p - barques[i].xy - av * 3.2;
		float derriere = -dot(d, av);
		float cote = abs(dot(d, vec2(-av.y, av.x)));
		float q = cote - 0.35 - derriere * 0.28;
		float k = allure * smoothstep(0.0, 1.0, derriere) * exp(-derriere * 0.13) * exp(-q * q * 3.0);
		pente += vec2(-av.y, av.x) * sign(dot(d, vec2(-av.y, av.x))) * cos(q * 6.0) * k * 0.35;
		mousse += k * 0.35 * smoothstep(0.35, 0.8, bruit(p * 5.0 + t * 2.0));
	}
	// Écume au pied des jets.
	for (int i = 0; i < 6; i++) {
		float r = length(p - jets[i].xy) / max(jets[i].z, 0.01);
		float k = 1.0 - smoothstep(0.15, 1.0, r);
		mousse += k * smoothstep(0.25, 0.75, bruit(p * 6.0 + vec2(t * 4.0, -t * 3.0)));
		pente += (p - jets[i].xy) * cos(r * 14.0 - temps * 7.0) * k * 0.15;
	}

	vec3 n = normalize(vec3(pente.x, 1.0, pente.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);

	// Reflet du papillon : le rayon réfléchi coupe le plan de ses ailes.
	vec3 rayon = normalize(pos_monde - CAMERA_POSITION_WORLD);
	vec3 nr = normalize(vec3(pente.x * 0.5, 1.0, pente.y * 0.5));
	vec3 re = reflect(rayon, nr);
	re.y = abs(re.y);
	vec3 f3 = vec3(face.x, 0.0, face.y);
	float den = dot(re, f3);
	float dist = dot(papillon - pos_monde, f3) / (abs(den) < 0.001 ? 0.001 : den);
	vec3 reflet = vec3(0.0);
	if (dist > 0.0) {
		vec3 q = pos_monde + re * dist - papillon;
		vec2 u = vec2(abs(q.x * -face.y + q.z * face.x), q.y);
		float aile = max(tache(u, vec2(3.3, 2.1), vec2(3.6, 1.7), 0.62), tache(u, vec2(1.9, -1.0), vec2(1.9, 1.3), -0.1));
		float coeur = exp(-dot(u, u) * 0.12);
		reflet = c_reflet * (aile * 0.9 + coeur * 0.5);
		reflet += vec3(1.0, 0.74, 0.80) * exp(-pow((u.x - 11.4) / 1.5, 2.0)) * (1.0 - smoothstep(1.0, 5.0, u.y)) * 0.28;
	}

	mousse = clamp(mousse, 0.0, 1.0);
	ALBEDO = mix(couleur_fond, couleur_ciel, fresnel * 0.5);
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.90, 0.86), mousse * 0.65);
	ROUGHNESS = mix(0.03, 0.6, mousse);
	METALLIC = 0.0;
	SPECULAR = 0.9;
	EMISSION = couleur_ciel * fresnel * 0.08 * agitation + couleur_ciel * cerne * 0.10
			+ reflet * lueur * (0.18 + 0.62 * fresnel) * (1.0 - mousse);
}
