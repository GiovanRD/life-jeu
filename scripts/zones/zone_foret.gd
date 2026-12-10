class_name ZoneForet
extends Batisseur
## La Forêt des Murmures (chapitre 1, Niham), d'après la fiche projet :
## « De grands arbres dans une brume dorée, des rayons de soleil, un ruisseau qui reflète le ciel,
## des lucioles. » On y trouve le sentier qui part du Pont des Arches, les 4 échos, la mare des lucioles
## et, au cœur, le Chêne Ancien entouré des 3 lanternes de lucioles à rallumer.
##
## Construite en arrière-plan par GestionZones quand on s'engage sur le pont, retirée quand on s'éloigne.

const SENTIER := [Vector2(-292, -10), Vector2(-330, -8), Vector2(-380, 8), Vector2(-430, 2),
		Vector2(-470, 14), Vector2(-515, 18), Vector2(-540, 20)]
const SENTIER_MARE := [Vector2(-430, 2), Vector2(-448, -34), Vector2(-466, -58)]
const ECHOS := [Vector2(-398, 30), Vector2(-452, -44), Vector2(-512, -30), Vector2(-598, 78)]
const NB_ARBRES := 430

var _arbres: Array[Vector3] = []    # x, z, rayon du tronc


func construire() -> void:
	_preparer(101)
	_sentiers()
	_chene_ancien()
	_mare()
	_ruisseau()
	_foret()
	_sous_bois()
	_echos()
	_entree()
	_faune()
	_terminer()
	if etape >= 3:
		_lumiere_doree()


func _v(p: Vector2, dy := 0.0) -> Vector3:
	return Vector3(p.x, _sol(p.x, p.y) + dy, p.y)


func _loin_des_lieux(p: Vector2, marge: float) -> bool:
	if Relief._distance_polyligne(p, SENTIER) < 5.0 + marge or Relief._distance_polyligne(p, SENTIER_MARE) < 4.0 + marge:
		return false
	if Relief._distance_polyligne(p, Relief.RUISSEAU) < 4.0 + marge:
		return false
	if p.distance_to(Relief.MARE) < Relief.MARE_RAYON + 5.0 + marge or p.distance_to(Relief.FORET) < 30.0 + marge:
		return false
	for e in ECHOS:
		if p.distance_to(e) < 6.0 + marge:
			return false
	if Relief._distance_segment(p, Relief.LUCIOLES_BAS - (Relief.LUCIOLES_HAUT - Relief.LUCIOLES_BAS).normalized() * 12.0,
			Relief.LUCIOLES_HAUT) < 6.0 + marge:
		return false     # sous le Pont des Lucioles et devant son entrée
	return p.distance_to(Relief.PONT_OUEST) > 18.0 + marge


## Point au hasard dans la forêt, toujours dans la région (à quelques mètres du bord) et pas sous un pont.
## La région déborde la forêt d'origine d'une trentaine de mètres : la forêt va jusqu'au bord.
func _point_au_hasard(rayon: float) -> Vector2:
	var p := Relief.FORET
	for essai in 12:
		var a := _hasard.randf() * TAU
		var r := sqrt(_hasard.randf()) * (rayon + 35.0)
		p = Relief.FORET + Vector2(cos(a), sin(a)) * r
		if Relief.dans_region(p.x, p.y, 6.0) and Relief.distance_ponts(p.x, p.y) > 7.0:
			return p
	return p


# ---------------------------------------------------------------- sentiers

func _sentiers() -> void:
	for chemin in [SENTIER, SENTIER_MARE]:
		var largeur := 3.6 if chemin == SENTIER else 2.4
		for i in chemin.size() - 1:
			var a: Vector2 = chemin[i]
			var b: Vector2 = chemin[i + 1]
			var n := int(ceil(a.distance_to(b) / 4.0))
			for k in n:
				var p := a.lerp(b, (k + 0.5) / n)
				var d := b - a
				var pa := _v(a.lerp(b, float(k) / n), 0.06)
				var pb := _v(a.lerp(b, float(k + 1) / n), 0.06)
				var base := Basis.looking_at((pb - pa).normalized(), Vector3.UP)
				_lot(_quad_sol_unite, "terre", _t((pa + pb) * 0.5, Vector3(largeur + _hasard.randf_range(-0.4, 0.4), 1, pa.distance_to(pb) + 0.4), base))
				# Pierres plates en bordure.
				if _hasard.randf() < 0.5:
					var cote := Vector2(-d.y, d.x).normalized() * (largeur * 0.5 + 0.4) * (1.0 if _hasard.randf() < 0.5 else -1.0)
					if kit_present():
						_nature("galet", _v(p + cote, 0.0), 0.0, _hasard.randf() * TAU, 50.0, Color.WHITE, _hasard.randf_range(1.5, 2.5), false)
					else:
						_boule(Vector3(0.7, 0.25, 0.5), _v(p + cote, 0.05), "roche", _ry(_hasard.randf() * TAU))
				# Herbes hautes en bordure du sentier.
				if kit_present() and _hasard.randf() < 0.7:
					var cote2 := Vector2(-d.y, d.x).normalized() * (largeur * 0.5 + _hasard.randf_range(0.6, 1.6)) * (1.0 if _hasard.randf() < 0.5 else -1.0)
					_nature("herbe_haute" if _hasard.randf() < 0.5 else "herbe_fine_1", _v(p + cote2, -0.05), 0.0, _hasard.randf() * TAU, 50.0, Color.WHITE, _hasard.randf_range(0.6, 1.0), false)


# ---------------------------------------------------------------- le Chêne Ancien

func _chene_ancien() -> void:
	var pied := _v(Relief.FORET, -0.5)
	_objet(_cylindre(2.2, 3.4, 20.0, 18), "ecorce_claire", Transform3D(Basis(), pied + Vector3(0, 10, 0)))
	_cone(Vector3(11, 5, 11), pied + Vector3(0, 2.0, 0), "ecorce_claire")
	var tronc := CylinderShape3D.new()
	tronc.radius = 3.3
	tronc.height = 22.0
	_solide(tronc, Transform3D(Basis(), pied + Vector3(0, 11, 0)))
	# Racines qui plongent dans la mousse.
	for i in 9:
		var a := TAU * i / 9.0 + _hasard.randf_range(-0.2, 0.2)
		var dirr := Vector3(cos(a), 0, sin(a))
		var fin := pied + dirr * _hasard.randf_range(8.0, 11.0)
		fin.y = _sol(fin.x, fin.z) - 0.4
		_segment(pied + dirr * 2.4 + Vector3(0, 1.4, 0), fin, _hasard.randf_range(1.0, 1.6), "ecorce_claire")
		_boule(Vector3(2.2, 0.7, 2.2), fin + Vector3(0, 0.2, 0), "mousse")
	# Grandes branches et couronne dorée.
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var depart := pied + Vector3(0, _hasard.randf_range(13, 17), 0)
		var bout := depart + Vector3(cos(a) * _hasard.randf_range(9, 13), _hasard.randf_range(5, 8), sin(a) * _hasard.randf_range(9, 13))
		_segment(depart, bout, _hasard.randf_range(1.6, 2.2), "ecorce_claire")
		_segment(bout, bout + Vector3(cos(a + 0.6) * 5, 3, sin(a + 0.6) * 5), 0.9, "ecorce_claire")
	for i in 18:
		var a := _hasard.randf() * TAU
		var r := _hasard.randf_range(3.0, 14.0)
		var t := _hasard.randf_range(9.0, 15.0)
		var mat := "feuillage_or" if i % 3 != 2 else "feuillage"
		_boule(Vector3(t, t * 0.6, t), pied + Vector3(cos(a) * r, _hasard.randf_range(19, 27), sin(a) * r), mat)
	# Le creux lumineux, tourné vers le sentier : c'est là que dort le fragment.
	_boule(Vector3(0.7, 3.4, 2.4), pied + Vector3(3.15, 2.6, 0), "or_lumineux")
	_lumiere(pied + Vector3(5.0, 2.6, 0), Color("ffc060"), 2.2, 16.0)

	# Les 3 lanternes de lucioles, éteintes, à rallumer pour chasser les Phalènes.
	for i in 3:
		var a := TAU * i / 3.0 + PI / 6.0
		_lanterne(_v(Relief.FORET + Vector2(cos(a), sin(a)) * 14.0, -0.1), "verre_eteint")
	# Cercle de pierres levées couvertes de mousse, et fleurs de la clairière.
	for i in 9:
		var a := TAU * i / 9.0
		var p := Relief.FORET + Vector2(cos(a), sin(a)) * 22.0
		var h := _hasard.randf_range(1.6, 2.8)
		_bloc(Vector3(1.0, h, 0.7), _v(p, h * 0.5 - 0.3), "roche", true, _ry(-a))
		_boule(Vector3(1.1, 0.4, 0.8), _v(p, h - 0.25), "mousse", _ry(-a))
	for i in 70:
		var p := _point_au_hasard(28.0)
		if p.distance_to(Relief.FORET) < 7.0:
			continue
		_boule(Vector3.ONE * _hasard.randf_range(0.18, 0.3), _v(p, 0.2), "fleurs" if i % 3 else "fleurs_roses")


# ---------------------------------------------------------------- l'eau

func _mare() -> void:
	var c := Relief.MARE
	var niveau := Relief.hauteur(c.x, c.y) + 1.15 - position.y
	_disque_eau(Relief.MARE_RAYON - 0.5, Vector3(c.x, niveau, c.y))
	for i in 70:
		var a := _hasard.randf() * TAU
		var r := Relief.MARE_RAYON + _hasard.randf_range(-1.0, 1.5)
		var p := c + Vector2(cos(a), sin(a)) * r
		var h := _hasard.randf_range(0.8, 1.8)
		_lot(_cyl_unite, "jonc", _t(_v(p, h * 0.5 - 0.2), Vector3(0.06, h, 0.06), Basis(Vector3.RIGHT, _hasard.randf_range(-0.15, 0.15))))
	for i in 26:
		var a := _hasard.randf() * TAU
		var r := sqrt(_hasard.randf()) * (Relief.MARE_RAYON - 3.0)
		var p := c + Vector2(cos(a), sin(a)) * r
		var t := _hasard.randf_range(0.8, 1.6)
		_lot(_cyl_unite, "nenuphar", _t(Vector3(p.x, niveau + 0.03, p.y), Vector3(t, 0.03, t)))
		if i % 4 == 0:
			_boule(Vector3(0.35, 0.25, 0.35), Vector3(p.x, niveau + 0.15, p.y), "coeur_fleur")
	for i in 14:
		var a := _hasard.randf() * TAU
		var p := c + Vector2(cos(a), sin(a)) * (Relief.MARE_RAYON + 2.0)
		if kit_present():
			_nature(KIT_ROCHERS[i % 3], _v(p, -0.3), _hasard.randf_range(0.6, 1.2), a)
		else:
			_boule(Vector3(1.4, 0.7, 1.1), _v(p, 0.1), "roche", _ry(a))
	if kit_present():
		for i in 24:
			var a := _hasard.randf() * TAU
			var p := c + Vector2(cos(a), sin(a)) * (Relief.MARE_RAYON + _hasard.randf_range(2.5, 6.0))
			_nature("fleurs_1" if i % 2 else "trefle_2", _v(p, -0.05), 0.0, _hasard.randf() * TAU, 60.0, Color.WHITE, _hasard.randf_range(0.6, 1.0), false)
	_lumiere(Vector3(c.x, niveau + 1.5, c.y), Color("8fd4ff"), 0.7, 12.0)


func _ruisseau() -> void:
	var points: Array = Relief.RUISSEAU
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n := int(ceil(a.distance_to(b) / 6.0))
		for k in n:
			var pa := a.lerp(b, float(k) / n)
			var pb := a.lerp(b, float(k + 1) / n)
			var ya := Relief.hauteur(pa.x, pa.y) + 0.75 - position.y
			var yb := Relief.hauteur(pb.x, pb.y) + 0.75 - position.y
			_bande_eau(Vector3(pa.x, ya, pa.y), Vector3(pb.x, yb, pb.y), 3.8)
			if _hasard.randf() < 0.6:
				var cote := Vector2(-(pb - pa).y, (pb - pa).x).normalized() * 2.4 * (1.0 if _hasard.randf() < 0.5 else -1.0)
				if kit_present():
					_nature(KIT_ROCHERS[_hasard.randi() % 3], _v(pa + cote, -0.2), _hasard.randf_range(0.4, 0.8), _hasard.randf() * TAU, 80.0)
				else:
					_boule(Vector3(0.8, 0.4, 0.6), _v(pa + cote, 0.0), "roche", _ry(_hasard.randf() * TAU))
	# Une passerelle de bois là où le sentier de la mare approche du ruisseau n'est pas nécessaire :
	# le ruisseau reste à l'écart des sentiers.


# ---------------------------------------------------------------- arbres

func _foret() -> void:
	var essais := 0
	while _arbres.size() < NB_ARBRES and essais < 9000:
		essais += 1
		var p := _point_au_hasard(Relief.FORET_RAYON - 4.0)
		var diametre := _hasard.randf_range(0.9, 1.9)
		if not _loin_des_lieux(p, diametre):
			continue
		var libre := true
		for a in _arbres:
			if Vector2(a.x, a.y).distance_to(p) < 7.2:
				libre = false
				break
		if not libre:
			continue
		_arbres.append(Vector3(p.x, p.y, diametre))
		_grand_arbre(p, diametre)


## Feuillage doré par le soleil (une partie des arbres), comme sur la fiche projet : couleur moyenne des feuilles.
const TEINTE_DOREE := Color("d9b64a")
const TEINTE_AUTOMNE := Color("cf7d3c")


func _grand_arbre(p: Vector2, diametre: float) -> void:
	if kit_present():
		# Modèles du kit : de grands arbres tordus (les « géants »), des feuillus, des pins, quelques arbres morts.
		var pied := _v(p, 0.0)
		var tirage := _hasard.randf()
		var teinte := Color.WHITE
		var r := _hasard.randf()
		if r < 0.18:
			teinte = TEINTE_DOREE
		elif r < 0.24:
			teinte = TEINTE_AUTOMNE
		if diametre > 1.6 or tirage < 0.2:
			_arbre_kit(KIT_TORDUS, pied, _hasard.randf_range(17.0, 25.0), teinte)
		elif tirage < 0.62:
			_arbre_kit(KIT_ARBRES, pied, _hasard.randf_range(11.0, 16.0), teinte)
		elif tirage < 0.95:
			_arbre_kit(KIT_PINS, pied, _hasard.randf_range(12.0, 18.0))
		else:
			_arbre_kit(KIT_MORTS, pied, _hasard.randf_range(10.0, 14.0))
		# Racines moussues et herbes au pied.
		if _hasard.randf() < 0.5:
			_boule(Vector3(diametre * 3.0, 0.5, diametre * 3.0), pied + Vector3(0, 0.1, 0), "mousse")
		for k in 2:
			var a := _hasard.randf() * TAU
			_nature(KIT_HERBES[_hasard.randi() % KIT_HERBES.size()], pied + Vector3(cos(a), 0, sin(a)) * _hasard.randf_range(1.5, 3.0),
					0.0, _hasard.randf() * TAU, 60.0, Color.WHITE, _hasard.randf_range(0.8, 1.3), false)
		return
	var pied := _v(p, -0.6)
	var hauteur := diametre * 11.0 + _hasard.randf_range(2.0, 6.0)
	var penche := Vector3(_hasard.randf_range(-0.8, 0.8), 0, _hasard.randf_range(-0.8, 0.8))
	var sommet := pied + Vector3(0, hauteur, 0) + penche
	_segment(pied, sommet, diametre, "ecorce")
	_cone(Vector3(diametre * 2.3, 2.2, diametre * 2.3), pied + Vector3(0, 1.1, 0), "ecorce")
	if _hasard.randf() < 0.6:
		_boule(Vector3(diametre * 3.2, 0.6, diametre * 3.2), pied + Vector3(0, 0.6, 0), "mousse")
	var forme := CylinderShape3D.new()
	forme.radius = diametre * 0.55
	forme.height = 6.0
	_solide(forme, Transform3D(Basis(), pied + Vector3(0, 3.0, 0)))
	# Deux branches, puis une couronne de feuillage, parfois dorée par le soleil.
	for i in 2:
		var a := _hasard.randf() * TAU
		var depart := pied.lerp(sommet, _hasard.randf_range(0.55, 0.75))
		_segment(depart, depart + Vector3(cos(a) * 4.0, 2.5, sin(a) * 4.0), diametre * 0.35, "ecorce")
	var nb := 4 + _hasard.randi() % 2
	for i in nb:
		var t := _hasard.randf_range(6.0, 10.0) * (0.7 + diametre * 0.25)
		var d := Vector3(_hasard.randf_range(-3.5, 3.5), _hasard.randf_range(-2.5, 1.5), _hasard.randf_range(-3.5, 3.5))
		var tirage := _hasard.randf()
		var mat := "feuillage" if tirage < 0.5 else ("feuillage_clair" if tirage < 0.8 else "feuillage_or")
		_boule(Vector3(t, t * 0.7, t), sommet + d, mat)


# ---------------------------------------------------------------- sous-bois

func _sous_bois() -> void:
	if kit_present():
		_sous_bois_kit()
		return
	# Fougères : quelques frondes allongées, inclinées en étoile.
	var faites := 0
	while faites < 650:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -1.5):
			continue
		faites += 1
		var c := _v(p, 0.0)
		var nb := 5
		var taille := _hasard.randf_range(0.7, 1.4)
		for i in nb:
			var a := TAU * i / nb + _hasard.randf() * 0.5
			var b := _ry(a) * Basis(Vector3.RIGHT, -0.55)
			_boule(Vector3(0.28, 0.07, 1.3) * taille, c + _ry(a) * Vector3(0, 0.35 * taille, -0.55 * taille), "fougere", b)
	# Buissons, rochers moussus, troncs tombés, champignons lumineux.
	for i in 220:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -1.0):
			continue
		var t := _hasard.randf_range(1.4, 3.2)
		_boule(Vector3(t, t * 0.7, t), _v(p, t * 0.2), "feuillage" if i % 4 else "feuillage_clair")
	for i in 90:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -1.0):
			continue
		var t := _hasard.randf_range(0.8, 2.6)
		var b := _ry(_hasard.randf() * TAU)
		_boule(Vector3(t * 1.3, t * 0.8, t), _v(p, t * 0.15), "roche", b)
		_boule(Vector3(t * 1.1, t * 0.3, t * 0.85), _v(p, t * 0.5), "mousse", b)
	for i in 14:
		var p := _point_au_hasard(Relief.FORET_RAYON - 10.0)
		if not _loin_des_lieux(p, 4.0):
			continue
		var a := _hasard.randf() * TAU
		var l := _hasard.randf_range(6.0, 12.0)
		var d := Vector2(cos(a), sin(a)) * l * 0.5
		var pa := _v(p - d, 0.5)
		var pb := _v(p + d, 0.5)
		_segment(pa, pb, _hasard.randf_range(0.8, 1.2), "ecorce")
		_segment(pa + Vector3(0, 0.45, 0), pb + Vector3(0, 0.45, 0), 0.5, "mousse")
		_boite_solide(Vector3(1.0, 1.0, l), Transform3D(Basis.looking_at((pb - pa).normalized(), Vector3.UP), (pa + pb) * 0.5))
	for i in 110:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -2.0):
			continue
		for k in 3 + _hasard.randi() % 3:
			var q := _v(p + Vector2(_hasard.randf_range(-0.6, 0.6), _hasard.randf_range(-0.6, 0.6)), 0.0)
			var h := _hasard.randf_range(0.15, 0.4)
			_colonne(0.06, h, q + Vector3(0, h * 0.5, 0), "parchemin")
			_boule(Vector3(0.28, 0.12, 0.28) * (0.6 + h * 2.0), q + Vector3(0, h, 0), "champignon")


## Sous-bois avec les modèles du kit : fougères, buissons, rochers, herbes folles, champignons, fleurs.
## Les petites plantes ne sont dessinées qu'à moins de 45-70 m (la brume dorée cache le reste).
func _sous_bois_kit() -> void:
	var faites := 0
	while faites < 520:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -1.5):
			continue
		faites += 1
		_nature("fougere", _v(p, -0.05), _hasard.randf_range(0.9, 1.5), _hasard.randf() * TAU, 70.0, Color.WHITE, 1.0, false)
	faites = 0
	while faites < 200:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -1.0):
			continue
		faites += 1
		var nom := "buisson_fleuri" if faites % 5 == 0 else "buisson"
		_nature(nom, _v(p, -0.1), _hasard.randf_range(1.2, 2.4), _hasard.randf() * TAU, 0.0)
	faites = 0
	while faites < 90:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -1.0):
			continue
		faites += 1
		var h := _hasard.randf_range(0.8, 2.6)
		var pied := _v(p, -0.25 * h)
		_nature(KIT_ROCHERS[faites % 3], pied, h, _hasard.randf() * TAU)
		_boite_solide(Vector3(h * 1.1, h, h * 1.1), Transform3D(Basis(), pied + Vector3(0, h * 0.5, 0)))
		if _hasard.randf() < 0.5:
			_boule(Vector3(h * 1.0, h * 0.25, h * 0.9), pied + Vector3(0, h * 0.95, 0), "mousse", _ry(_hasard.randf() * TAU))
	# Herbes folles et trèfles partout où l'on marche.
	faites = 0
	while faites < 2400:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -3.0):
			continue
		faites += 1
		_nature(KIT_HERBES[faites % KIT_HERBES.size()], _v(p, -0.05), 0.0, _hasard.randf() * TAU, 45.0,
				Color.WHITE, _hasard.randf_range(0.7, 1.3), false)
	# Troncs tombés, couverts de mousse et de champignons « étagère ».
	for i in 16:
		var p := _point_au_hasard(Relief.FORET_RAYON - 10.0)
		if not _loin_des_lieux(p, 4.0):
			continue
		var a := _hasard.randf() * TAU
		var l := _hasard.randf_range(6.0, 12.0)
		var d := Vector2(cos(a), sin(a)) * l * 0.5
		var pa := _v(p - d, 0.5)
		var pb := _v(p + d, 0.5)
		_segment(pa, pb, _hasard.randf_range(0.8, 1.2), "ecorce")
		_segment(pa + Vector3(0, 0.45, 0), pb + Vector3(0, 0.45, 0), 0.5, "mousse")
		_boite_solide(Vector3(1.0, 1.0, l), Transform3D(Basis.looking_at((pb - pa).normalized(), Vector3.UP), (pa + pb) * 0.5))
		for k in 3:
			var q := pa.lerp(pb, _hasard.randf_range(0.15, 0.85)) + Vector3(0, 0.2, 0)
			_nature("champignon_etagere", q, 0.0, _hasard.randf() * TAU, 60.0, Color.WHITE, _hasard.randf_range(0.4, 0.7), false)
	# Champignons : ronds de sorcière lumineux (la magie de la forêt) et champignons du kit.
	for i in 110:
		var p := _point_au_hasard(Relief.FORET_RAYON)
		if not _loin_des_lieux(p, -2.0):
			continue
		for k in 3 + _hasard.randi() % 3:
			var q := _v(p + Vector2(_hasard.randf_range(-0.6, 0.6), _hasard.randf_range(-0.6, 0.6)), 0.0)
			var h := _hasard.randf_range(0.15, 0.4)
			_colonne(0.06, h, q + Vector3(0, h * 0.5, 0), "parchemin")
			_boule(Vector3(0.28, 0.12, 0.28) * (0.6 + h * 2.0), q + Vector3(0, h, 0), "champignon")
		if i % 2 == 0:
			_nature("champignons", _v(p + Vector2(1.2, 0.4), -0.02), 0.0, _hasard.randf() * TAU, 55.0, Color.WHITE, _hasard.randf_range(0.8, 1.4), false)
	# Taches de fleurs dans les clairières et au bord des sentiers.
	for i in 70:
		var c: Vector2 = SENTIER[_hasard.randi() % SENTIER.size()] if i % 2 == 0 else _point_au_hasard(Relief.FORET_RAYON - 20.0)
		var p := c + Vector2(_hasard.randf_range(-12, 12), _hasard.randf_range(-12, 12))
		if not _loin_des_lieux(p, -2.0):
			continue
		_nature("fleurs_1" if i % 3 else "fleurs_2", _v(p, -0.05), 0.0, _hasard.randf() * TAU, 60.0, Color.WHITE, _hasard.randf_range(0.6, 1.0), false)


# ---------------------------------------------------------------- échos et entrée

## Les 4 échos de la mission « Les voix de la brume » : des volutes de lumière au-dessus d'un cercle de pierres.
func _echos() -> void:
	for e in ECHOS:
		var c := _v(e, 0.0)
		for i in 6:
			var a := TAU * i / 6.0
			_boule(Vector3(0.6, 0.35, 0.5), c + Vector3(cos(a) * 2.2, 0.1, sin(a) * 2.2), "roche", _ry(a))
		for i in 3:
			_boule(Vector3.ONE * (0.35 - i * 0.08), c + Vector3(sin(i * 2.1) * 0.4, 1.4 + i * 0.5, cos(i * 2.1) * 0.4), "or_lumineux")
		_lumiere(c + Vector3(0, 1.8, 0), Color("ffd890"), 0.8, 7.0)


## L'orée de la forêt, au bout du Pont des Arches : une guirlande de lucioles entre deux grands arbres.
func _entree() -> void:
	var o := Relief.PONT_OUEST + Vector2(-14, 0)
	var gauche := o + Vector2(0, -6.5)
	var droite := o + Vector2(0, 6.5)
	_grand_arbre(gauche, 1.8)
	_grand_arbre(droite, 1.7)
	var a := _v(gauche, 6.0)
	var b := _v(droite, 6.0)
	for k in 14:
		var t := (k + 0.5) / 14.0
		_boule(Vector3.ONE * 0.16, a.lerp(b, t) - Vector3(0, sin(t * PI) * 1.4, 0), "or_lumineux")
	_lumiere(a.lerp(b, 0.5) - Vector3(0, 1.0, 0), Color("ffcf7a"), 1.0, 10.0)


# ---------------------------------------------------------------- habitants de la forêt

const ANIMAUX := "res://modeles/animaux/"
const HABITANTS := "res://modeles/habitants/"
const ANIMS_CERVIDES := {"marche": ["Walk"], "repos": ["Idle", "Eating", "Idle_Headlow", "Idle_2"], "fuite": ["Gallop"], "salut": []}
const ANIMS_RENARD := {"marche": ["Walk"], "repos": ["Idle", "Idle_2", "Idle_2_HeadLow", "Eating"], "fuite": ["Gallop"], "salut": []}
const ANIMS_GENS := {"marche": ["Walk"], "repos": ["Idle", "Idle_Neutral", "Interact"], "fuite": ["Run"], "salut": ["Wave"]}


## Biches et cerfs qui broutent dans les clairières (ils s'enfuient si l'on court vers eux), renards,
## une herboriste près de la mare, un voyageur sur le sentier, un autre qui se repose au pied du Chêne.
func _faune() -> void:
	for troupeau: Vector2 in [Vector2(-470, 40), Vector2(-505, -40), Vector2(-620, 60), Vector2(-560, -120)]:
		var c := _v(troupeau, 0.0)
		for k in 3 + _hasard.randi() % 2:
			var cerf := k == 0 and _hasard.randf() < 0.7
			var p := c + Vector3(_hasard.randf_range(-6, 6), 0, _hasard.randf_range(-6, 6))
			var f := _figurant(ANIMAUX + ("cerf.glb" if cerf else "biche.glb"), 1.9 if cerf else _hasard.randf_range(1.3, 1.5), Figurant.Genre.SAUVAGE, p)
			f.centre = c
			f.rayon = 12.0
			f.vitesse = 0.9
			f.vitesse_fuite = 7.5
			f.pauses = Vector2(4, 12)
			f.anims = ANIMS_CERVIDES
	for i in 4:
		var p := _v(_point_au_hasard(Relief.FORET_RAYON - 30.0), 0.0)
		var f := _figurant(ANIMAUX + "renard.glb", _hasard.randf_range(0.5, 0.6), Figurant.Genre.SAUVAGE, p)
		f.rayon = 25.0
		f.vitesse = 1.4
		f.vitesse_fuite = 6.5
		f.pauses = Vector2(2, 6)
		f.anims = ANIMS_RENARD
	# L'herboriste cueille près de la mare.
	var h := _figurant(HABITANTS + "herboriste.glb", 1.8, Figurant.Genre.HABITANT, _v(Relief.MARE + Vector2(20, 6), 0.0))
	h.rayon = 7.0
	h.pauses = Vector2(4, 10)
	h.anims = ANIMS_GENS
	# Un voyageur fait l'aller-retour entre l'orée et le Chêne Ancien.
	var trajet: Array[Vector3] = []
	for p: Vector2 in SENTIER:
		trajet.append(_v(p, 0.0))
	var v := _figurant(HABITANTS + "voyageur_sac.glb", 1.8, Figurant.Genre.HABITANT, trajet[0])
	v.trajet = trajet
	v.pauses = Vector2(1, 4)
	v.anims = ANIMS_GENS
	# Un autre se repose dans la clairière du Chêne, son chien à ses pieds.
	var r := _figurant(HABITANTS + "voyageur_capuche.glb", 1.8, Figurant.Genre.HABITANT, _v(Relief.FORET + Vector2(17, 6), 0.0))
	r.caches.assign(["Sword"])
	r.rayon = 2.0
	r.pauses = Vector2(8, 16)
	r.point_de_regard = _v(Relief.FORET, 2.0)
	r.anims = ANIMS_GENS
	var chien := _figurant(ANIMAUX + "chien_husky.glb", 0.72, Figurant.Genre.CALME, _v(Relief.FORET + Vector2(18, 8), 0.0))
	chien.maitre = r
	chien.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_2"], "fuite": ["Gallop"], "salut": []}
	# Des chevaux qu'on peut monter : deux à l'orée (bout du Pont des Arches), un au pied du Pont des Lucioles.
	var vers_pont := (Relief.LUCIOLES_HAUT - Relief.LUCIOLES_BAS).normalized()
	var places := [[Vector2(-312, 18), Color(0.62, 0.42, 0.28)], [Vector2(-318, 24), Color.WHITE],
			[Relief.LUCIOLES_BAS - vers_pont * 16.0 + vers_pont.orthogonal() * 8.0, Color(0.35, 0.3, 0.32)]]
	for place: Array in places:
		var c := _figurant(ANIMAUX + "cheval_blanc.glb", 2.25, Figurant.Genre.CALME, _v(place[0], 0.0))
		c.rayon = 4.0
		c.pauses = Vector2(8, 16)
		c.teinte = place[1]
		c.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_2", "Eating", "Idle_Headlow"], "fuite": ["Gallop"], "salut": []}
		c.montable = true


# ---------------------------------------------------------------- lumière dorée (étape 3)

func _lumiere_doree() -> void:
	# Rayons de soleil obliques, dans l'axe du soleil (voir l'ambiance de monde_test.gd).
	var vers_soleil := -(Basis.from_euler(Vector3(deg_to_rad(-25), deg_to_rad(-56), 0)) * Vector3.FORWARD)
	var axe := _selon(vers_soleil)
	var clairieres := [Relief.FORET + Vector2(8, 4), Relief.MARE, Vector2(-380, 8), Vector2(-470, 14), Vector2(-330, -8)]
	for i in 18:
		var p: Vector2 = clairieres[i % clairieres.size()] + Vector2(_hasard.randf_range(-14, 14), _hasard.randf_range(-14, 14))
		var c := _v(p, 0.0) + vers_soleil * 22.0
		var largeur := _hasard.randf_range(2.5, 6.0)
		_quad(Vector2(largeur, 46), "rayon", Transform3D(axe, c))
		_quad(Vector2(largeur, 46), "rayon", Transform3D(axe * _ry(PI * 0.5), c))

	# Lucioles le long des sentiers, autour du Chêne et sur la mare.
	var luciole := _quad_maillage(0.14, _mat_halo(Color(1.8, 1.5, 0.5)))
	for p in SENTIER + SENTIER_MARE:
		_particules(45, 6.0, _v(p, 1.6), Vector3(16, 1.6, 16), luciole, Vector3.ZERO, 0.35)
	_particules(140, 6.0, _v(Relief.FORET, 3.0), Vector3(24, 4, 24), luciole, Vector3(0, 0.05, 0), 0.3)
	_particules(60, 6.0, _v(Relief.MARE, 1.2), Vector3(14, 1.2, 14), luciole, Vector3.ZERO, 0.3)

	# Brume dorée au ras du sol.
	var brume := _quad_maillage(9.0, _mat_halo(Color(1.0, 0.86, 0.62, 0.10), false))
	for p in [Vector2(-350, 0), Vector2(-450, 10), Vector2(-540, 30), Vector2(-500, -80), Vector2(-620, -40), Vector2(-600, 120)]:
		_particules(18, 12.0, _v(p, 1.0), Vector3(30, 0.6, 30), brume, Vector3.ZERO, 0.15)

	# Feuilles dorées qui tombent.
	var feuille := StandardMaterial3D.new()
	feuille.albedo_color = Color("d9b24c")
	feuille.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	feuille.cull_mode = BaseMaterial3D.CULL_DISABLED
	var feuilles := _particules(90, 12.0, _v(Relief.FORET, 18.0), Vector3(60, 4, 60), _quad_maillage(0.18, feuille), Vector3(0, -0.5, 0), 0.6)
	feuilles.angular_velocity_min = -180.0
	feuilles.angular_velocity_max = 180.0
	feuilles.angle_max = 360.0
