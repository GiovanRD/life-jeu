// Eau des bassins : vaguelettes animées (relief calculé), reflet du ciel plus fort en angle rasant.
// `agitation` : 0 = eau dormante (miroir sombre), 1 = eau vive (fontaine en marche), avec des ronds
// concentriques autour du centre de la fontaine (`centre`, en coordonnées monde).
shader_type spatial;

uniform vec3 couleur_fond : source_color = vec3(0.10, 0.24, 0.34);
uniform vec3 couleur_ciel : source_color = vec3(0.98, 0.72, 0.78);
uniform float vitesse = 0.35;
uniform float echelle = 1.0;
uniform float agitation : hint_range(0.0, 1.0) = 1.0;
uniform vec2 centre = vec2(0.0, -8.0);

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
	float r = length(p - centre);
	v += sin(r * 6.0 - t * 14.0) * 0.25 * agitation * smoothstep(9.0, 2.0, r);
	return v * mix(0.15, 1.0, agitation);
}

void fragment() {
	vec2 p = pos_monde.xz;
	float t = TIME * vitesse;
	float e = 0.05;
	float h0 = vagues(p, t);
	float hx = vagues(p + vec2(e, 0.0), t);
	float hz = vagues(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3((h0 - hx) * 2.5, 1.0, (h0 - hz) * 2.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(couleur_fond, couleur_ciel, fresnel * 0.5);
	ROUGHNESS = 0.03;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	EMISSION = couleur_ciel * fresnel * 0.08 * agitation;
}
