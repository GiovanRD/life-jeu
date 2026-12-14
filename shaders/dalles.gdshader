// Dallage de la Grande Place : marbre poli (textures Poly Haven « marble_tiles », éclaircies en marbre
// crème rosé), légèrement brillant pour refléter le ciel et le monument, avec des incrustations d'or
// en cercles et en rayons autour de la fontaine (visuel « grande_place »).
// Sans textures (`textures = false`) : dalles calculées, pour les routes et les ponts.
shader_type spatial;

uniform sampler2D tex_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_arm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool textures = true;
uniform float metres_par_texture = 22.0;   // la texture compte 20 dalles : ~1,1 m par dalle

uniform vec3 couleur_a : source_color = vec3(0.94, 0.88, 0.82);
uniform vec3 couleur_b : source_color = vec3(0.86, 0.79, 0.76);
uniform vec3 couleur_veine : source_color = vec3(0.66, 0.57, 0.56);
uniform vec3 couleur_joint : source_color = vec3(0.46, 0.40, 0.50);
uniform vec3 couleur_or : source_color = vec3(1.0, 0.74, 0.30);
uniform float taille_dalle = 1.6;
uniform float poli = 1.0;                  // 1 = marbre poli (reflets nets), 0 = mat
uniform vec2 centre = vec2(0.0, -8.0);     // centre des incrustations : la fontaine
uniform float lueur_or = 0.35;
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
	float l = fwidth(distance) * 0.75;
	return 1.0 - smoothstep(epaisseur - l, epaisseur + l, distance);
}

void fragment() {
	vec2 p = pos_monde.xz;
	vec3 c;
	float rugosite;
	float ao = 1.0;

	if (textures) {
		vec2 uv = p / metres_par_texture;
		vec3 t = texture(tex_couleur, uv).rgb;
		vec3 arm = texture(tex_arm, uv).rgb;
		NORMAL_MAP = texture(tex_normale, uv).rgb;
		NORMAL_MAP_DEPTH = 0.7;
		// Clarté de la texture : 1 sur le marbre, 0 dans les taches et les joints.
		float l = dot(t, vec3(0.299, 0.587, 0.114));
		float clair = smoothstep(0.08, 0.32, l);
		// Chaque dalle a sa nuance (20 dalles par texture).
		vec2 id = floor(uv * 20.0);
		float nuance = hash(id);
		float nuage = bruit(p * 0.08) * 0.5 + bruit(p * 0.31) * 0.5;
		vec3 dalle = mix(couleur_a, couleur_b, nuance * 0.55 + nuage * 0.35);
		c = mix(couleur_veine, dalle, mix(1.0, clair, 0.45));
		c *= 0.9 + 0.2 * (t / max(l, 0.01)) * 0.5;   // un soupçon de la teinte d'origine
		rugosite = mix(mix(0.1, 0.2, arm.g), arm.g, 1.0 - poli);
		rugosite = mix(rugosite + 0.3, rugosite, clair);
		ao = arm.r;
	} else {
		// Dalles calculées en quinconce, veinées.
		vec2 q = p / taille_dalle;
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 id = floor(q);
		vec2 f = fract(q);
		float bord = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float joint = 1.0 - smoothstep(0.012, 0.035, bord);
		float nuance = hash(id);
		float veines = pow(bruit(p * 1.1 + nuance * 17.0) * 0.6 + bruit(p * 4.3) * 0.4, 1.6);
		c = mix(couleur_a, couleur_b, nuance * 0.6 + veines * 0.4);
		c = mix(c, couleur_joint, joint);
		rugosite = mix(0.2, 0.5, veines * 0.4 + joint);
	}

	float metal = 0.0;
	vec3 lueur = vec3(0.0);
	if (incrustations) {
		vec2 d = p - centre;
		float r = length(d);
		float angle = atan(d.y, d.x);
		float l = 0.0;
		l = max(l, trait(abs(r - 8.4), 0.06));
		l = max(l, trait(abs(r - 9.0), 0.035));
		l = max(l, trait(abs(r - 15.0), 0.07));
		l = max(l, trait(abs(r - 15.6), 0.035));
		// Huit rayons entre les deux couronnes.
		float rayon = abs(sin(angle * 4.0)) * r;
		l = max(l, trait(rayon, 0.05) * step(9.0, r) * step(r, 15.0));
		// Écailles d'aile de papillon entre les rayons.
		float ecaille = abs(fract(r * 0.5) - 0.5) + abs(fract(angle * 16.0 / 6.2832) - 0.5) * 0.6;
		l = max(l, trait(abs(ecaille - 0.32), 0.022) * step(9.6, r) * step(r, 14.4) * 0.85);
		// Allée dorée de la fontaine jusqu'au grand escalier.
		float allee = step(p.y, centre.y - 15.6) * step(-22.0, p.y);
		l = max(l, trait(abs(abs(p.x) - 2.4), 0.045) * allee);
		c = mix(c, couleur_or, l);
		metal = l;
		rugosite = mix(rugosite, 0.18, l);
		lueur = couleur_or * l * lueur_or;
	}

	ALBEDO = c;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	SPECULAR = 0.5;
	AO = ao;
	AO_LIGHT_AFFECT = 0.2;
	EMISSION = lueur;
}
