// Pierre du Sentier des Gardiens : statues, piédestaux, rochers et dalles. Calcaire patiné, mousse sur le dessus,
// lumière chaude qui remonte depuis le pied des statues (calculée ici : aucune vraie lampe par statue).
// Couleur du sommet : r = creux (ombre), g = intérieur de la capuche, b = mousse, a = 0 pour les filets et
// emblèmes qui s'allument (1 partout ailleurs).
shader_type spatial;

uniform vec3 pierre : source_color = vec3(0.74, 0.65, 0.52);
uniform vec3 patine : source_color = vec3(0.42, 0.37, 0.31);
uniform vec3 mousse : source_color = vec3(0.27, 0.34, 0.11);
uniform vec3 chaud : source_color = vec3(1.0, 0.62, 0.26);
uniform float socle = 1.1;                // hauteur du piédestal : la lumière rasante part de là
uniform float rampe = 0.0;                // force de cette lumière (0 pour les rochers)

instance uniform float eveil = 0.0;       // 0 = endormi, 1 = éveillé (dépasse 1 pendant l'éclat)

varying vec3 pos;
varying vec3 pl;
varying vec3 nm;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float bruit(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	pl = VERTEX;
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float gros = bruit(pos * 1.7);
	float moyen = bruit(pos * 6.0);
	float grain = bruit(pos * 31.0);
	float h = gros * 0.35 + moyen * 0.4 + grain * 0.25;
	// Relief : la normale suit la pente du bruit (dérivées d'écran).
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 pente = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - 0.035 * pente);

	float creux = COLOR.r;
	vec3 c = mix(patine, pierre, smoothstep(0.18, 0.72, h * 0.75 + creux * 0.35));
	// Coulures sombres et lichens pâles.
	float coulure = smoothstep(0.55, 0.85, bruit(vec3(pos.x * 5.0, pos.y * 0.7, pos.z * 5.0)));
	c = mix(c, patine * 0.8, coulure * 0.45);
	c = mix(c, vec3(0.78, 0.74, 0.60), smoothstep(0.72, 0.86, bruit(pos * 3.1 + 7.0)) * 0.35);
	c *= mix(0.22, 1.0, creux);
	float verte = smoothstep(0.35, 0.8, COLOR.b * 0.9 + nm.y * 0.42 + (gros - 0.5) * 0.7 - 0.12) * step(0.02, COLOR.b);
	c = mix(c, mousse * (0.55 + 0.9 * grain + 0.3 * moyen), verte * 0.92);

	float filet = 1.0 - COLOR.a;
	ALBEDO = mix(c, chaud * 0.5, filet);
	ROUGHNESS = mix(0.82, 0.95, verte);
	SPECULAR = 0.3;
	AO = mix(0.35, 1.0, creux);
	AO_LIGHT_AFFECT = 0.35;

	// Lampe cachée au pied : forte en bas, sur les faces avant, elle s'essouffle en montant.
	float y = max(pl.y - socle, 0.0);
	float monte = exp(-y * mix(1.15, 0.62, clamp(eveil, 0.0, 1.0))) * step(socle - 0.02, pl.y);
	float face = 0.35 + 0.65 * smoothstep(-0.5, 0.9, pl.z * 1.4);
	float souffle = 0.92 + 0.08 * sin(TIME * 2.1 + pos.x);
	EMISSION = chaud * c * monte * face * creux * rampe * (0.55 + 1.5 * eveil) * souffle;
	EMISSION += chaud * COLOR.g * eveil * (1.3 + 0.35 * sin(TIME * 1.3 + pos.x * 2.0));
	EMISSION += chaud * filet * (0.12 + 2.6 * eveil) * souffle;
}
