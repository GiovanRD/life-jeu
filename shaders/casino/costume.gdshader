shader_type spatial;
// Costume des croupiers : chemise blanche, gilet noir à liseré d'or, boutons, broche papillon.
// Le rouge de COLOR dit de quelle partie il s'agit (0 = couleur du sommet dans UV, 1 = torse) ; UV2 donne la
// position au repos sur le torse (mètres : x depuis le milieu, y depuis la taille), pour des bords nets.
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 teinte;

uniform vec2 encolure = vec2(0.115, 0.30);   // demi-largeur en haut du V, hauteur du bas du V au-dessus de la taille
uniform float haut = 0.56;                   // hauteur des épaules au-dessus de la taille

void vertex() {
	teinte = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 c = teinte;
	float rugosite = 0.75;
	float metal = 0.0;
	if (COLOR.a < 0.5) {        // torse
		vec2 p = UV2;
		float devant = UV.x;     // 1 devant, 0 derrière
		float u = clamp((p.y - encolure.y) / (haut - encolure.y), 0.0, 1.0);
		float bord = devant > 0.5 && p.y > encolure.y ? abs(p.x) - encolure.x * u : 1.0;
		vec3 noir = vec3(0.012, 0.009, 0.016);
		vec3 blanc = vec3(0.86, 0.84, 0.82);
		vec3 dore = vec3(0.80, 0.46, 0.10);
		c = bord < 0.0 ? blanc : noir;
		if (abs(bord - 0.010) < 0.006) {
			c = dore; metal = 0.7; rugosite = 0.3;
		}
		// Bord du gilet à la taille, couture du milieu et boutons.
		if (devant > 0.5 && p.y < encolure.y) {
			float b = abs(fract(p.y / 0.085) - 0.5) * 0.085;
			if (length(vec2(p.x - 0.018, 0.0425 - b)) < 0.010) {
				c = dore; metal = 0.8; rugosite = 0.25;
			}
		}
	}
	ALBEDO = c;
	ROUGHNESS = rugosite;
	METALLIC = metal;
}
