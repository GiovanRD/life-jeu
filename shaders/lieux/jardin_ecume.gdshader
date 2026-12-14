// Écume et ronds dans l'eau au pied des cascades du Jardin des Glycines (UV de 0 à 1 sur chaque disque).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 couleur : source_color = vec3(0.95, 0.93, 1.0);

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
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float n = bruit(p * 9.0 + vec2(TIME * 0.9, -TIME * 0.7));
	float bouillon = smoothstep(0.55, 0.0, r + (n - 0.5) * 0.5);
	float ronds = smoothstep(0.55, 1.0, sin((r + n * 0.06) * 26.0 - TIME * 5.0)) * smoothstep(1.0, 0.35, r) * 0.45;
	ALBEDO = couleur;
	ALPHA = clamp(bouillon * (0.45 + 0.55 * n) + ronds, 0.0, 0.9);
	ROUGHNESS = 0.4;
}
