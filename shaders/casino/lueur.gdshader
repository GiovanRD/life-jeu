shader_type spatial;
// Tout ce qui brille sur les meubles du casino (ampoules, liserés, papillons, symboles éclairés) : couleur du
// sommet, sans éclairage. La transparence du sommet est la phase du scintillement : 1 = lumière fixe.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float energie = 1.5;

varying flat float eclat;

void vertex() {
	// Les ampoules s'allument l'une après l'autre, doucement.
	float p = COLOR.a;
	eclat = p > 0.95 ? 1.0 : 0.75 + 0.45 * sin(TIME * 2.4 - p * 12.566);
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * energie * eclat;
}
