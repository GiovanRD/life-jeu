// Lanternes du sentier (bronze et verre ambré) en une seule maille. Couleur du sommet : r = verre, b = flamme.
// `balance` : celles qui pendent se balancent autour de leur attache (l'origine). `eveil` : elles s'embrasent.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 bronze : source_color = vec3(0.50, 0.33, 0.16);
uniform vec3 verre : source_color = vec3(1.0, 0.60, 0.22);
uniform vec3 flamme : source_color = vec3(1.0, 0.82, 0.50);
uniform float balance = 0.0;
uniform float eveil = 0.0;
uniform float energie = 1.5;

varying float phase;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	phase = base.x * 1.7 + base.z * 2.3;
	float a = sin(TIME * 0.9 + phase) * balance;
	float b = cos(TIME * 0.7 + phase * 1.3) * balance * 0.7;
	VERTEX.x -= VERTEX.y * a;
	VERTEX.z -= VERTEX.y * b;
}

void fragment() {
	float v = COLOR.r;
	float fl = COLOR.b;
	float vacille = 0.88 + 0.08 * sin(TIME * 7.0 + phase) + 0.06 * sin(TIME * 11.3 + phase * 2.0);
	ALBEDO = mix(bronze, verre * 0.5, max(v, fl));
	METALLIC = 0.85 * (1.0 - max(v, fl));
	ROUGHNESS = mix(0.38, 0.2, v);
	// Le verre est plus clair au milieu (la flamme), plus ambré sur les bords.
	float coeur = 1.0 - clamp(length((UV - 0.5) * vec2(1.6, 2.0)), 0.0, 1.0);
	vec3 lueur = mix(verre * 0.8, flamme * 1.9, coeur * coeur) * v + flamme * 2.4 * fl;
	EMISSION = lueur * vacille * energie * (1.0 + 1.6 * eveil);
}
