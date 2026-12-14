// Lotus du Jardin des Glycines : les pétales, modelés ouverts, se referment en bouton.
// UV2.x = angle du pétale autour du cœur, UV2.y = rang (0 dehors, 1 au cœur), UV.y = 0 au cœur, 1 à la pointe.
// INSTANCE_CUSTOM.x = ouverture (0 bouton … 1 ouvert, un peu plus pendant le rebond), .y = lumière du cœur.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 clair : source_color = vec3(1.0, 0.93, 0.88);
uniform vec3 rose : source_color = vec3(1.0, 0.52, 0.80);
uniform vec3 pointe : source_color = vec3(0.86, 0.24, 0.62);

varying float lumiere;

void vertex() {
	float ouverture = INSTANCE_CUSTOM.x;
	lumiere = INSTANCE_CUSTOM.y;
	vec3 d = vec3(cos(UV2.x), 0.0, sin(UV2.x));
	vec3 t = vec3(-d.z, 0.0, d.x);
	float r = dot(VERTEX, d);
	float h = VERTEX.y;
	float s = dot(VERTEX, t);
	float a = (1.0 - ouverture) * mix(1.15, 0.35, UV2.y);
	VERTEX = d * (r * cos(a) - h * sin(a)) + vec3(0.0, r * sin(a) + h * cos(a), 0.0) + t * s;
	VERTEX.y += sin(TIME * 1.1 + MODEL_MATRIX[3].x * 2.0) * 0.015;
}

void fragment() {
	vec3 c = mix(clair, rose, smoothstep(0.05, 0.6, UV.y));
	c = mix(c, pointe, smoothstep(0.65, 1.0, UV.y));
	c *= 0.9 + 0.1 * cos(UV.x * 40.0);                 // fines nervures
	ALBEDO = c;
	ROUGHNESS = 0.45;
	BACKLIGHT = c * 0.5;
	EMISSION = c * (0.12 + lumiere * 0.9) + vec3(1.0, 0.62, 0.22) * lumiere * (1.0 - smoothstep(0.0, 0.5, UV.y));
}
