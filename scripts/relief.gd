class_name Relief
## Le relief du royaume d'Aurélia, calculé par une formule.
##
## Le générateur de terrain (outils/generer_terrain.gd) s'en sert pour fabriquer la carte de hauteurs,
## et chaque lieu s'en sert pour poser ses objets au bon niveau, sans avoir besoin du terrain chargé
## (ce qui permet de construire une région en arrière-plan).
##
## Repères (en mètres) : la Cité est au centre, -Z = nord, -X = ouest. La carte de la fiche projet
## place la Forêt des Murmures à l'ouest et les Jardins du Crépuscule au nord-ouest.
##
## Le royaume est d'un seul tenant : trois régions (Cité, Forêt, Jardins) posées dans un même paysage.
## Entre elles, des vallées (la rivière sous le Pont des Arches, le ravin sous le Pont des Lucioles) et la
## falaise du plateau des Jardins. Tout autour, des collines boisées puis des montagnes ferment
## l'horizon ; une limite invisible, au pied des montagnes, garde le joueur dans la zone jouable.

const CITE_PLAT := 150.0                 # zone plate de la Cité (remparts à ±100 m, coins à 141 m)

# Pont des Arches (passage a) : de la Cité à la Forêt, au-dessus de la rivière.
const PONT_EST := Vector2(-125, -10)
const PONT_OUEST := Vector2(-292, -10)
const PONT_Y := 0.4                      # niveau du tablier

# Forêt des Murmures (chapitre 1).
const FORET := Vector2(-560, 20)         # le Chêne Ancien, au cœur de la forêt
const FORET_RAYON := 260.0
const MARE := Vector2(-478, -72)
const MARE_RAYON := 16.0
const RUISSEAU := [Vector2(-640, -228), Vector2(-622, -150), Vector2(-600, -60), Vector2(-604, 40),
		Vector2(-560, 120), Vector2(-490, 170), Vector2(-420, 230)]

# Jardins du Crépuscule (chapitre 5) : un plateau perché sur une falaise.
const JARDINS := Vector2(-380, -400)
const JARDINS_Y := 32.0
const JARDINS_RAYON := 150.0

# Escalier du Crépuscule (passage f) : de la Cité au bord du plateau des Jardins (dans l'axe de son centre).
const ESCALIER_BAS := Vector2(-110, -150)
const ESCALIER_HAUT := Vector2(-253.8, -283.2)

# Pont des Lucioles : de la Forêt (au sol) au bord du plateau des Jardins, 32 m plus haut.
const LUCIOLES_BAS := Vector2(-479.3, -168.4)
const LUCIOLES_HAUT := Vector2(-446.2, -245.6)
const LARGEUR_LUCIOLES := 6.0

# L'emprise des régions : centre, rayon moyen, irrégularité du bord, forme du bord.
const REGIONS := {
	"cite": {"centre": Vector2(0, 0), "rayon": 206.0, "bord": 7.0, "phase": 0.3},
	"foret": {"centre": FORET, "rayon": 298.0, "bord": 11.0, "phase": 1.7},
	"jardins": {"centre": JARDINS, "rayon": 184.0, "bord": 5.0, "phase": 4.1},
}
## La Forêt s'arrête à cette distance du centre des Jardins (le ravin au pied de la falaise).
const ECART_JARDINS := 207.0

## Limite de la zone jouable : à cette distance au-delà du bord des régions (et des passages).
const LIMITE := 46.0
## Hauteur des montagnes qui ferment l'horizon.
const MONTAGNES := 230.0

# Rivière qui sépare la Cité des régions de l'ouest.
const RIVIERE_FOND := -16.0
const RIVIERE_EAU := -14.5

# Routes de la Cité vers les passages.
const ROUTES := [
	[Vector2(-103, 13), Vector2(-112, 4), Vector2(-125, -10)],   # de la Porte de l'Ouest au pont
	[Vector2(-112, 4), Vector2(-118, -60), Vector2(-112, -120), Vector2(-110, -150)],
]

static var _collines: FastNoiseLite
static var _douce: FastNoiseLite
static var _cretes: FastNoiseLite


## À appeler une fois sur le fil principal avant toute construction en arrière-plan.
static func preparer() -> void:
	if _collines:
		return
	_collines = FastNoiseLite.new()
	_collines.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_collines.frequency = 0.0035
	_collines.fractal_octaves = 4
	_collines.seed = 1
	_douce = FastNoiseLite.new()
	_douce.frequency = 0.008
	_douce.fractal_octaves = 3
	_douce.seed = 7
	_cretes = FastNoiseLite.new()
	_cretes.frequency = 0.004
	_cretes.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_cretes.fractal_octaves = 5
	_cretes.seed = 3


static func hauteur(x: float, z: float) -> float:
	preparer()
	var p := Vector2(x, z)

	# Le paysage entre et autour des régions : collines douces, puis montagnes au-delà de la limite.
	var d := distance_hors_jeu(x, z)
	var colline := (_collines.get_noise_2d(x, z) * 0.5 + 0.5)
	var h := colline * 12.0 * smoothstep(0.0, LIMITE, d)
	if d > LIMITE * 0.6:
		var crete := clampf(_cretes.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
		h += MONTAGNES * smoothstep(LIMITE * 0.6, LIMITE + 260.0, d) * (0.45 + 0.55 * crete)

	# Cité : à plat autour de la ville, légèrement vallonnée vers le bord.
	var k := _poids("cite", p, 14.0)
	if k > 0.0:
		var hc := _douce.get_noise_2d(x, z) * 4.0 * smoothstep(CITE_PLAT, 200.0, p.length())
		hc = lerpf(0.0, hc, smoothstep(8.0, 35.0, distance_routes(x, z)))
		# Les cinq lieux et la promenade sont à plat ; le lac, l'étang, le ruisseau et la mare sont creusés.
		hc *= 1.0 - PlanLieux.poids_plat(p)
		h = lerpf(h, hc, k)
		if p.length() > 100.0:
			h = lerpf(h, PlanLieux.EAU_FOND, 1.0 - smoothstep(-4.0, 0.0, PlanLieux.distance_rive(p)))

	# Forêt : sous-bois presque plat, lit du ruisseau et mare, pied du Pont des Lucioles à niveau.
	k = _poids("foret", p, 14.0)
	if k > 0.0:
		var hf := _douce.get_noise_2d(x, z) * 3.0
		hf -= 1.3 * (1.0 - smoothstep(1.5, 4.5, _distance_polyligne(p, RUISSEAU)))
		hf -= 1.6 * (1.0 - smoothstep(MARE_RAYON - 4.0, MARE_RAYON + 3.0, p.distance_to(MARE)))
		var vers := (LUCIOLES_HAUT - LUCIOLES_BAS).normalized()
		var dl := _distance_segment(p, LUCIOLES_BAS - vers * 14.0, LUCIOLES_BAS + vers * 6.0)
		hf = lerpf(0.0, hf, smoothstep(5.0, 20.0, dl))
		h = lerpf(h, hf, k)

	# Jardins : plateau à 32 m, bordé d'une falaise (bord net, la roche apparaît sur la pente).
	k = _poids("jardins", p, 5.0, 9.0)
	if k > 0.0:
		h = lerpf(h, JARDINS_Y + _douce.get_noise_2d(x, z), k)

	# Têtes du Pont des Arches à niveau, puis la gorge de la rivière en dessous.
	var dp := _distance_segment(p, PONT_EST + Vector2(25, 0), PONT_OUEST - Vector2(25, 0))
	h = lerpf(0.0, h, smoothstep(8.0, 35.0, dp))
	var gorge := 1.0 - smoothstep(12.0, 55.0, absf(x - riviere_x(z)))
	if gorge > 0.0:
		h = lerpf(h, RIVIERE_FOND, gorge * (1.0 - _poids("jardins", p, 5.0, 9.0)))

	# Sous l'Escalier du Crépuscule et le Pont des Lucioles : le sol reste sous le tablier.
	h = minf(h, _plafond(p, ESCALIER_BAS, ESCALIER_HAUT, 6.0, 12.0))
	h = minf(h, _plafond(p, LUCIOLES_BAS, LUCIOLES_HAUT, 0.0, 6.0))
	return h


## Poids (0 à 1) de la région `nom` au point p : 1 à l'intérieur, 0 au-delà de `fondu` m hors du bord.
static func _poids(nom: String, p: Vector2, fondu: float, dedans := -1.0) -> float:
	var e := exces(nom, p)
	return 1.0 - smoothstep(-(fondu if dedans < 0.0 else dedans), fondu, e)


## Hauteur maximale du sol sous une rampe qui monte de 0 (en a) à JARDINS_Y (en b), `debut` et `fin`
## mètres plats à ses deux bouts.
static func _plafond(p: Vector2, a: Vector2, b: Vector2, debut: float, fin: float) -> float:
	var e := _projection(p, a, b)
	if e.x < -0.05 or e.x > 1.05 or e.y > 40.0:
		return INF
	var L := a.distance_to(b)
	var y := JARDINS_Y * clampf((e.x * L - debut) / (L - debut - fin), 0.0, 1.0)
	return y - 2.5 + smoothstep(7.0, 30.0, e.y) * 400.0


# ---------------------------------------------------------------- régions et limite

## Rayon du bord de la région `nom` dans la direction `angle` (radians, atan2(z, x) depuis son centre).
## Le bord ondule doucement ; au départ des passages, il est calé pour que le passage arrive au bord.
static func rayon_region(nom: String, angle: float) -> float:
	var donnees: Dictionary = REGIONS[nom]
	var ph: float = donnees["phase"]
	var r: float = donnees["rayon"] + donnees["bord"] * (0.55 * sin(3.0 * angle + ph) + 0.3 * sin(7.0 * angle + ph * 2.3)
			+ 0.15 * sin(13.0 * angle + ph * 4.1))
	var centre: Vector2 = donnees["centre"]
	match nom:
		"jardins":
			r = _encoche(r, angle, centre, ESCALIER_HAUT, 175.0)
			r = _encoche(r, angle, centre, LUCIOLES_HAUT, 171.0)
		"foret":
			# Côté Jardins, la forêt s'arrête au cercle ECART_JARDINS autour du centre des Jardins.
			var d := Vector2(cos(angle), sin(angle))
			var o := centre - JARDINS
			var b := o.dot(d)
			var disc := b * b - (o.length_squared() - ECART_JARDINS * ECART_JARDINS)
			if disc > 0.0:
				var t := -b - sqrt(disc)
				if t > 0.0:
					r = minf(r, t)
	return r


## Le bord prend exactement le rayon `voulu` dans la direction du point `p` (et se raccorde doucement).
static func _encoche(r: float, angle: float, centre: Vector2, p: Vector2, voulu: float) -> float:
	var a := (p - centre).angle()
	var k := 1.0 - smoothstep(0.05, 0.16, absf(angle_difference(angle, a)))
	return lerpf(r, voulu, k)


## Distance (m) de p au bord de la région `nom` : négative à l'intérieur.
static func exces(nom: String, p: Vector2) -> float:
	var c: Vector2 = REGIONS[nom]["centre"]
	var d := p.distance_to(c)
	if d > REGIONS[nom]["rayon"] + REGIONS[nom]["bord"] + 400.0:
		return d - REGIONS[nom]["rayon"]
	return d - rayon_region(nom, (p - c).angle())


## Nom de la région sous (x, z), ou "" entre les régions. `marge` > 0 : à au moins `marge` m du bord.
static func region(x: float, z: float, marge := 0.0) -> String:
	var p := Vector2(x, z)
	for nom: String in REGIONS:
		if exces(nom, p) < -marge:
			return nom
	return ""


static func dans_region(x: float, z: float, marge := 0.0) -> bool:
	return region(x, z, marge) != ""


## Distance de (x, z) à la zone jouable (régions et passages) : 0 ou moins à l'intérieur.
static func distance_hors_jeu(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d := distance_ponts(x, z) - 12.0
	for nom: String in REGIONS:
		d = minf(d, exces(nom, p))
	return d


## Distance de (x, z) à l'axe d'un des ponts (Pont des Arches, Escalier, Pont des Lucioles).
static func distance_ponts(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return minf(minf(_distance_segment(p, PONT_EST, PONT_OUEST), _distance_segment(p, ESCALIER_BAS, ESCALIER_HAUT)),
			_distance_segment(p, LUCIOLES_BAS, LUCIOLES_HAUT))


## Contour d'une région : `n` points de son bord (en tournant), à `retrait` m à l'intérieur.
static func contour_region(nom: String, n: int, retrait := 0.0) -> PackedVector2Array:
	var c: Vector2 = REGIONS[nom]["centre"]
	var points := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		points.append(c + Vector2(cos(a), sin(a)) * (rayon_region(nom, a) - retrait))
	return points

## Position (x) du milieu de la rivière à la hauteur z : elle serpente du nord au sud.
static func riviere_x(z: float) -> float:
	return -205.0 + 22.0 * sin(z / 95.0) + 8.0 * sin(z / 37.0)


static func distance_routes(x: float, z: float) -> float:
	var d := INF
	for route in ROUTES:
		d = minf(d, _distance_polyligne(Vector2(x, z), route))
	return d


## Vrai si un arbre « de décor » ne doit pas pousser là (lieux construits, rivière, routes, passages).
static func zone_reservee(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if p.length() < 140.0 or (absf(x) < 115.0 and absf(z) < 115.0):   # la Cité et ses remparts
		return true
	if p.distance_to(FORET) < FORET_RAYON + 30.0 or p.distance_to(JARDINS) < JARDINS_RAYON + 100.0:
		return true
	if absf(x - riviere_x(z)) < 60.0 or distance_routes(x, z) < 12.0:
		return true
	if _distance_segment(p, PONT_EST, PONT_OUEST) < 20.0:
		return true
	var proj := _projection(p, ESCALIER_BAS, ESCALIER_HAUT)
	return proj.y < 25.0 and proj.x > -0.05 and proj.x < 1.05


static func _distance_polyligne(p: Vector2, points: Array) -> float:
	var d := INF
	for i in points.size() - 1:
		d = minf(d, _distance_segment(p, points[i], points[i + 1]))
	return d


static func _distance_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## (t, distance) : position relative le long de [a, b] (0 en a, 1 en b, non bornée) et écart à la droite.
static func _projection(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var t := (p - a).dot(ab) / ab.length_squared()
	return Vector2(t, p.distance_to(a + ab * t))
