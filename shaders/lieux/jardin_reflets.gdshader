// Reflets dorés des lumières sur l'étang : une traînée par lumière, couchée sur l'eau et tournée vers la caméra.
// L'instance est posée à l'aplomb de la lumière, au niveau de l'eau ; INSTANCE_CUSTOM.x = hauteur de la lumière / 10,
// .y = largeur de la traînée / 4, .z = 0 doré … 1 rose, .w = hasard. Ce qui tombe sur la berge est caché par le sol.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;

uniform vec3 dore : source_color = vec3(1.0, 0.66, 0.28);
uniform vec3 mauve : source_color = vec3(0.95, 0.45, 0.90);
uniform float force = 0.75;

varying vec4 donnees;
varying vec2 sur_eau;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	donnees = INSTANCE_CUSTOM;
	vec3 lampe = MODEL_MATRIX[3].xyz;
	vec2 vers = CAMERA_POSITION_WORLD.xz - lampe.xz;
	float loin = max(length(vers), 0.5);
	vec2 dir = vers / loin;
	float h = donnees.x * 10.0;
	float oeil = max(CAMERA_POSITION_WORLD.y - lampe.y, 0.4);
	// Point où la lumière se reflète, puis étirement en angle rasant.
	vec2 centre = lampe.xz + vers * (h / (h + oeil));
	float longueur = clamp(loin * 0.30, 1.5, 7.0);
	vec2 local = UV - 0.5;
	sur_eau = centre + vec2(-dir.y, dir.x) * local.x * donnees.y * 4.0 + dir * local.y * longueur;
	VERTEX = vec3(sur_eau.x, lampe.y, sur_eau.y);
}

void fragment() {
	vec2 p = UV - 0.5;
	float t = TIME;
	// Les vaguelettes hachent la traînée en éclats qui glissent de côté.
	float n = bruit(vec2(sur_eau.x * 1.6 + t * 0.5, sur_eau.y * 1.6 - t * 0.4) + donnees.w * 9.0);
	p.x += (n - 0.5) * 0.35;
	float eclats = smoothstep(0.35, 0.75, bruit(vec2(UV.x * 3.0 + t * 0.3, UV.y * 22.0 + t * 1.3 + donnees.w * 20.0)));
	float a = exp(-p.x * p.x * 26.0) * smoothstep(0.5, 0.1, abs(p.y));
	ALBEDO = mix(dore, mauve, donnees.z) * force;
	ALPHA = clamp(a * mix(0.25, 1.0, eclats), 0.0, 1.0) * smoothstep(0.5, 0.35, abs(UV.x - 0.5));
}
