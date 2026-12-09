// Dallage de la Grande Place : grandes dalles polies posées en quinconce, veinées comme du marbre,
// avec des incrustations d'or en cercles et en rayons autour de la fontaine (visuel « grande_place »).
// Tout est calculé à partir de la position dans le monde : aucune texture à charger, léger pour le mobile.
shader_type spatial;

uniform vec3 couleur_a : source_color = vec3(0.88, 0.83, 0.86);
uniform vec3 couleur_b : source_color = vec3(0.78, 0.72, 0.80);
uniform vec3 couleur_joint : source_color = vec3(0.46, 0.40, 0.50);
uniform vec3 couleur_or : source_color = vec3(1.0, 0.76, 0.32);
uniform float taille_dalle = 1.6;
uniform vec2 centre = vec2(0.0, -8.0);   // centre des incrustations : la fontaine
uniform float lueur_or = 0.5;
uniform bool incrustations = true;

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

float trait(float distance, float epaisseur) {
	return 1.0 - smoothstep(epaisseur, epaisseur * 2.0, distance);
}

void fragment() {
	vec2 p = pos_monde.xz;

	// Dalles en quinconce, chacune avec sa nuance.
	vec2 q = p / taille_dalle;
	q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
	vec2 id = floor(q);
	vec2 f = fract(q);
	float bord = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float joint = 1.0 - smoothstep(0.012, 0.035, bord);
	float nuance = hash(id);
	float veines = bruit(p * 1.1 + nuance * 17.0) * 0.6 + bruit(p * 4.3) * 0.4;
	veines = pow(veines, 1.6);

	vec3 c = mix(couleur_a, couleur_b, nuance * 0.6 + veines * 0.4);
	c = mix(c, couleur_joint, joint);
	float rugosite = mix(0.16, 0.42, veines * 0.4 + joint);   // dalles polies, joints mats
	float metal = 0.0;
	vec3 lueur = vec3(0.0);

	if (incrustations) {
		vec2 d = p - centre;
		float r = length(d);
		float angle = atan(d.y, d.x);
		float l = 0.0;
		l = max(l, trait(abs(r - 8.4), 0.05));
		l = max(l, trait(abs(r - 9.0), 0.035));
		l = max(l, trait(abs(r - 15.0), 0.06));
		l = max(l, trait(abs(r - 15.6), 0.035));
		// Huit rayons entre les deux couronnes.
		float rayon = abs(sin(angle * 4.0)) * r;
		l = max(l, trait(rayon, 0.045) * step(9.0, r) * step(r, 15.0));
		// Écailles d'aile de papillon entre les rayons.
		float ecaille = abs(fract(r * 0.5) - 0.5) + abs(fract(angle * 16.0 / 6.2832) - 0.5) * 0.6;
		l = max(l, trait(abs(ecaille - 0.32), 0.02) * step(9.6, r) * step(r, 14.4) * 0.8);
		// Allée dorée de la fontaine jusqu'au grand escalier.
		float allee = step(p.y, centre.y - 15.6) * step(-22.0, p.y);
		l = max(l, trait(abs(abs(p.x) - 2.4), 0.04) * allee);
		c = mix(c, couleur_or, l);
		metal = l;
		rugosite = mix(rugosite, 0.22, l);
		lueur = couleur_or * l * lueur_or;
	}

	ALBEDO = c;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	SPECULAR = 0.6;
	EMISSION = lueur;
}
