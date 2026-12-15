shader_type spatial;
// Ciel violet étoilé des frontons et des panneaux de machines. UV en mètres : mêmes étoiles partout.
render_mode unshaded, shadows_disabled;

float hasard(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 fond = pow(COLOR.rgb, vec3(2.2));
	vec2 p = UV * 42.0;
	vec2 c = floor(p);
	float h = hasard(c);
	vec2 d = fract(p) - 0.5 - (vec2(h, hasard(c + 7.0)) - 0.5) * 0.6;
	float force = step(0.80, h) * (0.6 + 0.4 * sin(TIME * (1.0 + h * 2.0) + h * 40.0));
	float etoile = exp(-dot(d, d) * 60.0) + 0.5 * exp(-abs(d.x) * 30.0) * exp(-abs(d.y) * 6.0) + 0.5 * exp(-abs(d.y) * 30.0) * exp(-abs(d.x) * 6.0);
	// Nuages mauves très doux.
	float nuage = 0.5 + 0.5 * sin(UV.x * 9.0 + sin(UV.y * 7.0) * 1.7);
	ALBEDO = fond * (0.75 + 0.6 * nuage) + vec3(1.0, 0.78, 0.5) * etoile * force * 1.1;
}
