// Studio de présentation de l'écran de choix : jamais affiché, seulement reflété par l'or, le satin et les gemmes.
// Deux grands panneaux de lumière côté spectateur (doré à gauche, lilas à droite) et deux derrière le
// personnage, qui dessinent ses bords quand il tourne. Le spectateur est vers -Z.
shader_type sky;

const float PI2 = 6.28318530718;

vec3 panneau(vec3 d, float azimut, float centre, float large, float bas, float haut, vec3 teinte) {
	float e = abs(mod(azimut - centre + PI2 * 0.5, PI2) - PI2 * 0.5);
	float m = (1.0 - smoothstep(large - 0.03, large + 0.06, e)) * smoothstep(bas - 0.06, bas + 0.06, d.y)
			* (1.0 - smoothstep(haut - 0.06, haut + 0.06, d.y));
	return teinte * m;
}

void sky() {
	vec3 d = EYEDIR;
	float azimut = atan(-d.x, -d.z);
	// Fond très sombre : un fond clair voilerait les cheveux et la peau.
	vec3 c = mix(vec3(0.03, 0.02, 0.05), vec3(0.13, 0.10, 0.18), smoothstep(-0.4, 1.0, d.y));
	c += panneau(d, azimut, -0.75, 0.28, -0.15, 0.85, vec3(2.6, 1.9, 1.15));
	c += panneau(d, azimut, 0.95, 0.13, -0.5, 0.9, vec3(1.3, 1.1, 1.9));
	c += panneau(d, azimut, 2.3, 0.22, -0.4, 0.8, vec3(3.0, 2.1, 1.2));
	c += panneau(d, azimut, -2.3, 0.22, -0.4, 0.8, vec3(1.6, 1.2, 2.8));
	COLOR = c;
}
