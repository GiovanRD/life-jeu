// Filet de lumière au bord du quai : doré devant une nacelle dont la porte est ouverte (« monte ici »), violet ailleurs.
// UV.x = position le long du quai, en mètres d'arc. `decalage` = position d'une nacelle, `ecart` = entre deux nacelles.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 ouvert : source_color = vec3(1.0, 0.78, 0.36);
uniform vec3 ferme : source_color = vec3(0.50, 0.16, 0.78);
uniform float decalage = 0.0;
uniform float ecart = 6.48;
uniform float limite = 3.8;

void fragment() {
	float d = mod(UV.x - decalage + ecart * 0.5, ecart) - ecart * 0.5;
	float nacelle = UV.x - d;
	float ici = (1.0 - smoothstep(0.78, 0.98, abs(d))) * (1.0 - smoothstep(limite - 0.4, limite, abs(nacelle)));
	float pouls = 0.8 + 0.2 * sin(TIME * 5.0 - abs(d) * 6.0);
	ALBEDO = mix(ferme * 0.9, ouvert * 3.2 * pouls, ici);
}
