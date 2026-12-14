// Rayon de soleil entre les arbres : une carte additive qui tourne autour de son axe pour rester face à la caméra,
// s'efface aux deux bouts et quand on la traverse. L'axe Y de l'instance va du sol vers le soleil.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 couleur : source_color = vec3(1.0, 0.74, 0.40);
uniform float force = 0.13;

varying float proche;
varying float phase;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 axe = MODEL_MATRIX[1].xyz;
	float largeur = length(MODEL_MATRIX[0].xyz);
	vec3 p = o + axe * VERTEX.y;
	vec3 cote = normalize(cross(normalize(axe), normalize(CAMERA_POSITION_WORLD - p)) + vec3(1e-4));
	vec3 w = p + cote * VERTEX.x * largeur;
	proche = smoothstep(2.0, 9.0, length(CAMERA_POSITION_WORLD - p));
	phase = o.x * 0.7 + o.z * 0.3;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float doux = (1.0 - x * x) * (1.0 - x);
	float bouts = smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.55, UV.y);
	float stries = 0.7 + 0.3 * sin(UV.x * 23.0 + phase + TIME * 0.15) * sin(UV.x * 11.0 - TIME * 0.11);
	float souffle = 0.75 + 0.25 * sin(TIME * 0.35 + phase);
	ALBEDO = couleur * doux * bouts * stries * souffle * proche * force;
}
