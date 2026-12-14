// Monument aux ailes de papillon (modèle importé, textures couleur / normale / ORM du modèle).
// Les vitraux sont repérés dans la texture (verre = couleurs vives et claires) et leur lumière se règle
// par zones : les ailes, la façade (fenêtres, rosace, portail) et le cristal du sommet.
// `couleur_vitraux` : 0 = verre gris éteint (place endormie), 1 = verre coloré.
// `ouverture` : les ailes pivotent autour de charnières verticales (final) ; `pulsation` : vagues de lumière.
// Les zones sont exprimées dans la boîte du modèle (-1..1 sur chaque axe), à régler pour un nouveau modèle.
shader_type spatial;

uniform sampler2D tex_couleur : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_normale : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec3 boite_centre = vec3(0.0);
uniform vec3 boite_demi = vec3(1.0);

uniform float couleur_vitraux : hint_range(0.0, 1.0) = 1.0;
uniform float lumiere_ailes = 1.0;
uniform float lumiere_facade = 1.0;
uniform float lumiere_cristal = 1.0;
uniform float energie = 3.0;
uniform float pulsation = 0.0;
uniform float ouverture = 0.0;          // radians

// Zones (coordonnées normalisées de la boîte).
uniform float aile_x_debut = 0.20;      // |x| à partir duquel commence l'aile
uniform float aile_x_plein = 0.38;
uniform float aile_y_bas = -0.40;       // sous cette hauteur : le bâtiment
uniform float charniere_x = 0.14;
uniform float cristal_x = 0.09;
uniform float cristal_y = 0.62;

varying vec3 n_local;

void vertex() {
	vec3 n = (VERTEX - boite_centre) / boite_demi;
	n_local = n;
	float aile = smoothstep(aile_x_debut, aile_x_plein, abs(n.x)) * smoothstep(aile_y_bas, aile_y_bas + 0.25, n.y);
	if (aile > 0.0 && ouverture != 0.0) {
		float s = sign(n.x);
		float a = -s * ouverture * aile;
		vec3 pivot = vec3(boite_centre.x + s * charniere_x * boite_demi.x, VERTEX.y, boite_centre.z);
		vec3 v = VERTEX - pivot;
		float c = cos(a);
		float si = sin(a);
		VERTEX = pivot + vec3(c * v.x + si * v.z, v.y, -si * v.x + c * v.z);
		vec3 nn = NORMAL;
		NORMAL = vec3(c * nn.x + si * nn.z, nn.y, -si * nn.x + c * nn.z);
	}
}

void fragment() {
	vec3 a = texture(tex_couleur, UV).rgb;
	vec3 orm = texture(tex_orm, UV).rgb;
	float vmax = max(a.r, max(a.g, a.b));
	float vmin = min(a.r, min(a.g, a.b));
	float sat = (vmax - vmin) / max(vmax, 0.001);
	// Verre : vif et clair (l'or est plus sombre, la pierre grise, le plomb brun foncé).
	float verre = smoothstep(0.28, 0.45, sat) * smoothstep(0.62, 0.8, vmax);

	vec3 n = n_local;
	float ailes = smoothstep(aile_x_debut, aile_x_plein, abs(n.x)) * smoothstep(aile_y_bas, aile_y_bas + 0.15, n.y);
	float cristal = (1.0 - smoothstep(cristal_x, cristal_x + 0.05, abs(n.x))) * smoothstep(cristal_y, cristal_y + 0.1, n.y);
	float facade = clamp(1.0 - ailes - cristal, 0.0, 1.0);
	float l = ailes * lumiere_ailes + facade * lumiere_facade + cristal * lumiere_cristal;

	// Verre éteint : gris bleuté, sombre.
	float g = dot(a, vec3(0.3, 0.59, 0.11));
	vec3 eteint = vec3(g * 0.5, g * 0.52, g * 0.6);
	vec3 couleur = mix(eteint, a, couleur_vitraux);
	vec3 albedo = mix(a, couleur * 0.55, verre);

	// Vagues de lumière qui parcourent les ailes depuis le corps (final).
	float vague = 1.0 + pulsation * (0.6 + 0.6 * sin(abs(n.x) * 9.0 - TIME * 4.0 + n.y * 3.0));
	vec3 lueur = pow(couleur, vec3(1.6)) * 1.4;
	EMISSION = lueur * verre * l * energie * vague;

	ALBEDO = albedo;
	NORMAL_MAP = texture(tex_normale, UV).rgb;
	AO = orm.r;
	ROUGHNESS = mix(orm.g, 0.12, verre);
	METALLIC = orm.b * (1.0 - verre);
	SPECULAR = 0.5;
}
