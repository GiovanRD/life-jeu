// Ciel de la Grande Place : le panorama HDR « belfast_sunset_puresky » étalonné aux couleurs de LIFE
// (zénith violet, horizon or et rose), avec un halo autour du soleil et quelques étoiles.
// `eveil` : 0 = crépuscule bleu-gris endormi, 1 = coucher de soleil doré éclatant.
shader_type sky;

uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;
uniform float rotation = 0.0;            // décalage du panorama (en tours) pour aligner son soleil sur la lumière
uniform float exposition = 1.0;
uniform float eveil : hint_range(0.0, 1.0) = 1.0;

// Dégradé « endormi » et « éveillé » (zénith, milieu, horizon côté soleil, horizon opposé).
uniform vec3 zenith_dort : source_color = vec3(0.13, 0.15, 0.25);
uniform vec3 milieu_dort : source_color = vec3(0.30, 0.31, 0.42);
uniform vec3 soleil_dort : source_color = vec3(0.58, 0.52, 0.56);
uniform vec3 oppose_dort : source_color = vec3(0.40, 0.40, 0.50);
uniform vec3 zenith_eveil : source_color = vec3(0.20, 0.14, 0.50);
uniform vec3 milieu_eveil : source_color = vec3(0.70, 0.44, 0.82);
uniform vec3 soleil_eveil : source_color = vec3(1.00, 0.62, 0.30);
uniform vec3 oppose_eveil : source_color = vec3(1.00, 0.60, 0.52);
uniform float teinte = 0.62;             // part du dégradé dans la couleur (le reste : le panorama, détails des nuages)
uniform float etoiles = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + 0.5 + rotation, acos(clamp(d.y, -1.0, 1.0)) / PI);
	// Sous l'horizon, on garde la dernière bande du ciel (la place cache presque tout).
	uv.y = min(uv.y, 0.497);
	vec3 h = texture(panorama, uv).rgb;
	float lum = dot(h, vec3(0.2126, 0.7152, 0.0722));
	// Le disque du panorama est remplacé par notre soleil (qui suit la vraie lumière).
	float l_plafond = mix(1.2, 3.5, eveil);
	h *= min(1.0, l_plafond / max(lum, 0.001));
	lum = min(lum, l_plafond);

	vec3 s = normalize(LIGHT0_DIRECTION);
	float vers_soleil = dot(d, s) * 0.5 + 0.5;
	float y = max(d.y, 0.0);
	// Horizon : or du côté du soleil, rose-violet à l'opposé.
	float cote = smoothstep(0.15, 1.0, vers_soleil);
	vec3 horizon = mix(mix(oppose_dort, soleil_dort, cote), mix(oppose_eveil, soleil_eveil, cote), eveil);
	vec3 milieu = mix(milieu_dort, milieu_eveil, eveil);
	vec3 zenith = mix(zenith_dort, zenith_eveil, eveil);
	vec3 degrade = mix(horizon, milieu, smoothstep(0.0, 0.22, y));
	degrade = mix(degrade, zenith, smoothstep(0.18, 0.85, y));

	// Étalonnage : la lumière du panorama (nuages, dégradés) colorée par notre dégradé.
	vec3 grise = vec3(lum);
	vec3 c = mix(h, grise * degrade * 2.2, teinte);
	c = mix(c, degrade * (0.55 + 0.45 * lum), 0.35);

	// Halo du soleil (large et doux) et disque.
	float cs = dot(d, s);
	float halo = pow(max(cs, 0.0), 8.0) * 0.6 + pow(max(cs, 0.0), 64.0) * 1.6;
	vec3 or_soleil = mix(vec3(0.75, 0.62, 0.62), vec3(1.0, 0.66, 0.30), eveil);
	c += or_soleil * halo * mix(0.25, 1.6, eveil) * LIGHT0_ENERGY;
	float disque = smoothstep(0.99955, 0.99985, cs);
	c += vec3(1.0, 0.85, 0.6) * disque * mix(3.0, 40.0, eveil) * LIGHT0_ENERGY;

	// Étoiles, seulement en haut du ciel et loin du soleil.
	if (!AT_CUBEMAP_PASS && etoiles > 0.0) {
		vec3 g = d * 220.0;
		vec3 id = floor(g);
		float e = hash(id);
		// (pas de TIME ici : il forcerait le recalcul des reflets du ciel à chaque image)
		float scint = 0.6 + 0.4 * sin(e * 40.0);
		float etoile = step(0.9965, e) * smoothstep(0.25, 0.7, d.y) * (1.0 - smoothstep(0.55, 0.9, vers_soleil));
		vec3 f = fract(g) - 0.5;
		etoile *= smoothstep(0.32, 0.0, length(f));
		c += vec3(1.0, 0.92, 0.85) * etoile * scint * etoiles * 1.6;
	}

	// Sous l'horizon : on assombrit doucement (reflets des sols et du marbre).
	c *= mix(0.55, 1.0, smoothstep(-0.25, 0.02, d.y));
	COLOR = c * exposition;
}
