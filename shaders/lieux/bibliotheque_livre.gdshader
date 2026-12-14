// Livre rangé (boîte de 1 m mise à l'échelle) : cuir teinté par l'instance, filets d'or et titre sur le dos (+Z),
// tranche de papier crème sur le dessus.
shader_type spatial;

uniform vec3 dorure : source_color = vec3(1.0, 0.72, 0.30);
uniform vec3 papier : source_color = vec3(0.90, 0.78, 0.56);

varying vec3 pl;
varying vec3 nl;
varying vec3 teinte;

void vertex() {
	pl = VERTEX;
	nl = NORMAL;
	teinte = COLOR.rgb;
}

float bande(float d, float demi) {
	float l = fwidth(d) + 0.002;
	return (1.0 - smoothstep(demi, demi + l, abs(d))) * clamp(demi * 3.0 / l, 0.0, 1.0);
}

void fragment() {
	vec3 c = teinte;
	float or_ = 0.0;
	if (nl.z > 0.5) {
		or_ = max(bande(abs(pl.y) - 0.37, 0.012), bande(abs(pl.y) - 0.31, 0.008));
		or_ = max(or_, bande(pl.y - 0.14, 0.045) * step(abs(pl.x), 0.30) * 0.8);
		// Le dos est rond : plus sombre sur les bords.
		c *= 0.55 + 0.55 * cos(pl.x * 2.6);
	} else if (nl.y > 0.5) {
		c = mix(c, papier, step(abs(pl.x), 0.40));
	}
	ALBEDO = mix(c, dorure, or_);
	METALLIC = or_ * 0.8;
	ROUGHNESS = mix(0.55, 0.3, or_);
	EMISSION = dorure * or_ * 0.10 + c * 0.05;
}
