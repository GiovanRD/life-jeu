// Guirlandes d'ampoules de la Grande Roue : la lumière court de l'une à la suivante (ordre des instances).
// `fete` : 0 = guirlande dorée qui court doucement, 1 = tout scintille en or, rose et violet.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 dore : source_color = vec3(1.0, 0.74, 0.34);
uniform vec3 violet : source_color = vec3(0.80, 0.38, 1.0);
uniform float energie = 2.6;
uniform float pas = 10.0;         // nombre d'ampoules entre deux lumières qui courent
uniform float fete = 0.0;

varying vec3 teinte;

void vertex() {
	float i = float(INSTANCE_ID);
	float course = fract(i / pas - TIME * 0.45);
	float douce = 0.28 + 0.95 * course * course * course;
	float vive = 0.55 + 0.9 * step(0.5, fract(i * 0.5 + TIME * 3.0 + sin(i * 0.37)));
	teinte = mix(dore, violet, fete * step(0.5, fract(i / 6.0 + TIME * 0.6))) * mix(douce, vive, fete) * energie;
	VERTEX *= 1.0 + 0.35 * course * course * course + 0.3 * fete;
}

void fragment() {
	ALBEDO = teinte;
}
