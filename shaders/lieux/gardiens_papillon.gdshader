// Sculptures de papillons en métal : nervures de bronze, panneaux d'émail orangé. Le corps est sur l'axe Y, les ailes
// s'ouvrent de part et d'autre en X. Couleur du sommet : r = panneau, g = distance à la racine de l'aile.
// `battement` referme les ailes (radians), `lueur` allume l'émail.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 bronze : source_color = vec3(0.46, 0.28, 0.13);
uniform vec3 email : source_color = vec3(0.86, 0.40, 0.10);
uniform vec3 coeur : source_color = vec3(1.0, 0.72, 0.28);

instance uniform float battement = 0.0;
instance uniform float lueur = 0.0;

varying vec2 aile;

void vertex() {
	aile = VERTEX.xy;
	float a = 0.45 + battement + 0.02 * sin(TIME * 0.8 + MODEL_MATRIX[3].x);
	float s = sign(VERTEX.x) * step(0.03, abs(VERTEX.x));
	float c = cos(a);
	float d = sin(a);
	if (s != 0.0) {
		float x = abs(VERTEX.x);
		VERTEX = vec3(s * (x * c - VERTEX.z * d), VERTEX.y, x * d + VERTEX.z * c);
		NORMAL = vec3(NORMAL.x * c - s * NORMAL.z * d, NORMAL.y, s * NORMAL.x * d + NORMAL.z * c);
	}
}

void fragment() {
	float p = COLOR.r;
	float r = COLOR.g;
	float martele = 0.85 + 0.15 * sin(aile.x * 60.0) * sin(aile.y * 60.0);
	vec3 c = mix(coeur, email, smoothstep(0.1, 0.8, r));
	c = mix(c, bronze * 0.5, smoothstep(0.86, 1.0, r));
	ALBEDO = mix(bronze, c, p) * martele;
	METALLIC = mix(0.9, 0.55, p);
	ROUGHNESS = mix(0.4, 0.3, p);
	EMISSION = c * p * (0.18 + 2.0 * lueur) * (1.2 - r);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
