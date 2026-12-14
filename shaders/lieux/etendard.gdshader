// Étendard violet au papillon d'or, qui ondule au vent. Le tissu est un quad : UV.y = 0 en haut (accroché).
shader_type spatial;
render_mode cull_disabled;

uniform vec3 tissu : source_color = vec3(0.26, 0.05, 0.30);
uniform vec3 or : source_color = vec3(1.0, 0.66, 0.24);
uniform float lueur = 1.6;

float ellipse(vec2 p, vec2 c, vec2 r, float a) {
	p -= c;
	float s = sin(a);
	float co = cos(a);
	return length(vec2(co * p.x + s * p.y, -s * p.x + co * p.y) / r);
}

void vertex() {
	float t = TIME * 1.6 + MODEL_MATRIX[3].x * 0.7 + MODEL_MATRIX[3].z * 0.4;
	float bas = UV.y * UV.y;
	VERTEX.z += (sin(t + UV.y * 5.0) * 0.10 + sin(t * 1.9 + UV.x * 4.0 + UV.y * 8.0) * 0.03) * bas;
	NORMAL = normalize(NORMAL + vec3(0.0, cos(t + UV.y * 5.0) * 0.35 * bas, 0.0));
}

void fragment() {
	// Bas de l'étendard en pointe.
	float pointe = 0.86 + 0.14 * (1.0 - abs(UV.x - 0.5) * 2.0);
	if (UV.y > pointe) {
		discard;
	}
	float bord = min(min(UV.x, 1.0 - UV.x), min(UV.y * 2.4, (pointe - UV.y) * 2.4));
	float galon = smoothstep(0.035, 0.045, bord) * (1.0 - smoothstep(0.065, 0.075, bord));
	float frange = 1.0 - smoothstep(0.015, 0.02, bord);
	// Papillon : deux ailes par côté, ajourées.
	vec2 p = vec2(abs(UV.x - 0.5) * 2.2, (0.42 - UV.y) * 5.0);
	float haut = ellipse(p, vec2(0.42, 0.26), vec2(0.42, 0.27), 0.5);
	float bas = ellipse(p, vec2(0.27, -0.26), vec2(0.27, 0.21), -0.6);
	float aile = min(haut, bas);
	float nervures = smoothstep(0.80, 0.86, aile) + (1.0 - smoothstep(0.0, 0.05, abs(sin(atan(p.y, p.x) * 5.0)) * length(p)));
	float motif = step(aile, 1.0) * clamp(nervures + 0.35, 0.0, 1.0);
	motif = max(motif, step(p.x, 0.045) * step(abs(p.y + 0.02), 0.38));
	float d = clamp(max(max(galon, frange), motif), 0.0, 1.0);
	float trame = 0.92 + 0.08 * sin(UV.x * 420.0) * sin(UV.y * 900.0);
	ALBEDO = mix(tissu * trame, or, d);
	METALLIC = d * 0.7;
	ROUGHNESS = mix(0.85, 0.35, d);
	EMISSION = or * motif * lueur * 0.55;
	BACKLIGHT = tissu * 0.6;
}
