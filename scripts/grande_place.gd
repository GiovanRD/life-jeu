class_name GrandePlace
extends Batisseur
## La Grande Place de la Cité de la Chrysalide, d'après la fiche projet (page « La Cité de la Chrysalide »
## et visuel « grande_place ») : dallage brillant incrusté d'or, fontaine LIFE à trois vasques, grand escalier
## vers la terrasse, monument gothique aux ailes de papillon en vitrail, viaducs à arcades, cascades,
## glycines, lanternes, maisons de la Cité, et les lieux de la Cité (scène des danses, tableau des quêtes,
## portail des papillons, atelier des tenues, belvédères).
##
## Elle se construit par étapes (`etape`) :
##   1 = blocs gris (volumes et distances seulement) ;
##   2 = + matériaux et textures ;
##   3 = + lumières, ombres, reflets et effets (papillons, pétales, jets d'eau, brume).
##
## Pour rester léger sur iPhone, les objets répétés (balustres, dalles de marches, maisons, arbres…)
## sont regroupés en MultiMesh : un seul appel de dessin par type d'objet et par matériau.

# Repères (mètres, origine au centre de la place, -Z = vers le monument).
const FONTAINE := Vector3(0, 0, -8)
const T := 6.0                       # hauteur de la terrasse du monument
const Z_ESCALIER := -21.5            # pied du grand escalier
const Z_TERRASSE := -34.0            # bord de la terrasse
const Z_MONUMENT := -52.0
const X_VIADUC := 39.0
const Z_SORTIE := 13.0               # sorties latérales de la place (Rue de la Porte, Rue des Lanternes)
const DEMI_SORTIE := 3.2

# Modèles 3D importés (allégés par outils/alleger_modeles.gd). S'ils manquent, on construit en formes simples.
const M_CATHEDRALE := "res://modeles/ville/cathedrale.glb"
const M_CATHEDRALE_LOIN := "res://modeles/ville/cathedrale_loin.res"
const M_FONTAINE := "res://modeles/ville/fontaine.glb"
const M_KIOSQUE := "res://modeles/ville/pavillon_a.glb"
const LARGEUR_CATHEDRALE := 57.0
const Z_CATHEDRALE := -60.0
const DIAMETRE_FONTAINE := 13.4

var fragment: Node3D
var _hauteur_fragment := 6.4
var _hauteur_jet := 5.3
var _centre_monument := Vector3(0, T + 20, Z_MONUMENT + 6)
## Pointe de la flèche du monument (repère de la place) : le papillon de l'intro s'y pose.
var sommet_monument := Vector3(0, T + 44.2, Z_MONUMENT + 2)
## Bancs autour de la fontaine (repère de la place) : +Z de la base = devant le banc.
var bancs: Array[Transform3D] = []


func construire() -> void:
	_preparer(2026)
	_dallage()
	_fontaine()
	_escalier_et_terrasse()
	if maillage_modele(M_CATHEDRALE) and etape >= 1:
		_cathedrale()
	else:
		_monument()
	_viaducs_et_cascades()
	_balustrades()
	_lanternes()
	_vegetation()
	_lieux_de_la_cite()
	_terminer()
	if etape >= 3:
		_effets()


func _process(delta: float) -> void:
	if fragment:
		fragment.rotate_y(delta * 0.8)
		fragment.position.y = FONTAINE.y + _hauteur_fragment + sin(Time.get_ticks_msec() / 600.0) * 0.15


## Le monument aux ailes de papillon (modèle importé) sur la terrasse, face à la place.
func _cathedrale() -> void:
	var m := maillage_modele(M_CATHEDRALE)
	var s := LARGEUR_CATHEDRALE / m.get_aabb().size.x
	var pied := Vector3(0, T, Z_CATHEDRALE)
	var mi := _modele(M_CATHEDRALE, Basis.from_scale(Vector3.ONE * s), pied, M_CATHEDRALE_LOIN, 260.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var t := m.get_aabb().size * s
	_centre_monument = Vector3(0, T + t.y * 0.6, Z_CATHEDRALE + t.z * 0.5 + 2.0)
	# Pointe de la flèche : le point le plus haut du modèle.
	var boite := m.get_aabb()
	var decal := Vector3(boite.get_center().x, boite.position.y, boite.get_center().z)
	var haut := -INF
	for surface in m.get_surface_count():
		for p: Vector3 in m.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if p.y > haut:
				haut = p.y
				sommet_monument = pied + (p - decal) * s
	# On ne peut pas entrer : un volume solide sous le bâtiment.
	_boite_solide(Vector3(t.x * 0.62, t.y * 0.5, t.z * 0.85), Transform3D(Basis(), pied + Vector3(0, t.y * 0.25, 0)))
	_boite_solide(Vector3(t.x * 0.92, t.y * 0.2, t.z * 0.7), Transform3D(Basis(), pied + Vector3(0, t.y * 0.1, 0)))
	# Lumières : portail violet, ailes orangées au soleil couchant, cristal au sommet.
	_lumiere(Vector3(0, T + 6.0, Z_CATHEDRALE + t.z * 0.5 + 4.0), Color("d58cff"), 1.6, 14.0)
	for c: float in [-1.0, 1.0]:
		_lumiere(Vector3(c * t.x * 0.3, T + t.y * 0.6, Z_CATHEDRALE + t.z * 0.5 + 6.0), Color("ff9a5a"), 2.0, 26.0)
	_lumiere(Vector3(0, T + t.y * 0.95, Z_CATHEDRALE + 4.0), Color("ffc060"), 2.5, 30.0)
	# Parvis : cyprès de part et d'autre.
	for c: float in [-1.0, 1.0]:
		for x: float in [31.0, 37.0]:
			_cypres(Vector3(c * x, T, Z_CATHEDRALE + 10.0 - (x - 31.0)), 6.5)


## Rideau d'eau cylindrique (eau qui déborde d'une vasque).
func _rideau(rayon: float, haut: float, bas: float) -> void:
	var c := CylinderMesh.new()
	c.top_radius = rayon
	c.bottom_radius = rayon * 1.04
	c.height = haut - bas
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 40
	_objet(c, "cascade", Transform3D(Basis(), FONTAINE + Vector3(0, (haut + bas) * 0.5, 0)))



# ---------------------------------------------------------------- la place

## Dallage en carreaux de ~12 m : sur mobile, chaque objet ne reçoit que 8 lumières ;
## découper le sol permet à chaque lanterne d'éclairer sa zone.
func _dallage() -> void:
	var nx := 6
	var nz := 6
	var largeur := 73.0
	var profondeur := 68.0
	for i in nx:
		for j in nz:
			var taille := Vector3(largeur / nx, 1.0, profondeur / nz)
			var pos := Vector3(-largeur * 0.5 + taille.x * (i + 0.5), -0.45, 34.0 - taille.z * (j + 0.5))
			var mi := _objet(_boite_unite, "dalles", _t(pos, taille))
			mi.name = "Dalles"
			var forme := BoxShape3D.new()
			forme.size = taille
			_solide(forme, Transform3D(Basis(), pos))


func _fontaine() -> void:
	var f := FONTAINE
	if maillage_modele(M_FONTAINE):
		_fontaine_modele()
	else:
		_fontaine_formes()
	# Le fragment de souvenir qui flotte au-dessus de la fontaine.
	var prisme := PrismMesh.new()
	prisme.size = Vector3(0.6, 0.9, 0.6)
	fragment = _objet(prisme, "or_lumineux", Transform3D(Basis(), f + Vector3(0, _hauteur_fragment, 0)))
	if etape >= 3:
		var halo := OmniLight3D.new()
		halo.light_color = Color("ffb547")
		halo.light_energy = 2.5
		halo.omni_range = 10.0
		fragment.add_child(halo)
	_lumiere(f + Vector3(0, 1.4, 0), Color("9fd8ff"), 0.8, 8.0)   # lueur de l'eau
	# Quatre bancs autour de la fontaine, tournés vers elle.
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var p := f + Vector3(cos(a), 0, sin(a)) * 11.5
		var vers := (f - p).normalized()
		_banc(p, _ry(atan2(vers.x, vers.z)))
		bancs.append(Transform3D(_ry(atan2(vers.x, vers.z)), p))


## Fontaine importée : bassin à trois vasques ; on y ajoute l'eau animée, les collisions et le jet.
func _fontaine_modele() -> void:
	var f := FONTAINE
	var m := maillage_modele(M_FONTAINE)
	var boite := m.get_aabb()
	var s := DIAMETRE_FONTAINE / boite.size.x
	_modele(M_FONTAINE, Basis.from_scale(Vector3.ONE * s), f)
	var haut := boite.size.y * s
	# Niveaux mesurés sur le modèle : fond du bassin à 4 %, margelle à 16 % de la hauteur.
	var eau := haut * 0.13
	_disque_eau(DIAMETRE_FONTAINE * 0.43, f + Vector3(0, eau, 0))
	var bassin := CylinderShape3D.new()
	bassin.radius = DIAMETRE_FONTAINE * 0.49
	bassin.height = haut * 0.17
	_solide(bassin, Transform3D(Basis(), f + Vector3(0, haut * 0.085, 0)))
	var pied := CylinderShape3D.new()
	pied.radius = DIAMETRE_FONTAINE * 0.2
	pied.height = haut
	_solide(pied, Transform3D(Basis(), f + Vector3(0, haut * 0.5, 0)))
	_hauteur_fragment = haut + 1.6
	_hauteur_jet = haut - 0.2


func _fontaine_formes() -> void:
	var f := FONTAINE
	# Marche circulaire, bassin, margelle et eau.
	_objet(_cylindre(7.4, 7.6, 0.22, 48), "pierre", Transform3D(Basis(), f + Vector3(0, 0.11, 0)))
	_objet(_cylindre(6.2, 6.4, 0.6, 48), "marbre", Transform3D(Basis(), f + Vector3(0, 0.5, 0)))
	var bassin := CylinderShape3D.new()
	bassin.radius = 6.4
	bassin.height = 1.6
	_solide(bassin, Transform3D(Basis(), f + Vector3(0, 0.8, 0)))
	_tore(5.7, 6.45, f + Vector3(0, 0.85, 0), "marbre")
	_disque_eau(5.75, f + Vector3(0, 0.82, 0))
	# Pied, vasques et rideaux d'eau.
	_objet(_cylindre(0.7, 1.0, 1.6, 24), "marbre", Transform3D(Basis(), f + Vector3(0, 1.6, 0)))
	_objet(_cylindre(2.8, 1.0, 0.7, 40), "marbre", Transform3D(Basis(), f + Vector3(0, 2.75, 0)))
	_tore(2.6, 2.95, f + Vector3(0, 3.1, 0), "or")
	_disque_eau(2.62, f + Vector3(0, 3.12, 0))
	_rideau(2.85, 3.05, 0.85)
	_objet(_cylindre(0.35, 0.5, 1.0, 16), "marbre", Transform3D(Basis(), f + Vector3(0, 3.6, 0)))
	_objet(_cylindre(1.4, 0.5, 0.45, 32), "marbre", Transform3D(Basis(), f + Vector3(0, 4.33, 0)))
	_tore(1.25, 1.45, f + Vector3(0, 4.55, 0), "or")
	_disque_eau(1.27, f + Vector3(0, 4.57, 0))
	_rideau(1.42, 4.5, 3.12)
	_objet(_cylindre(0.15, 0.25, 0.8, 12), "or", Transform3D(Basis(), f + Vector3(0, 4.95, 0)))
	# Huit papillons d'or posés sur la margelle.
	for i in 8:
		var a := TAU * i / 8.0
		var p := f + Vector3(cos(a) * 6.05, 1.22, sin(a) * 6.05)
		for cote in [-1.0, 1.0]:
			var aile := _ry(-a) * Basis(Vector3.FORWARD, cote * 0.5)
			_boule(Vector3(0.05, 0.42, 0.34), p + _ry(-a) * Vector3(0, 0.12, cote * 0.16), "or", aile)


func _escalier_et_terrasse() -> void:
	# Douze marches de 0,5 m sur 1 m de profondeur, d'un nez de marche doré.
	for i in 12:
		var h := (i + 1) * 0.5
		var z := -22.0 - i - 0.5
		_bloc(Vector3(20, h, 1.0), Vector3(0, h * 0.5, z), "marbre", false)
		_bloc(Vector3(20, 0.05, 0.06), Vector3(0, h, z + 0.48), "or", false)
	# Collision : une rampe invisible sous les marches (on monte en marchant, sans sauter).
	var pente := atan2(6.0, 12.0)
	var longueur := sqrt(12.0 * 12.0 + 6.0 * 6.0)
	var rampe := BoxShape3D.new()
	rampe.size = Vector3(20, 0.5, longueur)
	var base_rampe := Basis(Vector3.RIGHT, pente)
	_solide(rampe, Transform3D(base_rampe, Vector3(0, 3.0, -27.5) - base_rampe.y * 0.25))
	var palier := BoxShape3D.new()   # raccord entre le haut de la rampe et la terrasse
	palier.size = Vector3(20, 0.5, 0.8)
	_solide(palier, Transform3D(Basis(), Vector3(0, T - 0.25, -33.8)))
	# Limons de part et d'autre, avec piédestaux et urnes dorées.
	for s in [-1.0, 1.0]:
		_bloc(Vector3(1.2, 1.6, longueur), Vector3(s * 10.6, 3.0, -27.5) + base_rampe.y * 0.35, "pierre", true, base_rampe)
		for p in [Vector3(s * 10.6, 0.0, -21.0), Vector3(s * 10.6, T, -34.6)]:
			_bloc(Vector3(1.6, 1.8, 1.6), p + Vector3(0, 0.9, 0), "pierre")
			_bloc(Vector3(1.9, 0.2, 1.9), p + Vector3(0, 1.9, 0), "marbre", false)
			_boule(Vector3(0.8, 0.9, 0.8), p + Vector3(0, 2.45, 0), "or")

	# Terrasse du monument : un grand socle de pierre, dallé sur le dessus.
	_bloc(Vector3(84, T, 44), Vector3(0, T * 0.5, Z_TERRASSE - 22.0), "pierre")
	_objet(_boite_unite, "dalles", _t(Vector3(0, T - 0.04, Z_TERRASSE - 22.0), Vector3(84, 0.1, 44)))
	# Mur de soutènement rythmé d'arcades aveugles, et corniche.
	var arcade := Formes.arcade(6.0, T, 3.6, 3.0, 0.8)
	for s in [-1.0, 1.0]:
		for k in 5:
			var x: float = s * (15.0 + 6.0 * k)
			_lot(arcade, "pierre", Transform3D(Basis(), Vector3(x, 0, Z_TERRASSE + 0.4)))
			_bloc(Vector3(3.6, 4.8, 0.1), Vector3(x, 2.4, Z_TERRASSE - 0.02), "pierre_sombre", false)
		_bloc(Vector3(30.8, 0.3, 1.0), Vector3(s * 26.6, T + 0.02, Z_TERRASSE + 0.3), "marbre", false)


func _monument() -> void:
	var z := Z_MONUMENT
	var avant := z + 12.0   # façade (z = -40)
	# Nef, toit et bas-côtés.
	_bloc(Vector3(20, 15, 24), Vector3(0, T + 7.5, z), "marbre")
	_prisme(Vector3(20.6, 6, 24.6), Vector3(0, T + 18, z), "toit")
	for s in [-1.0, 1.0]:
		_bloc(Vector3(6, 9, 20), Vector3(s * 13, T + 4.5, z - 2), "pierre")
		_bloc(Vector3(7, 0.4, 20.6), Vector3(s * 13, T + 9.9, z - 2), "toit", false, Basis(Vector3.BACK, -s * 0.31))
		for k in 3:
			var zf := z - 8.0 + k * 6.0
			_ogive(Vector2(1.4, 4.0), Vector3(s * 16.06, T + 4.2, zf), _ry(s * PI * 0.5))
		for k in 5:
			var zc := z + 6.0 - k * 4.6
			_bloc(Vector3(0.8, 10, 1.2), Vector3(s * 16.4, T + 5, zc), "pierre", false)
			_cone(Vector3(0.9, 2.2, 0.9), Vector3(s * 16.4, T + 11.1, zc), "toit", true)
			_boule(Vector3(0.22, 0.22, 0.22), Vector3(s * 16.4, T + 12.3, zc), "or")

	# Tours de façade et leurs flèches.
	for s in [-1.0, 1.0]:
		var tz := avant - 1.5
		_bloc(Vector3(5.5, 20, 5.5), Vector3(s * 12.5, T + 10, tz), "marbre")
		_bloc(Vector3(6.0, 0.4, 6.0), Vector3(s * 12.5, T + 20.2, tz), "or", false)
		_cone(Vector3(6.4, 9, 6.4), Vector3(s * 12.5, T + 24.9, tz), "toit")
		_boule(Vector3(0.6, 0.6, 0.6), Vector3(s * 12.5, T + 29.6, tz), "or")
		for cx in [-1.0, 1.0]:
			for cz in [-1.0, 1.0]:
				_cone(Vector3(0.8, 2.4, 0.8), Vector3(s * 12.5 + cx * 2.5, T + 21.6, tz + cz * 2.5), "toit", true)
		_ogive(Vector2(1.4, 5.0), Vector3(s * 12.5, T + 12, tz + 2.77), Basis())
		_ogive(Vector2(1.2, 3.0), Vector3(s * 12.5, T + 4, tz + 2.77), Basis())

	# Portail : porte en ogive, encadrement doré.
	_bloc(Vector3(5.2, 7.4, 0.3), Vector3(0, T + 3.7, avant + 0.05), "or", false)
	_prisme(Vector3(5.2, 2.8, 0.3), Vector3(0, T + 8.8, avant + 0.05), "or")
	_bloc(Vector3(4.4, 7, 0.4), Vector3(0, T + 3.5, avant + 0.15), "bois", false)
	_prisme(Vector3(4.4, 2.4, 0.4), Vector3(0, T + 8.2, avant + 0.15), "bois")
	_bloc(Vector3(0.12, 7, 0.45), Vector3(0, T + 3.5, avant + 0.16), "or", false)
	# Rosace et grandes fenêtres de la façade.
	_quad(Vector2(6.4, 6.4), "rosace", Transform3D(Basis(), Vector3(0, T + 12.0, avant + 0.08)))
	_tore(3.15, 3.55, Vector3(0, T + 12.0, avant + 0.1), "or", Basis(Vector3.RIGHT, PI * 0.5))
	for s in [-1.0, 1.0]:
		_bloc(Vector3(2.6, 8.4, 0.25), Vector3(s * 5.2, T + 5.0, avant + 0.05), "pierre", false)
		_ogive(Vector2(1.8, 6.0), Vector3(s * 5.2, T + 4.6, avant + 0.2), Basis())
	_bloc(Vector3(20.4, 0.35, 0.6), Vector3(0, T + 15.0, avant + 0.2), "or", false)

	# Tour centrale, flèche et cristal d'or.
	_bloc(Vector3(6, 10, 6), Vector3(0, T + 20, z + 2), "marbre", false)
	_bloc(Vector3(6.4, 0.3, 6.4), Vector3(0, T + 25.1, z + 2), "or", false)
	_lot(_octogone(), "marbre", _t(Vector3(0, T + 27.5, z + 2), Vector3(1, 5, 1)))
	_cone(Vector3(5.6, 10, 5.6), Vector3(0, T + 35, z + 2), "toit")
	for k in 4:
		var a := PI * 0.5 * k
		_ogive(Vector2(1.3, 4.5), Vector3(0, T + 19.5, z + 2) + _ry(a) * Vector3(0, 0, 3.02), _ry(a))
	var cristal := SphereMesh.new()
	cristal.radial_segments = 4
	cristal.rings = 1
	cristal.radius = 1.2
	cristal.height = 4.0
	_objet(cristal, "or_lumineux", Transform3D(Basis(), Vector3(0, T + 42.2, z + 2)))
	_lumiere(Vector3(0, T + 42.2, z + 4), Color("ffc060"), 3.0, 40.0)

	# Les ailes de papillon en vitrail, de part et d'autre de la flèche, légèrement repliées vers l'arrière.
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, T + 22, z + 2)
		pivot.rotation.y = s * deg_to_rad(20.0)
		add_child(pivot)
		var aile := _quad(Vector2(22, 28), "vitrail_aile", Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3(s * 14.0, 0, 0)), pivot)
		aile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		# Antennes.
		_colonne(0.18, 7.0, Vector3(s * 1.8, T + 31.5, z + 2.5), "or")
		_lumiere(Vector3(s * 12, T + 20, z + 9), Color("ff9a5a"), 1.8, 24.0)
	_lumiere(Vector3(0, T + 11.5, avant + 3), Color("d58cff"), 1.0, 10.0)

	# Parvis : cyprès et massifs.
	for s in [-1.0, 1.0]:
		for x in [8.0, 18.0]:
			_cypres(Vector3(s * x, T, avant + 2.8), 6.5)


## Fenêtre en ogive : vitrail rectangulaire + pointe, dans un encadrement de pierre.
## `pos` = centre de la partie rectangulaire ; la fenêtre regarde vers +Z de `base`.
func _ogive(taille: Vector2, pos: Vector3, base: Basis) -> void:
	_bloc(Vector3(taille.x + 0.5, taille.y + 0.4, 0.2), pos + base * Vector3(0, 0, -0.08), "pierre", false, base)
	_prisme(Vector3(taille.x + 0.5, taille.x * 0.9 + 0.25, 0.2), pos + base * Vector3(0, taille.y * 0.5 + taille.x * 0.45 + 0.1, -0.08), "pierre", base)
	_quad(taille, "vitrail", Transform3D(base, pos + base * Vector3(0, 0, 0.04)))
	_prisme(Vector3(taille.x, taille.x * 0.8, 0.06), pos + base * Vector3(0, taille.y * 0.5 + taille.x * 0.4, 0.02), "vitrail", base)


var _octogone_cache: CylinderMesh
func _octogone() -> CylinderMesh:
	if _octogone_cache == null:
		_octogone_cache = _cylindre(2.6, 3.0, 1.0, 8)
	return _octogone_cache


func _viaducs_et_cascades() -> void:
	var arcade := Formes.arcade(6.0, T, 4.0, 3.4, 3.5)
	for s in [-1.0, 1.0]:
		var x: float = s * X_VIADUC
		# Viaduc à arcades le long de la place, au niveau de la terrasse : on peut marcher dessus.
		for k in 10:
			var zc := 25.0 - 6.0 * k
			_lot(arcade, "pierre", Transform3D(_ry(PI * 0.5), Vector3(x, 0, zc)))
			for cz in [-2.5, 2.5]:
				var pile := BoxShape3D.new()
				pile.size = Vector3(3.5, 3.4, 1.0)
				_solide(pile, Transform3D(Basis(), Vector3(x, 1.7, zc + cz)))
		var tablier := BoxShape3D.new()
		tablier.size = Vector3(3.5, 0.4, 66)
		_solide(tablier, Transform3D(Basis(), Vector3(x, T - 0.2, -5)))
		_objet(_boite_unite, "dalles", _t(Vector3(x, T - 0.04, -5), Vector3(3.5, 0.1, 66)))
		# Belvédère au bout du viaduc.
		_objet(_cylindre(4.0, 4.4, T, 32), "pierre", Transform3D(Basis(), Vector3(x, T * 0.5, 31)))
		_objet(_cylindre(4.0, 4.0, 0.1, 32), "dalles", Transform3D(Basis(), Vector3(x, T - 0.04, 31)))
		var socle := CylinderShape3D.new()
		socle.radius = 4.0
		socle.height = T
		_solide(socle, Transform3D(Basis(), Vector3(x, T * 0.5, 31)))

		# Falaise et cascades derrière le viaduc.
		_bloc(Vector3(24, 18, 40), Vector3(s * 58, 9, -18), "roche", false)
		for i in 8:
			var taille := Vector3(_hasard.randf_range(6, 12), _hasard.randf_range(6, 16), _hasard.randf_range(6, 12))
			var p := Vector3(s * _hasard.randf_range(47, 53), _hasard.randf_range(2, 12), _hasard.randf_range(-36, 0))
			var b := Basis.from_euler(Vector3(_hasard.randf_range(-0.3, 0.3), _hasard.randf_range(0, TAU), _hasard.randf_range(-0.3, 0.3)))
			_bloc(taille, p, "roche", false, b)
		for c in [[-6.0, 6.0], [-24.0, 8.0], [-14.0, 3.5]]:
			_quad(Vector2(c[1], 18), "cascade", Transform3D(_ry(-s * PI * 0.5), Vector3(s * 45.6, 9.2, c[0])))
			_disque_eau(4.5, Vector3(s * 44.5, 0.12, c[0]))
			for r in 5:
				var a := _hasard.randf() * TAU
				_boule(Vector3.ONE * _hasard.randf_range(0.8, 1.6), Vector3(s * 44.5 + cos(a) * 4.6, 0.3, c[0] + sin(a) * 4.6), "roche")
		_glycine(Vector3(s * 54, 18, -6))
		_glycine(Vector3(s * 61, 18, -28))
		_cypres(Vector3(s * 50, 18, -34), 7.0)
		_cypres(Vector3(s * 66, 18, -10), 8.0)


func _balustrades() -> void:
	for s in [-1.0, 1.0]:
		# Côtés de la place (ouverts sur les rues latérales) et façade d'entrée (ouverte sur la Grande-Rue).
		_balustrade(Vector3(s * 34.5, 0, 33.5), Vector3(s * 34.5, 0, Z_SORTIE + DEMI_SORTIE))
		_balustrade(Vector3(s * 34.5, 0, Z_SORTIE - DEMI_SORTIE), Vector3(s * 34.5, 0, Z_TERRASSE + 0.6))
		_balustrade(Vector3(s * 34.5, 0, 33.5), Vector3(s * 5.0, 0, 33.5))
		# Le long du grand escalier, sur les limons (dessus du limon ≈ 1,29 m au-dessus de la pente).
		var ligne := func(z: float) -> float: return (Z_ESCALIER - z) * 0.5 + 1.29
		_balustrade(Vector3(s * 10.6, ligne.call(-22.2), -22.2), Vector3(s * 10.6, ligne.call(-33.2), -33.2))
		# Bord de la terrasse (ouvert sur l'escalier et sur les viaducs), côtés et fond.
		_balustrade(Vector3(s * 11.4, T, Z_TERRASSE - 0.4), Vector3(s * (X_VIADUC - 2.0), T, Z_TERRASSE - 0.4))
		_balustrade(Vector3(s * 41.8, T, Z_TERRASSE - 2.0), Vector3(s * 41.8, T, -77.6))
		_balustrade(Vector3(s * 41.8, T, -77.6), Vector3(0, T, -77.6))
		# Les deux bords du viaduc.
		for d in [-1.6, 1.6]:
			_balustrade(Vector3(s * X_VIADUC + d, T, 27.6), Vector3(s * X_VIADUC + d, T, Z_TERRASSE + 0.2))
		# Tour du belvédère, raccordé aux bords du viaduc.
		var c := Vector3(s * X_VIADUC, T, 31)
		for k in 7:
			var a0 := -PI * 0.5 + PI * k / 7.0
			var a1 := -PI * 0.5 + PI * (k + 1) / 7.0
			_balustrade(c + Vector3(sin(a0) * 3.7, 0, cos(a0) * 3.7), c + Vector3(sin(a1) * 3.7, 0, cos(a1) * 3.7))
		for d in [-1.0, 1.0]:
			_balustrade(c + Vector3(d * 3.7, 0, 0), Vector3(s * X_VIADUC + d * 1.6, T, 27.6))


func _lanternes() -> void:
	var allumees: Array[Vector3] = []
	for s in [-1.0, 1.0]:
		for z in [26.0, 18.0, 8.0, -4.0, -16.0]:
			allumees.append(Vector3(s * 31.0, 0, z))
		allumees.append(Vector3(s * 6.0, 0, 31.0))
		allumees.append(Vector3(s * 13.4, 0, -20.0))
	var eteintes: Array[Vector3] = []   # éclat seulement, sans lumière, pour ménager le mobile
	for s in [-1.0, 1.0]:
		eteintes.append(Vector3(s * 4.0, T, -36.5))
		for z in [20.0, 0.0, -20.0]:
			eteintes.append(Vector3(s * (X_VIADUC + 1.2), T, z))
		eteintes.append(Vector3(s * X_VIADUC, T, 31.0))
	for p in allumees:
		_lanterne(p)
		_lumiere(p + Vector3(0, 3.95, 0), Color("ffbf6a"), 1.5, 9.0)
	for p in eteintes:
		_lanterne(p)


# ---------------------------------------------------------------- végétation

func _vegetation() -> void:
	for s in [-1.0, 1.0]:
		for z in [30.0, 3.0, -16.0]:
			_glycine(Vector3(s * 28.5, 0, z))
		_glycine(Vector3(s * 34.0, T, -42.0))
		_glycine(Vector3(s * 34.0, T, -70.0))
		_glycine(Vector3(s * 22.0, T, -74.0))
		# Massifs fleuris le long des balustrades.
		var zm := 31.0
		while zm > -32.0:
			var pres_lanterne := absf(zm - Z_SORTIE) < DEMI_SORTIE + 1.0   # sortie latérale
			for zl in [26.0, 18.0, 8.0, -4.0, -16.0, 30.0]:
				if absf(zm - zl) < 2.0:
					pres_lanterne = true
			if not pres_lanterne:
				_massif(Vector3(s * 33.4, 0, zm))
			zm -= 2.6
	for x in [-30.0, -24.0, -18.0, -12.0, 12.0, 18.0, 24.0, 30.0]:
		_massif(Vector3(x, 0, 32.4))



# ---------------------------------------------------------------- lieux de la Cité

func _lieux_de_la_cite() -> void:
	# La Scène des danses : le kiosque importé s'il existe (on y monte par ses marches), sinon une estrade.
	if maillage_modele(M_KIOSQUE):
		_kiosque(Vector3(-20, 0, 24))
	else:
		_estrade(Vector3(-21, 0, 22))
	_lieux_suite()


## Kiosque octogonal tourné vers la fontaine. Plancher à 26,7 % de la hauteur du modèle,
## marches côté façade (+Z du modèle) : une rampe invisible permet d'y monter en marchant.
func _kiosque(pied: Vector3) -> void:
	var m := maillage_modele(M_KIOSQUE)
	var boite := m.get_aabb()
	var s := 10.5 / boite.size.x
	var vers := (FONTAINE - pied)
	vers.y = 0.0
	var base := _ry(atan2(vers.x, vers.z))
	_modele(M_KIOSQUE, base * Basis.from_scale(Vector3.ONE * s), pied)
	var plancher := (-0.272 - boite.position.y) * s
	var centre := pied + base * Vector3(0, 0, (-0.17 - boite.get_center().z) * s)
	var socle := CylinderShape3D.new()
	socle.radius = 0.74 * s
	socle.height = plancher
	_solide(socle, Transform3D(Basis(), centre + Vector3(0, plancher * 0.5, 0)))
	var debut := (0.58 - boite.get_center().z) * s
	var fin := debut + 3.4
	var longueur := sqrt((fin - debut) ** 2 + plancher ** 2)
	var pente := atan2(plancher, fin - debut)
	var b_rampe := base * Basis(Vector3.RIGHT, pente)
	_solide(_boite(Vector3(3.6, 0.4, longueur)), Transform3D(b_rampe, pied + base * Vector3(0, plancher * 0.5, (debut + fin) * 0.5) - b_rampe.y * 0.2))
	_lumiere(centre + Vector3(0, plancher + 3.2, 0), Color("ffc27a"), 1.6, 11.0)
	_etiquette("Scène des danses", centre + Vector3(0, plancher + 7.5, 0), 44)


func _boite(taille: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = taille
	return b


func _estrade(scene: Vector3) -> void:
	_objet(_cylindre(4.5, 4.7, 0.3, 40), "pierre", Transform3D(Basis(), scene + Vector3(0, 0.15, 0)))
	_tore(4.35, 4.6, scene + Vector3(0, 0.3, 0), "or")
	var poteaux: Array[Vector3] = []
	for i in 6:
		var a := TAU * i / 6.0
		var p := scene + Vector3(cos(a), 0, sin(a)) * 5.0
		poteaux.append(p)
		_colonne(0.18, 3.2, p + Vector3(0, 1.6, 0), "fer", true)
		_boule(Vector3.ONE * 0.35, p + Vector3(0, 3.3, 0), "or_lumineux")
	for i in 6:
		var a: Vector3 = poteaux[i] + Vector3(0, 3.1, 0)
		var b: Vector3 = poteaux[(i + 1) % 6] + Vector3(0, 3.1, 0)
		for k in 8:
			var t := (k + 0.5) / 8.0
			_boule(Vector3.ONE * 0.13, a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.6, 0), "or_lumineux")
	_lumiere(scene + Vector3(0, 3.0, 0), Color("ffc27a"), 1.2, 9.0)


func _lieux_suite() -> void:
	# Le Tableau des quêtes.
	var tableau := Vector3(21, 0, 24)
	var tb := _ry(-0.6)
	for c in [-1.4, 1.4]:
		_colonne(0.16, 2.8, tableau + tb * Vector3(c, 1.4, 0), "bois")
	_bloc(Vector3(3.2, 1.8, 0.15), tableau + Vector3(0, 1.8, 0), "bois", true, tb)
	_prisme(Vector3(0.7, 0.5, 3.7), tableau + Vector3(0, 2.95, 0), "bois", tb * _ry(PI * 0.5))
	for i in 6:
		var d := Vector3(_hasard.randf_range(-1.2, 1.2), _hasard.randf_range(-0.6, 0.6), 0.09)
		_bloc(Vector3(0.45, 0.55, 0.02), tableau + Vector3(0, 1.8, 0) + tb * d, "parchemin", false, tb * Basis(Vector3.BACK, _hasard.randf_range(-0.15, 0.15)))

	# Le Portail des papillons (voyage rapide).
	var portail := Vector3(24, 0, -6)
	_objet(_cylindre(2.8, 3.0, 0.3, 32), "pierre", Transform3D(Basis(), portail + Vector3(0, 0.15, 0)))
	_tore(2.0, 2.45, portail + Vector3(0, 2.75, 0), "or", Basis(Vector3.BACK, PI * 0.5))
	_quad(Vector2(4.1, 4.1), "portail", Transform3D(_ry(-PI * 0.5), portail + Vector3(0, 2.75, 0)))
	for c in [-1.0, 1.0]:
		_bloc(Vector3(0.6, 0.8, 0.6), portail + Vector3(0, 0.55, c * 2.3), "pierre")
	_lumiere(portail + Vector3(-1.5, 2.75, 0), Color("ffc46a"), 1.5, 8.0)

	# L'Atelier des tenues : une échoppe avec un auvent.
	var atelier := Vector3(-24, 0, -6)
	var ab := _ry(PI * 0.5)
	_bloc(Vector3(5, 3.2, 3.5), atelier + Vector3(0, 1.6, 0), "crepi", true, ab)
	_prisme(Vector3(4.0, 1.4, 5.6), atelier + Vector3(0, 3.9, 0), "toit", ab * _ry(PI * 0.5))
	_bloc(Vector3(5.2, 0.12, 1.6), atelier + ab * Vector3(0, 2.7, 2.4), "fleurs_roses", false, ab * Basis(Vector3.RIGHT, 0.3))
	_bloc(Vector3(3.0, 0.9, 0.6), atelier + ab * Vector3(0, 0.45, 2.1), "bois", false, ab)
	_bloc(Vector3(1.6, 1.4, 0.1), atelier + ab * Vector3(0, 1.7, 1.8), "fenetre", false, ab)


# ---------------------------------------------------------------- effets (étape 3)

func _effets() -> void:
	var halo := GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	var dg := Gradient.new()
	dg.set_color(0, Color(1, 1, 1, 1))
	dg.set_color(1, Color(1, 1, 1, 0))
	halo.gradient = dg

	# Papillons dorés qui volent sur la place et autour des ailes du monument.
	var papillon := ShaderMaterial.new()
	papillon.shader = load("res://shaders/papillon.gdshader")
	_particules(70, 14.0, Vector3(0, 4, 0), Vector3(32, 3.5, 30), _quad_maillage(0.3, papillon), Vector3.ZERO, 0.6)
	_particules(40, 14.0, _centre_monument, Vector3(24, 14, 4), _quad_maillage(0.5, papillon), Vector3.ZERO, 0.8)

	# Poussière d'or qui flotte.
	var etincelle := StandardMaterial3D.new()
	etincelle.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	etincelle.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	etincelle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	etincelle.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	etincelle.albedo_texture = halo
	etincelle.albedo_color = Color(2.2, 1.6, 0.7)
	_particules(180, 9.0, Vector3(0, 3, -6), Vector3(36, 4, 36), _quad_maillage(0.1, etincelle), Vector3(0, 0.06, 0), 0.25)

	# Pétales de glycine qui tombent.
	var petale := StandardMaterial3D.new()
	petale.albedo_color = Color("e2a6ee")
	petale.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	petale.cull_mode = BaseMaterial3D.CULL_DISABLED
	var petales := _particules(110, 11.0, Vector3(0, 9, 0), Vector3(36, 2, 36), _quad_maillage(0.14, petale), Vector3(0, -0.35, 0), 0.5)
	petales.angular_velocity_min = -160.0
	petales.angular_velocity_max = 160.0
	petales.angle_max = 360.0

	# Jets de la fontaine.
	var goutte := StandardMaterial3D.new()
	goutte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	goutte.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	goutte.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	goutte.albedo_texture = halo
	goutte.albedo_color = Color(1.4, 1.5, 1.7, 0.8)
	var jet := _particules(140, 1.3, FONTAINE + Vector3(0, _hauteur_jet, 0), Vector3(0.05, 0.05, 0.05), _quad_maillage(0.09, goutte), Vector3(0, -9.8, 0), 0.0)
	jet.direction = Vector3.UP
	jet.spread = 14.0
	jet.initial_velocity_min = 3.2
	jet.initial_velocity_max = 3.8

	# Brume au pied des cascades.
	var brume := StandardMaterial3D.new()
	brume.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brume.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	brume.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	brume.albedo_texture = halo
	brume.albedo_color = Color(1, 0.92, 1, 0.22)
	for s in [-1.0, 1.0]:
		for z in [-6.0, -24.0, -14.0]:
			_particules(14, 3.5, Vector3(s * 44.5, 0.8, z), Vector3(2.5, 0.4, 2.5), _quad_maillage(3.0, brume), Vector3(0, 0.25, 0), 0.4)

	# Reflets : une sonde capture la place une fois, pour les dalles brillantes et l'eau.
	var sonde := ReflectionProbe.new()
	sonde.size = Vector3(80, 30, 80)
	sonde.position = Vector3(0, 6, -6)
	sonde.update_mode = ReflectionProbe.UPDATE_ONCE
	sonde.intensity = 0.7
	sonde.interior = false
	add_child(sonde)

