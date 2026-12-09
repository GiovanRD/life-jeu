// Eau des bassins : vaguelettes animées (relief calculé), reflet du ciel plus fort en angle rasant.
shader_type spatial;

uniform vec3 couleur_fond : source_color = vec3(0.16, 0.30, 0.42);
uniform vec3 couleur_ciel : source_color = vec3(0.98, 0.72, 0.78);
uniform float vitesse = 0.35;
uniform float echelle = 1.0;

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
	return bruit(p * 2.0 * echelle + vec2(t, t * 0.6)) + bruit(p * 3.7 * echelle - vec2(t * 1.3, -t)) * 0.5;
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
	ALBEDO = mix(couleur_fond, couleur_ciel, fresnel * 0.7);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	EMISSION = couleur_ciel * fresnel * 0.12;
}
