// Aile d'un grand papillon doré (ceux qui portent les îles) : aile avant et aile arrière,
// nervures, bordure sombre piquetée de points clairs. Lumineuse (non éclairée), un peu de halo.
// UV : x = 0 contre le corps, 1 au bout de l'aile ; y = 0 à l'avant, 1 à l'arrière.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 or_clair : source_color = vec3(1.0, 0.82, 0.32);
uniform vec3 or_fonce : source_color = vec3(0.95, 0.5, 0.08);
uniform vec3 bordure : source_color = vec3(0.22, 0.09, 0.04);
uniform float energie = 2.2;

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y * 2.0);    // p.y : +1 à l'avant, -1 à l'arrière
	float avant = length((p - vec2(0.5, 0.3)) / vec2(0.52, 0.52));
	float arriere = length((p - vec2(0.36, -0.42)) / vec2(0.37, 0.43));
	float aile = min(avant, arriere);
	if (aile > 1.0) {
		discard;
	}
	float r = length(p);
	float bord = smoothstep(0.8, 0.88, aile);
	float nervure = smoothstep(0.9, 1.0, abs(sin(atan(p.y, p.x) * 8.0))) * smoothstep(0.12, 0.35, r) * (1.0 - bord);
	vec3 c = mix(or_clair, or_fonce, smoothstep(0.05, 0.95, r));
	c = mix(c, or_fonce * 0.45, nervure * 0.7);
	c = mix(c, bordure, bord);
	float points = step(length(fract(p * 10.0) - 0.5), 0.2) * smoothstep(0.86, 0.93, aile) * step(aile, 0.97);
	c = mix(c, vec3(1.0, 0.95, 0.82), points);
	// Près du corps, un peu plus sombre (racine de l'aile).
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.12, p.x));
	ALBEDO = c * energie;
}
