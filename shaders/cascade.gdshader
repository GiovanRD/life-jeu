// Eau qui tombe (cascades, rideaux de la fontaine) : filets qui descendent en accélérant, écume en bas,
// transparence sur les bords. UV.y = 0 en haut, 1 en bas.
// `debit` : 0 = à sec (invisible), 1 = plein débit (la fontaine se remet en marche au palier 2).
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 couleur : source_color = vec3(0.86, 0.92, 1.0);
uniform float vitesse = 1.2;
uniform float densite = 5.0;
uniform float opacite = 0.75;
uniform float debit : hint_range(0.0, 1.0) = 1.0;
uniform float lueur = 0.35;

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

void fragment() {
	float t = TIME * vitesse;
	// L'eau accélère en tombant : on étire le motif vers le bas.
	float y = pow(UV.y, 0.7);
	float a = bruit(vec2(UV.x * densite * 5.0, y * densite - t * 4.0));
	float b = bruit(vec2(UV.x * densite * 13.0, y * densite * 2.0 - t * 6.5));
	float c = bruit(vec2(UV.x * densite * 29.0, y * densite * 3.0 - t * 9.0));
	float traits = smoothstep(0.35, 0.95, a * 0.5 + b * 0.35 + c * 0.25);
	float bords = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x);
	float ecume = smoothstep(0.78, 1.0, UV.y) * (0.6 + 0.4 * bruit(vec2(UV.x * 40.0, t * 3.0)));
	// Quand le débit baisse, l'eau ne descend plus jusqu'en bas et se réduit à quelques filets.
	float front = smoothstep(debit * 1.15, debit * 1.15 - 0.15, UV.y);
	float filets = mix(step(0.72, bruit(vec2(UV.x * densite * 7.0, 3.0))), 1.0, debit);
	ALBEDO = mix(couleur * 0.75, vec3(1.0), ecume * 0.7 + traits * 0.2);
	ALPHA = clamp((0.22 + traits * 0.65 + ecume * 0.4) * bords * opacite * front * filets, 0.0, 1.0);
	EMISSION = couleur * (traits * 0.5 + ecume * 0.4) * lueur;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
