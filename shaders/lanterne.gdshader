// Verre des lanternes de la Grande Place (MultiMesh) : chaque instance a sa propre lumière,
// donnée par INSTANCE_CUSTOM.r (0 = éteinte, 1 = allumée, plus pendant l'éclat de l'allumage).
// Une flamme qui vacille doucement (INSTANCE_CUSTOM.a = valeur au hasard de l'instance).
shader_type spatial;

uniform vec3 verre_eteint : source_color = vec3(0.32, 0.30, 0.34);
uniform vec3 lueur : source_color = vec3(1.0, 0.70, 0.34);
uniform float energie = 6.0;

varying float allume;
varying float hasard;

void vertex() {
	allume = INSTANCE_CUSTOM.r;
	hasard = INSTANCE_CUSTOM.a;
}

void fragment() {
	float vacille = 0.92 + 0.08 * sin(TIME * 7.0 + hasard * 40.0) * sin(TIME * 3.1 + hasard * 13.0);
	// Cœur plus chaud au centre du verre.
	float coeur = 1.0 - abs(UV.y - 0.55) * 1.4;
	ALBEDO = mix(verre_eteint, vec3(1.0, 0.9, 0.7), clamp(allume, 0.0, 1.0));
	ROUGHNESS = 0.1;
	SPECULAR = 0.8;
	EMISSION = lueur * energie * allume * vacille * (0.6 + 0.6 * coeur);
}
