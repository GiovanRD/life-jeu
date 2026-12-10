class_name ZoneJardins
extends Batisseur
## Les Jardins du Crépuscule (chapitre 5), d'après la fiche projet :
## « Les ruines d'un ancien palais envahies de fleurs géantes, sous un coucher de soleil éternel.
## C'est d'ici qu'est né l'Oubli. »
##
## Sur un plateau 32 m au-dessus de la Cité, au sommet de l'Escalier du Crépuscule : une allée bordée
## d'un canal mène au palais en ruine (colonnades, arcades effondrées, squelette de coupole), avec
## les fleurs géantes (dont les 5 fleurs fanées de la mission « Le jardin fané ») et, au fond du palais,
## le cœur de l'Oubli d'où sortent les Phalènes grises.

const NB_FLEURS := 40

var _palais: Vector3          # centre du palais (au sol)
var _repere: Basis            # -Z local = vers le fond du palais, +Z = vers l'escalier
var _arrivee: Vector3
var _chemin_lucioles: Vector2  # bout du chemin qui part de l'arrivée du Pont des Lucioles


func construire() -> void:
	_preparer(505)
	var haut := Relief.ESCALIER_HAUT
	var j := Relief.JARDINS
	var p := j + (j - haut).normalized() * 45.0
	_palais = _v(p, 0.0)
	_arrivee = _v(haut, 0.0)
	var vers_escalier := Vector3(haut.x - p.x, 0, haut.y - p.y).normalized()
	_repere = Basis.looking_at(-vers_escalier, Vector3.UP)

	_chemin_lucioles = Relief.LUCIOLES_HAUT + (j - Relief.LUCIOLES_HAUT).normalized() * 70.0
	_belvedere_d_arrivee()
	_allee_et_canal()
	_chemin_du_pont()
	_palais_en_ruine()
	_fleurs_geantes()
	_parterres()
	_statues()
	if kit_present():
		_vegetation_kit()
	_faune()
	_terminer()
	if etape >= 3:
		_crepuscule()


func _v(p: Vector2, dy := 0.0) -> Vector3:
	return Vector3(p.x, _sol(p.x, p.y) + dy, p.y)


## Point du palais en coordonnées locales (x à droite, y en haut, z vers l'escalier).
func _l(x: float, y: float, z: float) -> Vector3:
	return _palais + _repere * Vector3(x, y, z)


func _xz(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


# ---------------------------------------------------------------- arrivée de l'escalier

func _belvedere_d_arrivee() -> void:
	var c := _arrivee
	_objet(_cylindre(9.0, 9.4, 1.0, 40), "ruine", Transform3D(Basis(), c + Vector3(0, -0.45, 0)))
	_tore(8.6, 9.2, c + Vector3(0, 0.08, 0), "or")
	var forme := CylinderShape3D.new()
	forme.radius = 9.2
	forme.height = 1.0
	_solide(forme, Transform3D(Basis(), c + Vector3(0, -0.5, 0)))
	# Balustrade en arc, cassée par endroits, tournée vers la Cité.
	var vers_cite := Vector3(-c.x, 0, -c.z).normalized()
	var a0 := atan2(vers_cite.z, vers_cite.x)
	for k in 9:
		if k == 2 or k == 6:
			continue      # morceaux tombés
		var a := a0 + (k - 4) * 0.16
		var b := a + 0.16
		var pa := c + Vector3(cos(a), 0, sin(a)) * 8.8
		var pb := c + Vector3(cos(b), 0, sin(b)) * 8.8
		if k == 4:
			continue      # ouverture : c'est par là qu'arrive l'escalier
		_balustrade(pa, pb, "ruine")
	_lumiere(c + Vector3(0, 3, 0), Color("ffb070"), 1.2, 14.0)


# ---------------------------------------------------------------- chemin du Pont des Lucioles

## Un chemin de dalles disjointes, de l'arrivée du Pont des Lucioles vers le cœur des jardins.
func _chemin_du_pont() -> void:
	var a := Relief.LUCIOLES_HAUT
	var b := _chemin_lucioles
	var d := b - a
	var base := Basis.looking_at(Vector3(d.x, 0, d.y).normalized(), Vector3.UP)
	var n := int(d.length() / 1.6)
	for k in n:
		var p := a + d * ((k + 0.5) / n) + Vector2(_hasard.randf_range(-0.6, 0.6), 0).rotated(d.angle())
		for s: float in [-1.0, 1.0]:
			var q := p + Vector2(0, s * 0.85).rotated(d.angle()) + Vector2(_hasard.randf_range(-0.2, 0.2), 0)
			_bloc(Vector3(1.4, 0.2, 1.3), _v(q, 0.02), "ruine", false, base * _ry(_hasard.randf_range(-0.2, 0.2)))
	for k in 4:
		var p := a + d * ((k + 0.5) / 4.0) + Vector2(0, 3.2 * (1.0 if k % 2 == 0 else -1.0)).rotated(d.angle())
		_bloc(Vector3(0.7, 2.0, 0.7), _v(p, 1.0), "ruine")
		_boule(Vector3.ONE * 0.5, _v(p, 2.3), "or_lumineux")


# ---------------------------------------------------------------- allée et canal

func _allee_et_canal() -> void:
	var debut := _arrivee
	var fin := _l(0, 0, 26)
	var d := fin - debut
	d.y = 0
	var base := Basis.looking_at(d.normalized(), Vector3.UP)
	var n := int(d.length() / 6.0)
	for k in n:
		var t := (k + 0.5) / n
		var p2 := _xz(debut.lerp(fin, t))
		var c := _v(p2, 0.0)
		# Dallage de part et d'autre du canal.
		for s: float in [-1.0, 1.0]:
			_bloc(Vector3(3.4, 0.3, 6.1), c + base.x * s * 3.0 + Vector3(0, -0.1, 0), "paves", false, base)
			_bloc(Vector3(0.35, 0.5, 6.1), c + base.x * s * 1.4 + Vector3(0, 0.0, 0), "ruine", false, base)
		_lot(_quad_sol_unite, "eau", _t(c + Vector3(0, -0.12, 0), Vector3(2.5, 1, 6.1), base))
		# Bornes et lanternes de pierre tous les 18 m ; une sur trois est renversée.
		if k % 3 == 1:
			for s: float in [-1.0, 1.0]:
				var q := c + base.x * s * 5.2
				if (k + int(s)) % 4 == 0:
					_bloc(Vector3(0.7, 0.7, 2.2), q + Vector3(0, 0.3, 0), "ruine_sombre", false, base * Basis(Vector3.RIGHT, 0.2))
				else:
					_bloc(Vector3(0.7, 2.2, 0.7), q + Vector3(0, 1.1, 0), "ruine")
					_boule(Vector3.ONE * 0.5, q + Vector3(0, 2.5, 0), "or_lumineux")

	# Grand bassin de reflet devant le palais.
	var bassin := _l(0, 0, 33)
	_bloc(Vector3(18, 0.6, 12), bassin + Vector3(0, -0.4, 0), "ruine", false, _repere)
	_lot(_quad_sol_unite, "eau", _t(bassin + Vector3(0, -0.05, 0), Vector3(16.4, 1, 10.4), _repere))
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(0.8, 0.8, 12.6), bassin + _repere.x * s * 9.0 + Vector3(0, 0.1, 0), "ruine", true, _repere)
	_bloc(Vector3(18.6, 0.8, 0.8), bassin + _repere.z * 6.0 + Vector3(0, 0.1, 0), "ruine", true, _repere)
	_lumiere(bassin + Vector3(0, 2, 0), Color("ff9fbd"), 0.8, 14.0)


# ---------------------------------------------------------------- le palais en ruine

func _palais_en_ruine() -> void:
	var b := _repere
	# Socle et marches.
	_bloc(Vector3(50, 2.0, 46), _l(0, 0.4, 0), "ruine", true, b)
	for i in 4:
		_bloc(Vector3(20, 0.35 * (i + 1), 1.0), _l(0, 0.35 * (i + 1) * 0.5 - 0.6, 24.5 - i), "ruine", false, b)
	_boite_solide(Vector3(20, 0.4, 5.5), Transform3D(b * Basis(Vector3.RIGHT, -atan2(1.4, 4.0)), _l(0, 0.55, 24.2)))
	var y := 1.4    # niveau du sol du palais

	# Façade : arcades, deux sont tombées et ont laissé des gravats.
	var arcade := Formes.arcade(7.0, 10.0, 5.0, 5.0, 1.4)
	for k in 6:
		var x := -17.5 + 7.0 * k
		if k == 1 or k == 4:
			for g in 6:
				var t := Vector3(_hasard.randf_range(0.8, 2.2), _hasard.randf_range(0.6, 1.4), _hasard.randf_range(0.8, 2.0))
				_bloc(t, _l(x + _hasard.randf_range(-3, 3), y + t.y * 0.4, 20 + _hasard.randf_range(-3, 4)), "ruine_sombre", true, b * _ry(_hasard.randf() * TAU))
			continue
		_lot(arcade, "ruine", Transform3D(b, _l(x, y, 20)))
		_boite_solide(Vector3(1.0, 10.0, 1.4), Transform3D(b, _l(x - 3.0, y + 5.0, 20)))
		_boite_solide(Vector3(1.0, 10.0, 1.4), Transform3D(b, _l(x + 3.0, y + 5.0, 20)))

	# Colonnades latérales : colonnes entières, brisées, ou couchées dans l'herbe.
	for s: float in [-1.0, 1.0]:
		for k in 9:
			var z := -18.0 + k * 4.5
			var p := _l(s * 19.0, y, z)
			var tirage := _hasard.randf()
			if tirage < 0.55:
				_colonne(1.3, 9.0, p + Vector3(0, 4.5, 0), "ruine", true)
				_bloc(Vector3(1.8, 0.6, 1.8), p + Vector3(0, 9.3, 0), "ruine", false, b)
			elif tirage < 0.85:
				var h := _hasard.randf_range(2.0, 6.0)
				_colonne(1.3, h, p + Vector3(0, h * 0.5, 0), "ruine", true)
				if _hasard.randf() < 0.3:
					_glycine(p + Vector3(0, h, 0))
				else:
					_boule(Vector3(1.5, 0.6, 1.5), p + Vector3(0, h, 0), "mousse")
			else:
				var dir := b * Vector3(s, 0, _hasard.randf_range(-0.5, 0.5))
				var a := _l(s * 21.0, y + 0.65, z)
				_segment(a, a + dir.normalized() * 8.0, 1.3, "ruine")
			_bloc(Vector3(1.8, 0.5, 1.8), p + Vector3(0, 0.25, 0), "ruine", false, b)
		# Architrave, entière par morceaux seulement.
		for k in 4:
			if _hasard.randf() < 0.6:
				_bloc(Vector3(1.6, 1.0, 9.0), _l(s * 19.0, y + 10.1, -15.75 + k * 9.0), "ruine", false, b)

	# Mur du fond, percé de hautes fenêtres vides.
	for k in 7:
		var x := -18.0 + k * 6.0
		var h := 14.0 if k % 2 == 0 else _hasard.randf_range(6.0, 12.0)
		_bloc(Vector3(2.0, h, 2.0), _l(x, y + h * 0.5, -21.5), "ruine")
		if k < 6:
			var hm := minf(h, 4.0)
			_bloc(Vector3(4.0, hm, 1.2), _l(x + 3.0, y + hm * 0.5, -21.5), "ruine_sombre")

	# Squelette de coupole : un anneau sur colonnes, et des nervures dont certaines sont brisées.
	var centre := _l(0, y, -4)
	var rayon := 11.0
	for k in 10:
		var a := TAU * k / 10.0
		_colonne(1.0, 10.0, centre + Vector3(cos(a) * rayon, 5.0, sin(a) * rayon), "ruine", true)
	_tore(rayon - 0.5, rayon + 0.5, centre + Vector3(0, 10.2, 0), "ruine")
	for k in 10:
		if k == 2 or k == 7 or k == 8:
			continue
		var a := TAU * k / 10.0
		var morceaux := 2 if k == 5 else 4
		var precedent := centre + Vector3(cos(a) * rayon, 10.2, sin(a) * rayon)
		for m in morceaux:
			var angle := PI * 0.5 * (m + 1) / 4.0
			var suivant := centre + Vector3(cos(a) * rayon * cos(angle), 10.2 + rayon * sin(angle), sin(a) * rayon * cos(angle))
			_segment(precedent, suivant, 0.7, "ruine")
			precedent = suivant
	_boule(Vector3(2.0, 1.0, 2.0), centre + Vector3(0, 10.2 + rayon, 0), "or")

	# Au fond : l'estrade du trône brisé et le cœur de l'Oubli.
	_bloc(Vector3(12, 2.2, 7), _l(0, y + 1.1, -16), "ruine", true, b)
	_bloc(Vector3(3, 4.5, 1.2), _l(0, y + 4.4, -18.5), "ruine_sombre", false, b)
	_bloc(Vector3(3.4, 1.2, 2.6), _l(0, y + 2.8, -17.3), "ruine_sombre", false, b)
	_boule(Vector3.ONE * 3.2, _l(0, y + 9.0, -16), "oubli")
	_tore(2.4, 2.7, _l(0, y + 9.0, -16), "oubli", b * Basis(Vector3.RIGHT, 0.4))
	_lumiere(_l(0, y + 7.0, -12), Color("8a6cff"), 0.9, 14.0)

	# Gravats autour du palais.
	for i in 40:
		var a := _hasard.randf() * TAU
		var r := _hasard.randf_range(22.0, 34.0)
		var t := Vector3(_hasard.randf_range(0.6, 2.0), _hasard.randf_range(0.4, 1.2), _hasard.randf_range(0.6, 2.0))
		var p := _palais + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _sol(p.x, p.z) + t.y * 0.3
		_bloc(t, p, "ruine_sombre" if i % 3 == 0 else "ruine", false, _ry(_hasard.randf() * TAU))


# ---------------------------------------------------------------- fleurs géantes

func _fleurs_geantes() -> void:
	var placees: Array[Vector2] = []
	# Les 5 fleurs fanées, devant le palais : la mission les fait refleurir.
	for k in 5:
		var p := _xz(_l(-16.0 + k * 8.0, 0, 42.0 + (k % 2) * 5.0))
		placees.append(p)
		_fleur(p, _hasard.randf_range(6.0, 8.0), "petale_fane", true)
	var essais := 0
	while placees.size() < NB_FLEURS + 5 and essais < 1500:
		essais += 1
		var a := _hasard.randf() * TAU
		var p := Relief.JARDINS + Vector2(cos(a), sin(a)) * sqrt(_hasard.randf()) * (Relief.JARDINS_RAYON + 20.0)
		if _xz(_palais).distance_to(p) < 34.0 or p.distance_to(_xz(_arrivee)) < 14.0 or not _plantable(p, 2.0):
			continue
		if Relief._distance_segment(p, _xz(_arrivee), _xz(_l(0, 0, 26))) < 9.0:
			continue
		var libre := true
		for q in placees:
			if q.distance_to(p) < 9.0:
				libre = false
				break
		if not libre:
			continue
		placees.append(p)
		var mats := ["petale_rose", "petale_orange", "petale_violet"]
		_fleur(p, _hasard.randf_range(4.0, 13.0), mats[_hasard.randi() % 3], false)


func _fleur(p: Vector2, hauteur: float, petale: String, fanee: bool) -> void:
	var pied := _v(p, -0.3)
	var courbe := Vector3(_hasard.randf_range(-1.5, 1.5), 0, _hasard.randf_range(-1.5, 1.5))
	var milieu := pied + Vector3(0, hauteur * 0.55, 0) + courbe * 0.4
	var sommet := pied + Vector3(0, hauteur, 0) + courbe
	if fanee:
		sommet = milieu + Vector3(courbe.x, hauteur * 0.25, courbe.z).normalized() * hauteur * 0.45
		sommet.y = milieu.y + hauteur * 0.15
	var tige := "petale_fane" if fanee else "tige"
	var epaisseur := 0.25 + hauteur * 0.035
	_segment(pied, milieu, epaisseur, tige)
	_segment(milieu, sommet, epaisseur * 0.85, tige)
	var forme := CylinderShape3D.new()
	forme.radius = epaisseur * 0.6
	forme.height = hauteur * 0.5
	_solide(forme, Transform3D(Basis(), pied + Vector3(0, hauteur * 0.25, 0)))
	# Feuilles.
	for i in 3:
		var a := _hasard.randf() * TAU
		var h := pied.lerp(milieu, _hasard.randf_range(0.2, 0.9))
		var t := 0.8 + hauteur * 0.18
		_boule(Vector3(t * 0.45, 0.08, t), h + _ry(a) * Vector3(0, 0.1, -t * 0.45), tige, _ry(a) * Basis(Vector3.RIGHT, 0.35))
	# Corolle : un cœur doré et des pétales qui s'ouvrent (ou pendent, si la fleur est fanée).
	var axe := (sommet - milieu).normalized() if fanee else Vector3.UP.lerp(courbe.normalized() * 0.3, 0.3).normalized()
	var base_tete := _selon(axe)
	var t := 1.2 + hauteur * 0.22
	_boule(Vector3(t * 0.6, t * 0.4, t * 0.6), sommet, "petale_fane" if fanee else "coeur_fleur", base_tete)
	var nb := 7
	for i in nb:
		var a := TAU * i / nb
		var ouverture := 0.35 if not fanee else -0.9
		var b := base_tete * _ry(a) * Basis(Vector3.RIGHT, ouverture)
		_boule(Vector3(t * 0.55, 0.12, t * 1.3), sommet + base_tete * (_ry(a) * Vector3(0, 0, -t * 0.6)), petale, b)


func _parterres() -> void:
	# Haies basses des anciens parterres, interrompues par endroits, remplies de petites fleurs.
	var base := _repere
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var c := _l(s * 26.0, 0, 34.0 + k * 13.0)
			c.y = _sol(c.x, c.z)
			for cote in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				if _hasard.randf() < 0.25:
					continue
				var longueur := 10.0
				var taille := Vector3(longueur, 1.1, 0.9) if cote.x == 0.0 else Vector3(0.9, 1.1, longueur)
				_bloc(taille, c + base * (cote * 5.0) + Vector3(0, 0.45, 0), "haie", true, base)
			for i in 26:
				var q := c + base * Vector3(_hasard.randf_range(-4, 4), 0, _hasard.randf_range(-4, 4))
				q.y = _sol(q.x, q.z) + 0.25
				var mats := ["fleurs_roses", "fleurs", "petale_orange", "petale_violet"]
				_boule(Vector3.ONE * _hasard.randf_range(0.3, 0.55), q, mats[i % 4])


func _statues() -> void:
	# Papillons de pierre sur leurs socles ; l'un a perdu une aile.
	var places := [_l(-12, 0, 44), _l(12, 0, 44), _l(-12, 0, 70), _l(12, 0, 70)]
	for k in places.size():
		var p: Vector3 = places[k]
		p.y = _sol(p.x, p.z)
		_bloc(Vector3(1.6, 2.4, 1.6), p + Vector3(0, 1.2, 0), "ruine")
		_boule(Vector3(0.35, 1.6, 0.35), p + Vector3(0, 3.2, 0), "ruine")
		for s: float in [-1.0, 1.0]:
			if k == 2 and s > 0.0:
				_boule(Vector3(0.2, 1.4, 1.1), p + Vector3(1.4, 0.2, 0.6), "ruine_sombre", Basis(Vector3.FORWARD, 1.4))
				continue
			var aile := _repere * Basis(Vector3.FORWARD, s * 0.35)
			_boule(Vector3(2.2, 2.6, 0.18), p + _repere * Vector3(s * 1.2, 3.6, 0), "ruine", aile)


# ---------------------------------------------------------------- végétation (kit nature)

# Couleur moyenne des feuillages du plateau, sous le coucher de soleil éternel.
const ROSE := Color("f2a2c9")
const VIOLET := Color("b58be3")
const ORANGE := Color("f0a062")


## Vrai si on peut planter en p : ni sur le palais, ni sur l'allée, le bassin ou l'arrivée de l'escalier.
func _plantable(p: Vector2, marge := 0.0) -> bool:
	if not Relief.dans_region(p.x, p.y, 6.0):
		return false
	# L'arrivée du Pont des Lucioles et son chemin.
	if Relief._distance_segment(p, Relief.LUCIOLES_HAUT, _chemin_lucioles) < 6.0 + marge:
		return false
	if p.distance_to(_xz(_palais)) < 31.0 + marge or p.distance_to(_xz(_arrivee)) < 13.0 + marge:
		return false
	if Relief._distance_segment(p, _xz(_arrivee), _xz(_l(0, 0, 26))) < 8.0 + marge:
		return false
	return p.distance_to(_xz(_l(0, 0, 33))) > 12.0 + marge


func _vegetation_kit() -> void:
	# L'allée : des cerisiers en fleurs de chaque côté, comme au Jardin des Cerisiers de la Cité.
	var debut := _arrivee
	var fin := _l(0, 0, 26)
	var d := fin - debut
	d.y = 0
	var cote := d.normalized().cross(Vector3.UP)
	var n := int(d.length() / 13.0)
	for k in n:
		var t := (k + 0.6) / n
		for s: float in [-1.0, 1.0]:
			var p := _xz(debut.lerp(fin, t) + cote * s * 8.5)
			_cerisier(_v(p, -0.1), _hasard.randf_range(0.85, 1.05))
			for i in 4:
				var q := p + Vector2(_hasard.randf_range(-2.5, 2.5), _hasard.randf_range(-2.5, 2.5))
				_nature("trefle_1" if i % 2 else "herbe_fine_1", _v(q, -0.05), 0.0, _hasard.randf() * TAU, 50.0, Color.WHITE, 0.9, false)

	# Arbres du plateau, feuillages roses, violets et orangés du coucher de soleil éternel.
	var places: Array[Vector2] = []
	var essais := 0
	while places.size() < 34 and essais < 2000:
		essais += 1
		var a := _hasard.randf() * TAU
		var p := Relief.JARDINS + Vector2(cos(a), sin(a)) * _hasard.randf_range(60.0, Relief.JARDINS_RAYON + 28.0)
		if not _plantable(p, 6.0):
			continue
		var libre := true
		for q in places:
			if q.distance_to(p) < 14.0:
				libre = false
				break
		if not libre:
			continue
		places.append(p)
		var teintes := [ROSE, VIOLET, ORANGE, ROSE]
		var famille := KIT_TORDUS if places.size() % 3 != 0 else KIT_ARBRES
		_arbre_kit(famille, _v(p, 0.0), _hasard.randf_range(12.0, 20.0), teintes[places.size() % 4])
		for i in 3:
			var q := p + Vector2(_hasard.randf_range(-4, 4), _hasard.randf_range(-4, 4))
			_nature("buisson_fleuri" if i == 0 else "fleurs_1", _v(q, -0.1), 0.0, _hasard.randf() * TAU, 70.0, teintes[(places.size() + i) % 4], _hasard.randf_range(0.7, 1.1), false)

	# Autour du palais, là où est né l'Oubli : des arbres morts, gris, et des rochers effondrés.
	for k in 9:
		var a := PI * 0.15 + PI * 0.7 * k / 8.0
		var p := _xz(_l(cos(a) * 40.0, 0, -sin(a) * 40.0))
		if not _plantable(p, 2.0):
			continue
		_arbre_kit(KIT_MORTS, _v(p, 0.0), _hasard.randf_range(9.0, 14.0))
	for k in 16:
		var a := _hasard.randf() * TAU
		var p := _xz(_palais) + Vector2(cos(a), sin(a)) * _hasard.randf_range(30.0, 45.0)
		if not _plantable(p, -1.0):
			continue
		var h := _hasard.randf_range(0.8, 2.0)
		_nature(KIT_ROCHERS[k % 3], _v(p, -0.3 * h), h, _hasard.randf() * TAU)

	# Parterres : massifs fleuris dans les anciennes haies.
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var c := _l(s * 26.0, 0, 34.0 + k * 13.0)
			var teintes := [ROSE, VIOLET, ORANGE]
			for i in 5:
				var q := c + _repere * Vector3(_hasard.randf_range(-3.5, 3.5), 0, _hasard.randf_range(-3.5, 3.5))
				_nature("fleurs_1" if i % 2 else "buisson_fleuri", _v(_xz(q), -0.1), 0.0, _hasard.randf() * TAU, 70.0,
						teintes[(k + i) % 3], _hasard.randf_range(0.6, 0.9), false)
			# Pas japonais qui relient le parterre à l'allée.
			for i in 4:
				var q := _l(s * (20.0 - i * 2.3), 0, 34.0 + k * 13.0 + _hasard.randf_range(-0.4, 0.4))
				_nature("pas_japonais", _v(_xz(q), 0.0), 0.0, _hasard.randf() * TAU, 60.0, Color.WHITE, 1.0, false)

	# Herbes folles sur tout le plateau.
	var faites := 0
	while faites < 1800:
		var a := _hasard.randf() * TAU
		var p := Relief.JARDINS + Vector2(cos(a), sin(a)) * sqrt(_hasard.randf()) * (Relief.JARDINS_RAYON + 32.0)
		if not _plantable(p, -3.0):
			continue
		faites += 1
		_nature(KIT_HERBES[faites % KIT_HERBES.size()], _v(p, -0.05), 0.0, _hasard.randf() * TAU, 45.0,
				Color.WHITE, _hasard.randf_range(0.7, 1.2), false)


# ---------------------------------------------------------------- habitants des Jardins

const ANIMAUX := "res://modeles/animaux/"
const HABITANTS := "res://modeles/habitants/"
const ANIMS_GENS := {"marche": ["Walk"], "repos": ["Idle", "Idle_Neutral", "Interact"], "fuite": ["Run"], "salut": ["Wave"]}


## Deux chevaux blancs et des biches qui paissent entre les parterres, un jardinier qui soigne les fleurs,
## des visiteurs qui remontent l'allée, et le vieux mage, gardien des Jardins, sur le belvédère.
func _faune() -> void:
	for i in 2:
		var p := _l(_hasard.randf_range(-40, 40), 0, _hasard.randf_range(60, 90))
		var f := _figurant(ANIMAUX + "cheval_blanc.glb", 2.25, Figurant.Genre.CALME, p)
		f.rayon = 18.0
		f.pauses = Vector2(6, 14)
		f.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_2", "Eating", "Idle_Headlow"], "fuite": ["Gallop"], "salut": []}
		f.montable = true
	for i in 3:
		var a := TAU * i / 3.0 + 0.4
		var p := _v(Relief.JARDINS + Vector2(cos(a), sin(a)) * 95.0, 0.0)
		var f := _figurant(ANIMAUX + "biche.glb", 1.4, Figurant.Genre.SAUVAGE, p)
		f.rayon = 14.0
		f.vitesse = 0.9
		f.vitesse_fuite = 7.0
		f.pauses = Vector2(5, 12)
		f.anims = {"marche": ["Walk"], "repos": ["Idle", "Eating", "Idle_Headlow"], "fuite": ["Gallop"], "salut": []}
	# Le jardinier passe de parterre en parterre.
	var trajet: Array[Vector3] = []
	for k in 5:
		trajet.append(_l(-21.0 + (k % 2) * 42.0, 0, 34.0 + k * 13.0))
	for i in trajet.size():
		trajet[i].y = _sol(trajet[i].x, trajet[i].z)
	var j := _figurant(HABITANTS + "fermier.glb", 1.78, Figurant.Genre.HABITANT, trajet[0])
	j.trajet = trajet
	j.pauses = Vector2(5, 10)
	j.anims = ANIMS_GENS
	# Des visiteurs qui remontent l'allée jusqu'au palais.
	for i in 2:
		var allee: Array[Vector3] = []
		for k in 4:
			var q := _arrivee.lerp(_l(0, 0, 26), k / 3.0) + _repere.x * (3.0 if i == 0 else -3.0)
			q.y = _sol(q.x, q.z)
			allee.append(q)
		var v := _figurant(HABITANTS + ("villageois.glb" if i == 0 else "noble.glb"), 1.78, Figurant.Genre.HABITANT, allee[i + 1])
		v.trajet = allee
		v.pauses = Vector2(2, 6)
		v.anims = ANIMS_GENS
	# Le vieux mage, gardien des Jardins, contemple la Cité depuis le belvédère.
	var vers_cite := Vector3(-_arrivee.x, 0, -_arrivee.z).normalized()
	var m := _figurant(HABITANTS + "mage.glb", 2.4, Figurant.Genre.HABITANT, _arrivee + vers_cite * 5.0 + _repere.x * 3.0)
	m.rayon = 1.5
	m.pauses = Vector2(10, 20)
	m.point_de_regard = _arrivee + vers_cite * 60.0
	m.anims = {"marche": ["Walk"], "repos": ["Idle"], "fuite": ["Run"], "salut": ["Spell1"]}


# ---------------------------------------------------------------- crépuscule éternel (étape 3)

func _crepuscule() -> void:
	var c := _v(Relief.JARDINS, 0.0)
	# Pétales roses et orangés portés par le vent.
	var petale := StandardMaterial3D.new()
	petale.albedo_color = Color("ff9fcf")
	petale.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	petale.cull_mode = BaseMaterial3D.CULL_DISABLED
	var maillage := _quad_maillage(0.2, petale)
	for k in 5:
		var a := TAU * k / 5.0
		var p := c + Vector3(cos(a) * 60.0, 8.0, sin(a) * 60.0)
		var e := _particules(70, 12.0, p, Vector3(40, 6, 40), maillage, Vector3(0.4, -0.3, 0.2), 0.8)
		e.angular_velocity_min = -200.0
		e.angular_velocity_max = 200.0
		e.angle_max = 360.0
	# Poussière d'or au-dessus des fleurs.
	_particules(160, 9.0, c + Vector3(0, 4, 0), Vector3(110, 4, 110), _quad_maillage(0.12, _mat_halo(Color(2.0, 1.4, 0.7))), Vector3(0, 0.06, 0), 0.25)
	# Les Phalènes grises qui tournent autour du cœur de l'Oubli.
	var phalene := _quad_maillage(0.5, _mat_papillon(Color(0.55, 0.52, 0.62), 0.5))
	var e := _particules(40, 10.0, _l(0, 9.0, -16), Vector3(8, 5, 8), phalene, Vector3.ZERO, 1.2)
	e.tangential_accel_min = 0.6
	e.tangential_accel_max = 1.2
	# Brume rose au ras des parterres.
	var brume := _quad_maillage(10.0, _mat_halo(Color(1.0, 0.75, 0.8, 0.09), false))
	_particules(30, 12.0, c + Vector3(0, 1.0, 0), Vector3(90, 0.6, 90), brume, Vector3.ZERO, 0.15)
	# Quelques fleurs géantes brillent doucement.
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		_lumiere(c + Vector3(cos(a) * 70.0, 9.0, sin(a) * 70.0), Color("ffb07a"), 1.0, 22.0)
