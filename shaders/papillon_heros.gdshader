// Aile du papillon doré de l'intro (une aile par maillage, l'autre est son reflet).
// UV : x = 0 à l'attache, 1 à la pointe ; y = 0 à l'avant, 1 à l'arrière.
// Or chaud qui s'éclaircit vers la pointe, nervures, bordure violette (couleurs LIFE), ocelle sur l'aile
// arrière, liseré lumineux et reflets qui ondulent. Valeurs > 1 : le halo lumineux (glow) les fait briller.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 or_clair : source_color = vec3(1.0, 0.84, 0.42);
uniform vec3 or_profond : source_color = vec3(0.86, 0.42, 0.10);
uniform vec3 violet : source_color = vec3(0.36, 0.16, 0.53);
uniform vec3 lumiere : source_color = vec3(1.0, 0.95, 0.78);
uniform float energie = 1.7;

void fragment() {
	vec2 q = UV;
	// Aile avant : grande, pointe tirée vers l'avant et l'extérieur. Aile arrière : plus ronde.
	float avant = length((q - vec2(0.50, 0.30 - 0.12 * q.x)) / vec2(0.52, 0.29));
	float arriere = length((q - vec2(0.34, 0.72)) / vec2(0.36, 0.27));
	float forme = min(avant, arriere);
	if (forme > 1.0) {
		discard;
	}
	float d = length(vec2(q.x, (q.y - 0.45) * 0.8));
	vec3 c = mix(or_profond, or_clair, smoothstep(0.0, 0.7, d));

	// Nervures qui rayonnent depuis l'attache.
	float angle = atan(q.y - 0.45, q.x + 0.03);
	float nervure = smoothstep(0.92, 1.0, abs(sin(angle * 9.0))) * smoothstep(0.08, 0.3, d);
	c = mix(c, c * 0.5, nervure);

	// Bordure violette, ponctuée de points clairs.
	float bord = smoothstep(0.8, 0.9, forme);
	float points = smoothstep(0.55, 0.85, sin(angle * 40.0)) * smoothstep(0.86, 0.9, forme) * (1.0 - smoothstep(0.94, 0.97, forme));
	c = mix(c, violet * 1.3, bord * 0.75);
	c = mix(c, lumiere * 1.4, points * 0.8);

	// Ocelle sur l'aile arrière : anneau clair, cœur violet.
	float e = length(q - vec2(0.42, 0.74));
	c = mix(c, lumiere * 1.6, 1.0 - smoothstep(0.065, 0.075, e));
	c = mix(c, violet, 1.0 - smoothstep(0.035, 0.045, e));

	// Reflets qui ondulent, et liseré lumineux tout au bord.
	c *= 0.88 + 0.24 * sin(TIME * 2.2 + q.x * 7.0 + q.y * 4.0);
	ALBEDO = c * energie + lumiere * 2.2 * smoothstep(0.955, 1.0, forme);
}
