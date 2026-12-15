// Verre éclairé de l'intérieur, à la couleur de l'instance : bouteilles, cocktails, fruits de lumière.
shader_type spatial;

uniform float energie = 0.9;

void fragment() {
	float bord = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = COLOR.rgb * 0.35;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	EMISSION = COLOR.rgb * energie * (0.45 + bord * 0.9) + vec3(0.10) * bord;
}
