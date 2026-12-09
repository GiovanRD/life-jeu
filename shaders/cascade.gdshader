// Eau qui tombe (cascades, rideaux de la fontaine) : traînées qui descendent, transparence sur les bords.
// UV.y = 0 en haut, 1 en bas.
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 couleur : source_color = vec3(0.86, 0.92, 1.0);
uniform float vitesse = 1.2;
uniform float densite = 5.0;
uniform float opacite = 0.75;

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
	float a = bruit(vec2(UV.x * densite * 5.0, UV.y * densite - t * 4.0));
	float b = bruit(vec2(UV.x * densite * 11.0, UV.y * densite * 2.0 - t * 6.0));
	float traits = smoothstep(0.35, 0.95, a * 0.6 + b * 0.5);
	float bords = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	float ecume = smoothstep(0.8, 1.0, UV.y);   // plus blanc en bas, là où l'eau frappe
	ALBEDO = mix(couleur * 0.8, vec3(1.0), ecume * 0.6);
	ALPHA = clamp((0.3 + traits * 0.6 + ecume * 0.3) * bords * opacite, 0.0, 1.0);
	EMISSION = couleur * (traits * 0.3 + ecume * 0.25);
	ROUGHNESS = 0.15;
}
