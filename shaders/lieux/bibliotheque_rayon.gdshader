// Rayonnages vus de dehors, derrière les carreaux : rangées de livres éclairées par les lampes.
// UV = panneau entier ; `metres` = sa taille.
shader_type spatial;
render_mode cull_disabled;

uniform vec2 metres = vec2(4.4, 3.8);
uniform float etagere = 0.46;
uniform float lueur = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * metres;
	float rang = floor(p.y / etagere);
	float y = fract(p.y / etagere);
	float x = p.x / 0.085 + hash(vec2(rang, 3.0));
	float n = floor(x);
	float h = hash(vec2(n, rang));
	float haut = 0.62 + 0.28 * h;
	vec3 bois = vec3(0.13, 0.05, 0.025);
	vec3 c = mix(vec3(0.34, 0.09, 0.05), vec3(0.42, 0.24, 0.10), step(0.35, h));
	c = mix(c, vec3(0.10, 0.16, 0.15), step(0.62, h));
	c = mix(c, vec3(0.26, 0.10, 0.28), step(0.82, h));
	float bord = smoothstep(0.0, 0.16, fract(x)) * smoothstep(0.0, 0.16, 1.0 - fract(x));
	float livre = step(0.09, y) * step(y, haut) * step(0.05, hash(vec2(n, rang + 40.0)));
	float dorure = step(abs(abs(y - haut * 0.5 - 0.04) - haut * 0.3), 0.018) * step(0.4, h);
	c = mix(c * (0.35 + 0.65 * bord), vec3(1.0, 0.66, 0.26), dorure * 0.7);
	// Montants tous les 1,45 m.
	float montant = step(abs(fract(p.x / 1.45) - 0.5), 0.025);
	c = mix(bois, c, livre * (1.0 - montant));
	// Nappes de lumière chaude entre les rayons.
	float nappe = 0.45 + 0.75 * exp(-3.0 * pow(fract(p.x / 1.45) - 0.0, 2.0)) * (0.6 + 0.4 * sin(p.y * 1.7));
	ALBEDO = c;
	ROUGHNESS = 0.7;
	EMISSION = c * vec3(1.0, 0.68, 0.36) * lueur * nappe * 3.0;
}
