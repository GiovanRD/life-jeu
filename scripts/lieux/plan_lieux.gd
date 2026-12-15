class_name PlanLieux
## Le plan des cinq lieux autour de la Cité et de la promenade qui les relie (mètres, -Z = nord).
## Le relief, la peinture du sol, la campagne, la carte et les lieux eux-mêmes lisent ce plan :
## c'est lui qui garde la carte cohérente. On sort de la Cité par la Porte de l'Est.
##
##   NORD-EST  Jardin des Glycines (138,-104) : son ruisseau descend vers le lac
##   EST       Lac des Papillons   (156,-22)  : au sud, la Grande Roue s'y reflète
##   EST       Grande Roue         (146, 64)
##   SUD-EST   Sentier des Gardiens (58,150)  : la forêt, qui mène à…
##   SUD       Bibliothèque des Souvenirs (-42,158), puis retour par la Porte de l'Ouest
##   NORD      Casino LIFE (20,-157), derrière la cathédrale-papillon, ouvert sur la Promenade du Nord

const LIEUX := {
	"jardin": {"nom": "Jardin des Glycines", "centre": Vector2(138, -104), "rayon": 36.0, "plat": 36.0},
	"lac": {"nom": "Lac des Papillons", "centre": Vector2(156, -22), "rayon": 44.0, "plat": 44.0},
	"roue": {"nom": "Grande Roue", "centre": Vector2(146, 64), "rayon": 36.0, "plat": 36.0},
	"gardiens": {"nom": "Sentier des Gardiens", "centre": Vector2(58, 150), "rayon": 46.0, "plat": 30.0},
	"bibliotheque": {"nom": "Bibliothèque des Souvenirs", "centre": Vector2(-42, 154), "rayon": 32.0, "plat": 28.0},
	"casino": {"nom": "Casino LIFE", "centre": Vector2(20, -157), "rayon": 29.0, "plat": 30.0},
}

## Niveau de l'eau (lac, ruisseau, étang, mare) : la berge est à 0, le fond à EAU_FOND (on a pied partout).
const EAU := -0.5
const EAU_FOND := -1.5
const LAC := Vector2(156, -22)
const LAC_RAYON := 33.0
const ILE := Vector2(162, -26)            # île du papillon géant
const ILE_RAYON := 8.5
const ETANG := Vector2(142, -106)         # étang du Jardin des Glycines
const ETANG_RAYON := 12.0
const RUISSEAU := [Vector2(142, -106), Vector2(151, -88), Vector2(154, -70), Vector2(156, -50)]
const RUISSEAU_DEMI := 3.2
const MARE := Vector2(82, 152)            # mare de la cascade, sur le Sentier des Gardiens
const MARE_RAYON := 6.0

const LARGEUR_PROMENADE := 5.0
const PORTE_EST := Vector2(100, 13)
## La promenade fait le tour de la Cité : [nom, matériau, points].
const PROMENADE := [
	["Promenade du Lac", "dalles_claires", [Vector2(103, 13), Vector2(111, 12), Vector2(112, -8), Vector2(112, -34), Vector2(112, -60),
			Vector2(114, -78), Vector2(116, -96), Vector2(110, -114), Vector2(94, -126)]],
	["Promenade du Nord", "dalles_claires", [Vector2(94, -126), Vector2(60, -124), Vector2(20, -126), Vector2(-20, -124), Vector2(-60, -126),
			Vector2(-92, -127), Vector2(-107, -121), Vector2(-113, -107)]],     # rejoint la route de la Porte de l'Ouest
	["Allée de la Roue", "dalles_claires", [Vector2(111, 12), Vector2(112, 32), Vector2(113, 54), Vector2(113, 78), Vector2(109, 98), Vector2(101, 114)]],
	["Sentier des Gardiens", "terre", [Vector2(101, 114), Vector2(92, 128), Vector2(76, 136), Vector2(58, 138), Vector2(40, 144), Vector2(22, 144),
			Vector2(4, 138), Vector2(-16, 134)]],
	["Allée des Souvenirs", "dalles_claires", [Vector2(-16, 134), Vector2(-42, 132), Vector2(-70, 126), Vector2(-99, 117), Vector2(-116, 96), Vector2(-116, 54),     # au large de la tour
			Vector2(-112, 13)]],
]


static func centre(id: String) -> Vector2:
	return LIEUX[id]["centre"]


## Rayon du lac dans la direction `angle` : une rive qui ondule.
static func rayon_lac(angle: float) -> float:
	return LAC_RAYON * (1.0 + 0.055 * sin(3.0 * angle + 1.0) + 0.03 * sin(5.0 * angle + 2.2))


## Distance de p à la rive la plus proche : négative dans l'eau (l'île compte comme terre).
static func distance_rive(p: Vector2) -> float:
	var lac := p - LAC
	var d := maxf(lac.length() - rayon_lac(lac.angle()), ILE_RAYON - p.distance_to(ILE))
	var e := p - ETANG
	d = minf(d, e.length() - ETANG_RAYON * (1.0 + 0.08 * sin(3.0 * e.angle() + 0.6)))
	for i in RUISSEAU.size() - 1:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, RUISSEAU[i], RUISSEAU[i + 1])) - RUISSEAU_DEMI)
	return minf(d, p.distance_to(MARE) - MARE_RAYON)


static func distance_promenade(p: Vector2) -> float:
	var d := INF
	for troncon: Array in PROMENADE:
		var points: Array = troncon[2]
		for i in points.size() - 1:
			d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, points[i], points[i + 1])))
	return d


## 1 là où le sol doit être à plat (lieux, promenade), 0 ailleurs.
static func poids_plat(p: Vector2) -> float:
	if p.length() < 100.0 or p.length() > 240.0:
		return 0.0
	var k := 1.0 - smoothstep(4.0, 18.0, distance_promenade(p))
	for id: String in LIEUX:
		k = maxf(k, 1.0 - smoothstep(LIEUX[id]["plat"], LIEUX[id]["plat"] + 14.0, p.distance_to(LIEUX[id]["centre"])))
	return k


## Lieu sous p ("" s'il n'y en a pas).
static func lieu(p: Vector2, marge := 0.0) -> String:
	for id: String in LIEUX:
		if p.distance_to(LIEUX[id]["centre"]) < LIEUX[id]["rayon"] + marge:
			return id
	return ""


## Vrai si la campagne ne doit rien faire pousser en p.
static func occupe(p: Vector2, marge := 0.0) -> bool:
	return lieu(p, marge) != "" or distance_promenade(p) < 6.0 + marge or distance_rive(p) < 3.0 + marge


## Vrai dans le bois du sud (sol de feuilles, arbres) : Sentier des Gardiens et Bibliothèque.
static func dans_bois(p: Vector2) -> bool:
	return lieu(p, 8.0) in ["gardiens", "bibliotheque"] or (p.y > 118.0 and p.x > -80.0 and p.x < 106.0)


## Heure commune à tous les joueurs (secondes) : ce qui bouge tout seul (roue, barques) s'en sert
## pour être au même endroit chez chacun, sans message réseau.
static func horloge() -> float:
	return fmod(Time.get_unix_time_from_system(), 86400.0)
