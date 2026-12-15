// Ampoules et cristaux du Casino LIFE : la lumière court doucement de l'une à la suivante (ordre des instances).
// `fete` : 1 = tout s'embrase un instant, en or et en violet.
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 dore : source_color = vec3(1.0, 0.72, 0.34);
uniform vec3 violet : source_color = vec3(0.78, 0.36, 1.0);
uniform float energie = 2.6;
uniform float pas = 9.0;          // nombre d'ampoules entre deux lumières qui courent
uniform float vitesse = 0.35;
uniform float relief = 0.9;       // part de la lumière qui court
uniform float fete = 0.0;
uniform float facettes = 0.0;     // cristaux : éclat qui change avec l'angle

varying vec3 teinte;

void vertex() {
	float i = float(INSTANCE_ID);
	float course = fract(i / pas - TIME * vitesse);
	float douce = 1.0 - relief * 0.55 + relief * course * course * course;
	float vive = 1.0 + 0.5 * sin(TIME * 9.0 + i * 2.4);
	teinte = mix(dore, violet, fete * step(0.5, fract(i / 6.0 + TIME * 0.5))) * mix(douce, vive, fete) * energie;
	VERTEX *= 1.0 + 0.25 * relief * course * course * course;
}

void fragment() {
	float f = mix(1.0, 0.35 + 1.1 * pow(abs(dot(NORMAL, VIEW)), 2.0), facettes);
	ALBEDO = teinte * f;
}
