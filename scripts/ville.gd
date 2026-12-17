class_name Ville
extends Batisseur
## La Cité de la Chrysalide autour de la Grande Place : un plan de ville lisible.
##
##   · La Grande Place au centre (voir GrandePlace), le monument au nord (-Z).
##   · Des rues pavées bordées de maisons dont la façade donne toujours sur la rue, séparées par des
##     ruelles et de petits jardins où l'on peut se glisser.
##   · Un boulevard fait le tour de la ville, à l'intérieur des remparts.
##   · La Rue de la Porte part du flanc ouest de la place, passe sous le viaduc et mène à la Porte de
##     l'Ouest : c'est la sortie de la ville. Juste après, la route et ses panneaux mènent au
##     Pont des Arches (Forêt des Murmures) et à l'Escalier du Crépuscule (Jardins du Crépuscule).
##   · Au bout de la Grande-Rue, le Grand Hall ; au nord-est, la Tour de la Lune ;
##     au nord-ouest, le Jardin des Cerisiers.
##
## Le plan (rues, maisons, lieux) est aussi lu par la carte du jeu.

const REMPART := 100.0               # demi-côté de l'enceinte (axe du mur)
const EPAISSEUR_MUR := 2.6
const HAUTEUR_MUR := 9.0
const PORTE := Vector2(-100, 13)     # Porte de l'Ouest, sortie vers les autres régions
const PORTE_EST := PlanLieux.PORTE_EST   # Porte de l'Est, vers le lac, la Grande Roue et les jardins
const LARGEUR_PORTE := 8.0

## [nom, début, fin, largeur]
const RUES := [
	["Grande-Rue", Vector2(0, 34), Vector2(0, 70), 8.0],
	["Rue de la Porte", Vector2(-34, 13), Vector2(-102, 13), 7.0],
	["Rue des Lanternes", Vector2(34, 13), Vector2(102, 13), 7.0],
	["Rue des Glycines", Vector2(-84, 42), Vector2(84, 42), 7.0],
	["Boulevard du Sud", Vector2(-84, 66), Vector2(84, 66), 8.0],
	["Boulevard de l'Ouest", Vector2(-80, 70), Vector2(-80, -94), 8.0],
	["Boulevard de l'Est", Vector2(80, 70), Vector2(80, -94), 8.0],
	["Boulevard du Nord", Vector2(-84, -90), Vector2(84, -90), 8.0],
]

## Lieux remarquables (pour la carte) : [nom, position]
const LIEUX := [
	["Grande Place", Vector2(0, 0)],
	["Monument aux Ailes", Vector2(0, -60)],
	["Grand Hall", Vector2(0, 85)],
	["Tour de la Lune", Vector2(61, -62)],
	["Jardin des Cerisiers", Vector2(-60, -64)],
	["Porte de l'Ouest", PORTE],
	["Porte de l'Est", PORTE_EST],
]

const GRAND_HALL := Vector3(0, 0, 85)
const TOUR := Vector3(61, 0, -62)
const JARDIN := Rect2(-76, -86, 32, 44)

const MAISONS := ["res://modeles/ville/atelier.glb", "res://modeles/ville/pavillon_b.glb"]
const MAISONS_LOIN := ["res://modeles/ville/atelier_loin.glb", "res://modeles/ville/pavillon_b_loin.res"]
const DISTANCE_LOIN := 110.0
const TEINTES := [Color(1, 1, 1), Color(1.0, 0.92, 0.97), Color(0.92, 0.95, 1.06), Color(1.06, 1.0, 0.9), Color(0.97, 0.9, 1.05)]

## Rectangles occupés par les maisons (x, z, largeur, profondeur), rempli à la construction : lu par la carte.
static var plan_maisons: Array[Rect2] = []

var _kit: MaisonKit
var _interdits: Array[Rect2] = []
var _maisons_faites: Array[Rect2] = []


func construire() -> void:
	_preparer(1789)
	decoupe = 50.0
	_m["etendard"] = _pierre(Color("6b3c9e"), 0.9, 0.3, 1.0) if etape >= 2 else _gris
	_m["pelouse"] = _pierre(Color("5d8a4a"), 0.95, 0.6, 1.0) if etape >= 2 else _gris
	_preparer_interdits()
	_rues()
	_remparts()
	_porte("Porte de l'Ouest", PORTE, -1.0)
	_porte("Porte de l'Est", PORTE_EST, 1.0)
	_grand_hall()
	_tour_de_la_lune()
	_jardin_des_cerisiers()
	if MaisonKit.kit_present():
		_kit = MaisonKit.new(self)
	_quartiers()
	if _kit:
		_kit.terminer()
	_ornements_cite()
	_terminer()
	sans_ombres(self)   # la Cité est surtout cachée par les viaducs : ses ombres ne se voient pas
	Portee.automatique(self)


# ---------------------------------------------------------------- plan

func _preparer_interdits() -> void:
	_interdits = [
		Rect2(-45, -79, 90, 116),        # Grande Place, terrasse, viaducs, belvédères
		Rect2(-74, -41, 30, 43),         # falaises et cascades
		Rect2(44, -41, 30, 43),
		Rect2(-19, 72, 38, 26),          # Grand Hall
		Rect2(50, -73, 22, 22),          # Tour de la Lune
		JARDIN.grow(1.0),                # Jardin des Cerisiers
		Rect2(-100, 1, 16, 24),          # abords des portes
		Rect2(84, 1, 16, 24),
	]
	for r in RUES:
		_interdits.append(_rect_rue(r).grow(0.8))


static func _rect_rue(r: Array) -> Rect2:
	var a: Vector2 = r[1]
	var b: Vector2 = r[2]
	var l: float = r[3]
	var mini := Vector2(minf(a.x, b.x), minf(a.y, b.y))
	var maxi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y))
	return Rect2(mini, maxi - mini).grow(l * 0.5)


func _libre(r: Rect2) -> bool:
	if not Rect2(-REMPART + 3.0, -REMPART + 3.0, 2.0 * REMPART - 6.0, 2.0 * REMPART - 6.0).encloses(r):
		return false
	for i in _interdits:
		if i.intersects(r):
			return false
	for m in _maisons_faites:
		if m.grow(0.8).intersects(r):
			return false
	return true


# ---------------------------------------------------------------- rues

func _rues() -> void:
	for r in RUES:
		var a: Vector2 = r[1]
		var b: Vector2 = r[2]
		var largeur: float = r[3]
		var d := b - a
		var u := d.normalized()
		var n := Vector2(-u.y, u.x)
		var longueur := d.length()
		# Pavés par tronçons de ~20 m (sur mobile, chaque objet ne reçoit que quelques lumières).
		var nb := maxi(1, ceili(longueur / 20.0))
		for k in nb:
			var c := a + d * ((k + 0.5) / nb)
			var taille := Vector3(absf(u.x) * longueur / nb + absf(u.y) * largeur, 0.3, absf(u.y) * longueur / nb + absf(u.x) * largeur)
			_objet(_boite_unite, "paves", _t(Vector3(c.x, -0.1, c.y), taille))
			# Bordures de trottoir.
			for s: float in [-1.0, 1.0]:
				var bord := c + n * s * (largeur * 0.5 + 0.15)
				var tb := Vector3(absf(u.x) * longueur / nb + absf(u.y) * 0.3, 0.16, absf(u.y) * longueur / nb + absf(u.x) * 0.3)
				_bloc(tb, Vector3(bord.x, 0.08, bord.y), "pierre", false)
		# Lanternes en quinconce, une sur deux allumée.
		var nl := int(longueur / 17.0)
		for k in nl:
			var s := 1.0 if k % 2 == 0 else -1.0
			var p := a + d * ((k + 0.5) / nl) + n * s * (largeur * 0.5 + 0.55)
			if _hors_place(p):
				_lanterne(Vector3(p.x, 0, p.y))
				if k % 2 == 0:
					_lumiere(Vector3(p.x, 3.95, p.y), Color("ffbf6a"), 1.4, 13.0)


func _hors_place(p: Vector2) -> bool:
	return not Rect2(-44, -80, 88, 117).has_point(p)


# ---------------------------------------------------------------- remparts et porte

func _remparts() -> void:
	var m := REMPART
	var cotes := [
		[Vector2(-m, -m), Vector2(m, -m)],
		[Vector2(m, -m), Vector2(m, PORTE_EST.y - LARGEUR_PORTE * 0.5 - 4.0)],
		[Vector2(m, PORTE_EST.y + LARGEUR_PORTE * 0.5 + 4.0), Vector2(m, m)],
		[Vector2(m, m), Vector2(-m, m)],
		[Vector2(-m, m), Vector2(-m, PORTE.y + LARGEUR_PORTE * 0.5 + 4.0)],
		[Vector2(-m, PORTE.y - LARGEUR_PORTE * 0.5 - 4.0), Vector2(-m, -m)],
	]
	var creneau := BoxMesh.new()
	creneau.size = Vector3(1.3, 1.5, EPAISSEUR_MUR + 0.2)
	for c in cotes:
		var a: Vector2 = c[0]
		var b: Vector2 = c[1]
		var d := b - a
		var base := Basis.looking_at(Vector3(d.x, 0, d.y).normalized(), Vector3.UP)
		var milieu := (a + b) * 0.5
		_bloc(Vector3(EPAISSEUR_MUR, HAUTEUR_MUR, d.length()), Vector3(milieu.x, HAUTEUR_MUR * 0.5, milieu.y), "pierre", true, base)
		# Ce que le rempart cache n'est pas dessiné : la ville vue des lieux, et les lieux vus de la ville.
		_occulteur(Vector3(EPAISSEUR_MUR * 0.5, HAUTEUR_MUR - 0.3, d.length() - 0.5), Transform3D(base, Vector3(milieu.x, HAUTEUR_MUR * 0.5 - 0.15, milieu.y)))
		_bloc(Vector3(EPAISSEUR_MUR + 0.6, 0.5, d.length()), Vector3(milieu.x, HAUTEUR_MUR, milieu.y), "marbre", false, base)
		var n := int(d.length() / 2.6)
		for k in n:
			var p := a + d * ((k + 0.5) / n)
			_lot(creneau, "pierre", Transform3D(base * _ry(PI * 0.5), Vector3(p.x, HAUTEUR_MUR + 1.0, p.y)))
		# Étendards violets côté ville.
		var interieur := Vector2(-d.y, d.x).normalized()
		if interieur.dot(-milieu) < 0.0:
			interieur = -interieur
		var ne := int(d.length() / 40.0)
		for k in ne:
			var p := a + d * ((k + 0.5) / ne)
			var q := p + interieur * (EPAISSEUR_MUR * 0.5 + 0.06)
			_bloc(Vector3(0.06, 4.0, 1.6), Vector3(q.x, HAUTEUR_MUR - 2.6, q.y), "etendard", false, base)
			_bloc(Vector3(0.12, 0.12, 1.7), Vector3(q.x, HAUTEUR_MUR - 0.55, q.y), "or", false, base)
	# Tours rondes aux angles et au milieu des côtés nord et sud (à l'ouest et à l'est, ce sont les portes).
	for p in [Vector2(-m, -m), Vector2(m, -m), Vector2(m, m), Vector2(-m, m), Vector2(0, -m), Vector2(0, m)]:
		_tour_ronde(Vector3(p.x, 0, p.y), 4.6, HAUTEUR_MUR + 5.0)


func _tour_ronde(pied: Vector3, rayon: float, hauteur: float) -> void:
	_objet(_cylindre(rayon, rayon * 1.08, hauteur, 20), "pierre", Transform3D(Basis(), pied + Vector3(0, hauteur * 0.5, 0)))
	_objet(_cylindre(rayon + 0.5, rayon + 0.5, 0.6, 20), "marbre", Transform3D(Basis(), pied + Vector3(0, hauteur + 0.3, 0)))
	_cone(Vector3(rayon * 2.4, rayon * 1.9, rayon * 2.4), pied + Vector3(0, hauteur + 0.6 + rayon * 0.95, 0), "toit")
	_boule(Vector3.ONE * 0.6, pied + Vector3(0, hauteur + 0.7 + rayon * 1.9, 0), "or")
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var p := pied + Vector3(cos(a) * (rayon + 0.02), hauteur * 0.62, sin(a) * (rayon + 0.02))
		_bloc(Vector3(0.7, 1.4, 0.1), p, "fenetre", false, _ry(-a + PI * 0.5))
	var forme := CylinderShape3D.new()
	forme.radius = rayon
	forme.height = hauteur
	_solide(forme, Transform3D(Basis(), pied + Vector3(0, hauteur * 0.5, 0)))


## Une porte de la Cité. `dehors` : -1 si l'extérieur est vers l'ouest, 1 vers l'est.
func _porte(nom: String, ou: Vector2, dehors: float) -> void:
	var x := ou.x
	var z := ou.y
	var demi := LARGEUR_PORTE * 0.5
	# Deux tours carrées encadrent le passage.
	for s: float in [-1.0, 1.0]:
		var c := Vector3(x, 0, z + s * (demi + 3.0))
		_bloc(Vector3(7, 15, 6), c + Vector3(0, 7.5, 0), "pierre")
		_bloc(Vector3(7.6, 0.5, 6.6), c + Vector3(0, 15.2, 0), "marbre", false)
		_cone(Vector3(9.4, 6.0, 8.4), c + Vector3(0, 18.4, 0), "toit", true, _ry(PI * 0.25))
		_boule(Vector3.ONE * 0.7, c + Vector3(0, 21.6, 0), "or")
		for f: float in [-1.0, 1.0]:
			_bloc(Vector3(0.1, 1.8, 0.9), c + Vector3(f * 3.52, 10.5, 0), "fenetre", false)
			_bloc(Vector3(0.06, 5.0, 2.2), c + Vector3(f * 3.55, 6.0, 0), "etendard", false)
	# Arche au-dessus du passage (le passage fait 8 m de large et 6 m sous la clé).
	var arche := Formes.arcade(LARGEUR_PORTE, 12.0, LARGEUR_PORTE, 6.0, 6.0)
	_lot(arche, "pierre", Transform3D(_ry(PI * 0.5), Vector3(x, 0, z)))
	_bloc(Vector3(6.6, 0.5, LARGEUR_PORTE + 0.6), Vector3(x, 12.2, z), "marbre", false)
	_boite_solide(Vector3(6, 3.2, LARGEUR_PORTE), Transform3D(Basis(), Vector3(x, 12.0 - 1.6, z)))
	# Écusson au papillon d'or, côté extérieur et côté ville.
	for f: float in [-1.0, 1.0]:
		_objet(_cylindre(1.1, 1.1, 0.15, 24), "or", Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x + f * 3.1, 9.4, z)))
		for a: float in [-1.0, 1.0]:
			_boule(Vector3(0.12, 0.9, 0.7), Vector3(x + f * 3.22, 9.4, z + a * 0.45), "or_lumineux", Basis(Vector3.RIGHT, a * 0.5))
	_etiquette(nom, Vector3(x + dehors * 3.4, 13.5, z), 56)
	# Lanternes allumées de part et d'autre, dehors et dedans.
	for f: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			_lanterne(Vector3(x + f * 5.0, 0, z + s * (demi + 0.3)))
		_lumiere(Vector3(x + f * 5.0, 4.0, z), Color("ffbf6a"), 1.6, 12.0)
	# Pavés dans le passage.
	_objet(_boite_unite, "paves", _t(Vector3(x, -0.1, z), Vector3(8, 0.3, LARGEUR_PORTE)))


# ---------------------------------------------------------------- lieux

func _grand_hall() -> void:
	# Version texturée de près, version légère (couleurs sur les sommets) au-delà de 140 m.
	var chemin := "res://modeles/ville/grand_hall.glb"
	if not modele_existe(chemin):
		chemin = "res://modeles/ville/grand_hall.res"
	var m := maillage_modele(chemin)
	if m:
		var s := 36.0 / m.get_aabb().size.x
		var loin := "res://modeles/ville/grand_hall.res" if chemin.ends_with(".glb") else ""
		_modele(chemin, _ry(PI).scaled(Vector3.ONE * s), GRAND_HALL, loin, 140.0)
		var t := m.get_aabb().size * s
		_boite_solide(Vector3(t.x * 0.9, t.y * 0.7, t.z * 0.8), Transform3D(Basis(), GRAND_HALL + Vector3(0, t.y * 0.35, 0)))
	else:
		_hall_procedural()
		_boite_solide(Vector3(32, 14, 17), Transform3D(Basis(), GRAND_HALL + Vector3(0, 7, 0)))
	# Parvis pavé entre le boulevard et le hall, avec deux cerisiers et deux lanternes allumées.
	_objet(_boite_unite, "paves", _t(Vector3(0, -0.1, 73), Vector3(30, 0.3, 6)))
	for s: float in [-1.0, 1.0]:
		_cerisier(Vector3(s * 14, 0, 72.5), 1.0)
		_lanterne(Vector3(s * 6, 0, 72))
		_lumiere(Vector3(s * 6, 3.95, 72), Color("ffbf6a"), 1.6, 12.0)


## Grand Hall de remplacement : façade civique néo-gothique, galerie à arcades et lanternon.
func _hall_procedural() -> void:
	var c := GRAND_HALL
	_bloc(Vector3(34, 14, 18), c + Vector3(0, 7, 0), "crepi", false)
	_prisme(Vector3(35, 6, 19), c + Vector3(0, 17, 0), "toit")
	_bloc(Vector3(35.4, 0.45, 19.4), c + Vector3(0, 14.15, 0), "or", false)
	# Trois travées vitrées et leur encadrement de pierre.
	for x: float in [-10.0, 0.0, 10.0]:
		_bloc(Vector3(5.4, 8.0, 0.28), c + Vector3(x, 6.7, 9.18), "fenetre", false)
		_bloc(Vector3(6.0, 0.35, 0.5), c + Vector3(x, 2.45, 9.35), "marbre", false)
		_bloc(Vector3(6.0, 0.35, 0.5), c + Vector3(x, 10.95, 9.35), "or", false)
		for side: float in [-1.0, 1.0]:
			_colonne(0.42, 8.8, c + Vector3(x + side * 3.0, 6.9, 9.25), "marbre")
			_colonne(0.68, 0.24, c + Vector3(x + side * 3.0, 2.5, 9.25), "or")
	# Portique avancé, porte centrale et fronton.
	_bloc(Vector3(8.0, 6.4, 0.6), c + Vector3(0, 3.2, 9.55), "bois", false)
	_bloc(Vector3(10.0, 0.42, 2.0), c + Vector3(0, 6.8, 10.0), "marbre", false)
	_prisme(Vector3(10.5, 4.0, 2.2), c + Vector3(0, 9.0, 9.85), "pierre")
	_tore(1.2, 1.38, c + Vector3(0, 9.1, 11.02), "or", Basis(Vector3.RIGHT, PI * 0.5))
	# Tours latérales avec pinacles et balcons.
	for side: float in [-1.0, 1.0]:
		var p := c + Vector3(side * 15.0, 0, 5.2)
		_bloc(Vector3(4.5, 18.0, 5.0), p + Vector3(0, 9.0, 0), "pierre", false)
		for y: float in [1.0, 8.0, 15.0]:
			_bloc(Vector3(5.0, 0.3, 5.5), p + Vector3(0, y, 0), "or", false)
		_cone(Vector3(5.4, 6.5, 5.4), p + Vector3(0, 21.0, 0), "toit")
		_boule(Vector3(0.65, 0.8, 0.65), p + Vector3(0, 24.7, 0), "or")
		_lumiere(p + Vector3(0, 8.0, 3.0), Color("ffbd72"), 1.2, 12.0)
	# Lucarne centrale, arête de toit et emblème papillon.
	_colonne(0.22, 3.0, c + Vector3(0, 20.5, 0), "or")
	_boule(Vector3(1.1, 1.4, 1.1), c + Vector3(0, 22.8, 0), "or_lumineux")
	for x: float in [-7.0, 7.0]:
		_segment(c + Vector3(x, 14.0, 9.45), c + Vector3(x * 0.65, 19.0, 0), 0.24, "or")


func _tour_de_la_lune() -> void:
	var chemin := "res://modeles/ville/tour_lune.glb"
	var m := maillage_modele(chemin)
	if m:
		var s := 13.0 / m.get_aabb().size.x
		_modele(chemin, _ry(PI * 0.5).scaled(Vector3.ONE * s), TOUR)
		var t := m.get_aabb().size * s
		var forme := CylinderShape3D.new()
		forme.radius = minf(t.x, t.z) * 0.42
		forme.height = t.y
		_solide(forme, Transform3D(Basis(), TOUR + Vector3(0, t.y * 0.5, 0)))
	else:
		_tour_ronde(TOUR, 5.0, 22.0)
	_lumiere(TOUR + Vector3(8, 4, 0), Color("c9a2ff"), 1.4, 14.0)


func _jardin_des_cerisiers() -> void:
	var c := JARDIN.get_center()
	var centre := Vector3(c.x, 0, c.y)
	# Allées en croix et bassin rond au milieu.
	_objet(_boite_unite, "paves", _t(centre + Vector3(0, -0.12, 0), Vector3(JARDIN.size.x, 0.3, 3.0)))
	_objet(_boite_unite, "paves", _t(centre + Vector3(0, -0.12, 0), Vector3(3.0, 0.3, JARDIN.size.y)))
	_objet(_cylindre(4.2, 4.4, 0.7, 32), "marbre", Transform3D(Basis(), centre + Vector3(0, 0.35, 0)))
	_tore(3.75, 4.25, centre + Vector3(0, 0.72, 0), "marbre")
	_disque_eau(3.8, centre + Vector3(0, 0.62, 0))
	var bassin := CylinderShape3D.new()
	bassin.radius = 4.3
	bassin.height = 1.0
	_solide(bassin, Transform3D(Basis(), centre + Vector3(0, 0.5, 0)))
	_lumiere(centre + Vector3(0, 2.5, 0), Color("ffc8e8"), 1.4, 14.0)
	# Cerisiers dans les quatre parterres, bancs le long des allées.
	for qx: float in [-1.0, 1.0]:
		for qz: float in [-1.0, 1.0]:
			for k in 2:
				var p := centre + Vector3(qx * _hasard.randf_range(7.0, 12.0), 0, qz * (7.0 + k * 10.0 + _hasard.randf_range(-1.5, 1.5)))
				_cerisier(p, _hasard.randf_range(0.85, 1.15))
			_banc(centre + Vector3(qx * 2.4, 0, qz * 9.0), _ry(-qx * PI * 0.5))
	for s: float in [-1.0, 1.0]:
		_lanterne(centre + Vector3(s * 2.2, 0, s * 5.5))
	_etiquette("Jardin des Cerisiers", centre + Vector3(0, 5.0, 0), 48)


# ---------------------------------------------------------------- quartiers

## Les rangées de maisons : [début, fin, côté (vers l'intérieur de l'îlot), profondeur maximale, largeur de rue].
func _quartiers() -> void:
	_maisons_faites.clear()
	var rangees := [
		[Vector2(0, 36), Vector2(0, 62), Vector2(-1, 0), 8.5, 8.0, 1.0],     # Grande-Rue, côté ouest
		[Vector2(0, 36), Vector2(0, 62), Vector2(1, 0), 8.5, 8.0, 1.0],      # Grande-Rue, côté est
		[Vector2(-44, 13), Vector2(-76, 13), Vector2(0, -1), 6.6, 7.0, 0.9], # Rue de la Porte
		[Vector2(-44, 13), Vector2(-76, 13), Vector2(0, 1), 9.5, 7.0, 1.0],
		[Vector2(-84, 13), Vector2(-97, 13), Vector2(0, 1), 10.0, 7.0, 1.0],
		[Vector2(-84, 13), Vector2(-97, 13), Vector2(0, -1), 10.0, 7.0, 1.0],
		[Vector2(44, 13), Vector2(76, 13), Vector2(0, -1), 6.6, 7.0, 0.9],   # Rue des Lanternes
		[Vector2(44, 13), Vector2(76, 13), Vector2(0, 1), 9.5, 7.0, 1.0],
		[Vector2(-76, 42), Vector2(76, 42), Vector2(0, 1), 7.6, 7.0, 1.0],   # Rue des Glycines, côté sud
		[Vector2(-46, 42), Vector2(-76, 42), Vector2(0, -1), 9.5, 7.0, 1.0], # … et côté nord, hors de la place
		[Vector2(46, 42), Vector2(76, 42), Vector2(0, -1), 9.5, 7.0, 1.0],
		[Vector2(-76, 66), Vector2(76, 66), Vector2(0, -1), 7.6, 8.0, 1.0],  # Boulevard du Sud
		[Vector2(-97, 66), Vector2(97, 66), Vector2(0, 1), 13.0, 8.0, 1.25],
		[Vector2(-80, 62), Vector2(-80, -87), Vector2(-1, 0), 11.5, 8.0, 1.25], # Boulevard de l'Ouest
		[Vector2(-80, 62), Vector2(-80, -87), Vector2(1, 0), 10.0, 8.0, 1.0],
		[Vector2(80, 62), Vector2(80, -87), Vector2(1, 0), 11.5, 8.0, 1.25],   # Boulevard de l'Est
		[Vector2(80, 62), Vector2(80, -87), Vector2(-1, 0), 10.0, 8.0, 1.0],
		[Vector2(-44, -90), Vector2(44, -90), Vector2(0, 1), 5.6, 8.0, 0.9],   # Boulevard du Nord (côté terrasse)
		[Vector2(-76, -90), Vector2(-46, -90), Vector2(0, 1), 9.0, 8.0, 1.0],
		[Vector2(46, -90), Vector2(76, -90), Vector2(0, 1), 9.0, 8.0, 1.0],
	]
	for r in rangees:
		_rangee(r[0], r[1], r[2], r[3], r[4], r[5])
	_arbres_des_cours()
	plan_maisons = _maisons_faites.duplicate()


## Arbres dans les cours et jardins derrière les maisons : la ville paraît habitée et verdoyante.
func _arbres_des_cours() -> void:
	var faits := 0
	var essais := 0
	while faits < 30 and essais < 900:
		essais += 1
		var p := Vector2(_hasard.randf_range(-95, 95), _hasard.randf_range(-95, 95))
		if not _libre(Rect2(p - Vector2(3.0, 3.0), Vector2(6, 6))):
			continue
		var trop_pres := false
		for m in _maisons_faites:
			if m.grow(1.5).has_point(p):
				trop_pres = true
				break
		if trop_pres:
			continue
		if _hasard.randf() < 0.55:
			_cerisier(Vector3(p.x, 0, p.y), _hasard.randf_range(0.8, 1.1))
		else:
			_chene(Vector3(p.x, 0, p.y), _hasard.randf_range(0.9, 1.2))
		_maisons_faites.append(Rect2(p - Vector2(2.0, 2.0), Vector2(4, 4)))
		faits += 1


func _rangee(a: Vector2, b: Vector2, cote: Vector2, profondeur_max: float, largeur_rue: float, grandeur := 1.0) -> void:
	if _kit:
		_rangee_kit(a, b, cote, profondeur_max, largeur_rue, grandeur)
		return
	var d := b - a
	var longueur := d.length()
	var u := d / longueur
	var recul := largeur_rue * 0.5 + 0.9
	var t := 1.0
	while t < longueur - 4.0:
		var v := 0 if _hasard.randf() < 0.62 else 1
		var m := maillage_modele(MAISONS[v])
		var boite := m.get_aabb() if m else AABB(Vector3(-0.94, -0.58, -0.74), Vector3(1.88, 1.13, 1.48))
		var s := minf(_hasard.randf_range(5.0, 6.6) * grandeur, profondeur_max / boite.size.z)
		var largeur := boite.size.x * s
		var profondeur := boite.size.z * s
		if t + largeur > longueur:
			break
		var c := a + u * (t + largeur * 0.5) + cote * (recul + profondeur * 0.5)
		var le_long_x := absf(u.x) > 0.5
		var taille := Vector2(largeur, profondeur) if le_long_x else Vector2(profondeur, largeur)
		var r := Rect2(c - taille * 0.5, taille)
		if not _libre(r):
			t += 1.5
			continue
		_maisons_faites.append(r)
		var face := -cote   # la façade (+Z du modèle) regarde la rue
		var base := _ry(atan2(face.x, face.y))
		var miroir := -1.0 if _hasard.randf() < 0.5 else 1.0
		var teinte: Color = TEINTES[_hasard.randi() % TEINTES.size()]
		var pied := Vector3(c.x, 0, c.y)
		if m:
			_modele(MAISONS[v], base * Basis.from_scale(Vector3(s * miroir, s, s)), pied, MAISONS_LOIN[v], DISTANCE_LOIN, teinte)
		else:
			_maison_procedurale(pied, largeur, profondeur, 7.0, base)
		var hauteur := boite.size.y * s
		_boite_solide(Vector3(largeur * 0.86, hauteur * 0.8, profondeur * 0.84), Transform3D(base, pied + Vector3(0, hauteur * 0.4, 0)))
		_occulteur(Vector3(largeur * 0.7, hauteur * 0.55, profondeur * 0.65), Transform3D(base, pied + Vector3(0, hauteur * 0.3, 0)))
		t += largeur
		# Ruelle, ou petit jardin avec un cerisier.
		if _hasard.randf() < 0.18:
			var ecart := _hasard.randf_range(7.5, 10.0)
			var j := a + u * (t + ecart * 0.5) + cote * (recul + 3.5)
			if _libre(Rect2(j - Vector2(2.5, 2.5), Vector2(5, 5))):
				_cerisier(Vector3(j.x, 0, j.y), _hasard.randf_range(0.7, 0.9))
				_maisons_faites.append(Rect2(j - Vector2(1.5, 1.5), Vector2(3, 3)))
			t += ecart
		else:
			t += _hasard.randf_range(2.2, 4.0)


## Maison de remplacement complète lorsque les modèles GLB de la bibliothèque ne sont pas installés.
## Façade orientée vers +Z local : volume ivoire, toit prune, baies chaudes, porte et détails dorés.
func _maison_procedurale(pied: Vector3, largeur: float, profondeur: float, hauteur: float, base: Basis) -> void:
	var w := maxf(largeur, 5.2)
	var d := maxf(profondeur, 5.0)
	var h := hauteur
	_bloc(Vector3(w, h, d), pied + Vector3(0, h * 0.5, 0), "crepi", false, base)
	# Soubassement et corniche qui séparent visuellement les étages.
	_bloc(Vector3(w + 0.32, 0.42, d + 0.28), pied + Vector3(0, 0.25, 0), "pierre", false, base)
	_bloc(Vector3(w + 0.38, 0.24, d + 0.34), pied + Vector3(0, h - 0.18, 0), "marbre", false, base)
	_bloc(Vector3(w + 0.55, 0.18, d + 0.48), pied + Vector3(0, h + 0.12, 0), "or", false, base)
	# Toiture à deux pans, avec faîtage et rives contrastées.
	var pente := deg_to_rad(31.0)
	var toit_base_g := base * Basis(Vector3.RIGHT, pente)
	var toit_base_d := base * Basis(Vector3.RIGHT, -pente)
	_bloc(Vector3(w + 1.0, 0.28, d * 0.62), pied + base * Vector3(0, h + 0.82, -d * 0.17), "toit", false, toit_base_g)
	_bloc(Vector3(w + 1.0, 0.28, d * 0.62), pied + base * Vector3(0, h + 0.82, d * 0.17), "toit", false, toit_base_d)
	_bloc(Vector3(w + 0.5, 0.36, 0.42), pied + Vector3(0, h + 1.48, 0), "bois", false, base)
	# Encadrements verticaux et baies lumineuses sur la façade.
	for side: float in [-1.0, 1.0]:
		var x := side * (w * 0.31)
		_bloc(Vector3(0.18, h - 0.7, 0.22), pied + base * Vector3(x, h * 0.5, d * 0.5 + 0.08), "marbre", false, base)
		for floor_y: float in [h * 0.34, h * 0.73]:
			_bloc(Vector3(w * 0.22, 1.35, 0.16), pied + base * Vector3(x, floor_y, d * 0.5 + 0.13), "fenetre", false, base)
			_bloc(Vector3(w * 0.24, 0.12, 0.24), pied + base * Vector3(x, floor_y - 0.76, d * 0.5 + 0.18), "or", false, base)
			_bloc(Vector3(w * 0.24, 0.12, 0.24), pied + base * Vector3(x, floor_y + 0.76, d * 0.5 + 0.18), "or", false, base)
			_bloc(Vector3(0.10, 1.45, 0.20), pied + base * Vector3(x, floor_y, d * 0.5 + 0.19), "or", false, base)
	# Porte centrale, auvent, marches et heurtoir papillon.
	_bloc(Vector3(1.25, 2.45, 0.18), pied + base * Vector3(0, 1.25, d * 0.5 + 0.14), "bois", false, base)
	_bloc(Vector3(1.65, 0.18, 0.42), pied + base * Vector3(0, 2.58, d * 0.5 + 0.20), "or", false, base)
	_bloc(Vector3(1.7, 0.22, 0.7), pied + base * Vector3(0, 0.12, d * 0.5 + 0.44), "marbre", false, base)
	_boule(Vector3(0.18, 0.18, 0.12), pied + base * Vector3(0.38, 1.35, d * 0.5 + 0.26), "or_lumineux")
	# Lucarne et petit pinacle au-dessus du faîtage.
	_bloc(Vector3(1.45, 1.05, 0.2), pied + base * Vector3(0, h + 1.02, d * 0.05), "pierre", false, base)
	_bloc(Vector3(0.92, 0.65, 0.12), pied + base * Vector3(0, h + 1.03, d * 0.17), "fenetre", false, base)
	_cone(Vector3(1.75, 1.3, 1.15), pied + Vector3(0, h + 1.95, 0), "toit", true, base)
	_colonne(0.16, 1.2, pied + Vector3(0, h + 2.65, 0), "or")
	_boule(Vector3(0.32, 0.42, 0.32), pied + Vector3(0, h + 3.25, 0), "or")
	# Lanternes murales miniatures de part et d'autre de l'entrée.
	for side: float in [-1.0, 1.0]:
		var lp := pied + base * Vector3(side * (w * 0.24), 2.8, d * 0.5 + 0.34)
		_colonne(0.12, 0.55, lp + Vector3(0, 0.24, 0), "or")
		_boule(Vector3(0.32, 0.42, 0.32), lp + Vector3(0, 0.64, 0), "verre_lanterne")


## Rangée de maisons du kit modulaire : maisons mitoyennes ou séparées par une ruelle,
## pignon sur rue, de 1 à 3 étages selon la place et l'importance de la rue.
func _rangee_kit(a: Vector2, b: Vector2, cote: Vector2, profondeur_max: float, largeur_rue: float, grandeur: float) -> void:
	var d := b - a
	var longueur := d.length()
	var u := d / longueur
	var recul := largeur_rue * 0.5 + 1.0
	var t := 0.5
	var possibles: Array[Vector2i] = []
	for taille: Vector2i in MaisonKit.TAILLES:
		if taille.y <= profondeur_max - 0.3:
			possibles.append(taille)
	if possibles.is_empty():
		return
	var echecs := 0
	while t < longueur - 3.0 and echecs < 60:
		var taille: Vector2i = possibles[_hasard.randi() % possibles.size()]
		if grandeur > 1.1 and _hasard.randf() < 0.6:
			taille = possibles[possibles.size() - 1 - _hasard.randi() % mini(3, possibles.size())]
		var largeur := float(taille.x)
		var profondeur := float(taille.y)
		if t + largeur > longueur:
			if largeur > 4.0:
				echecs += 1
				continue
			break
		var c := a + u * (t + largeur * 0.5) + cote * (recul + profondeur * 0.5)
		var le_long_x := absf(u.x) > 0.5
		var empreinte := Vector2(largeur, profondeur) if le_long_x else Vector2(profondeur, largeur)
		var r := Rect2(c - empreinte * 0.5, empreinte)
		if not _libre(r.grow(-0.15)):
			t += 1.0
			echecs += 1
			continue
		_maisons_faites.append(r)
		var face := -cote   # la façade (porte) regarde la rue
		var base := Transform3D(_ry(atan2(face.x, face.y)), Vector3(c.x, _sol(c.x, c.y), c.y))
		var etages := 2
		var tirage := _hasard.randf()
		if taille.x * taille.y <= 16 or tirage < 0.15:
			etages = 1
		elif grandeur > 1.1 and tirage > 0.45 or tirage > 0.85:
			etages = 3
		_kit.maison(base, taille, etages, _hasard)
		_facade_cite(base, largeur, profondeur, etages)
		_occulteur(Vector3(largeur - 0.6, etages * 3.0 - 0.4, profondeur - 0.6), base * Transform3D(Basis(), Vector3(0, etages * 1.5, 0)))
		t += largeur
		# Mitoyenne, ruelle, ou petit jardin avec un cerisier.
		var jet := _hasard.randf()
		if jet < 0.14:
			var ecart := _hasard.randf_range(7.0, 9.0)
			var j := a + u * (t + ecart * 0.5) + cote * (recul + 3.5)
			if _libre(Rect2(j - Vector2(2.5, 2.5), Vector2(5, 5))):
				_cerisier(Vector3(j.x, 0, j.y), _hasard.randf_range(0.7, 0.9))
				_maisons_faites.append(Rect2(j - Vector2(1.5, 1.5), Vector2(3, 3)))
			t += ecart
		elif jet < 0.5:
			t += _hasard.randf_range(1.8, 3.0)    # ruelle
		else:
			t += 0.05                              # maisons mitoyennes


## Boîte qui cache ce qui est derrière elle (culling d'occlusion) : allège le rendu dans les rues.
func _occulteur(taille: Vector3, t: Transform3D) -> void:
	var o := OccluderInstance3D.new()
	var boite := BoxOccluder3D.new()
	boite.size = taille
	o.occluder = boite
	o.transform = t
	add_child(o)


# ---------------------------------------------------------------- signature architecturale de la Cité

## Détails communs qui relient les quartiers aux lieux majeurs : ivoire, or chaud et violet LIFE.
## Les ajouts sont décoratifs et regroupés par matériau via Batisseur._lot ; ils ne changent pas les collisions.
func _facade_cite(base: Transform3D, largeur: float, profondeur: float, etages: int) -> void:
	var h := float(etages) * 3.0
	var z := profondeur * 0.5 + 0.055
	# Corniche continue et socle de façade.
	_bloc(Vector3(largeur + 0.28, 0.16, 0.18), base * Vector3(0, 0.38, z), "or", false, base.basis)
	_bloc(Vector3(largeur + 0.42, 0.22, 0.24), base * Vector3(0, h - 0.22, z), "marbre", false, base.basis)
	# Pilastres fins, chapiteaux et bandeaux entre les étages.
	for x: float in [-largeur * 0.46, largeur * 0.46]:
		_bloc(Vector3(0.16, h - 0.65, 0.20), base * Vector3(x, h * 0.5, z), "marbre", false, base.basis)
		_bloc(Vector3(0.34, 0.13, 0.30), base * Vector3(x, h - 0.42, z + 0.015), "or", false, base.basis)
	for niveau in range(1, etages):
		_bloc(Vector3(largeur + 0.18, 0.12, 0.20), base * Vector3(0, float(niveau) * 3.0, z), "or", false, base.basis)
	# Médaillon papillon discret au-dessus de la porte, côté rue.
	_boule(Vector3(0.34, 0.34, 0.12), base * Vector3(0, 2.82, z + 0.075), "or_lumineux")
	# Les petites baies reçoivent des appuis et des linteaux dorés, sans masquer le vitrage.
	var nb_baies := maxi(1, int(largeur / 2.8))
	for i in nb_baies:
		var x := (float(i) + 0.5) / float(nb_baies) * largeur - largeur * 0.5
		for niveau in etages:
			var y := float(niveau) * 3.0 + 1.85
			_bloc(Vector3(1.05, 0.09, 0.16), base * Vector3(x, y - 0.78, z + 0.045), "or", false, base.basis)
			_bloc(Vector3(1.05, 0.09, 0.16), base * Vector3(x, y + 0.78, z + 0.045), "marbre", false, base.basis)


## Petits salons urbains aux carrefours : jardinières, lanternes et étendards papillon.
func _ornements_cite() -> void:
	var carrefours: Array[Vector3] = [
		Vector3(-80, 0, 42), Vector3(80, 0, 42),
		Vector3(-80, 0, 66), Vector3(80, 0, 66),
		Vector3(0, 0, 66), Vector3(0, 0, -90),
	]
	for index in carrefours.size():
		var c := carrefours[index]
		# Deux jardinières décalées du flux piéton.
		for side: float in [-1.0, 1.0]:
			var p := c + Vector3(side * 6.0, 0, 3.8)
			_bloc(Vector3(1.8, 0.58, 1.8), p + Vector3(0, 0.29, 0), "marbre", false)
			_bloc(Vector3(1.92, 0.10, 1.92), p + Vector3(0, 0.62, 0), "or", false)
			_massif(p + Vector3(0, 0.66, 0))
		# Une lanterne à papillon donne un repère lumineux à chaque carrefour.
		var lp := c + Vector3(0, 0, -5.2)
		_lanterne(lp)
		_lumiere(lp + Vector3(0, 4.0, 0), Color("ffc77c"), 1.25, 11.0)
		if index % 2 == 0:
			_etendard_cite(c + Vector3(0, 0, 5.8))
	# Accentuer les deux portes de la ville avec des colonnettes et des médaillons.
	for porte: Vector2 in [PORTE, PORTE_EST]:
		for side: float in [-1.0, 1.0]:
			var p := Vector3(porte.x + side * 8.2, 0, porte.y)
			_colonne(0.18, 4.6, p + Vector3(0, 2.3, 0), "or")
			_boule(Vector3(0.48, 0.62, 0.48), p + Vector3(0, 4.85, 0), "or_lumineux")
	# Un fil de guirlandes au-dessus de la Grande-Rue, sans descendre dans le gabarit des joueurs.
	for z: float in [48.0, 58.0]:
		var points := PackedVector3Array([Vector3(-5.0, 8.2, z), Vector3(0, 7.3, z), Vector3(5.0, 8.2, z)])
		_segment(points[0], points[1], 0.045, "or")
		_segment(points[1], points[2], 0.045, "or")
		_lanterne(Vector3(0, 7.15, z))


## Étendard LIFE simplifié pour les carrefours : tissu violet, traverse et pointe dorée.
func _etendard_cite(pied: Vector3) -> void:
	_colonne(0.10, 3.8, pied + Vector3(0, 1.9, 0), "or")
	_bloc(Vector3(1.05, 1.55, 0.07), pied + Vector3(0.57, 3.0, 0), "etendard", false)
	_bloc(Vector3(1.18, 0.10, 0.12), pied + Vector3(0.57, 3.82, 0), "or", false)
	_boule(Vector3(0.24, 0.34, 0.24), pied + Vector3(0, 3.95, 0), "or_lumineux")
