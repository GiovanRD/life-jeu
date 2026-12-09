// Portail des papillons : tourbillon doré lumineux dans un disque (QuadMesh).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec3 couleur : source_color = vec3(1.0, 0.76, 0.35);
uniform float energie = 2.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float angle = atan(p.y, p.x);
	float spirale = sin(angle * 5.0 + r * 9.0 - TIME * 2.5) * 0.5 + 0.5;
	float halo = smoothstep(1.0, 0.75, r) * (0.35 + 0.65 * spirale) + smoothstep(0.35, 0.0, r);
	ALBEDO = couleur * energie * halo;
}
