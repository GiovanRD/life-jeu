class_name Bibliotheque
extends Lieu
## La Bibliothèque des Souvenirs : rotonde de pierre claire au dôme de verre, au sud de la Cité.
##
## Dehors : parvis, perron lumineux, lutrin, pile de livres géants, enseigne au livre ouvert, jardin en anneau.
## Dedans : rayonnages courbes, deux escaliers le long du mur, deux galeries, table ronde, fenêtre au papillon.
## Vie : les lampes s'allument en cascade et les livres s'envolent quand on entre, le livre du lutrin s'ouvre
## quand on s'en approche, les marches brillent sous les pas, et sept « souvenirs » sont à retrouver.
##
## Repère : tout se place par (angle en degrés, rayon, hauteur) autour de CENTRE. Angle 0 = l'entrée (nord),
## les angles positifs partent vers l'ouest, donc à droite quand on regarde la façade.

const CENTRE := Vector3(-42, 0, 157)
const SOL := 0.9                      # plancher de la bibliothèque
const RAYON := 13.0                   # axe du mur, aux angles
const APOTHEME := 12.557              # axe du mur, au milieu d'une travée : RAYON * cos(15°)
const TRAVEES := 12
const MUR := 7.2                      # hauteur du mur
const MONTEE := 7.0                   # hauteur du dôme : il se voit au-dessus de la corniche depuis l'allée
const GALERIE := 4.0                # plancher des galeries, au-dessus de SOL
const ESCALIER := Vector2(20.0, 72.0) # angles de départ et d'arrivée des escaliers
const FIN_GALERIE := 164.0
const PERRON := 15.7                  # rayon du palier, devant l'entrée
const GIRON := 0.5
const MARCHES := 5
const DEMI_PERRON := 23.0             # demi-angle du perron (degrés)

const NB_VOLANTS := 18
const REPOS := 20.0                   # secondes entre deux grands réveils

const VIOLETS: Array[Color] = [Color("9a63d8"), Color("b27be6"), Color("7d4fc4"), Color("c79af0"), Color("a86fd0")]
const CUIRS: Array[Color] = [Color("7a2418"), Color("8f3a1c"), Color("5a1a1a"), Color("a0622a"), Color("3a4a34"),
		Color("2c3a52"), Color("5a2a5c"), Color("b08a4a"), Color("6a3018"), Color("8a2a30")]

## Les souvenirs : [angle, rayon, hauteur, texte]. Le livre flotte à cet endroit.
const SOUVENIRS := [
	[0.0, 0.0, 2.45, "« Le premier soir, on n'était que trois.\nPersonne n'a raccroché avant l'aube. »"],
	[159.0, 11.3, 6.1, "« Ici, on ne demande pas d'où tu viens.\nOn te garde une place. »"],
	[-159.0, 11.3, 6.1, "« Juste une petite partie, disait-on.\nC'était il y a six heures. »"],
	[176.0, 21.5, 1.3, "« Quelqu'un est parti sans dire au revoir.\nOn a laissé la lampe allumée. »"],
	[-30.5, 19.4, 2.75, "« Nos plus belles victoires tiennent\ndans un fou rire, à deux heures du matin. »"],
	[90.0, 21.4, 1.3, "« Un papillon ne voit pas ses propres ailes.\nAlors on lui raconte. »"],
	[180.0, 10.6, 2.35, "« La dernière page est blanche.\nC'est la tienne. »"],
]


## Triangles rassemblés : un seul appel de dessin par matériau pour toutes les formes courbes.
class Amas:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
		if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:      # faces visibles : sens horaire
			p.append_array([a, c, b])
			n.append_array([na, nc, nb])
			uv.append_array([ua, uc, ub])
		else:
			p.append_array([a, b, c])
			n.append_array([na, nb, nc])
			uv.append_array([ua, ub, uc])

	func carre(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3,
			ua := Vector2.ZERO, ub := Vector2.RIGHT, uc := Vector2.ONE, ud := Vector2.DOWN) -> void:
		tri(a, b, c, na, nb, nb, ua, ub, uc)
		tri(a, c, d, na, nb, na, ua, uc, ud)

	func boite(centre: Vector3, taille: Vector3, base := Basis()) -> void:
		var x := base.x * taille.x * 0.5
		var y := base.y * taille.y * 0.5
		var z := base.z * taille.z * 0.5
		for f: Array in [[x, y, z], [-x, y, z], [y, z, x], [-y, z, x], [z, x, y], [-z, x, y]]:
			var c: Vector3 = centre + f[0]
			var nn: Vector3 = (f[0] as Vector3).normalized()
			carre(c - f[1] - f[2], c + f[1] - f[2], c + f[1] + f[2], c - f[1] + f[2], nn, nn)

	## Tube le long de `points` ; `ref` : direction à peu près perpendiculaire au tracé.
	func tube(points: PackedVector3Array, rayon: float, ref: Vector3, cotes := 6, ferme := false) -> void:
		var nb := points.size()
		var anneaux: Array[PackedVector3Array] = []
		for i in nb:
			var suivant := points[(i + 1) % nb] if ferme else points[mini(i + 1, nb - 1)]
			var avant := points[(i - 1 + nb) % nb] if ferme else points[maxi(i - 1, 0)]
			var t := (suivant - avant).normalized()
			var v := t.cross(ref).normalized()
			var u := v.cross(t)
			var a := PackedVector3Array()
			for k in cotes + 1:
				a.append(u * cos(TAU * k / cotes) + v * sin(TAU * k / cotes))
			anneaux.append(a)
		for i in (nb if ferme else nb - 1):
			var j := (i + 1) % nb
			for k in cotes:
				var a := anneaux[i][k]
				var b := anneaux[i][k + 1]
				var c := anneaux[j][k + 1]
				var d := anneaux[j][k]
				tri(points[i] + a * rayon, points[i] + b * rayon, points[j] + c * rayon, a, b, c, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
				tri(points[i] + a * rayon, points[j] + c * rayon, points[j] + d * rayon, a, c, d, Vector2.ZERO, Vector2.ONE, Vector2.DOWN)

	func ajouter_a(m: ArrayMesh, mat: Material = null) -> ArrayMesh:
		var t := []
		t.resize(Mesh.ARRAY_MAX)
		t[Mesh.ARRAY_VERTEX] = p
		t[Mesh.ARRAY_NORMAL] = n
		t[Mesh.ARRAY_TEX_UV] = uv
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		if mat:
			m.surface_set_material(m.get_surface_count() - 1, mat)
		return m


var _amas := {}
var _lampes: Array[Dictionary] = []       # groupes : maillage, t, matériau, lumières, position, valeur
var _filets: Array[StandardMaterial3D] = []
var _volants: MultiMeshInstance3D
var _volants_depart: Array[Vector3] = []
var _coeur: Node3D                        # papillon au-dessus de la table
var _ailes_coeur: Array[Node3D] = []
var _lutrin: Node3D
var _demis: Array[Node3D] = []            # les deux moitiés du livre du lutrin
var _lum_lutrin: OmniLight3D
var _souvenirs: Array[Dictionary] = []

var _vol := 0.0                           # 0 : livres sur les rayons, 1 : en vol
var _dedans := false
var _repos_reveil := 0.0
var _repos_lutrin := 0.0
var _lutrin_ouvert := false
var _marche := -1
var _trouves := 0
var _tween_lampes: Tween
var _tween_lutrin: Tween


func construire() -> void:
	_preparer(1542)
	_materiaux()
	_sols()
	_murs()
	_baies()
	_dome_de_verre()
	_enseigne()
	_portes()
	_abords()
	_jardin()
	_rayonnages()
	_escaliers_et_galeries()
	_salon()
	_luminaires()
	_livres_volants()
	_creer_lutrin(_pos(25.5, 16.9, 0.0), _dehors(25.5))
	_creer_souvenirs()
	_fondre_amas()
	_terminer()


# ---------------------------------------------------------------- repère, matériaux, formes courbes

static func _dir(angle: float) -> Vector3:
	var a := deg_to_rad(angle)
	return Vector3(-sin(a), 0, -cos(a))


static func _pos(angle: float, rayon: float, y: float) -> Vector3:
	return CENTRE + _dir(angle) * rayon + Vector3(0, y, 0)


## Base dont +Z regarde vers l'extérieur du bâtiment.
static func _dehors(angle: float) -> Basis:
	return Basis(Vector3.UP, PI + deg_to_rad(angle))


## Base dont +Z regarde vers le centre.
static func _vers_centre(angle: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(angle))


func _materiaux() -> void:
	_m["calcaire"] = _marbre_poli(Color(1.0, 0.94, 0.82), 0.68)
	_m["acajou"] = _pierre(Color("552516"), 0.34, 0.48, 0.8)
	_m["cuir"] = _pierre(Color("71301b"), 0.3, 0.55, 2.2)
	_m["cuir_violet"] = _pierre(Color("35113f"), 0.38, 0.55, 2.0)
	_m["cuir_vert"] = _pierre(Color("2f4632"), 0.45, 0.5, 2.0)
	_m["fer_noir"] = _metal(Color("4a3524"), 0.85, 0.38)
	_m["ruban"] = _pierre(Color("32102f"), 0.48, 0.42, 1.5)
	_m["tapis"] = _pierre(Color("4b174f"), 0.88, 0.62, 3.0)
	_m["or_texte"] = _lumineux(Color("ffd58a"), Color("ffb95a"), 0.9)
	var interieur := (_m["paves"] as ShaderMaterial).duplicate() as ShaderMaterial
	interieur.set_shader_parameter("incrustations", true)
	interieur.set_shader_parameter("centre", Vector2(CENTRE.x, CENTRE.z))
	interieur.set_shader_parameter("couleur_a", Color("f0ddbd"))
	interieur.set_shader_parameter("couleur_b", Color("c49a70"))
	interieur.set_shader_parameter("lueur_or", 0.82)
	_m["plancher"] = interieur
	for v: Array in [["verre", Color(0.62, 0.70, 0.86, 0.13), 0.0], ["vitre", Color(1.0, 0.72, 0.38, 0.22), 0.25]]:
		var m := StandardMaterial3D.new()
		m.albedo_color = v[1]
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.05
		m.metallic = 0.2
		if v[2] > 0.0:
			m.emission_enabled = true
			m.emission = Color("ffb044")
			m.emission_energy_multiplier = v[2]
		_m[v[0]] = m
	for nom: String in ["livre", "rayon", "page"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/lieux/bibliotheque_%s.gdshader" % nom)
		_m["biblio_" + nom] = m


func _am(mat: String) -> Amas:
	if not _amas.has(mat):
		_amas[mat] = Amas.new()
	return _amas[mat]


func _fondre_amas() -> void:
	for mat: String in _amas:
		var a: Amas = _amas[mat]
		if a.p.size() > 0:
			_objet(a.ajouter_a(ArrayMesh.new()), mat, Transform3D())
	_amas.clear()


## Profil fermé (rayon, hauteur), sens trigonométrique, tourné de l'angle a0 à a1 (degrés) autour de CENTRE.
func _secteur(mat: String, profil: PackedVector2Array, a0: float, a1: float, pas := 5.0) -> void:
	var am := _am(mat)
	var nb := maxi(1, ceili(absf(a1 - a0) / pas))
	var dirs: Array[Vector3] = []
	for i in nb + 1:
		dirs.append(_dir(lerpf(a0, a1, float(i) / nb)))
	var long := 0.0
	for j in profil.size():
		var p := profil[j]
		var q := profil[(j + 1) % profil.size()]
		var e := q - p
		if e.length() < 0.0001:
			continue
		var nr := e.y / e.length()
		var ny := -e.x / e.length()
		for i in nb:
			var d0 := dirs[i]
			var d1 := dirs[i + 1]
			var n0 := d0 * nr + Vector3(0, ny, 0)
			var n1 := d1 * nr + Vector3(0, ny, 0)
			var u0 := deg_to_rad(a0 + (a1 - a0) * i / nb) * maxf(p.x, 1.0)
			var u1 := deg_to_rad(a0 + (a1 - a0) * (i + 1) / nb) * maxf(p.x, 1.0)
			am.carre(CENTRE + d0 * p.x + Vector3(0, p.y, 0), CENTRE + d1 * p.x + Vector3(0, p.y, 0),
					CENTRE + d1 * q.x + Vector3(0, q.y, 0), CENTRE + d0 * q.x + Vector3(0, q.y, 0), n0, n1,
					Vector2(u0, long), Vector2(u1, long), Vector2(u1, long + e.length()), Vector2(u0, long + e.length()))
		long += e.length()
	if absf(a1 - a0) < 359.9:
		var idx := Geometry2D.triangulate_polygon(profil)
		for bout in 2:
			var d := dirs[0] if bout == 0 else dirs[nb]
			var n := (dirs[0] - dirs[1]).normalized() if bout == 0 else (dirs[nb] - dirs[nb - 1]).normalized()
			for k in range(0, idx.size(), 3):
				var t: Array[Vector3] = []
				for h in 3:
					t.append(CENTRE + d * profil[idx[k + h]].x + Vector3(0, profil[idx[k + h]].y, 0))
				am.tri(t[0], t[1], t[2], n, n, n, profil[idx[k]], profil[idx[k + 1]], profil[idx[k + 2]])


static func _rect(r0: float, r1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r0, y0), Vector2(r1, y0), Vector2(r1, y1), Vector2(r0, y1)])


## Morceau d'anneau solide ; le dessus monte de `haut0` (à l'angle a0) à `haut1` (à l'angle a1).
func _tranche_solide(r0: float, r1: float, a0: float, a1: float, bas: float, haut0: float, haut1: float) -> void:
	var pts := PackedVector3Array()
	for r: float in [r0, r1]:
		pts.append(_pos(a0, r, bas))
		pts.append(_pos(a1, r, bas))
		pts.append(_pos(a0, r, haut0))
		pts.append(_pos(a1, r, haut1))
	var f := ConvexPolygonShape3D.new()
	f.points = pts
	_solide(f, Transform3D())


## Lot qui n'est dessiné que de près, sans découpage en paquets (l'intérieur se voit ou ne se voit pas d'un bloc).
func _lot_dedans(maillage: Mesh, mat: String, t: Transform3D, couleur := Color.TRANSPARENT, fin := 75.0, ombre := true) -> void:
	var cle := "dedans:%d:%s:%d" % [maillage.get_instance_id(), mat, int(fin)]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": maillage, "materiau": mat, "t": [], "c": [], "fin": fin, "sans_ombre": not ombre}
	_lots[cle]["t"].append(t)
	if couleur.a > 0.0:
		_lots[cle]["c"].append(couleur.srgb_to_linear())


# ---------------------------------------------------------------- sols, marches, murs

func _sols() -> void:
	# Plancher, soubassement mouluré, palier.
	_secteur("plancher", _rect(0.0, 12.9, SOL - 0.1, SOL), 0, 360, 6.0)
	_secteur("calcaire", PackedVector2Array([Vector2(12.9, 0), Vector2(14.35, 0), Vector2(14.35, 0.22), Vector2(14.15, 0.32), Vector2(14.15, 0.72),
			Vector2(14.3, 0.78), Vector2(14.3, SOL), Vector2(12.9, SOL)]), DEMI_PERRON, 360 - DEMI_PERRON, 5.0)
	_secteur("dalles_claires", _rect(12.85, PERRON, SOL - 0.06, SOL), -DEMI_PERRON, DEMI_PERRON, 3.0)
	var socle := CylinderShape3D.new()
	socle.radius = 14.3
	socle.height = SOL + 0.6
	_solide(socle, Transform3D(Basis(), CENTRE + Vector3(0, SOL - (SOL + 0.6) * 0.5, 0)))

	# Cinq marches à filet lumineux ; chaque filet a son matériau, il s'avive sous les pas.
	var h := SOL / MARCHES
	for k in MARCHES:
		var r := PERRON + GIRON * k
		var y := SOL - h * k
		var demi := DEMI_PERRON + 0.5 * k
		_secteur("calcaire", PackedVector2Array([Vector2(12.9, -0.2), Vector2(r - 0.04, -0.2), Vector2(r - 0.04, y - 0.07), Vector2(r, y - 0.05),
				Vector2(r, y - 0.005), Vector2(12.9, y - 0.005)]), -demi, demi, 3.0)
		var garde: Amas = _amas.get("filet")
		_amas["filet"] = Amas.new()
		_secteur("filet", _rect(r - 0.045, r + 0.004, y - 0.095, y - 0.052), -demi + 0.6, demi - 0.6, 3.0)
		var mat := _lumineux(Color("ffe2b0"), Color("ffb044"), 3.0)
		_filets.append(mat)
		var mi := _objet((_amas["filet"] as Amas).ajouter_a(ArrayMesh.new()), "liseuse", Transform3D())
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_amas.erase("filet")
		if garde:
			_amas["filet"] = garde
	# Le joueur ne monte pas les marches tout seul : une pente invisible passe au milieu des nez de marche (19,8°).
	var pts := PackedVector3Array()
	for i in 9:
		var a := lerpf(-DEMI_PERRON - 1.0, DEMI_PERRON + 1.0, i / 8.0)
		pts.append(_pos(a, 13.0, -0.3))
		pts.append(_pos(a, 13.0, SOL))
		pts.append(_pos(a, PERRON - GIRON * 0.5, SOL))
		pts.append(_pos(a, PERRON + GIRON * (MARCHES - 0.5), 0.0))
		pts.append(_pos(a, PERRON + GIRON * (MARCHES - 0.5), -0.3))
	var pente := ConvexPolygonShape3D.new()
	pente.points = pts
	_solide(pente, Transform3D())


func _murs() -> void:
	var cote := 2.0 * (APOTHEME + 0.3) * tan(PI / TRAVEES)
	var baie := Formes.arcade(cote, MUR, 4.4, 3.4, 0.6, 24)
	var grande := Formes.arcade(cote, MUR, 5.4, 3.2, 0.7, 28)
	for k in TRAVEES:
		var a := 30.0 * k
		var b := _dehors(a)
		var m := _pos(a, APOTHEME, SOL)
		_lot(grande if k in [0, 6] else baie, "calcaire", Transform3D(b, m))
		if k == 0:
			for s: float in [-1.0, 1.0]:
				_boite_solide(Vector3(0.75, MUR, 0.7), Transform3D(b, m + b * Vector3(s * (2.7 + 0.375), MUR * 0.5, 0)))
			_boite_solide(Vector3(5.4, 1.1, 0.7), Transform3D(b, m + Vector3(0, MUR - 0.55, 0)))
		else:
			_boite_solide(Vector3(cote, MUR + 0.8, 0.6), Transform3D(b, m + Vector3(0, MUR * 0.5 + 0.4, 0)))
	# Colonnes engagées entre les travées.
	var fut := tourner(PackedVector2Array([Vector2(0.50, 0), Vector2(0.50, 0.3), Vector2(0.40, 0.4), Vector2(0.45, 0.48), Vector2(0.35, 0.58),
			Vector2(0.31, 5.75), Vector2(0.37, 5.8), Vector2(0.37, 5.9), Vector2(0.31, 5.95), Vector2(0.36, 6.3), Vector2(0.54, 6.65), Vector2(0.54, 6.75)]), 18)
	for k in TRAVEES:
		var a := 30.0 * k + 15.0
		var p := _pos(a, RAYON + 0.45, SOL)
		_lot(fut, "calcaire", Transform3D(_dehors(a), p))
		_bloc(Vector3(1.15, 0.5, 1.0), p + Vector3(0, 6.97, 0), "calcaire", false, _dehors(a))
		_lot(_anneau(0.36, 0.05), "or", Transform3D(Basis(), p + Vector3(0, 5.85, 0)))
		for i in 5:
			var f := a - 70.0 + 35.0 * i
			_bloc_detail(Vector3(0.16, 0.34, 0.07), p + Vector3(0, 6.4, 0) + _dir(f) * 0.44, "or", _dehors(f) * Basis(Vector3.RIGHT, 0.45))
		# Pot à feu sur la corniche.
		if k % 2 == 1:
			_lot(_vase(), "calcaire", _t(_pos(a, RAYON + 0.45, SOL + MUR + 0.95), Vector3.ONE * 0.55))
			_boule(Vector3(0.34, 0.5, 0.34), _pos(a, RAYON + 0.45, SOL + MUR + 1.75), "or")
	# Corniche : elle couronne le mur dehors et dedans.
	var y := SOL + MUR
	_secteur("calcaire", PackedVector2Array([Vector2(12.0, y), Vector2(13.7, y), Vector2(13.7, y + 0.22), Vector2(13.95, y + 0.34), Vector2(13.95, y + 0.48),
			Vector2(14.3, y + 0.68), Vector2(14.3, y + 0.86), Vector2(14.15, y + 0.95), Vector2(12.2, y + 0.95), Vector2(11.75, y + 0.7), Vector2(11.75, y + 0.5),
			Vector2(12.0, y + 0.3)]), 0, 360, 5.0)
	_secteur("or", _rect(13.68, 13.75, y + 0.05, y + 0.12), 0, 360, 5.0)
	_secteur("or", _rect(11.72, 11.76, y + 0.52, y + 0.66), 0, 360, 5.0)


func _vase() -> Mesh:
	if not _meshes.has("vase"):
		_meshes["vase"] = tourner(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.38, 0), Vector2(0.38, 0.08), Vector2(0.16, 0.2), Vector2(0.16, 0.3), Vector2(0.42, 0.48),
				Vector2(0.55, 0.75), Vector2(0.52, 0.92), Vector2(0.68, 1.0), Vector2(0.68, 1.06), Vector2(0.5, 1.04), Vector2(0.0, 0.95)]), 20)
	return _meshes["vase"]


## Fenêtres : petits carreaux de fer, vitres chaudes, archivolte, appui ; au sud, la rose au papillon.
func _baies() -> void:
	var archi := Amas.new()
	archi.tube(_arc_baie(2.2, 3.4, 0.0, 22), 0.12, Vector3.BACK, 6)
	var archivolte := archi.ajouter_a(ArrayMesh.new())
	var fer := Amas.new()
	_croisillons(fer, 2.2, 3.4, 8, 0.56)
	var croisee := fer.ajouter_a(ArrayMesh.new())
	var v := Amas.new()
	_vitre_arche(v, 2.2, 3.4)
	var vitre := v.ajouter_a(ArrayMesh.new())
	for k in range(1, TRAVEES):
		if k == 6:
			continue
		var a := 30.0 * k
		var b := _dehors(a)
		var m := _pos(a, APOTHEME, SOL)
		_lot(archivolte, "calcaire", Transform3D(b, m + b * Vector3(0, 0, 0.32)))
		_lot(croisee, "fer_noir", Transform3D(b, m + b * Vector3(0, 0, 0.1)))
		_lot_dedans(vitre, "vitre", Transform3D(b, m + b * Vector3(0, 0, 0.1)), Color.TRANSPARENT, 400.0, false)
		_bloc(Vector3(4.7, 0.5, 0.85), m + b * Vector3(0, 0.25, 0.05), "calcaire", false, b)
		_bloc(Vector3(0.5, 0.6, 0.3), m + b * Vector3(0, 5.75, 0.38), "calcaire", false, b)      # clef de l'arc
		if k in [3, 4, 5, 7, 8, 9]:
			_quad_lot(Vector2(4.4, 3.8), "biblio_rayon", Transform3D(b, m + b * Vector3(0, 1.9, -0.12)))
	# Entrée et fenêtre du fond : arc doré.
	for a: float in [0.0, 180.0]:
		var b := _dehors(a)
		var m := _pos(a, APOTHEME, SOL)
		for s: float in [0.37, -0.37]:
			var arc := PackedVector3Array()
			for q in _arc_baie(2.62, 3.2, 0.0, 26):
				arc.append(m + b * Vector3(q.x, q.y, s))
			_am("or").tube(arc, 0.055, b.z, 6)
			var gros := PackedVector3Array()
			for q in _arc_baie(2.86, 3.2, 0.0, 26):
				gros.append(m + b * Vector3(q.x, q.y, s))
			_am("calcaire").tube(gros, 0.14, b.z, 6)
	# Rose du fond : cercle d'or, rayons, papillon lumineux de 3 m.
	var b := _dehors(180.0)
	var m := _pos(180.0, APOTHEME, SOL)
	var grand := Amas.new()
	_croisillons(grand, 2.7, 3.2, 6, 0.8, Vector3(0, 3.6, 1.85))
	_lot(grand.ajouter_a(ArrayMesh.new()), "fer_noir", Transform3D(b, m))
	var gv := Amas.new()
	_vitre_arche(gv, 2.7, 3.2)
	_lot_dedans(gv.ajouter_a(ArrayMesh.new()), "vitre", Transform3D(b, m), Color.TRANSPARENT, 400.0, false)
	for r: float in [1.85, 1.62]:
		_lot(_anneau(r, 0.07 if r > 1.7 else 0.035), "or", Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), m + Vector3(0, 3.6, 0)))
	for i in 12:
		var q := TAU * (i + 0.5) / 12.0
		var d := b * Vector3(cos(q), sin(q), 0)
		_segment(m + Vector3(0, 3.6, 0) + d * 1.2, m + Vector3(0, 3.6, 0) + d * 1.82, 0.045, "or")
	_papillon(m + Vector3(0, 3.55, 0) - b.z * 0.12, _vers_centre(180.0), 2.9, 0.12, false)


## Contour d'une baie en plein cintre (dans le plan z) : montants puis arc, de gauche à droite.
static func _arc_baie(r: float, naissance: float, bas: float, nb: int) -> PackedVector3Array:
	var pts := PackedVector3Array([Vector3(-r, bas, 0)])
	for i in nb + 1:
		var t := PI - PI * i / nb
		pts.append(Vector3(cos(t) * r, naissance + sin(t) * r, 0))
	pts.append(Vector3(r, bas, 0))
	return pts


## Barres verticales et horizontales d'une baie ; `trou` (x, y, rayon) : cercle laissé libre.
func _croisillons(am: Amas, r: float, naissance: float, colonnes: int, pas_y: float, trou := Vector3(0, 0, -1)) -> void:
	am.tube(_arc_baie(r - 0.04, naissance, 0.0, 22), 0.06, Vector3.BACK, 5)
	for i in range(1, colonnes):
		var x := -r + 2.0 * r * i / colonnes
		var haut := naissance + sqrt(maxf(r * r - x * x, 0.0))
		var fort := 0.10 if i * 2 == colonnes else 0.045
		if trou.z > 0.0 and absf(x) < trou.z:
			var d := sqrt(trou.z * trou.z - x * x)
			am.boite(Vector3(x, (trou.y - d) * 0.5, 0), Vector3(fort, trou.y - d, 0.06))
			if haut > trou.y + d:
				am.boite(Vector3(x, (trou.y + d + haut) * 0.5, 0), Vector3(fort, haut - trou.y - d, 0.06))
		else:
			am.boite(Vector3(x, haut * 0.5, 0), Vector3(fort, haut, 0.06))
	var y := pas_y
	while y < naissance + r - 0.2:
		var l := r if y < naissance else sqrt(r * r - (y - naissance) * (y - naissance))
		var ep := 0.10 if absf(y - naissance) < pas_y * 0.5 else 0.045
		if trou.z > 0.0 and absf(y - trou.y) < trou.z:
			var d := sqrt(trou.z * trou.z - (y - trou.y) * (y - trou.y))
			if l > d:
				for s: float in [-1.0, 1.0]:
					am.boite(Vector3(s * (l + d) * 0.5, y, 0), Vector3(l - d, ep, 0.05))
		else:
			am.boite(Vector3(0, y, 0), Vector3(l * 2.0, ep, 0.05))
		y += pas_y


func _vitre_arche(am: Amas, r: float, naissance: float) -> void:
	var pts := _arc_baie(r, naissance, 0.0, 16)
	for i in pts.size() - 1:
		am.tri(Vector3(0, naissance * 0.5, 0), pts[i], pts[i + 1], Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	am.tri(Vector3(0, naissance * 0.5, 0), pts[0], pts[pts.size() - 1], Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)


func _quad_lot(taille: Vector2, mat: String, t: Transform3D) -> void:
	if not _meshes.has("quad"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_meshes["quad"] = q
	_lot(_meshes["quad"], mat, t * Transform3D(Basis.from_scale(Vector3(taille.x, taille.y, 1.0)), Vector3.ZERO))


# ---------------------------------------------------------------- dôme

func _dome_de_verre() -> void:
	var r := 12.75
	var montee := MONTEE
	var base := CENTRE + Vector3(0, SOL + MUR + 0.95, 0)
	var verre := _objet(_dome(r, montee, 24), "verre", Transform3D(_ry(PI / 24.0), base))
	verre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 24:
		var d := _dir(15.0 * k + 7.5)
		var gros := k % 2 == 0
		var nerf := PackedVector3Array()
		for j in 13:
			var t := (PI * 0.5 - 0.11) * j / 12.0
			nerf.append(base + d * cos(t) * (r + 0.03) + Vector3(0, sin(t) * (montee + 0.02), 0))
		_am("or" if gros else "fer_noir").tube(nerf, 0.10 if gros else 0.05, d.cross(Vector3.UP), 6)
	for e: Array in [[0.0, 0.16, "or"], [0.30, 0.05, "fer_noir"], [0.60, 0.08, "or"], [0.88, 0.05, "fer_noir"], [1.14, 0.06, "or"]]:
		var cercle := PackedVector3Array()
		for i in 48:
			cercle.append(base + _dir(7.5 * i) * cos(e[0]) * (r + 0.03) + Vector3(0, sin(e[0]) * (montee + 0.02), 0))
		_am(e[2]).tube(cercle, e[1], Vector3.UP, 6, true)
	# Lanternon et papillon au sommet.
	var haut := base + Vector3(0, montee - 0.05, 0)
	_lot(_anneau(1.4, 0.12), "or", Transform3D(Basis(), haut))
	_colonne(0.5, 0.5, haut + Vector3(0, 0.3, 0), "or")
	_boule(Vector3(0.75, 0.6, 0.75), haut + Vector3(0, 0.7, 0), "or")
	_papillon(haut + Vector3(0, 1.7, 0), _dehors(0.0), 2.4, 0.3, false)
	# Le verre arrête le joueur (et la caméra) : surface pleine de 12 pans.
	var faces := PackedVector3Array()
	for k in 12:
		for j in 4:
			var q: Array[Vector3] = []
			for e: Array in [[k, j], [k + 1, j], [k + 1, j + 1], [k, j + 1]]:
				var t: float = PI * 0.5 * e[1] / 4.0
				q.append(base + _dir(30.0 * e[0]) * cos(t) * r + Vector3(0, sin(t) * montee, 0))
			faces.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	var f := ConcavePolygonShape3D.new()
	f.backface_collision = true
	f.set_faces(faces)
	_solide(f, Transform3D())


# ---------------------------------------------------------------- enseigne et portes

const COURBE := 10.5                  # rayon de courbure du ruban


## Point du ruban : `x` le long de la courbe, `h` au-dessus de l'axe (repère de l'enseigne).
static func _sur_ruban(x: float, h: float, z := 0.0) -> Vector3:
	var a := x / COURBE
	return Vector3((COURBE + h) * sin(a), (COURBE + h) * cos(a) - COURBE, z)


func _enseigne() -> void:
	var b := _dehors(0.0)
	var o := _pos(0.0, 14.5, SOL + 6.75)
	var demi := 3.95
	var h := 0.58
	var ruban := _am("ruban")
	var n := 28
	for i in n:
		var x0 := lerpf(-demi, demi, float(i) / n)
		var x1 := lerpf(-demi, demi, float(i + 1) / n)
		for z: float in [0.0, -0.14]:
			var nn := b.z * (1.0 if z == 0.0 else -1.0)
			ruban.carre(o + b * _sur_ruban(x0, -h, z), o + b * _sur_ruban(x1, -h, z), o + b * _sur_ruban(x1, h, z), o + b * _sur_ruban(x0, h, z), nn, nn)
	# Cadre d'or et filet intérieur.
	for e: Array in [[h, demi, 0.085], [h - 0.15, demi - 0.18, 0.018]]:
		var cadre := PackedVector3Array()
		for i in n + 1:
			cadre.append(o + b * _sur_ruban(lerpf(-e[1], e[1], float(i) / n), e[0], 0.02))
		for i in n + 1:
			cadre.append(o + b * _sur_ruban(lerpf(e[1], -e[1], float(i) / n), -e[0], 0.02))
		_am("or").tube(cadre, e[2], b.z, 6, true)
	# Volutes aux deux bouts, en haut et en bas.
	for s: float in [-1.0, 1.0]:
		for v: Array in [[demi + 0.22, 0.42, 0.60, 1.0], [demi + 0.10, -0.60, 0.40, -1.0], [demi - 1.15, 0.92, 0.34, 1.0]]:
			var c := _sur_ruban(s * v[0], v[1], 0.05)
			var spirale := PackedVector3Array()
			for i in 23:
				var t := i / 22.0
				var ang: float = PI * 0.5 + s * v[3] * (PI * 0.5 - t * TAU * 1.45)
				var r: float = v[2] * pow(1.0 - t, 0.75) + 0.05
				spirale.append(o + b * (c + Vector3(cos(ang) * r, sin(ang) * r, 0.02)))
			_am("or").tube(spirale, 0.065, b.z, 6)
			_boule(Vector3.ONE * 0.2, o + b * c, "or")
	# Lettres d'or en relief, courbées avec le ruban (un seul maillage, pas d'étiquette à plat).
	var texte := TextMesh.new()
	texte.text = "La Bibliothèque des Souvenirs"
	texte.font = load("res://polices/Cinzel.ttf")
	texte.font_size = 48
	texte.pixel_size = 0.01
	texte.depth = 0.05
	texte.curve_step = 2.0
	var t := texte.get_mesh_arrays()
	var pts: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	if pts.size() > 0:
		var boite := texte.get_aabb()
		var k := 7.25 / boite.size.x
		var milieu := boite.get_center()
		for i in pts.size():
			var p := pts[i] - milieu
			pts[i] = _sur_ruban(p.x * k, p.y * k, p.z + 0.03)
		t[Mesh.ARRAY_VERTEX] = pts
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		var mi := _objet(m, "or_texte", Transform3D(b, o))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Pendeloque sous le ruban.
	for s: float in [-1.0, 1.0]:
		var c := PackedVector3Array()
		for i in 12:
			var u := i / 11.0
			c.append(o + b * Vector3(s * u * 1.1, -h - 0.05 - 0.42 * pow(1.0 - u, 2.0), 0.0))
		_am("or").tube(c, 0.04, b.z, 5)
	_boule(Vector3(0.16, 0.3, 0.16), o + b * Vector3(0, -h - 0.6, 0), "or")

	# Le livre géant, ouvert, penché vers le visiteur, et son papillon dans un cercle d'or.
	var lb := b * Basis(Vector3.RIGHT, 0.92)
	var lo := _pos(0.0, 14.1, SOL + MUR + 1.95)
	for s: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = _demi_livre(s, "cuir")
		mi.transform = Transform3D(lb * Basis(Vector3.BACK, s * 0.10) * Basis.from_scale(Vector3(3.0, 1.9, 1.75)), lo)
		add_child(mi)
	_bloc(Vector3(2.4, 1.0, 1.0), _pos(0.0, 13.5, SOL + MUR + 1.3), "calcaire", false, b)
	var pc := lo + b * Vector3(0, 0.95, 0.75)
	_lot(_anneau(1.02, 0.06), "or", Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), pc))
	_papillon(pc + b.z * 0.08, b, 2.3, 0.28, false)
	_lueur(_pos(0.0, 16.6, SOL + 6.2), OR_CHAUD, 2.6, 8.5)


## Moitié d'un livre ouvert : de la reliure (x = 0) au bord (x = `s`), profondeur 1,3, pages bombées vers +Y.
func _demi_livre(s: float, couverture: String) -> ArrayMesh:
	var cle := "demi:%s:%s" % [s, couverture]
	if _meshes.has(cle):
		return _meshes[cle]
	var page := Amas.new()
	var nb := 9
	var xs: Array[float] = []
	var ys: Array[float] = []
	for i in nb + 1:
		var u := float(i) / nb
		xs.append(u * 0.96)
		ys.append(0.05 + 0.19 * sin(PI * pow(maxf(u, 0.0001), 0.5)) + 0.05 * (1.0 - u))
	for i in nb:
		var n0 := Vector3(-s * (ys[mini(i + 1, nb)] - ys[maxi(i - 1, 0)]), xs[mini(i + 1, nb)] - xs[maxi(i - 1, 0)], 0).normalized()
		var n1 := Vector3(-s * (ys[mini(i + 2, nb)] - ys[i]), xs[mini(i + 2, nb)] - xs[i], 0).normalized()
		var a := Vector3(s * xs[i], ys[i], -0.62)
		var b := Vector3(s * xs[i + 1], ys[i + 1], -0.62)
		var z := Vector3(0, 0, 1.24)
		page.carre(a, b, b + z, a + z, n0, n1, Vector2(float(i) / nb, 0), Vector2(float(i + 1) / nb, 0), Vector2(float(i + 1) / nb, 1), Vector2(float(i) / nb, 1))
		for f: float in [-0.62, 0.62]:
			var nn := Vector3(0, 0, signf(f))
			page.carre(Vector3(s * xs[i], 0, f), Vector3(s * xs[i + 1], 0, f), Vector3(s * xs[i + 1], ys[i + 1], f), Vector3(s * xs[i], ys[i], f), nn, nn,
					Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, ys[i + 1]), Vector2(-1, ys[i]))
	var bx := s * xs[nb]
	page.carre(Vector3(bx, 0, -0.62), Vector3(bx, 0, 0.62), Vector3(bx, ys[nb], 0.62), Vector3(bx, ys[nb], -0.62), Vector3(s, 0, 0), Vector3(s, 0, 0),
			Vector2(-1, 0), Vector2(-1, 0), Vector2(-1, ys[nb]), Vector2(-1, ys[nb]))
	var m := page.ajouter_a(ArrayMesh.new(), _mat("biblio_page"))
	var cuir := Amas.new()
	cuir.boite(Vector3(s * 0.51, -0.025, 0), Vector3(1.02, 0.05, 1.32))
	cuir.ajouter_a(m, _mat(couverture))
	var coins := Amas.new()
	for z: float in [-0.6, 0.6]:
		coins.boite(Vector3(s * 0.95, -0.02, z), Vector3(0.16, 0.075, 0.14))
	coins.ajouter_a(m, _mat("or"))
	_meshes[cle] = m
	return m


## Deux battants de verre, ouverts vers le dehors : 5 m de passage.
func _portes() -> void:
	var fer := Amas.new()
	var l := 2.1
	var h := 4.7
	for x: float in [0.05, l * 0.5, l - 0.05]:
		fer.boite(Vector3(x, h * 0.5, 0), Vector3(0.10 if x != l * 0.5 else 0.045, h, 0.09))
	for i in 8:
		var y := 0.06 + (h - 0.12) * i / 7.0
		fer.boite(Vector3(l * 0.5, y, 0), Vector3(l, 0.14 if i in [0, 7] else 0.045, 0.07))
	fer.boite(Vector3(l * 0.5, 0.35, 0), Vector3(l, 0.6, 0.06))
	var battant := fer.ajouter_a(ArrayMesh.new())
	var verre := Amas.new()
	verre.carre(Vector3(0, 0, 0), Vector3(l, 0, 0), Vector3(l, h, 0), Vector3(0, h, 0), Vector3.BACK, Vector3.BACK)
	var vitre := verre.ajouter_a(ArrayMesh.new())
	var b := _dehors(0.0)
	for s: float in [-1.0, 1.0]:
		var gond := _pos(0.0, APOTHEME + 0.4, SOL) + b * Vector3(s * 2.66, 0, 0)
		var pb := b * Basis(Vector3.UP, -PI * 0.5 + s * 0.14)
		var t := Transform3D(pb, gond)
		_lot(battant, "fer_noir", t)
		_lot_dedans(vitre, "vitre", t, Color.TRANSPARENT, 400.0, false)
		_lot(_cyl_unite, "or", _t(gond + pb * Vector3(l - 0.2, 1.9, 0), Vector3(0.05, 0.7, 0.16), pb))
		_boite_solide(Vector3(l, h, 0.1), t * Transform3D(Basis(), Vector3(l * 0.5, h * 0.5, 0)))


# ---------------------------------------------------------------- abords : parvis, urnes, livres géants, jardin

func _abords() -> void:
	# Parvis : du bord de l'Allée des Souvenirs au pied du perron.
	var allee := lisser(PackedVector2Array(PlanLieux.PROMENADE[4][2]))
	var bord := PackedVector2Array()
	var c := Vector2(CENTRE.x, CENTRE.z)
	for i in range(1, allee.size()):
		var d := (allee[i] - allee[i - 1]).normalized()
		var cote := Vector2(-d.y, d.x)
		if cote.dot(c - allee[i]) < 0.0:
			cote = -cote
		var p := allee[i] + cote * (PlanLieux.LARGEUR_PROMENADE * 0.5 + 0.28)
		if absf(p.x - c.x) < 8.2:
			bord.append(p)
	var contour := bord.duplicate()
	for p: Vector2 in [Vector2(c.x - 8.6, 140.2), Vector2(c.x - 6.0, 142.5), Vector2(c.x + 6.0, 142.5), Vector2(c.x + 8.6, 140.2)]:
		contour.append(p)
	_plan_eau(contour, 0.04, "dalles_claires")
	for s: float in [-1.0, 1.0]:
		var depart := bord[bord.size() - 1] if s < 0.0 else bord[0]
		var cote := PackedVector2Array([depart, Vector2(c.x + s * 8.6, 140.2), Vector2(c.x + s * 7.6, 141.4)])
		_ruban(cote, -0.15, 0.15, 0.16, "calcaire")
		_ruban(cote, s * 0.18 - 0.03, s * 0.18 + 0.03, 0.10, "liseuse")      # du côté du parvis

	# De part et d'autre du perron : piédestaux, urnes d'hortensias violets, lanternes.
	for s: float in [-1.0, 1.0]:
		if s < 0.0:
			_urne(_pos(-26.5, 16.5, 0.0), 1.35, 1.0)
		_urne(_pos(s * 37.0, 15.75, 0.0), 0.75, 1.15)
		_lanterne_papillon(_pos(s * 20.5, 15.1, SOL), 1.35, deg_to_rad(s * 20.0), true)
		_lanterne_papillon(_pos(s * 19.0, 14.45, SOL), 0.85, 0.3)
		_lanterne_papillon(_pos(s * 26.2, 18.1, 0.0), 1.25, deg_to_rad(s * 30.0))
		_lanterne_papillon(_pos(s * 29.0, 18.4, 0.0), 0.85, 0.7)
		_lanterne_papillon(_pos(s * 22.0, 16.35, SOL * 0.6), 0.6, 0.4)
		# Étendards sur la façade, de chaque côté de l'enseigne.
		_drapeau(_pos(s * 22.0, 13.95, SOL + 6.5), _dehors(s * 22.0), 1.3, 3.7)
		_drapeau(_pos(s * 75.0, 14.1, SOL + 6.3), _dehors(s * 75.0), 1.1, 3.0)
		# Lanternes en applique sur les colonnes.
		for a: float in [45.0, 75.0, 105.0]:
			_bloc_detail(Vector3(0.06, 0.06, 0.75), _pos(s * a, 14.15, SOL + 4.6), "bronze", _dehors(s * a))
			_lanterne_suspendue(_pos(s * a, 14.45, SOL + 4.6), 0.12, 0.75)

	_pile_geante(_pos(-30.5, 19.4, 0.0), _dehors(36.0))      # les dos vers le parvis


func _urne(p: Vector3, hauteur: float, taille: float) -> void:
	_bloc(Vector3(1.0, hauteur, 1.0), p + Vector3(0, hauteur * 0.5, 0), "calcaire")
	_bloc(Vector3(1.2, 0.14, 1.2), p + Vector3(0, 0.07, 0), "calcaire", false)
	_bloc(Vector3(1.22, 0.13, 1.22), p + Vector3(0, hauteur - 0.03, 0), "calcaire", false)
	var h := p + Vector3(0, hauteur + 0.03, 0)
	_lot(_vase(), "calcaire", _t(h, Vector3.ONE * taille * 0.85))
	_hortensia(h + Vector3(0, taille * 0.72, 0), taille * 1.15, VIOLETS)
	var f := CylinderShape3D.new()
	f.radius = taille * 0.55
	f.height = taille * 1.4
	_solide(f, Transform3D(Basis(), h + Vector3(0, taille * 0.7, 0)))


## Pile de livres géants et coffret au papillon : on peut grimper dessus (un souvenir flotte au-dessus).
func _pile_geante(p: Vector3, b: Basis) -> void:
	var y := 0.0
	for e: Array in [[Vector3(2.7, 0.52, 1.9), "cuir", 0.0], [Vector3(2.45, 0.42, 1.75), "cuir_vert", 0.16]]:
		var t: Vector3 = e[0]
		var r := b * _ry(e[2])
		var c := p + Vector3(0, y + t.y * 0.5, 0)
		for s: float in [-1.0, 1.0]:
			_bloc(Vector3(t.x, 0.07, t.z), c + Vector3(0, s * (t.y * 0.5 - 0.035), 0), e[1], false, r)
		_bloc(Vector3(t.x - 0.16, t.y - 0.12, t.z - 0.14), c - r.z * 0.04, "parchemin", false, r)
		_bloc(Vector3(t.x, t.y, 0.12), c + r * Vector3(0, 0, t.z * 0.5 - 0.02), e[1], false, r)      # le dos, vers le visiteur
		for x: float in [-0.42, -0.30, 0.30, 0.42]:
			_bloc(Vector3(0.05, t.y + 0.02, 0.15), c + r * Vector3(x * t.x, 0, t.z * 0.5 - 0.02), "or", false, r)
		_boite_solide(t, Transform3D(r, c))
		y += t.y
	var taille := Vector3(1.5, 0.95, 0.75)
	var bc := b * _ry(-0.08)
	var cc := p + bc * Vector3(-0.1, y + taille.y * 0.5, 0)
	_bloc(taille, cc, "cuir", true, bc)
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(taille.x + 0.04, 0.05, taille.z + 0.04), cc + Vector3(0, s * taille.y * 0.47, 0), "or", false, bc)
		_bloc(Vector3(0.05, taille.y, taille.z + 0.04), cc + bc * Vector3(s * taille.x * 0.48, 0, 0), "or", false, bc)
	_papillon(cc + bc * Vector3(0, 0, taille.z * 0.5 + 0.04), bc, 1.0, 0.0, false)


func _jardin() -> void:
	# Sentier en anneau, d'un côté à l'autre du parvis.
	var anneau := PackedVector2Array()
	for i in 28:
		var p := _pos(30.0 + 300.0 * i / 27.0, 17.7, 0)
		anneau.append(Vector2(p.x, p.z))
	_chemin(anneau, 1.9, "terre", false)
	# Arcades de pierre de chaque côté, comme un cloître en ruine : le sentier passe dessous.
	var arche := Formes.arcade(3.8, 4.1, 2.9, 1.9, 0.6, 18)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var m := _pos(s * 90.0, 17.6 + 3.8 * k, 0.0)
			_lot(arche, "calcaire", Transform3D(Basis(), m))
			_bloc(Vector3(3.9, 0.22, 0.85), m + Vector3(0, 4.2, 0), "calcaire", false)
		for k in 3:
			var p := _pos(s * 90.0, 15.7 + 3.8 * k, 0.0)
			_bloc(Vector3(0.95, 4.2, 0.6), p + Vector3(0, 2.1, 0), "calcaire")
			_bloc(Vector3(1.15, 0.2, 0.85), p + Vector3(0, 1.95, 0), "calcaire", false)
		_bloc(Vector3(1.9, 3.6, 0.45), _pos(s * 90.0, 14.4, 1.8), "calcaire")      # attache au bâtiment
		_bloc(Vector3(2.0, 0.2, 0.7), _pos(s * 90.0, 14.4, 3.7), "calcaire", false)
		_guirlande(PackedVector3Array([_pos(s * 90.0, 14.5, 4.0), _pos(s * 90.0, 18.5, 4.5), _pos(s * 90.0, 23.2, 4.4)]), 2.6, 1.0)
	# Massifs au pied des murs et derrière le sentier.
	for s: float in [-1.0, 1.0]:
		for a: float in [47.0, 60.0, 76.0, 118.0, 146.0, 170.0]:
			var p := _pos(s * a, 15.5, 0.0)
			_hortensia(p, _hasard.randf_range(0.9, 1.2), VIOLETS if _hasard.randf() < 0.7 else ROSES)
			for i in 5:
				var q := _pos(s * (a + _hasard.randf_range(3.0, 11.0)), _hasard.randf_range(14.7, 15.9), 0.35)
				_feuillage(q, _hasard.randf_range(0.9, 1.5), _dir(s * a), 0.0)
		for i in 26:
			var a := _hasard.randf_range(38.0, 172.0)
			if absf(a - 90.0) < 5.0:
				continue
			var p := _pos(s * a, _hasard.randf_range(19.4, 22.5), 0.0)
			p.y = _sol(p.x, p.z)
			_feuillage(p + Vector3(0, 0.4, 0), _hasard.randf_range(0.9, 1.7), Vector3(0, 1, 0), 0.0)
			if i % 4 == 0:
				_nature("fougere" if _hasard.randf() < 0.5 else "herbe_haute", p, _hasard.randf_range(0.6, 1.0), _hasard.randf() * TAU, 60.0)
	# Lierre et glycine sur la façade et la corniche.
	for s: float in [-1.0, 1.0]:
		var ligne := PackedVector3Array()
		for i in 9:
			ligne.append(_pos(s * lerpf(17.5, 66.0, i / 8.0), 14.25, SOL + MUR + 0.95))
		_guirlande(ligne, 4.2, 1.15)
		_guirlande(PackedVector3Array([_pos(s * 15.0, 14.35, SOL + MUR + 1.0), _pos(s * 28.0, 14.4, SOL + MUR + 1.0)]), 7.0, 1.7)
		_guirlande(PackedVector3Array([_pos(s * 100.0, 14.2, SOL + MUR + 0.9), _pos(s * 135.0, 14.2, SOL + MUR + 0.9)]), 2.2, 1.0)
		# Quelques glycines retombent aussi à l'intérieur, au pied du dôme.
		for a: float in [62.0, 105.0, 148.0]:
			_guirlande(PackedVector3Array([_pos(s * (a - 7.0), 11.8, SOL + MUR + 0.8), _pos(s * (a + 7.0), 11.8, SOL + MUR + 0.8)]), 3.0, 0.8)
		# Lianes le long des colonnes de l'entrée.
		for a: float in [15.0, 45.0]:
			for i in 26:
				var t := i / 25.0
				_feuillage(_pos(s * (a + 1.9 + sin(t * 9.0) * 0.9), 13.75, SOL + 0.2 + t * 6.6), _hasard.randf_range(0.45, 0.8), _dir(s * a), 0.0)
	# Banc au fond du jardin, sous les grands arbres.
	_banc(_pos(169.0, 22.2, 0.0), _vers_centre(169.0))
	_lanterne_papillon(_pos(164.0, 21.8, 0.0), 1.1, 0.4)
	for e: Array in [[112.0, 24.5, 1.7], [138.0, 25.0, 1.9], [196.0, 25.5, 1.8], [222.0, 24.5, 1.9], [248.0, 24.5, 1.7], [62.0, 25.5, 1.6], [-60.0, 25.5, 1.65]]:
		var p := _pos(e[0], e[1], 0.0)
		_arbre_kit(KIT_ARBRES, Vector3(p.x, _sol(p.x, p.z), p.z), 8.6 * e[2], Color("7f9a4a"))
	_particules(14, 7.0, _pos(0.0, 18.0, 3.5), Vector3(9, 2.5, 4), _quad_maillage(0.26, _mat_papillon(Color("ffc657"), 2.6)), Vector3(0, 0.05, 0), 0.6)


# ---------------------------------------------------------------- dedans : rayonnages, escaliers, galeries

func _rayonnages() -> void:
	var lampes_b: Array[Transform3D] = []
	for s: float in [-1.0, 1.0]:
		var a0 := ESCALIER.y + 3.0
		var a1 := FIN_GALERIE
		var ya := SOL + 0.16
		_secteur("acajou", _rect(11.55, 12.24, SOL, ya), s * a0, s * a1, 4.0)
		_secteur("acajou", _rect(12.19, 12.24, ya, SOL + 3.78), s * a0, s * a1, 4.0)
		for k in range(1, 8):
			_secteur("acajou", _rect(11.68, 12.2, ya + 0.455 * k - 0.035, ya + 0.455 * k), s * a0, s * a1, 4.0)
		_secteur("acajou", PackedVector2Array([Vector2(11.62, SOL + 3.6), Vector2(12.2, SOL + 3.6), Vector2(12.2, SOL + 3.79), Vector2(11.45, SOL + 3.79), Vector2(11.45, SOL + 3.72)]),
				s * a0, s * a1, 4.0)
		_secteur("or", _rect(11.6, 11.625, SOL + 3.62, SOL + 3.67), s * a0, s * a1, 4.0)
		var nb := 12
		for i in nb + 1:
			var a := lerpf(a0, a1, float(i) / nb)
			var b := _vers_centre(s * a)
			_lot_dedans(_boite_unite, "acajou", _t(_pos(s * a, 11.92, SOL + 1.88), Vector3(0.09, 3.76, 0.62), b), Color.TRANSPARENT, 400.0)
			_lot_dedans(_boite_unite, "or", _t(_pos(s * a, 11.60, SOL + 3.45), Vector3(0.13, 0.14, 0.05), b))
		for k in 8:
			for i in nb:
				var m := (a1 - a0) / nb
				_rangee(s, a0 + m * i + 0.25, a0 + m * (i + 1) - 0.25, ya + 0.455 * k, 11.93, 0.40)
		for i in 6:
			_tranche_solide(11.55, 12.5, s * lerpf(a0, a1, i / 6.0), s * lerpf(a0, a1, (i + 1) / 6.0), SOL, SOL + 3.8, SOL + 3.8)
		for a: float in [91.0, 134.0]:
			_echelle(s * a)
		# Petites bibliothèques de la galerie, contre les piliers entre les fenêtres.
		for a: float in [105.0, 135.0]:
			var b := _vers_centre(s * a)
			var p := _pos(s * a, 12.22, SOL + GALERIE)
			_lot(_boite_unite, "acajou", _t(p + b * Vector3(0, 1.05, -0.17), Vector3(1.9, 2.1, 0.05), b))
			_boite_solide(Vector3(1.9, 2.1, 0.45), Transform3D(b, p + Vector3(0, 1.05, 0)))
			for x: float in [-0.94, 0.94]:
				_lot(_boite_unite, "acajou", _t(p + b * Vector3(x, 1.05, 0), Vector3(0.07, 2.1, 0.42), b))
			for k in 5:
				var y := 0.08 + 0.48 * k
				_lot(_boite_unite, "acajou", _t(p + b * Vector3(0, y, 0), Vector3(1.9, 0.05, 0.42 if k < 4 else 0.52), b))
				if k < 4:
					_rangee(s, a - 4.0, a + 4.0, SOL + GALERIE + y + 0.025, 12.22, 0.40)


## Une rangée de livres entre deux angles, posée à la hauteur y.
func _rangee(s: float, a0: float, a1: float, y: float, r: float, haut: float) -> void:
	var a := a0
	var deg := rad_to_deg(1.0 / r)
	var teinte := CUIRS[_hasard.randi() % CUIRS.size()]
	var reste := 0
	while a < a1:
		if reste <= 0:      # des séries de même reliure, comme de vraies collections
			reste = _hasard.randi_range(2, 8)
			teinte = CUIRS[_hasard.randi() % CUIRS.size()].lightened(_hasard.randf_range(0.0, 0.12))
			if _hasard.randf() < 0.10:
				a += _hasard.randf_range(0.08, 0.2) * deg
		reste -= 1
		var l := _hasard.randf_range(0.05, 0.095)
		var h := haut * _hasard.randf_range(0.68, 0.98)
		var m := a + l * 0.5 * deg
		if a + l * deg > a1:
			break
		var d := _hasard.randf_range(0.26, 0.34)
		var b := _vers_centre(s * m)
		if _hasard.randf() < 0.04:
			b = b * Basis(Vector3.BACK, s * 0.16)
		_lot_dedans(_livre_range(), "biblio_livre", Transform3D(b * Basis.from_scale(Vector3(l * 0.94, h, d)),
				_pos(s * m, r - 0.05 + (0.34 - d) * 0.5, y + h * 0.5)), teinte, 90.0, false)
		a += l * deg


## Livre sur un rayon : une boîte sans ses faces cachées (dessous et fond).
func _livre_range() -> Mesh:
	if not _meshes.has("range"):
		var a := Amas.new()
		for f: Array in [[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.UP, Vector3.RIGHT, Vector3.BACK],
				[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.BACK]]:
			var c: Vector3 = f[0] * 0.5
			var u: Vector3 = f[1] * 0.5
			var v: Vector3 = f[2] * 0.5
			a.carre(c - u - v, c + u - v, c + u + v, c - u + v, f[0], f[0])
		_meshes["range"] = a.ajouter_a(ArrayMesh.new())
	return _meshes["range"]


func _echelle(a: float) -> void:
	var b := _vers_centre(a)
	var bas := _pos(a, 10.95, SOL)
	var haut := _pos(a, 11.52, SOL + 3.55)
	for x: float in [-0.24, 0.24]:
		_segment(bas + b.x * x, haut + b.x * x, 0.065, "bois_ponton")
	for i in 10:
		var p := bas.lerp(haut, (i + 0.6) / 10.5)
		_lot_dedans(_cyl_unite, "bois_ponton", _t(p, Vector3(0.045, 0.48, 0.045), b * Basis(Vector3.BACK, PI * 0.5)))
	_lot_dedans(_boite_unite, "or", _t(haut, Vector3(0.6, 0.06, 0.1), b))


func _escaliers_et_galeries() -> void:
	var nb := 20
	var largeur := Vector2(10.6, 12.26)
	for s: float in [-1.0, 1.0]:
		for i in nb:
			var a0 := lerpf(ESCALIER.x, ESCALIER.y, float(i) / nb)
			var a1 := lerpf(ESCALIER.x, ESCALIER.y, float(i + 1) / nb)
			var h := SOL + GALERIE * (i + 1) / nb
			_secteur("acajou", _rect(largeur.x, largeur.y, SOL, h - 0.04), s * a0, s * a1, 3.0)
			_secteur("dalles_claires", _rect(largeur.x - 0.04, largeur.y, h - 0.04, h), s * a0, s * a1, 3.0)
			_secteur("liseuse", _rect(largeur.x + 0.1, largeur.y - 0.1, h - 0.075, h - 0.045), s * (a0 - 0.06), s * (a0 + 0.1), 1.0)
		# Moulures d'or sur le flanc : une qui suit la pente, une plinthe, des montants.
		for e: Array in [[0.30, 0.035], [0.48, 0.015]]:
			var pente := PackedVector3Array()
			var plinthe := PackedVector3Array()
			for i in 13:
				var a := lerpf(ESCALIER.x + 8.0 + e[0] * 6.0, ESCALIER.y - 1.0, i / 12.0)
				pente.append(_pos(s * a, largeur.x - 0.02, _hauteur_garde(a) - e[0]))
				plinthe.append(_pos(s * a, largeur.x - 0.02, SOL + e[0] * 0.6))
			_am("or").tube(pente, e[1], Vector3.UP, 5)
			_am("or").tube(plinthe, e[1], Vector3.UP, 5)
		for a: float in [42.0, 52.0, 62.0]:
			_am("or").tube(PackedVector3Array([_pos(s * a, largeur.x - 0.02, SOL + 0.29), _pos(s * a, largeur.x - 0.02, _hauteur_garde(a) - 0.48)]), 0.015, _dir(s * a), 5)
		# Pente invisible, posée au milieu des marches (21°).
		var demi := (ESCALIER.y - ESCALIER.x) / nb * 0.5
		for i in 10:
			var a0 := lerpf(ESCALIER.x - demi, ESCALIER.y - demi, i / 10.0)
			var a1 := lerpf(ESCALIER.x - demi, ESCALIER.y - demi, (i + 1) / 10.0)
			_tranche_solide(largeur.x, 12.5, s * a0, s * a1, SOL - 0.1, SOL + GALERIE * i / 10.0, SOL + GALERIE * (i + 1) / 10.0)
		_tranche_solide(largeur.x, 12.5, s * (ESCALIER.y - demi), s * (ESCALIER.y + 3.0), SOL - 0.1, SOL + GALERIE, SOL + GALERIE)
		# Galerie : plancher de bois, rive d'or, colonnettes, garde-corps.
		var y := SOL + GALERIE
		_secteur("acajou", PackedVector2Array([Vector2(10.5, y - 0.22), Vector2(12.26, y - 0.22), Vector2(12.26, y), Vector2(10.42, y), Vector2(10.42, y - 0.12)]),
				s * ESCALIER.y, s * FIN_GALERIE, 4.0)
		_secteur("or", _rect(10.39, 10.425, y - 0.1, y - 0.04), s * ESCALIER.y, s * FIN_GALERIE, 4.0)
		for i in 7:
			_tranche_solide(10.45, 12.5, s * lerpf(ESCALIER.y, FIN_GALERIE, i / 7.0), s * lerpf(ESCALIER.y, FIN_GALERIE, (i + 1) / 7.0), y - 0.22, y, y)
		for i in 4:
			var p := _pos(s * lerpf(ESCALIER.y + 1.0, FIN_GALERIE - 1.0, i / 3.0), 10.62, SOL)
			_colonne(0.17, GALERIE - 0.2, p + Vector3(0, (GALERIE - 0.2) * 0.5, 0), "or", true)
			_colonne(0.32, 0.18, p + Vector3(0, 0.09, 0), "acajou")
			_colonne(0.34, 0.14, p + Vector3(0, GALERIE - 0.3, 0), "or")
		_garde_corps(s)


func _hauteur_garde(a: float) -> float:
	return SOL + GALERIE * clampf((a - ESCALIER.x) / (ESCALIER.y - ESCALIER.x), 0.0, 1.0)


func _garde_corps(s: float) -> void:
	var r := 10.55
	var main := PackedVector3Array()
	var bas := PackedVector3Array()
	var n := 60
	for i in n + 1:
		var a := lerpf(ESCALIER.x + 1.0, FIN_GALERIE, float(i) / n)
		var y := _hauteur_garde(a)
		main.append(_pos(s * a, r, y + 1.05))
		bas.append(_pos(s * a, r, y + 0.16))
		_lot_dedans(_cyl_unite, "or", _t(_pos(s * a, r, y + 0.55), Vector3(0.035, 1.0, 0.035)))
		if i < n:      # une volute entre deux barreaux : simple losange d'or
			var m := lerpf(ESCALIER.x + 1.0, FIN_GALERIE, (i + 0.5) / n)
			_lot_dedans(_boite_unite, "or", _t(_pos(s * m, r, _hauteur_garde(m) + 0.6), Vector3(0.13, 0.13, 0.02), _dehors(s * m) * Basis(Vector3.BACK, PI * 0.25)))
	main.append(_pos(s * FIN_GALERIE, 12.2, SOL + GALERIE + 1.05))
	bas.append(_pos(s * FIN_GALERIE, 12.2, SOL + GALERIE + 0.16))
	_am("acajou").tube(main, 0.055, Vector3.UP, 6)
	_am("or").tube(bas, 0.025, Vector3.UP, 5)
	for i in 5:
		_lot_dedans(_cyl_unite, "or", _t(_pos(s * FIN_GALERIE, 10.85 + 0.3 * i, SOL + GALERIE + 0.55), Vector3(0.035, 1.0, 0.035)))
	for a: float in [ESCALIER.x + 0.6, ESCALIER.y]:
		_lot_dedans(_boite_unite, "acajou", _t(_pos(s * a, r, _hauteur_garde(a) + 0.6), Vector3(0.18, 1.25, 0.18), _dehors(s * a)))
		_lot_dedans(_sphere_unite, "or", _t(_pos(s * a, r, _hauteur_garde(a) + 1.32), Vector3.ONE * 0.2))
	for i in 6:
		var a0 := lerpf(ESCALIER.x, ESCALIER.y, i / 6.0)
		var a1 := lerpf(ESCALIER.x, ESCALIER.y, (i + 1) / 6.0)
		_tranche_solide(r - 0.05, r + 0.05, s * a0, s * a1, SOL, _hauteur_garde(a0) + 1.1, _hauteur_garde(a1) + 1.1)
	for i in 8:
		_tranche_solide(r - 0.05, r + 0.05, s * lerpf(ESCALIER.y, FIN_GALERIE, i / 8.0), s * lerpf(ESCALIER.y, FIN_GALERIE, (i + 1) / 8.0),
				SOL + GALERIE, SOL + GALERIE + 1.1, SOL + GALERIE + 1.1)
	_tranche_solide(r, 12.5, s * (FIN_GALERIE - 0.3), s * (FIN_GALERIE + 0.3), SOL + GALERIE, SOL + GALERIE + 1.1, SOL + GALERIE + 1.1)


# ---------------------------------------------------------------- salon : tapis, table, fauteuils

func _salon() -> void:
	_secteur("tapis", _rect(0.0, 5.3, SOL, SOL + 0.02), 0, 360, 8.0)
	for e: Array in [[5.0, 5.12], [4.7, 4.74], [2.2, 2.28]]:
		_secteur("or", _rect(e[0], e[1], SOL + 0.01, SOL + 0.028), 0, 360, 8.0)
	# Table ronde en acajou, pied central et quatre griffes.
	_secteur("acajou", PackedVector2Array([Vector2(0, SOL + 0.78), Vector2(1.45, SOL + 0.78), Vector2(1.55, SOL + 0.84), Vector2(1.55, SOL + 0.9), Vector2(0, SOL + 0.9)]), 0, 360, 9.0)
	_secteur("or", _rect(1.32, 1.36, SOL + 0.89, SOL + 0.906), 0, 360, 9.0)
	_secteur("or", _rect(1.545, 1.565, SOL + 0.85, SOL + 0.885), 0, 360, 9.0)
	_colonne(0.5, 0.8, CENTRE + Vector3(0, SOL + 0.4, 0), "acajou")
	_boule(Vector3(0.8, 0.45, 0.8), CENTRE + Vector3(0, SOL + 0.45, 0), "acajou")
	for k in 4:
		var d := _dir(45.0 + 90.0 * k)
		_segment(CENTRE + Vector3(0, SOL + 0.35, 0), CENTRE + d * 0.95 + Vector3(0, SOL + 0.08, 0), 0.16, "acajou")
		_boule(Vector3.ONE * 0.2, CENTRE + d * 0.98 + Vector3(0, SOL + 0.1, 0), "or")
	var plateau := CylinderShape3D.new()
	plateau.radius = 1.5
	plateau.height = 0.9
	_solide(plateau, Transform3D(Basis(), CENTRE + Vector3(0, SOL + 0.45, 0)))
	var y := SOL + 0.9
	var regicide := JeuRegicide.creer()      # le jeu de cartes au milieu de la table, tourné vers l'entrée
	regicide.transform = Transform3D(Basis(Vector3.UP, PI), CENTRE + Vector3(0, SOL, 0))
	add_child(regicide)
	for a: float in [30.0, 210.0]:
		_lot_dedans(_vase(), "bronze", _t(_pos(a, 0.95, y), Vector3.ONE * 0.24))
		_hortensia(_pos(a, 0.95, y + 0.16), 0.42, VIOLETS)
	for a: float in [70.0, 160.0, 250.0, 340.0]:
		var h := 0.0
		for i in 3:
			var ep := _hasard.randf_range(0.05, 0.08)
			_lot_dedans(_boite_unite, "biblio_livre", _t(_pos(a, 1.0, y + h + ep * 0.5), Vector3(ep, 0.36, 0.26),
					_ry(deg_to_rad(a) + _hasard.randf_range(-0.4, 0.4)) * Basis(Vector3.BACK, PI * 0.5)), CUIRS[_hasard.randi() % CUIRS.size()], 90.0, false)
			h += ep
	for a: float in [72.0, 130.0, -130.0, -72.0]:
		_fauteuil(_pos(a, 4.1, SOL), _vers_centre(a))
		if absf(a) > 100.0:      # guéridon et sa pile de livres
			var g := _pos(a - signf(a) * 24.0, 4.5, SOL)
			_colonne(0.75, 0.05, g + Vector3(0, 0.62, 0), "acajou", true)
			_colonne(0.1, 0.6, g + Vector3(0, 0.3, 0), "or")
			_colonne(0.45, 0.05, g + Vector3(0, 0.03, 0), "acajou")
	# Banquette sous la fenêtre au papillon.
	for s: float in [-1.0, 1.0]:
		_canape(_pos(180.0 + s * 8.2, 11.2, SOL), _vers_centre(180.0 + s * 8.2), 1.7)
	# Tentures pourpres de part et d'autre de la fenêtre du fond.
	for s: float in [-1.0, 1.0]:
		_tenture(_pos(180.0 + s * 13.0, 11.95, SOL + 5.6), _vers_centre(180.0 + s * 13.0), 0.95, 5.5, "velours")


## Fauteuil club en cuir : `base` +Z = devant.
func _fauteuil(p: Vector3, base: Basis) -> void:
	var b := base
	var fin := 75.0
	for e: Array in [[Vector3(0.82, 0.30, 0.86), Vector3(0, 0.27, 0.02)], [Vector3(1.02, 0.62, 0.20), Vector3(0, 0.70, -0.40)],
			[Vector3(0.20, 0.42, 0.88), Vector3(-0.50, 0.34, 0.0)], [Vector3(0.20, 0.42, 0.88), Vector3(0.50, 0.34, 0.0)]]:
		_lot_dedans(_boite_unite, "cuir", _t(p + b * e[1], e[0], b), Color.TRANSPARENT, fin)
	_lot_dedans(_sphere_fine, "cuir", _t(p + b * Vector3(0, 0.46, 0.06), Vector3(0.86, 0.26, 0.92), b), Color.TRANSPARENT, fin)      # assise bombée
	_lot_dedans(_sphere_fine, "cuir", _t(p + b * Vector3(0, 0.74, -0.31), Vector3(1.0, 0.68, 0.24), b), Color.TRANSPARENT, fin)     # dossier capitonné
	if not _meshes.has("rouleau"):
		var c := CapsuleMesh.new()
		c.radius = 0.5
		c.height = 4.6
		c.radial_segments = 12
		c.rings = 4
		_meshes["rouleau"] = c
	var r: Mesh = _meshes["rouleau"]
	for s: float in [-1.0, 1.0]:
		_lot_dedans(r, "cuir", _t(p + b * Vector3(s * 0.53, 0.60, 0.02), Vector3(0.27, 0.21, 0.27), b * Basis(Vector3.RIGHT, PI * 0.5)), Color.TRANSPARENT, fin)
		_lot_dedans(_sphere_unite, "or", _t(p + b * Vector3(s * 0.53, 0.60, 0.50), Vector3(0.12, 0.12, 0.05), b))
		for z: float in [-0.36, 0.36]:
			_lot_dedans(_sphere_unite, "or", _t(p + b * Vector3(s * 0.45, 0.06, z), Vector3.ONE * 0.12))
	_lot_dedans(r, "cuir", _t(p + b * Vector3(0, 1.03, -0.42), Vector3(0.28, 0.27, 0.28), b * Basis(Vector3.BACK, PI * 0.5)), Color.TRANSPARENT, fin)
	for i in 7:
		var x := (i % 4 - 1.5) * 0.22 if i < 4 else (i - 5.0) * 0.22
		_lot_dedans(_sphere_unite, "bronze", _t(p + b * Vector3(x, 0.84 if i < 4 else 0.68, -0.195), Vector3(0.035, 0.035, 0.02), b))
	_lot_dedans(_sphere_unite, "velours", _t(p + b * Vector3(0.12, 0.68, -0.12), Vector3(0.42, 0.40, 0.18), b * Basis(Vector3.RIGHT, -0.3)))
	_boite_solide(Vector3(1.2, 0.5, 0.95), Transform3D(b, p + Vector3(0, 0.25, 0)))
	_boite_solide(Vector3(1.2, 0.6, 0.25), Transform3D(b, p + b * Vector3(0, 0.8, -0.4)))


# ---------------------------------------------------------------- lampes (allumées en cascade)

## Groupe de lampes allumé d'un coup : un maillage, un matériau à lui, ses vraies lumières.
func _groupe_lampes(maillage: Mesh, t: Array, position_son: Vector3, lumieres: Array) -> void:
	var mat := _lumineux(Color("ffe3b0"), Color("ffab4a"), 1.6)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = maillage
	multi.instance_count = t.size()
	for i in t.size():
		multi.set_instance_transform(i, t[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Lampes%d" % _lampes.size()
	mmi.multimesh = multi
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if garder_lots:
		mmi.set_meta("lots", [t, []])
	add_child(mmi)
	var feux: Array[OmniLight3D] = []
	for l: Array in lumieres:
		feux.append(_lueur(l[0], OR_CHAUD, l[1] * 0.45, l[2]))
	_lampes.append({"mat": mat, "feux": feux, "energies": lumieres.map(func(l: Array) -> float: return l[1]), "pos": position_son, "v": 0.0})


func _luminaires() -> void:
	var flamme := _sphere_fine
	# Appliques sur les montants des rayonnages et lampes pendues aux galeries, de l'entrée vers le fond.
	for e: Array in [[24.0, 60.0], [76.0, 106.0], [106.0, 136.0], [136.0, 164.0]]:
		var t := []
		for s: float in [-1.0, 1.0]:
			if e[0] < 70.0:
				for a: float in [30.0, 45.0, 60.0]:      # sur le limon de l'escalier
					var p := _pos(s * a, 10.5, _hauteur_garde(a) - 0.35)
					t.append(_t(p, Vector3(0.14, 0.24, 0.14)))
					_lot_dedans(_boite_unite, "or", _t(p - Vector3(0, 0.15, 0), Vector3(0.2, 0.05, 0.2)))
				continue
			for i in 4:
				var a := lerpf(e[0], e[1], (i + 0.5) / 4.0)
				var p := _pos(s * a, 11.42, SOL + (2.95 if i % 2 == 0 else 1.75))
				t.append(_t(p, Vector3(0.13, 0.24, 0.13)))
				_lot_dedans(_cyl_unite, "or", _t(p - Vector3(0, 0.14, 0), Vector3(0.17, 0.04, 0.17)))
				_lot_dedans(_boite_unite, "or", _t(p - Vector3(0, 0.16, 0) - _dir(s * a) * -0.12, Vector3(0.03, 0.03, 0.28), _dehors(s * a)))
			for i in 2:
				var a := lerpf(e[0], e[1], (i + 0.5) / 2.0)
				var p := _pos(s * a, 10.75, SOL + GALERIE - 0.62)
				t.append(_t(p, Vector3(0.24, 0.34, 0.24)))
				_lot_dedans(_cyl_unite, "or", _t(p + Vector3(0, 0.28, 0), Vector3(0.02, 0.25, 0.02)))
				_lot_dedans(_cone_unite, "or", _t(p + Vector3(0, 0.2, 0), Vector3(0.34, 0.14, 0.34)))
		var feux := []
		if e[0] in [76.0, 136.0]:
			for s: float in [-1.0, 1.0]:
				feux.append([_pos(s * (e[0] + e[1]) * 0.5, 9.6, SOL + 2.7), 2.6, 8.0])
		_groupe_lampes(flamme, t, _pos(0.0, 12.0 - e[0] * 0.12, SOL + 3.0), feux)
	# Lampes de lecture sur la table et les guéridons.
	var abat := _cylindre(0.28, 0.5, 0.5, 16)
	var t := []
	for p: Vector3 in [_pos(100.0, 0.85, SOL + 0.9), _pos(-80.0, 0.85, SOL + 0.9), _pos(106.0, 4.5, SOL + 0.64), _pos(-106.0, 4.5, SOL + 0.64)]:
		_lot_dedans(_cyl_unite, "or", _t(p + Vector3(0, 0.2, 0), Vector3(0.06, 0.4, 0.06)))
		_lot_dedans(_cyl_unite, "or", _t(p + Vector3(0, 0.02, 0), Vector3(0.22, 0.04, 0.22)))
		_lot_dedans(_sphere_unite, "or", _t(p + Vector3(0, 0.16, 0), Vector3(0.14, 0.16, 0.14)))
		t.append(_t(p + Vector3(0, 0.5, 0), Vector3(0.42, 0.5, 0.42)))
	_groupe_lampes(abat, t, _pos(0.0, 0.0, SOL + 1.2), [[CENTRE + Vector3(0, SOL + 2.0, 0), 3.2, 8.5]])
	# Lustre : deux couronnes d'or pendues au dôme.
	var bougies := []
	var y := SOL + 6.6
	for c: Array in [[2.1, 0.0, 12], [1.2, 0.75, 8]]:
		_lot(_anneau(c[0], 0.05), "or", Transform3D(Basis(), CENTRE + Vector3(0, y + c[1], 0)))
		for i in int(c[2]):
			var p := _pos(360.0 * i / c[2], c[0], y + c[1])
			_lot(_cyl_unite, "parchemin", _t(p + Vector3(0, 0.14, 0), Vector3(0.07, 0.22, 0.07)))
			_lot(_cone_unite, "or", _t(p + Vector3(0, -0.02, 0), Vector3(0.2, 0.1, 0.2), Basis(Vector3.RIGHT, PI)))
			bougies.append(_t(p + Vector3(0, 0.34, 0), Vector3(0.11, 0.22, 0.11)))
	for i in 4:
		var d := _dir(45.0 + 90.0 * i)
		_segment(CENTRE + d * 2.1 + Vector3(0, y, 0), CENTRE + Vector3(0, y + 2.6, 0), 0.035, "or")
		_segment(CENTRE - d * 2.1 + Vector3(0, y, 0), CENTRE + d * 2.1 + Vector3(0, y, 0), 0.035, "or")
	_segment(CENTRE + Vector3(0, y + 2.6, 0), CENTRE + Vector3(0, SOL + MUR + 0.85 + MONTEE, 0), 0.06, "or")
	_boule(Vector3.ONE * 0.4, CENTRE + Vector3(0, y + 2.6, 0), "or")
	_groupe_lampes(flamme, bougies, _pos(0.0, 0.0, SOL + 4.0), [[CENTRE + Vector3(0, y - 0.6, 0), 3.4, 13.0]])
	# Papillon d'or qui bat des ailes au-dessus de la table.
	_coeur = Node3D.new()
	_coeur.name = "Coeur"
	_coeur.position = CENTRE + Vector3(0, SOL + 4.6, 0)
	add_child(_coeur)
	for s: float in [-1.0, 1.0]:
		var aile := _objet(_aile, "aile_or", Transform3D(Basis.from_scale(Vector3(s * 0.95, 1.1, 1.0)), Vector3.ZERO), _coeur)
		aile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ailes_coeur.append(aile)
	_objet(_sphere_fine, "or", _t(Vector3.ZERO, Vector3(0.09, 0.62, 0.09)), _coeur)
	# Poussière d'or dans la lumière.
	var grains := _particules(36, 7.0, CENTRE + Vector3(0, SOL + 3.4, 0), Vector3(8, 2.8, 8), _quad_maillage(0.05, _mat_halo(Color(1.8, 1.2, 0.5))), Vector3(0, 0.02, 0), 0.16)
	grains.visibility_range_end = 60.0


# ---------------------------------------------------------------- livres volants, lutrin, souvenirs

## Livre aux feuilles séparées, plié et battu par le shader « bibliotheque_vol ».
func _livre_volant() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		for f in 4:
			var demi := 0.36 if f == 0 else 0.335
			var l := 0.50 if f == 0 else 0.47
			for i in 3:
				for q: Array in [[i, -1], [i + 1, -1], [i + 1, 1], [i, -1], [i + 1, 1], [i, 1]]:
					st.set_normal(Vector3.UP)
					st.set_uv(Vector2(q[0] / 3.0, q[1] * 0.5 + 0.5))
					st.set_uv2(Vector2(s, f))
					st.add_vertex(Vector3(l * q[0] / 3.0, 0, demi * q[1]))
	return st.commit()


func _mat_vol(couleur: Color, lueur: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lieux/bibliotheque_vol.gdshader")
	m.set_shader_parameter("couleur", couleur)
	m.set_shader_parameter("lueur", lueur)
	return m


func _livres_volants() -> void:
	_meshes["vol"] = _livre_volant()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	multi.mesh = _meshes["vol"]
	multi.instance_count = NB_VOLANTS
	for i in NB_VOLANTS:
		var s := 1.0 if i % 2 == 0 else -1.0
		_volants_depart.append(_pos(s * lerpf(82.0, 158.0, (i / 2) / (NB_VOLANTS / 2.0 - 1.0)), 11.5, SOL + 0.8 + 0.45 * ((i * 5) % 6)))
		multi.set_instance_color(i, CUIRS[i % CUIRS.size()].lightened(0.1).srgb_to_linear())
	_volants = MultiMeshInstance3D.new()
	_volants.name = "LivresVolants"
	_volants.multimesh = multi
	_volants.material_override = _mat_vol(Color.WHITE, 0.6)
	_volants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_volants.custom_aabb = AABB(CENTRE + Vector3(-12.5, SOL, -12.5), Vector3(25, 9, 25))
	_volants.visible = false
	add_child(_volants)


## Place du livre volant `i` à l'instant `t` : [transformation, ouverture].
func _place_volant(i: int, t: float) -> Array:
	var retard := 0.55 * i / NB_VOLANTS
	var k := smoothstep(0.0, 1.0, clampf((_vol - retard) / 0.45, 0.0, 1.0))
	if k <= 0.001:
		return [Transform3D(Basis.from_scale(Vector3.ONE * 0.001), _volants_depart[i]), 0.0]
	var sens := 1.0 if i % 3 else -1.0
	var r := 3.4 + 1.25 * (i % 5)
	var a := TAU * i / NB_VOLANTS + sens * t * (0.62 - 0.07 * (i % 5))
	var y := SOL + 3.3 + 0.52 * ((i * 7) % 6) + 0.28 * sin(t * 1.3 + i * 2.1)
	var orbite := CENTRE + Vector3(sin(a) * r, y, cos(a) * r)
	var p := _volants_depart[i].lerp(orbite, k) + Vector3(0, sin(PI * k) * 1.2, 0)
	var avance := Vector3(cos(a), 0, -sin(a)) * sens
	var b := Basis.looking_at(avance, Vector3.UP) * Basis(Vector3.BACK, 0.22 * sens + 0.12 * sin(t * 1.7 + i))
	return [Transform3D(b.scaled(Vector3.ONE * lerpf(0.5, 1.0, k)), p), k]


func _poser_volants(t: float) -> void:
	_volants.visible = _vol > 0.001
	if not _volants.visible:
		return
	for i in NB_VOLANTS:
		var e := _place_volant(i, t)
		_volants.multimesh.set_instance_transform(i, e[0])
		_volants.multimesh.set_instance_custom_data(i, Color(e[1], fmod(i * 0.37, 1.0), 0, 0))


## Lutrin de pierre et d'acajou, avec son livre qui s'ouvre quand on s'en approche.
func _creer_lutrin(p: Vector3, b: Basis) -> void:
	_bloc(Vector3(1.5, 1.0, 1.3), p + Vector3(0, 0.5, 0), "calcaire", true, b)
	_bloc(Vector3(1.7, 0.14, 1.5), p + Vector3(0, 0.07, 0), "calcaire", false, b)
	_bloc(Vector3(1.7, 0.12, 1.5), p + Vector3(0, 1.0, 0), "calcaire", false, b)
	var c := p + Vector3(0, 1.52, 0)
	_bloc(Vector3(1.05, 0.92, 0.85), c, "acajou", true, b)
	for y: float in [-0.43, 0.43]:
		_bloc(Vector3(1.16, 0.07, 0.96), c + Vector3(0, y, 0), "or", false, b)
	_papillon(c + b * Vector3(0, -0.02, 0.45), b, 0.72, 0.0, false)
	_lutrin = Node3D.new()
	_lutrin.name = "Lutrin"
	_lutrin.transform = Transform3D(b * Basis(Vector3.RIGHT, 0.62), c + b * Vector3(0, 0.72, 0.02))
	add_child(_lutrin)
	_bloc(Vector3(1.3, 0.08, 0.9), c + b * Vector3(0, 0.63, -0.02), "acajou", false, b * Basis(Vector3.RIGHT, 0.62))
	for s: float in [-1.0, 1.0]:
		var charniere := Node3D.new()
		charniere.rotation.z = s * 0.62      # entrouvert
		_lutrin.add_child(charniere)
		var mi := MeshInstance3D.new()
		mi.mesh = _demi_livre(s, "cuir_violet")
		mi.scale = Vector3(1.0, 0.8, 0.85)
		charniere.add_child(mi)
		_demis.append(charniere)
	_lum_lutrin = _lueur(Vector3(0, 0.7, 0.1), Color("ffca70"), 0.9, 5.0, _lutrin)


func _creer_souvenirs() -> void:
	for i in SOUVENIRS.size():
		var e: Array = SOUVENIRS[i]
		var n := Node3D.new()
		n.name = "Souvenir%d" % (i + 1)
		n.position = _pos(e[0], e[1], e[2])
		n.rotation.y = PI + deg_to_rad(e[0] if absf(e[0]) < 91.0 and e[1] > 15.0 else e[0] + 180.0)
		add_child(n)
		var livre := MeshInstance3D.new()
		livre.mesh = _meshes["vol"]
		var mat := _mat_vol(Color("8a4fd0"), 2.2)
		mat.set_shader_parameter("battement", 0.12)
		mat.set_shader_parameter("ouverture", 0.35)
		livre.material_override = mat
		livre.rotation.x = 0.7
		livre.scale = Vector3.ONE * 0.75
		livre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(livre)
		var l := Label3D.new()
		l.text = e[3]
		l.font = load("res://polices/Cinzel.ttf")
		l.font_size = 44
		l.pixel_size = 0.0042
		l.line_spacing = 6.0
		l.outline_size = 14
		l.modulate = Color("ffe7b8")
		l.outline_modulate = Color("2a1034")
		l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		l.position = Vector3(0, 0.85, 0)
		l.visible = false
		n.add_child(l)
		_souvenirs.append({"noeud": n, "livre": livre, "mat": mat, "texte": l, "phrase": e[3], "y": n.position.y, "lu": false, "montre": false, "repos": 0.0})


# ---------------------------------------------------------------- vie

func _process(delta: float) -> void:
	var t := PlanLieux.horloge()
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var bat := 0.55 + 0.5 * sin(t * 2.4)
		_ailes_coeur[i].basis = Basis(Vector3.UP, -s * bat) * Basis.from_scale(Vector3(s * 0.95, 1.1, 1.0))
	_coeur.rotation.y = t * 0.35
	_coeur.position.y = SOL + 4.6 + 0.18 * sin(t * 1.1)
	for s in _souvenirs:
		(s["noeud"] as Node3D).position.y = s["y"] + 0.09 * sin(t * 1.6 + s["y"] * 3.0)
		(s["livre"] as Node3D).rotation.y = 0.5 * sin(t * 0.7 + s["y"])

	_vol = move_toward(_vol, 1.0 if _dedans else 0.0, delta / (4.5 if _dedans else 3.0))
	_poser_volants(t)

	var j := _joueur()
	if j == null:
		return
	_repos_reveil -= delta
	_repos_lutrin -= delta
	_surveiller_salle(j)
	_surveiller_marches(j, delta)
	_surveiller_lutrin(j)
	for s in _souvenirs:
		_surveiller_souvenir(s, j, delta)


func _surveiller_salle(j: Node3D) -> void:
	var p := j.global_position - CENTRE
	var r := Vector2(p.x, p.z).length()
	if not _dedans and r < 11.6 and p.y > SOL - 0.4 and p.y < SOL + MUR + 5.0:
		_dedans = true
		_reveiller(_repos_reveil <= 0.0)
		_repos_reveil = REPOS
	elif _dedans and r > 15.5:
		_dedans = false
		_endormir()


func _regler_lampes(v: float, k: int) -> void:
	var g := _lampes[k]
	g["v"] = v
	(g["mat"] as StandardMaterial3D).emission_energy_multiplier = lerpf(1.6, 5.0, v)
	for i in g["feux"].size():
		(g["feux"][i] as OmniLight3D).light_energy = maxf(0.0, g["energies"][i] * lerpf(0.45, 1.0, v))


## On entre : les lampes s'allument l'une après l'autre jusqu'au lustre, et les livres quittent leurs rayons.
func _reveiller(avec_bruit: bool) -> void:
	if _tween_lampes:
		_tween_lampes.kill()
	_tween_lampes = create_tween().set_parallel(true)
	for k in _lampes.size():
		var retard := 0.15 + 0.28 * k
		_tween_lampes.tween_method(_regler_lampes.bind(k), _lampes[k]["v"], 1.0, 0.7).set_delay(retard).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if avec_bruit:
			_tween_lampes.tween_callback(_son.bind("note", _lampes[k]["pos"], [1.0, 1.125, 1.25, 1.5, 1.667, 2.0][k % 6], -4.0)).set_delay(retard)
	_coeur.scale = Vector3.ONE * 0.4
	_tween_lampes.tween_property(_coeur, "scale", Vector3.ONE, 1.4).set_delay(1.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if avec_bruit:
		_tween_lampes.tween_callback(_son.bind("lumiere_vers_monument", CENTRE + Vector3(0, SOL + 4, 0), 1.0, 0.0)).set_delay(1.5)
		for s: float in [-1.0, 1.0]:
			_tween_lampes.tween_callback(_envolee.bind(_pos(s * 120.0, 10.2, SOL + 2.0), 14, 3.0)).set_delay(0.8)
		_tween_lampes.tween_callback(_envolee.bind(CENTRE + Vector3(0, SOL + 4.6, 0), 22, 3.0)).set_delay(1.6)


func _endormir() -> void:
	if _tween_lampes:
		_tween_lampes.kill()
	_tween_lampes = create_tween().set_parallel(true)
	for k in _lampes.size():
		_tween_lampes.tween_method(_regler_lampes.bind(k), _lampes[k]["v"], 0.0, 1.2).set_delay(0.2 * (_lampes.size() - 1 - k)).set_trans(Tween.TRANS_SINE)


## Les filets des marches s'avivent sous les pas.
func _surveiller_marches(j: Node3D, delta: float) -> void:
	var p := j.global_position - CENTRE
	var r := Vector2(p.x, p.z).length()
	var k := -1
	if p.z < 0.0 and absf(rad_to_deg(atan2(-p.x, -p.z))) < DEMI_PERRON + 2.0 and r > PERRON - 0.9 and r < PERRON + GIRON * MARCHES and p.y < SOL + 0.3:
		k = clampi(floori((r - PERRON) / GIRON) + 1, 0, MARCHES - 1)
	if k != _marche:
		_marche = k
		if k >= 0:
			_son("note", j.global_position, 1.0 + 0.125 * (MARCHES - 1 - k), -14.0)
			_filets[k].emission_energy_multiplier = 11.0
	for i in MARCHES:
		_filets[i].emission_energy_multiplier = lerpf(_filets[i].emission_energy_multiplier, 6.5 if i == k else 3.0, 1.0 - exp(-4.0 * delta))


func _surveiller_lutrin(j: Node3D) -> void:
	var d := Vector2(j.global_position.x - _lutrin.global_position.x, j.global_position.z - _lutrin.global_position.z).length()
	if not _lutrin_ouvert and d < 3.8 and _repos_lutrin <= 0.0:
		_lutrin_ouvert = true
		_bouger_lutrin(0.04, 2.8, 1.5, Tween.TRANS_ELASTIC)
		_son("ui_apparition", _lutrin.global_position, 0.9)
		_son("attraper_irise", _lutrin.global_position, 0.8, -6.0)
		_envolee(_lutrin.global_position + Vector3(0, 0.3, 0), 30, 3.6)
		_repos_lutrin = 12.0
	elif _lutrin_ouvert and d > 7.0:
		_lutrin_ouvert = false
		_bouger_lutrin(0.62, 0.9, 1.1, Tween.TRANS_BACK)


func _bouger_lutrin(angle: float, energie: float, duree: float, trans: Tween.TransitionType) -> void:
	if _tween_lutrin:
		_tween_lutrin.kill()
	_tween_lutrin = create_tween().set_parallel(true)
	for i in 2:
		_tween_lutrin.tween_property(_demis[i], "rotation:z", (-1.0 if i == 0 else 1.0) * angle, duree).set_trans(trans).set_ease(Tween.EASE_OUT)
	_tween_lutrin.tween_property(_lum_lutrin, "light_energy", energie, 0.6).set_trans(Tween.TRANS_SINE)


func _surveiller_souvenir(s: Dictionary, j: Node3D, delta: float) -> void:
	s["repos"] -= delta
	var n: Node3D = s["noeud"]
	var d := (j.global_position + Vector3(0, 1.0, 0)).distance_to(n.global_position)
	if not s["montre"] and d < 2.6 and s["repos"] <= 0.0:
		s["montre"] = true
		_montrer_souvenir(s)
	elif s["montre"] and d > 5.0:
		s["montre"] = false
		s["repos"] = 3.0
		var t := create_tween().set_parallel(true)
		t.tween_property(s["texte"], "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		t.tween_property(s["mat"], "shader_parameter/ouverture", 0.35, 0.6)
		t.chain().tween_callback((s["texte"] as Label3D).hide)


func _montrer_souvenir(s: Dictionary) -> void:
	var n: Node3D = s["noeud"]
	var nouveau: bool = not s["lu"]
	if nouveau:
		s["lu"] = true
		_trouves += 1
		(s["mat"] as ShaderMaterial).set_shader_parameter("couleur", Color("e0a030"))
		_envolee(n.global_position, 20, 2.6)
	var l: Label3D = s["texte"]
	l.text = "%s\n%s" % [s["phrase"], "Souvenir %d sur %d" % [_trouves, SOUVENIRS.size()] if _trouves < SOUVENIRS.size() else "Tous les souvenirs sont réunis"]
	l.show()
	l.scale = Vector3.ONE * 0.01
	var t := create_tween().set_parallel(true)
	t.tween_property(l, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(s["mat"], "shader_parameter/ouverture", 1.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	(s["livre"] as Node3D).scale = Vector3.ONE * 0.5
	t.tween_property(s["livre"], "scale", Vector3.ONE * 0.95, 1.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_son("attraper_irise" if nouveau else "ui_apparition", n.global_position, 1.0 + 0.06 * _trouves, -3.0)
	if nouveau and _trouves == SOUVENIRS.size():
		_son("record", n.global_position)
		for k in 6:
			_envolee(_pos(60.0 * k, 12.0 if n.position.y < 3.0 and Vector2(n.position.x - CENTRE.x, n.position.z - CENTRE.z).length() > 13.0 else 6.0, SOL + 3.5), 24, 5.0)
