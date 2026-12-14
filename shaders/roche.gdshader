// Roche des falaises de la Grande Place : rochers déformés par un bruit 3D (facettes taillées),
// texture « rock_face_03 » (Poly Haven) projetée en coordonnées monde (triplanaire).
shader_type spatial;

uniform sampler2D tex_couleur : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normale : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 teinte : source_color = vec3(0.95, 0.84, 0.88);
uniform vec3 mousse : source_color = vec3(0.42, 0.50, 0.30);
uniform float echelle = 0.12;
uniform float deformation = 0.2;

varying vec3 pos_monde;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float bruit(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = bruit(w * 0.16) * 0.65 + bruit(w * 0.45) * 0.35;
	VERTEX += NORMAL * (d - 0.5) * 2.0 * deformation;
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Normale des facettes (rocher taillé), en repère vue.
	vec3 n_vue = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(n_vue, 0.0)).xyz);
	vec3 poids = pow(abs(n), vec3(4.0));
	poids /= dot(poids, vec3(1.0));
	vec3 p = pos_monde * echelle;
	vec3 c = texture(tex_couleur, p.yz).rgb * poids.x + texture(tex_couleur, p.xz).rgb * poids.y + texture(tex_couleur, p.xy).rgb * poids.z;
	// Un peu de mousse sur les faces tournées vers le ciel.
	float haut = smoothstep(0.55, 0.9, n.y) * smoothstep(0.35, 0.65, bruit(pos_monde * 0.3));
	ALBEDO = mix(c * teinte, mousse * (0.6 + 0.6 * c.g), haut * 0.7);
	NORMAL = n_vue;
	ROUGHNESS = 0.88;
	SPECULAR = 0.3;
}
