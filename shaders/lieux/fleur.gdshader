// Boule de fleurs (hortensia) : une sphère couverte de petites fleurs à quatre pétales, en relief.
// La couleur de l'instance teinte la boule.
shader_type spatial;

uniform float fleurs = 9.0;

varying vec3 pl;
varying vec3 teinte;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	pl = normalize(VERTEX);
	teinte = COLOR.rgb;
}

void fragment() {
	vec3 a = abs(pl);
	vec2 uv = a.x > a.y && a.x > a.z ? pl.zy / a.x : (a.y > a.z ? pl.xz / a.y : pl.xy / a.z);
	vec3 face = step(max(a.yzx, a.zxy), a) * sign(pl);
	vec2 g = uv * fleurs * 0.5;
	g.x += mod(floor(g.y), 2.0) * 0.5;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(vec3(id, dot(face, vec3(1.0, 2.0, 4.0))));
	float ang = atan(f.y, f.x) + h * 6.28;
	float r = length(f);
	float petale = 0.34 + 0.16 * abs(cos(ang * 2.0));
	float dans = 1.0 - smoothstep(petale - 0.05, petale + 0.04, r);
	float coeur = 1.0 - smoothstep(0.05, 0.09, r);
	vec3 c = teinte * (0.72 + 0.45 * h);
	c = mix(c * 0.28, c * (0.75 + 0.6 * r), dans);
	ALBEDO = mix(c, vec3(1.0, 0.9, 0.7), coeur * 0.8);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = teinte * 0.35;
	AO = mix(0.35, 1.0, dans);
	AO_LIGHT_AFFECT = 0.5;
}
