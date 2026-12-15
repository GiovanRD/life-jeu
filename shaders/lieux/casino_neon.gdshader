// Papillon de lumière dessiné au trait, sur un carré (murs, dossiers des fauteuils, enseignes).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/lieux/casino_motifs.gdshaderinc"

uniform vec3 couleur : source_color = vec3(1.0, 0.62, 0.24);
uniform float energie = 2.2;
uniform float halo = 0.22;

varying float souffle;

void vertex() {
	souffle = 0.88 + 0.12 * sin(TIME * 1.1 + float(INSTANCE_ID) * 1.7);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec3 m = casino_papillon(p, min(fwidth(p.x) * 1.5, 0.2));
	ALBEDO = couleur * energie * souffle * (m.x + m.y * 0.10 + m.z * halo);
	ALPHA = 1.0;
}
