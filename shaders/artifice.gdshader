// Étincelle de feu d'artifice : un trait lumineux étiré dans le sens de la vitesse (la particule doit
// avoir `particle_flag_align_y`), dont la traînée raccourcit en ralentissant et qui scintille en fin de vie.
// La couleur vient de la rampe de couleurs des particules (COLOR).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;

uniform float energie = 3.0;
uniform float longueur = 3.0;       // longueur de la traînée au départ (m)
uniform float largeur = 0.2;        // épaisseur du trait (m)
uniform float scintillement = 1.0;  // 0 = pas de scintillement en fin de vie

varying float v_phase;
varying float v_graine;

void vertex() {
	vec3 origine = MODEL_MATRIX[3].xyz;
	vec3 axe = MODEL_MATRIX[1].xyz;
	float echelle = length(MODEL_MATRIX[0].xyz);
	vec3 dir = length(axe) > 1e-5 ? normalize(axe) : vec3(0.0, 1.0, 0.0);
	vec3 vers_cam = normalize(CAMERA_POSITION_WORLD - origine);
	vec3 cote = cross(dir, vers_cam);
	cote = length(cote) > 1e-4 ? normalize(cote) : vec3(1.0, 0.0, 0.0);
	v_phase = INSTANCE_CUSTOM.y;
	v_graine = float(INSTANCE_ID);
	float l = longueur * echelle * mix(1.0, 0.15, sqrt(clamp(v_phase, 0.0, 1.0)));
	// UV.y = 0 : tête de l'étincelle ; UV.y = 1 : bout de la traînée.
	VERTEX = origine + cote * (UV.x - 0.5) * largeur * echelle - dir * UV.y * l;
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float trait = (1.0 - x * x) * pow(1.0 - UV.y, 1.6);
	float tete = smoothstep(0.12, 0.0, UV.y) * 0.8;
	float a = clamp(trait + tete * (1.0 - x), 0.0, 1.0);
	float f = fract(sin(v_graine * 12.9898 + floor(TIME * 18.0) * 78.233) * 43758.5453);
	float flic = mix(1.0, step(0.45, f) * 1.6, smoothstep(0.5, 0.75, v_phase) * scintillement);
	ALBEDO = COLOR.rgb * energie * flic;
	ALPHA = COLOR.a * a;
}
