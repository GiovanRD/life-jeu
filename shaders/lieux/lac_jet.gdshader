// Jets d'eau du lac : colonnes et arcs, éclairés d'en bas. Un seul maillage pour tous les jets.
// UV.x = travers du jet, UV.y = 0 au pied, 1 au bout ; UV2.x = phase de la danse ;
// UV2.y = 0 pour une colonne, 1 pour un arc.
// `montee` : hauteur générale (0 = arrêté, 1 = plein jet), réglée par le jeu quand on approche.
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, shadows_disabled, unshaded;

uniform float montee = 0.7;
uniform float niveau = -0.5;
uniform vec3 c_pied : source_color = vec3(1.0, 0.66, 0.30);
uniform vec3 c_haut : source_color = vec3(1.0, 0.82, 0.96);
uniform float force = 0.75;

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

void vertex() {
	// La danse : deux rythmes lents décalés d'un jet à l'autre (la même des deux côtés du papillon).
	float danse = 0.80 + 0.14 * sin(TIME * 1.25 + UV2.x * 6.28) + 0.06 * sin(TIME * 2.9 + UV2.x * 11.0);
	VERTEX.y = niveau + (VERTEX.y - niveau) * danse * montee;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float y = UV.y;
	float t = TIME * 1.6;
	float a;
	if (UV2.y < 0.5) {
		// Colonne : un filet serré qui monte, et un voile de gouttes qui retombe en s'évasant.
		float filet = (1.0 - smoothstep(0.05, 0.17, x)) * (0.55 + 0.45 * bruit(vec2(UV.x * 30.0, y * 9.0 - t * 4.0)));
		float large = 0.12 + 0.86 * pow(1.0 - y, 0.75);
		float voile = 1.0 - smoothstep(large * 0.35, large, x);
		float gouttes = smoothstep(0.42, 0.85, bruit(vec2(UV.x * 34.0, y * 11.0 + t * 2.2)) * 0.6 + bruit(vec2(UV.x * 75.0, y * 22.0 + t * 3.4)) * 0.5);
		a = filet * (1.0 - smoothstep(0.90, 1.0, y)) + voile * (0.10 + 0.75 * gouttes) * (1.0 - smoothstep(0.75, 1.0, y)) * 0.7;
		a += (1.0 - smoothstep(0.0, 0.10, y)) * (1.0 - smoothstep(0.5, 1.0, x)) * 0.5;       // bouillonnement au pied
	} else {
		float filets = 0.35 + 0.65 * smoothstep(0.35, 0.8, bruit(vec2(UV.x * 9.0, y * 16.0 - t * 5.0)));
		a = (1.0 - smoothstep(0.25 + 0.3 * y, 1.0, x)) * filets;
		a += smoothstep(0.90, 1.0, y) * (1.0 - x) * 0.5;
	}
	ALBEDO = mix(c_pied * 1.25, c_haut, smoothstep(0.0, 0.55, y));
	ALPHA = clamp(a * force, 0.0, 1.0);
}
