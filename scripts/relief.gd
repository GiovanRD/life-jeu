class_name Relief
## Le relief du royaume d'Aurélia, calculé par une formule.
##
## Le générateur de terrain (outils/generer_terrain.gd) s'en sert pour fabriquer la carte de hauteurs,
## et chaque lieu s'en sert pour poser ses objets au bon niveau, sans avoir besoin du terrain chargé
## (ce qui permet de construire une région en arrière-plan).
##
## Repères (en mètres) : la Cité est au centre, -Z = nord, -X = ouest. La carte de la fiche projet
## place la Forêt des Murmures à l'ouest et les Jardins du Crépuscule au nord-ouest.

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
const RUISSEAU := [Vector2(-660, -250), Vector2(-622, -150), Vector2(-600, -60), Vector2(-604, 40),
		Vector2(-560, 120), Vector2(-490, 170), Vector2(-420, 230)]

# Jardins du Crépuscule (chapitre 5) : un plateau surélevé.
const JARDINS := Vector2(-380, -400)
const JARDINS_Y := 32.0
const JARDINS_RAYON := 150.0

# Escalier du Crépuscule (passage f) : de la Cité au bord du plateau des Jardins.
const ESCALIER_BAS := Vector2(-110, -150)
const ESCALIER_HAUT := Vector2(-277.3, -304.9)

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
	# Collines (±60 m), aplanies autour de la Cité.
	var h := _collines.get_noise_2d(x + 1024.0, z + 1024.0) * 60.0
	h *= smoothstep(CITE_PLAT, CITE_PLAT * 4.0, p.length())

	# Sous-bois presque plat dans la forêt.
	var k := 1.0 - smoothstep(FORET_RAYON, FORET_RAYON + 120.0, p.distance_to(FORET))
	if k > 0.0:
		h = lerpf(h, _douce.get_noise_2d(x, z) * 3.0, k)

	# Plateau des Jardins.
	k = 1.0 - smoothstep(JARDINS_RAYON, JARDINS_RAYON + 90.0, p.distance_to(JARDINS))
	if k > 0.0:
		h = lerpf(h, JARDINS_Y + _douce.get_noise_2d(x, z), k)

	# Routes et têtes du pont, à niveau.
	var d := distance_routes(x, z)
	d = minf(d, _distance_segment(p, PONT_EST + Vector2(25, 0), PONT_OUEST - Vector2(25, 0)))
	h = lerpf(0.0, h, smoothstep(8.0, 35.0, d))

	# Lit du ruisseau et mare de la forêt.
	if p.distance_to(FORET) < FORET_RAYON + 60.0:
		h -= 1.3 * (1.0 - smoothstep(1.5, 4.5, _distance_polyligne(p, RUISSEAU)))
		h -= 1.6 * (1.0 - smoothstep(MARE_RAYON - 4.0, MARE_RAYON + 3.0, p.distance_to(MARE)))

	# Sous l'escalier de lumière : le terrain reste sous les marches.
	var proj := _projection(p, ESCALIER_BAS, ESCALIER_HAUT)
	if proj.y < 40.0 and proj.x > 0.0 and proj.x < 1.0:
		var w := smoothstep(0.0, 0.08, proj.x) * (1.0 - smoothstep(0.82, 0.95, proj.x))
		var plafond := proj.x * JARDINS_Y - 5.0 * w + (1.0 - w) * 500.0 + smoothstep(10.0, 35.0, proj.y) * 500.0
		h = minf(h, plafond)

	# Gorge de la rivière.
	var gorge := 1.0 - smoothstep(12.0, 55.0, absf(x - riviere_x(z)))
	if gorge > 0.0:
		h = lerpf(h, RIVIERE_FOND, gorge)
	return h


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
