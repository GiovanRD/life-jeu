// Écorce du grand chêne : sillons profonds dans le sens du bois, mousse sur le dessus et près du sol.
// `eveil` fait monter des veines d'or des racines jusqu'aux branches (0 = endormi, 1 = tout l'arbre).
// UV.x = tour du tronc en nombre de côtes (UV2.x = nombre total, pour que le motif se referme), UV.y = mètres.
shader_type spatial;

uniform vec3 bois : source_color = vec3(0.40, 0.27, 0.17);
uniform vec3 sillon : source_color = vec3(0.11, 0.07, 0.045);
uniform vec3 mousse : source_color = vec3(0.26, 0.33, 0.09);
uniform vec3 seve : source_color = vec3(1.0, 0.66, 0.25);
uniform float eveil = 0.0;
uniform float hauteur = 20.0;

varying vec3 pos;
varying vec3 nm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p, float tour) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.x, tour);
	float b = mod(i.x + 1.0, tour);
	return mix(mix(hash(vec2(a, i.y)), hash(vec2(b, i.y)), f.x), mix(hash(vec2(a, i.y + 1.0)), hash(vec2(b, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float tour = max(UV2.x, 1.0);
	float onde = bruit(vec2(UV.x, UV.y * 0.9), tour);
	vec2 q = vec2(UV.x + (onde - 0.5) * 0.9, UV.y);
	float cotes = abs(fract(q.x) - 0.5) * 2.0;                       // 1 sur la côte, 0 dans le sillon
	float plaques = bruit(vec2(UV.x * 3.0, UV.y * 4.0), tour * 3.0);
	float grain = bruit(vec2(UV.x * 9.0, UV.y * 7.0 + 3.0), tour * 9.0);
	float h = smoothstep(0.0, 0.75, cotes) * 0.6 + plaques * 0.28 + grain * 0.14;

	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 pente = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - 0.07 * pente);

	vec3 c = mix(sillon, bois * (0.75 + 0.5 * grain), smoothstep(0.1, 0.75, h)) * mix(0.4, 1.0, COLOR.r);
	// Mousse : le dessus des racines et des branches, et des coulées sur le bas du tronc.
	float bas = 1.0 - smoothstep(0.3, 4.2, pos.y);
	float verte = smoothstep(0.42, 0.75, nm.y * 0.55 + bas * 0.45 + (onde - 0.5) * 0.75 + (plaques - 0.5) * 0.3 + 0.08);
	c = mix(c, mousse * (0.5 + 1.0 * grain), verte * 0.9);
	ALBEDO = c;
	ROUGHNESS = 0.93;
	SPECULAR = 0.2;
	AO = mix(0.45, 1.0, h);
	AO_LIGHT_AFFECT = 0.4;

	// La sève d'or suit les sillons et monte avec l'éveil.
	float front = eveil * (hauteur + 5.0);
	float atteint = smoothstep(front, front - 4.0, pos.y);
	float crete = exp(-pow((pos.y - front + 2.0) / 1.4, 2.0)) * step(0.01, eveil) * (1.0 - smoothstep(0.9, 1.0, eveil));
	float veine = (1.0 - smoothstep(0.0, 0.22, cotes)) * smoothstep(0.42, 0.62, onde);
	float pouls = 0.65 + 0.35 * sin(pos.y * 1.1 - TIME * 1.8);
	EMISSION = seve * (veine * atteint * pouls * 2.4 + veine * crete * 4.0 + crete * 0.12);
}
