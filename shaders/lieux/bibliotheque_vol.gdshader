// Livre qui vole en battant des pages. Le maillage (Bibliotheque._livre_volant) donne pour chaque feuille :
// VERTEX.x = distance à la reliure, UV2.x = côté (-1 ou 1), UV2.y = feuille (0 = couverture, 1 à 3 = pages).
// Par instance : INSTANCE_CUSTOM.x = ouverture (0 fermé, 1 ouvert), .y = décalage du battement.
shader_type spatial;
render_mode cull_disabled;

uniform float ouverture = 0.0;       // pour un livre seul (sans MultiMesh)
uniform float battement = 0.5;
uniform vec3 couleur : source_color = vec3(1.0);
uniform vec3 papier : source_color = vec3(0.96, 0.84, 0.60);
uniform vec3 dorure : source_color = vec3(1.0, 0.70, 0.28);
uniform float lueur = 0.6;

varying vec3 teinte;

void vertex() {
	float ouvert = clamp(ouverture + INSTANCE_CUSTOM.x, 0.0, 1.0);
	float d = VERTEX.x;
	float rang = UV2.y;
	float bat = sin(TIME * 7.0 + INSTANCE_CUSTOM.y * 6.2832 - rang * 0.55 - d * 2.2);
	float a = mix(1.52 - rang * 0.01, 0.12 + rang * 0.15 + bat * battement * (0.7 + rang * 0.15), ouvert);
	VERTEX = vec3(cos(a) * d * UV2.x + UV2.x * 0.02 * (1.0 - rang * 0.3), sin(a) * d, VERTEX.z);
	NORMAL = vec3(-sin(a) * UV2.x, cos(a), 0.0);
	teinte = COLOR.rgb * couleur;
}

void fragment() {
	float bord = min(min(1.0 - UV.x, UV.y), 1.0 - UV.y);
	if (UV2.y < 0.5) {
		float galon = smoothstep(0.05, 0.07, bord) * (1.0 - smoothstep(0.10, 0.12, bord));
		ALBEDO = mix(teinte, dorure, galon);
		METALLIC = galon * 0.7;
		ROUGHNESS = 0.5;
		EMISSION = mix(teinte * 0.35, dorure, galon) * lueur;
	} else {
		float ligne = step(0.45, fract(UV.y * 12.0)) * step(0.14, bord);
		ALBEDO = papier * (1.0 - 0.35 * ligne);
		ROUGHNESS = 0.85;
		EMISSION = mix(papier, dorure, 1.0 - UV.x) * lueur * (0.5 + 0.9 * (1.0 - UV.x));
	}
}
