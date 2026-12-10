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
## Le royaume est un archipel d'îles flottantes dans le ciel : une île par lieu (Cité, Forêt, Jardins),
## reliées par des ponts. Hors des îles, il n'y a pas de sol (trous dans le terrain).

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

# Jardins du Crépuscule (chapitre 5) : un plateau surélevé.
const JARDINS := Vector2(-380, -400)
const JARDINS_Y := 32.0
const JARDINS_RAYON := 150.0

# Escalier du Crépuscule (passage f) : de la Cité au bord de l'île des Jardins (dans l'axe de son centre).
const ESCALIER_BAS := Vector2(-110, -150)
const ESCALIER_HAUT := Vector2(-253.8, -283.2)

# Pont des Lucioles : de la Forêt (au sol) au bord de l'île des Jardins, 32 m plus haut.
const LUCIOLES_BAS := Vector2(-479.3, -168.4)
const LUCIOLES_HAUT := Vector2(-446.2, -245.6)
const LARGEUR_LUCIOLES := 6.0

# Les îles : centre, rayon moyen, irrégularité du bord, profondeur du dessous (pointe), forme du bord.
const ILES := {
	"cite": {"centre": Vector2(0, 0), "rayon": 206.0, "bord": 7.0, "profondeur": 125.0, "phase": 0.3},
	"foret": {"centre": FORET, "rayon": 298.0, "bord": 11.0, "profondeur": 170.0, "phase": 1.7},
	"jardins": {"centre": JARDINS, "rayon": 184.0, "bord": 5.0, "profondeur": 115.0, "phase": 4.1},
}
## La Forêt s'arrête à cette distance du centre des Jardins (un vide sépare les deux îles).
const ECART_JARDINS := 207.0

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


## À appeler une fois sur le fil principal avant toute construction en arrière-plan.
static func preparer() -> void:
	if _collines:
		return
	_collines = FastNoiseLite.new()
	_collines.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_collines.frequency = 0.0012
	_collines.fractal_octaves = 5
	_collines.seed = 1
	_douce = FastNoiseLite.new()
	_douce.frequency = 0.008
	_douce.fractal_octaves = 3
	_douce.seed = 7


static func hauteur(x: float, z: float) -> float:
	preparer()
	var p := Vector2(x, z)
	var nom := ile(x, z, -4.0)   # un peu au-delà du bord, pour que le bord du terrain soit régulier

	# Jardins : toute l'île est un plateau à 32 m.
	if nom == "jardins":
		return JARDINS_Y + _douce.get_noise_2d(x, z)

	var h := 0.0
	if nom == "foret":
		# Sous-bois presque plat, lit du ruisseau et mare.
		h = _douce.get_noise_2d(x, z) * 3.0
		h -= 1.3 * (1.0 - smoothstep(1.5, 4.5, _distance_polyligne(p, RUISSEAU)))
		h -= 1.6 * (1.0 - smoothstep(MARE_RAYON - 4.0, MARE_RAYON + 3.0, p.distance_to(MARE)))
		# Pied du Pont des Lucioles, à niveau.
		var vers := (LUCIOLES_HAUT - LUCIOLES_BAS).normalized()
		var dl := _distance_segment(p, LUCIOLES_BAS - vers * 14.0, LUCIOLES_BAS + vers * 60.0)
		h = lerpf(0.0, h, smoothstep(5.0, 20.0, dl))
	else:
		# Cité (et vide alentour) : collines (±60 m), aplanies autour de la Cité.
		h = _collines.get_noise_2d(x + 1024.0, z + 1024.0) * 60.0
		h *= smoothstep(CITE_PLAT, CITE_PLAT * 4.0, p.length())
		h = lerpf(0.0, h, smoothstep(8.0, 35.0, distance_routes(x, z)))

	# Têtes du Pont des Arches, à niveau.
	var d := _distance_segment(p, PONT_EST + Vector2(25, 0), PONT_OUEST - Vector2(25, 0))
	return lerpf(0.0, h, smoothstep(8.0, 35.0, d))


# ---------------------------------------------------------------- îles flottantes

## Rayon du bord de l'île `nom` dans la direction `angle` (radians, atan2(z, x) depuis son centre).
## Le bord ondule doucement ; au départ des ponts, il est calé pour que le pont arrive juste au bord.
static func rayon_ile(nom: String, angle: float) -> float:
	var donnees: Dictionary = ILES[nom]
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


## Nom de l'île sous (x, z), ou "" au-dessus du vide. `marge` > 0 : à au moins `marge` m du bord.
static func ile(x: float, z: float, marge := 0.0) -> String:
	var p := Vector2(x, z)
	for nom: String in ILES:
		var c: Vector2 = ILES[nom]["centre"]
		var d := p.distance_to(c)
		if d > ILES[nom]["rayon"] + ILES[nom]["bord"] - marge + 1.0:
			continue
		if d < rayon_ile(nom, (p - c).angle()) - marge:
			return nom
	return ""


static func sur_ile(x: float, z: float, marge := 0.0) -> bool:
	return ile(x, z, marge) != ""


## Distance de (x, z) à l'axe d'un des ponts (Pont des Arches, Escalier, Pont des Lucioles).
static func distance_ponts(x: float, z: float) -> float:
	var p := Vector2(x, z)
	return minf(minf(_distance_segment(p, PONT_EST, PONT_OUEST), _distance_segment(p, ESCALIER_BAS, ESCALIER_HAUT)),
			_distance_segment(p, LUCIOLES_BAS, LUCIOLES_HAUT))


## Hauteur (approchée, à ±2 m) du tablier du pont qui passe au-dessus de (x, z), ou NAN s'il n'y en a pas.
static func hauteur_pont(x: float, z: float, demi_largeur := 4.0) -> float:
	var p := Vector2(x, z)
	if _distance_segment(p, PONT_EST, PONT_OUEST) < demi_largeur:
		return PONT_Y
	var e := _projection(p, ESCALIER_BAS, ESCALIER_HAUT)
	if e.y < demi_largeur and e.x > -0.02 and e.x < 1.02:
		var L := ESCALIER_BAS.distance_to(ESCALIER_HAUT)
		return JARDINS_Y * clampf((e.x * L - 6.0) / (L - 12.0), 0.0, 1.0)
	var l := _projection(p, LUCIOLES_BAS, LUCIOLES_HAUT)
	if l.y < demi_largeur and l.x > -0.02 and l.x < 1.02:
		var L := LUCIOLES_BAS.distance_to(LUCIOLES_HAUT)
		return JARDINS_Y * clampf(l.x * L / (L - 6.0), 0.0, 1.0)
	return NAN


## Contour d'une île : `n` points de son bord (en tournant), à `retrait` m à l'intérieur.
static func contour_ile(nom: String, n: int, retrait := 0.0) -> PackedVector2Array:
	var c: Vector2 = ILES[nom]["centre"]
	var points := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		points.append(c + Vector2(cos(a), sin(a)) * (rayon_ile(nom, a) - retrait))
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
