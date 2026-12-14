// Aile du papillon géant du lac : verre lumineux, jaune d'or près du corps, orange puis rouge, bord violet et rose
// perlé de lumière, nervures sombres en éventail.
// UV.x = 0 à l'attache, 1 au bord de l'aile ; UV.y = position le long du bord ; UV2.x = 1 pour l'aile du bas.
// `feu` : 0 = au repos, 1 = embrasé (une vague de lumière part du corps).
shader_type spatial;
render_mode cull_disabled;

uniform float energie = 1.5;
uniform float feu = 0.0;
uniform vec3 c_coeur : source_color = vec3(1.0, 0.80, 0.34);
uniform vec3 c_milieu : source_color = vec3(1.0, 0.46, 0.10);
uniform vec3 c_loin : source_color = vec3(0.86, 0.20, 0.12);
uniform vec3 c_bord : source_color = vec3(0.50, 0.13, 0.46);
uniform vec3 c_perle : source_color = vec3(1.0, 0.62, 0.72);
uniform vec3 plomb : source_color = vec3(0.23, 0.11, 0.05);

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	float r = UV.x;
	float n = mix(9.0, 7.0, UV2.x);
	float v = UV.y * n;
	float cellule = floor(v);
	float f = fract(v);
	float bout = 0.74 + 0.09 * sin(f * PI);                        // les cellules finissent en arrondi

	// Nervures : de plus en plus fines en s'éloignant ; elles se dédoublent à mi-aile.
	float d = (0.5 - abs(f - 0.5)) * r;
	float nervure = 1.0 - smoothstep(0.018, 0.045, d);
	float f2 = fract(v * 2.0 + 0.5);
	float d2 = (0.5 - abs(f2 - 0.5)) * r * 0.5;
	nervure = max(nervure, (1.0 - smoothstep(0.010, 0.030, d2)) * smoothstep(0.50, 0.56, r) * step(r, bout));
	nervure = max(nervure, 1.0 - smoothstep(0.008, 0.020, abs(r - 0.44 - 0.05 * sin(f * PI))));

	float bord = smoothstep(bout - 0.012, bout + 0.012, r);
	float liseret = 1.0 - smoothstep(0.010, 0.022, abs(r - bout));
	float cadre = smoothstep(0.968, 0.985, r);

	vec3 c = mix(c_coeur, c_milieu, smoothstep(0.05, 0.50, r));
	c = mix(c, c_loin, smoothstep(0.50, 0.86, r) * 0.75);
	c *= 0.80 + 0.40 * hash(cellule + UV2.x * 31.0 + step(0.44, r) * 7.0);
	vec3 cb = mix(c_bord, c_loin, 0.25 + 0.25 * sin(UV.y * 20.0));
	// Perles du bord : une par demi-cellule.
	vec2 pp = vec2((f2 - 0.5) * 0.62, (r - 0.905) * 9.0);
	float perle = 1.0 - smoothstep(0.16, 0.24, length(pp));
	cb = mix(cb, c_perle * 1.5, perle);
	c = mix(c, cb, bord);

	float sombre = clamp(max(max(nervure * (1.0 - bord * 0.7), liseret), cadre), 0.0, 1.0);
	// Souffle lent, et vague de lumière quand il s'embrase.
	float souffle = 0.90 + 0.10 * sin(TIME * 1.1 - r * 3.0);
	float vague = feu * (0.7 + 0.8 * pow(0.5 + 0.5 * sin(r * 9.0 - TIME * 7.0), 3.0));
	float force = energie * souffle * mix(1.15, 0.75, r) * (1.0 + 1.6 * vague);

	ALBEDO = mix(c * 0.5, plomb, sombre);
	METALLIC = sombre * 0.8;
	ROUGHNESS = mix(0.16, 0.4, sombre);
	EMISSION = c * force * (1.0 - sombre);
}
