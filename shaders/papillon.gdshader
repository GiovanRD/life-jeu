// Papillon doré pour les particules : toujours face à la caméra, ailes qui battent.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 couleur : source_color = vec3(1.0, 0.78, 0.34);
uniform float energie = 2.5;

void vertex() {
	float phase = TIME * 13.0 + float(INSTANCE_ID) * 1.7;
	VERTEX.x *= 0.3 + 0.7 * abs(sin(phase));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;
	p.x = abs(p.x);
	float haut = length((p - vec2(0.48, 0.28)) / vec2(0.48, 0.42));
	float bas = length((p - vec2(0.36, -0.36)) / vec2(0.32, 0.30));
	float corps = step(p.x, 0.07) * step(abs(p.y), 0.55);
	float aile = min(haut, bas);
	if (aile > 1.0 && corps < 0.5) {
		discard;
	}
	float bord = smoothstep(0.75, 1.0, aile) * (1.0 - corps);
	ALBEDO = couleur * energie * (0.7 + 0.5 * bord);
}
