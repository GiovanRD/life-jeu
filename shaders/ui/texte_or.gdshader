// Texte en or brillant (titre « LIFE ») : dégradé doré vertical et reflet qui balaie les lettres.
// Seules les parties claires (le remplissage des lettres) sont dorées ; le contour sombre est gardé.
shader_type canvas_item;

uniform vec4 or_haut : source_color = vec4(1.0, 0.95, 0.72, 1.0);
uniform vec4 or_milieu : source_color = vec4(0.95, 0.74, 0.32, 1.0);
uniform vec4 or_bas : source_color = vec4(0.72, 0.42, 0.14, 1.0);
uniform float hauteur = 170.0;

varying vec2 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec4 c = COLOR;
	float clair = smoothstep(0.35, 0.8, dot(c.rgb, vec3(0.33)));
	float v = clamp(local.y / hauteur, 0.0, 1.0);
	vec3 degrade = v < 0.5 ? mix(or_haut.rgb, or_milieu.rgb, v * 2.0) : mix(or_milieu.rgb, or_bas.rgb, (v - 0.5) * 2.0);
	float reflet = smoothstep(0.08, 0.0, abs(fract(TIME * 0.18) * 3.0 - 1.0 - (local.x / 600.0 - v * 0.3)));
	degrade += vec3(1.0, 0.95, 0.85) * reflet * 0.7;
	c.rgb = mix(c.rgb, degrade * c.rgb, clair);
	COLOR = c;
}
