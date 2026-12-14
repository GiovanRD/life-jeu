// Feuillage des grands arbres du sentier, en cartes (voir glycine.gdshader) : de vraies feuilles pointues, du vert
// sombre à l'or, traversées par le soleil. INSTANCE_CUSTOM.xyz = direction vers l'extérieur de la couronne, w = hasard.
// `eveil` : le grand chêne scintille d'or, feuille par feuille.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 sombre : source_color = vec3(0.12, 0.20, 0.05);
uniform vec3 claire : source_color = vec3(0.36, 0.42, 0.10);
uniform vec3 doree : source_color = vec3(0.80, 0.56, 0.14);
uniform vec3 seve : source_color = vec3(1.0, 0.70, 0.28);
uniform float part_doree = 0.18;
uniform float mailles = 9.0;
uniform float eveil = 0.0;

varying float hasard;
varying vec3 normale_couronne;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	hasard = INSTANCE_CUSTOM.w;
	normale_couronne = normalize(INSTANCE_CUSTOM.xyz * 2.0 - 1.0);
	vec3 base = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.2 + base.x * 0.25 + base.z * 0.2;
	float frisson = sin(t) * 0.035 + sin(t * 2.3 + hasard * 6.0) * 0.02;
	VERTEX += vec3(frisson, frisson * 0.5, -frisson * 0.7) * (VERTEX.y + 0.5);
}

void fragment() {
	vec2 p = UV - 0.5;
	float r = length(p) * 2.0;
	float bord = 0.80 + 0.20 * hash(vec2(floor((atan(p.y, p.x) + 3.1416) * 3.5), hasard * 11.0));
	vec2 g = UV * mailles;
	g.x += mod(floor(g.y), 2.0) * 0.5;
	vec2 id = floor(g);
	float n = hash(id + hasard * 17.0);
	float n2 = hash(id.yx + hasard * 5.0 + 3.0);
	vec2 f = fract(g) - 0.5 - (vec2(n, n2) - 0.5) * 0.3;
	float a = n * 6.2832;
	f = vec2(cos(a) * f.x + sin(a) * f.y, -sin(a) * f.x + cos(a) * f.y);
	// Feuille pointue, un peu plus longue que large, avec sa nervure.
	float feuille = abs(f.y) - 0.30 * (1.0 - pow(abs(f.x) / 0.62, 1.6));
	if (feuille > 0.0 || r > bord || n2 < 0.06) {
		discard;
	}
	vec3 c = mix(sombre, claire, n2);
	c = mix(c, doree, step(1.0 - part_doree, hash(id + hasard * 31.0)));
	c *= 0.75 + 0.5 * smoothstep(0.02, 0.10, abs(f.y));
	ALBEDO = c;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(normale_couronne, 0.0)).xyz, 0.7));
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
	BACKLIGHT = c * vec3(1.1, 0.95, 0.5);
	float eclat = pow(0.5 + 0.5 * sin(TIME * (0.8 + n) + n2 * 40.0), 6.0);
	EMISSION = seve * eveil * (0.10 + 1.6 * eclat * step(0.55, n));
}
