// Halo lumineux toujours tourné vers la caméra (papillons de lumière, lumières qui volent au monument,
// éclats de capture). Additif : il ne fait qu'ajouter de la lumière. `etoile` ajoute deux traits en croix
// (reflet d'objectif) pour le papillon légendaire ; `anneau` dessine une onde de choc.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 couleur : source_color = vec3(1.0, 0.75, 0.35);
uniform float energie = 1.0;
uniform float etoile = 0.0;
uniform float anneau = 0.0;

instance uniform float opacite = 1.0;
instance uniform float pulsation = 0.0;

void vertex() {
	float echelle = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * echelle, INV_VIEW_MATRIX[1] * echelle,
			INV_VIEW_MATRIX[2] * echelle, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = exp(-r * r * 11.0) * 0.75 + exp(-r * r * 60.0) * 1.3;   // serré : la silhouette reste lisible
	float croix = exp(-abs(p.y) * 38.0) * exp(-abs(p.x) * 2.6) + exp(-abs(p.x) * 38.0) * exp(-abs(p.y) * 4.0) * 0.6;
	a = mix(a, a + croix, etoile);
	float onde = exp(-pow((r - 0.78) * 12.0, 2.0));
	a = mix(a, onde, anneau);
	a *= 1.0 - smoothstep(0.85, 1.0, r);
	float vie = 0.88 + 0.12 * sin(TIME * 5.0 + pulsation * 6.2831);
	ALBEDO = couleur * energie * a * opacite * vie;
}
