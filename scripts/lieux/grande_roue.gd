class_name GrandeRoue
extends Lieu
## La Grande Roue « LIFE » : roue blanc et or de 37 m au papillon monarque, gare aux toits de vitrail, parvis
## de marbre, bassin miroir. On monte dans une nacelle en marchant depuis le quai, on fait un tour, on redescend.
##
## Repère local (voir _l) : origine au sol sous le moyeu, +X = droite du visiteur, +Z = vers le visiteur
## (nord-ouest : l'Allée de la Roue et le lac), la gare et le quai sont du côté +Z.
##
## Le quai est creusé en arc, exactement comme la trajectoire du plancher des nacelles : il n'y a donc pas de
## marche entre les deux pendant tout le passage bas. Chaque nacelle porte sa porte et deux écrans invisibles
## qui ferment le bord du quai entre les portes ; une enceinte invisible entoure le dessous de la roue.

const RAYON := 16.5                 # cercle des pivots des nacelles
const NACELLES := 16
const PIVOT := 2.9                  # hauteur du pivot au-dessus du plancher d'une nacelle
const QUAI := 1.2                   # hauteur du plancher au point le plus bas
const MOYEU := QUAI + PIVOT + RAYON
const TOUR := 160.0                 # secondes par tour (divise 86 400 : pas de saut à minuit)
const PAS := TAU * RAYON / NACELLES # écart entre deux nacelles, le long de l'arc
const BORD := 1.74                  # bord du quai (z) ; le seuil des nacelles va jusqu'à 1,68
const FIN_QUAI := 5.2
const DEMI_QUAI := 5.4
const DEMI_RAMPE := 3.6
const BAS_RAMPE := 12.0
const OUVERTURE := 3.8              # la porte est ouverte quand la nacelle est à moins de 3,8 m du point bas
const ECRANS := 8.6                 # les écrans du bord du quai n'existent qu'en dessous de cette distance
const JANTE := 2.0                  # les deux jantes sont à ±2 m du plan de la roue
const NORMALE := Vector3(-0.766, 0, -0.643)
const BASSIN := Vector2(13.0, 27.5)
const PLACE := Vector2(0.0, 26.5)

## Essais : la roue tourne avec le temps du jeu au lieu de l'heure commune.
var temps_libre := false
var temps := 0.0

var _w := Vector3.ZERO
var _b := Basis()
var _roue: Node3D
var _corps_nacelles: Array[AnimatableBody3D] = []
var _corps_parois: Array[AnimatableBody3D] = []
var _portes: Array[CollisionShape3D] = []
var _ecrans: Array[CollisionShape3D] = []
var _mm: Array[MultiMesh] = []
var _mm_portes: MultiMesh
var _ailes: Array = []              # [pivot, sens, parent] des papillons qui battent
var _papillon_gare: Node3D
var _feu_gare := 0.0                # battement supplémentaire du papillon de la gare
var _flamme := 0.0
var _fete := 0.0
var _lueur_moyeu: OmniLight3D
var _lueur_nacelle: OmniLight3D
var _lueur_gare: OmniLight3D
var _mat_medaillon: ShaderMaterial
var _passager := -1
var _sommet_fait := false
var _saut_fait := 0.0
var _repos := {}
var _lotus_bassin: Node3D
var _toits := {"roue_toit": [], "acier_blanc": [], "or": []}     # pièces des voûtes, fondues à la fin
var _barre: CylinderMesh
var _ampoule: SphereMesh
var _tween_flamme: Tween
var _tween_fete: Tween
var _tween_medaillon: Tween


func construire() -> void:
	_preparer(1616)
	_b = _ry(atan2(NORMALE.x, NORMALE.z))
	_w = _v3(PlanLieux.centre("roue")) - _b.z * 14.0
	_barre = _cylindre(0.5, 0.5, 1.0, 6)
	_barre.rings = 0
	_barre.cap_top = false
	_barre.cap_bottom = false
	_ampoule = SphereMesh.new()
	_ampoule.radius = 0.5
	_ampoule.height = 1.0
	_ampoule.radial_segments = 5
	_ampoule.rings = 1
	# Moins de triangles que les formes communes : ce lieu en pose beaucoup.
	_cyl_unite.rings = 0
	_sphere_fine.radial_segments = 12
	_sphere_fine.rings = 6
	_materiaux()
	_construire_roue()
	_construire_pieds()
	_construire_papillons()
	_construire_nacelles()
	_construire_quai()
	_construire_gare()
	_construire_parvis()
	_construire_bassin()
	_construire_arcade()
	_construire_jardins()
	_terminer()
	temps = PlanLieux.horloge()
	_placer()


## Point du repère local de la roue, en coordonnées du monde.
func _l(x: float, y: float, z: float) -> Vector3:
	return _w + _b * Vector3(x, y, z)


func _l2(x: float, z: float) -> Vector2:
	var p := _l(x, 0, z)
	return Vector2(p.x, p.z)


func _materiaux() -> void:
	_m["roue_monarque"] = _verre({"nervures": 13.0, "rangs": 3.0, "trait": 0.013, "bordure": 0.17, "energie": 1.7})
	_m["roue_papillon_or"] = _verre({"nervures": 8.0, "rangs": 2.0, "trait": 0.016, "bordure": 0.12, "energie": 2.2,
			"c_bord": Color("ff9a2e"), "plomb": Color("6a3a12")})
	_m["roue_petale"] = _verre({"nervures": 2.0, "rangs": 3.0, "trait": 0.02, "energie": 1.35, "c_coeur": Color("ffb0ec"),
			"c_milieu": Color("d45ce8"), "c_bord": Color("7a34d0"), "plomb": Color("caa052")})
	_m["roue_toit"] = _verre({"nervures": 12.0, "rangs": 3.0, "trait": 0.010, "bordure": 0.0, "energie": 0.95,
			"c_coeur": Color("ffb24e"), "c_milieu": Color("e45cc4"), "c_bord": Color("8440d8"), "plomb": Color("3a2030")})
	_m["roue_tympan"] = _verre({"nervures": 16.0, "rangs": 3.0, "trait": 0.009, "energie": 1.7,
			"c_coeur": Color("ffc04e"), "c_milieu": Color("ff7a3a"), "c_bord": Color("b23ae0"), "plomb": Color("3a2030")})
	var guirlande := ShaderMaterial.new()
	guirlande.shader = load("res://shaders/lieux/roue_ampoules.gdshader")
	_m["roue_ampoule"] = guirlande
	var filet := ShaderMaterial.new()
	filet.shader = load("res://shaders/lieux/roue_quai.gdshader")
	filet.set_shader_parameter("ecart", PAS)
	filet.set_shader_parameter("limite", OUVERTURE)
	_m["roue_quai"] = filet
	_m["quai"] = _marbre_poli(Color(1.0, 0.91, 0.80), 0.36)
	_m["filet_violet"] = _lumineux(Color("e9c6ff"), Color("b45cff"), 2.6)
	var enseigne := _metal(Color("120d14"), 0.2, 0.28)
	enseigne.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m["enseigne"] = enseigne
	var verre := _metal(Color(1.0, 0.80, 0.55, 0.20), 0.4, 0.05)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.cull_mode = BaseMaterial3D.CULL_DISABLED
	verre.emission_enabled = true
	verre.emission = Color("ff9d4a")
	verre.emission_energy_multiplier = 0.12
	_m["verre_nacelle"] = verre


func _verre(reglages: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lieux/roue_vitrail.gdshader")
	for nom: String in reglages:
		m.set_shader_parameter(nom, reglages[nom])
	return m


# ---------------------------------------------------------------- maillages

## Nappe de points : `p[j][i]`. La face visible est tournée vers (d/dj) × (d/di), ou l'inverse si `sens` = -1.
func _nappe(p: Array[PackedVector3Array], uv: Array[PackedVector2Array], sens := 1.0) -> ArrayMesh:
	var lignes := p.size()
	var n := p[0].size()
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for j in lignes:
		for i in n:
			var du := p[j][mini(i + 1, n - 1)] - p[j][maxi(i - 1, 0)]
			var dv := p[mini(j + 1, lignes - 1)][i] - p[maxi(j - 1, 0)][i]
			if du.length_squared() < 1e-10:     # ligne réduite à un point : on prend la ligne suivante
				var v := clampi(j + (1 if j == 0 else -1), 0, lignes - 1)
				du = p[v][mini(i + 1, n - 1)] - p[v][maxi(i - 1, 0)]
			var normale := dv.cross(du) * sens
			sommets.append(p[j][i])
			normales.append(normale.normalized() if normale.length_squared() > 1e-14 else Vector3.UP)
			uvs.append(uv[j][i] if not uv.is_empty() else Vector2(float(i) / (n - 1), float(j) / (lignes - 1)))
	for j in lignes - 1:
		for i in n - 1:
			var a := j * n + i
			var b := a + n
			if sens > 0.0:
				index.append_array([a, a + 1, b, a + 1, b + 1, b])
			else:
				index.append_array([a, b, a + 1, a + 1, b, b + 1])
	return _maillage(sommets, normales, uvs, index)


func _maillage(sommets: PackedVector3Array, normales: PackedVector3Array, uvs: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = sommets
	t[Mesh.ARRAY_NORMAL] = normales
	t[Mesh.ARRAY_TEX_UV] = uvs
	t[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	return m


## Réunit plusieurs maillages [maillage, position] en un seul.
func _fondre(parts: Array) -> ArrayMesh:
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for part: Array in parts:
		var m: Mesh = part[0]
		var t: Transform3D = part[1]
		var a: Array = (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(0)
		var base := sommets.size()
		sommets.append_array(t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		var tn := Transform3D(t.basis.inverse().transposed(), Vector3.ZERO)
		for n: Vector3 in tn * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
			normales.append(n.normalized())
		uvs.append_array(a[Mesh.ARRAY_TEX_UV])
		for i: int in a[Mesh.ARRAY_INDEX]:
			index.append(base + i)
	return _maillage(sommets, normales, uvs, index)


## Tube le long d'une ligne de points ; `axe` = direction perpendiculaire à la courbe.
func _tube(points: PackedVector3Array, rayon: float, axe: Vector3, cotes := 8) -> ArrayMesh:
	var p: Array[PackedVector3Array] = []
	for j in points.size():
		var d := (points[mini(j + 1, points.size() - 1)] - points[maxi(j - 1, 0)]).normalized()
		var cote := d.cross(axe).normalized()
		var anneau := PackedVector3Array()
		for i in cotes + 1:
			var a := TAU * i / cotes
			anneau.append(points[j] + (cote * cos(a) + axe * sin(a)) * rayon)
		p.append(anneau)
	return _nappe(p, [])


## Coque de révolution ouverte de ±`trou` radians du côté +Z. `profil` : (rayon, hauteur) de bas en haut.
func _coque(profil: PackedVector2Array, segments: int, trou := 0.0) -> ArrayMesh:
	var p: Array[PackedVector3Array] = []
	for q in profil:
		var ligne := PackedVector3Array()
		for i in segments + 1:
			var a := lerpf(trou, TAU - trou, float(i) / segments)
			ligne.append(Vector3(sin(a) * q.x, q.y, cos(a) * q.x))
		p.append(ligne)
	return _nappe(p, [], -1.0)


## Panneau en éventail : du point `attache` au `contour` (dans le plan XY), avec les UV du vitrail de la roue.
func _eventail(contour: PackedVector2Array, attache: Vector2, bombe := 0.0, rangs := 7) -> ArrayMesh:
	var a0 := (contour[0] - attache).angle()
	var angles := PackedFloat32Array()
	var tour := 0.0
	for i in contour.size():
		if i > 0:
			tour += (contour[i - 1] - attache).angle_to(contour[i] - attache)
		angles.append(a0 + tour)
	var total := angles[angles.size() - 1] - a0
	var p: Array[PackedVector3Array] = []
	var uv: Array[PackedVector2Array] = []
	for j in rangs + 1:
		var k := float(j) / rangs
		var ligne := PackedVector3Array()
		var luv := PackedVector2Array()
		for i in contour.size():
			var q := attache.lerp(contour[i], k)
			ligne.append(Vector3(q.x, q.y, bombe * sin(PI * minf(k * 0.9 + 0.05, 1.0))))
			luv.append(Vector2((angles[i] - a0) / total, k))
		p.append(ligne)
		uv.append(luv)
	return _nappe(p, uv, 1.0 if total < 0.0 else -1.0)


static func _lisse(points: Array, pas: float) -> PackedVector2Array:
	var c := Curve2D.new()
	for i in points.size():
		var t: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		c.add_point(points[i], -t, t)
	c.bake_interval = pas
	return c.get_baked_points()


static func _en3(points: PackedVector2Array, z := 0.0) -> PackedVector3Array:
	var r := PackedVector3Array()
	for p in points:
		r.append(Vector3(p.x, p.y, z))
	return r


## Les lots créés par `action` (en coordonnées de `parent`) deviennent enfants de `parent`.
func _dans(parent: Node3D, action: Callable) -> void:
	var garde := _lots
	_lots = {}
	var avant := get_child_count()
	action.call()
	_construire_lots()
	while get_child_count() > avant:
		var n := get_child(avant)
		remove_child(n)
		parent.add_child(n)
	_lots = garde


func _tige(a: Vector3, b: Vector3, diametre: float, mat: String) -> void:
	var axe := (b - a).normalized()
	var base := Basis(Vector3.RIGHT, PI) if axe.y < -0.9999 else _selon(axe)
	_lot(_barre, mat, _t((a + b) * 0.5, Vector3(diametre, a.distance_to(b), diametre), base))


## Cercle de la roue à la distance z de son plan : [maillage, position], à fondre avec les autres.
func _cercle(rayon: float, epaisseur: float, z: float) -> Array:
	var t := TorusMesh.new()
	t.inner_radius = rayon - epaisseur
	t.outer_radius = rayon + epaisseur
	t.rings = 96
	t.ring_segments = 8 if epaisseur > 0.08 else 5
	return [t, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, z))]


# ---------------------------------------------------------------- la roue

## Écartement des rayons par rapport au plan de la roue : serrés au moyeu, larges à la jante.
static func _z_rayon(r: float) -> float:
	return 1.3 + (JANTE - 1.3) * clampf((r - 1.2) / (RAYON - 1.2), 0.0, 1.0)


func _construire_roue() -> void:
	_roue = Node3D.new()
	_roue.name = "Roue"
	_roue.transform = Transform3D(_b, _l(0, MOYEU, 0))
	add_child(_roue)
	var cercles := {"or": [], "acier_blanc": [], "filet_violet": []}
	for s: float in [-1.0, 1.0]:
		cercles["or"].append(_cercle(RAYON, 0.17, s * JANTE))
		cercles["acier_blanc"].append(_cercle(RAYON - 1.2, 0.10, s * JANTE))
		cercles["filet_violet"].append(_cercle(RAYON - 0.62, 0.045, s * (JANTE + 0.06)))
		cercles["acier_blanc"].append(_cercle(11.4, 0.09, s * _z_rayon(11.4)))
		cercles["or"].append(_cercle(10.3, 0.06, s * _z_rayon(10.3)))
	for mat: String in cercles:
		_objet(_fondre(cercles[mat]), mat, Transform3D(), _roue)
	_dans(_roue, _details_roue)
	# Étoile de pétales de vitrail : deux rangs devant, un derrière.
	var grand := _petale(8.6, 1.05)
	var petit := _petale(5.6, 1.25)
	_dans(_roue, func() -> void:
		for k in NACELLES:
			var a := TAU * k / NACELLES
			for cote: float in [1.0, -1.0]:
				var face := Basis() if cote > 0.0 else _ry(PI)
				_lot(grand, "roue_petale", Transform3D(face * Basis(Vector3.BACK, a + PI / NACELLES) * Basis(Vector3.RIGHT, 0.09), face * Vector3(0, 0, 2.25)))
				_lot(petit, "roue_petale", Transform3D(face * Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.2), face * Vector3(0, 0, 2.4))))
	# Ampoules, dans l'ordre où la lumière court : jantes, puis rayons.
	_dans(_roue, func() -> void:
		for s: float in [1.0, -1.0]:
			for i in 200:
				var a := TAU * i / 200.0
				_lot(_ampoule, "roue_ampoule", _t(Vector3(sin(a) * (RAYON + 0.05), cos(a) * (RAYON + 0.05), s * (JANTE + 0.20)), Vector3.ONE * 0.17))
			for k in NACELLES:
				var d := Vector3(sin(TAU * k / NACELLES), cos(TAU * k / NACELLES), 0)
				for i in 10:
					var r := 8.8 + i * 0.7
					_lot(_ampoule, "roue_ampoule", _t(d * r + Vector3(0, 0, s * (_z_rayon(r) + 0.12)), Vector3.ONE * 0.13)))


func _details_roue() -> void:
	for s: float in [-1.0, 1.0]:
		# Treillis entre les deux jantes, et sur l'anneau intermédiaire.
		for i in 96:
			var a := TAU * i / 96.0
			var b := a + TAU / 192.0 * (1.0 if i % 2 == 0 else -1.0)
			_tige(_polaire(RAYON, a, s * JANTE), _polaire(RAYON - 1.2, b, s * JANTE), 0.07, "acier_blanc")
		for i in 64:
			var a := TAU * i / 64.0
			var b := a + TAU / 64.0 * (1.0 if i % 2 == 0 else -1.0)
			_tige(_polaire(11.4, a, s * _z_rayon(11.4)), _polaire(10.3, b, s * _z_rayon(10.3)), 0.05, "acier_blanc")
		# Rayons : poutres jumelles blanches à barreaux d'or.
		for k in NACELLES:
			var a := TAU * k / NACELLES
			for c: float in [-1.0, 1.0]:
				_tige(_polaire(1.2, a + c * 0.14, s * 1.3), _polaire(RAYON, a + c * 0.02, s * JANTE), 0.17, "acier_blanc")
			for i in 6:
				var r := 4.5 + i * 1.95
				var e := lerpf(0.14 * 1.2, 0.02 * RAYON, (r - 1.2) / (RAYON - 1.2)) / r
				_tige(_polaire(r, a - e, s * _z_rayon(r)), _polaire(r, a + e, s * _z_rayon(r)), 0.07, "or")
	# Axes des nacelles et entretoises entre les deux faces.
	for k in NACELLES:
		var a := TAU * k / NACELLES
		_tige(_polaire(RAYON, a, -JANTE), _polaire(RAYON, a, JANTE), 0.16, "or")
		for s: float in [-1.0, 1.0]:
			_boule(Vector3(0.5, 0.5, 0.3), _polaire(RAYON, a, s * (JANTE + 0.12)), "or")
		_tige(_polaire(11.4, a, -_z_rayon(11.4)), _polaire(11.4, a, _z_rayon(11.4)), 0.09, "acier_blanc")
		_tige(_polaire(11.4, a, -_z_rayon(11.4)), _polaire(6.0, a, _z_rayon(6.0)), 0.06, "acier_blanc")
		_tige(_polaire(11.4, a, _z_rayon(11.4)), _polaire(6.0, a, -_z_rayon(6.0)), 0.06, "acier_blanc")
	# Moyeu.
	var couche := Basis(Vector3.RIGHT, PI * 0.5)
	_lot(_cylindre_mem(1.35, 4.2, 32), "or", Transform3D(couche, Vector3.ZERO))
	for z: float in [-2.1, -1.3, 1.3, 2.1]:
		_lot(_cylindre_mem(1.7, 0.16, 32), "acier_blanc", Transform3D(couche, Vector3(0, 0, z)))


## Point de la roue : `a` = 0 en haut, vers la droite.
static func _polaire(r: float, a: float, z: float) -> Vector3:
	return Vector3(sin(a) * r, cos(a) * r, z)


## Pétale en fer de lance, dressé le long de +Y, attaché près du moyeu, légèrement creusé.
func _petale(longueur: float, demi: float) -> ArrayMesh:
	var p: Array[PackedVector3Array] = []
	var uv: Array[PackedVector2Array] = []
	for j in 9:
		var k := j / 8.0
		var l := demi * pow(sin(PI * pow(k * 0.97 + 0.03, 0.75)), 0.85) * (1.0 if k < 1.0 else 0.0)
		var ligne := PackedVector3Array()
		var luv := PackedVector2Array()
		for i in 5:
			var x := i / 2.0 - 1.0
			ligne.append(Vector3(x * l, 1.0 + k * (longueur - 1.0), -0.28 * l * (1.0 - absf(x))))
			luv.append(Vector2(i / 4.0, k))
		p.append(ligne)
		uv.append(luv)
	return _nappe(p, uv, -1.0)


# ---------------------------------------------------------------- pieds et papillon du moyeu

## Poutre carrée qui s'affine de `a` (largeur la) à `b` (largeur lb).
func _poutre(a: Vector3, b: Vector3, la: float, lb: float) -> ArrayMesh:
	var axe := (b - a).normalized()
	var x := Vector3(0, 0, 1).cross(axe).normalized()
	var z := axe.cross(x)
	var parts := []
	for k in 4:
		var f := Basis(axe, PI * 0.5 * k)
		var n := f * z
		var t := f * x
		var p: Array[PackedVector3Array] = [
			PackedVector3Array([a + (n - t) * la * 0.5, a + (n + t) * la * 0.5]),
			PackedVector3Array([b + (n - t) * lb * 0.5, b + (n + t) * lb * 0.5])]
		parts.append([_nappe(p, [], 1.0 if (b - a).cross(t).dot(n) > 0.0 else -1.0), Transform3D()])
	return _fondre(parts)


func _construire_pieds() -> void:
	var ici := Transform3D(_b, _w)
	var blanc := []
	var dore := []
	var guirlande: Array[Vector3] = []
	for sz: float in [1.0, -1.0]:
		var sommet := Vector3(0, MOYEU, sz * 3.2)
		for sx: float in [1.0, -1.0]:
			var pied := Vector3(sx * 9.0, 0.9, sz * 6.5)
			blanc.append([_poutre(pied, sommet + Vector3(sx * 0.35, 0, 0), 1.25, 0.75), Transform3D()])
			# Arêtes d'or.
			for cx: float in [-1.0, 1.0]:
				var a := pied + Vector3(cx * 0.60, 0, sz * 0.60)
				var h := sommet + Vector3(sx * 0.35 + cx * 0.37, 0, sz * 0.38)
				dore.append([_tube(PackedVector3Array([a, h]), 0.065, Vector3.BACK, 6), Transform3D()])
				for i in 26:
					guirlande.append(a.lerp(h, (i + 0.5) / 28.0) + Vector3(0, 0, sz * 0.09))
			for i in 9:      # bagues d'or
				var q := pied.lerp(sommet + Vector3(sx * 0.35, 0, 0), (i + 1) / 10.5)
				var l := lerpf(1.25, 0.75, (i + 1) / 10.5) + 0.06
				dore.append([_boite_unite, _t(q, Vector3(l, 0.09, l), _selon(sommet - pied))])
			# Socle de marbre.
			var s := ici * Vector3(pied.x, 0, pied.z)
			_bloc(Vector3(2.9, 0.5, 2.9), s + Vector3(0, 0.25, 0), "marbre", true, _b)
			_bloc(Vector3(2.2, 0.75, 2.2), s + Vector3(0, 0.85, 0), "marbre", true, _b)
			_bloc(Vector3(2.35, 0.12, 2.35), s + Vector3(0, 1.22, 0), "or", false, _b)
			_bloc(Vector3(3.0, 0.07, 3.0), s + Vector3(0, 0.5, 0), "or", false, _b)
			var axe := (sommet - pied).normalized()
			_boite_solide(Vector3(1.3, 6.0, 1.3), ici * Transform3D(_selon(axe), pied + axe * 3.2))
		# Traverses du A, sous le papillon.
		for y: float in [10.4, 13.4]:
			var k := (y - 0.9) / (MOYEU - 0.9)
			var x := lerpf(9.0, 0.35, k)
			var z := sz * lerpf(6.5, 3.2, k)
			blanc.append([_poutre(Vector3(-x, y, z), Vector3(x, y, z), 0.42, 0.42), Transform3D()])
			dore.append([_tube(PackedVector3Array([Vector3(-x, y + 0.24, z + sz * 0.2), Vector3(x, y + 0.24, z + sz * 0.2)]), 0.05, Vector3.BACK, 6), Transform3D()])
		var k0 := (10.4 - 0.9) / (MOYEU - 0.9)
		var k1 := (13.4 - 0.9) / (MOYEU - 0.9)
		for s: float in [-1.0, 1.0]:
			blanc.append([_tube(PackedVector3Array([Vector3(s * lerpf(9.0, 0.35, k0), 10.4, sz * lerpf(6.5, 3.2, k0)),
					Vector3(-s * lerpf(9.0, 0.35, k1), 13.4, sz * lerpf(6.5, 3.2, k1))]), 0.11, Vector3.BACK, 6), Transform3D()])
		# Palier de l'axe.
		blanc.append([_cylindre(1.25, 1.25, 1.1, 28), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), sommet)])
		dore.append([_cylindre(1.0, 1.0, 1.35, 28), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), sommet)])
	_objet(_fondre(blanc), "acier_blanc", ici)
	_objet(_fondre(dore), "or", ici)
	for q in guirlande:
		_lot(_ampoule, "roue_ampoule", _t(ici * q, Vector3.ONE * 0.16))


## Contour d'une aile droite de monarque (unité : demi-envergure) ; l'attache est près de l'origine.
const CONTOUR_HAUT := [Vector2(0.03, 0.10), Vector2(0.20, 0.30), Vector2(0.45, 0.53), Vector2(0.72, 0.69), Vector2(0.92, 0.74), Vector2(1.0, 0.68),
		Vector2(0.97, 0.55), Vector2(0.88, 0.38), Vector2(0.80, 0.21), Vector2(0.70, 0.08), Vector2(0.56, 0.0), Vector2(0.30, -0.02), Vector2(0.04, -0.02)]
const CONTOUR_BAS := [Vector2(0.04, 0.02), Vector2(0.30, 0.03), Vector2(0.54, -0.02), Vector2(0.68, -0.13), Vector2(0.71, -0.29), Vector2(0.64, -0.46),
		Vector2(0.52, -0.58), Vector2(0.38, -0.62), Vector2(0.26, -0.53), Vector2(0.14, -0.32), Vector2(0.04, -0.12)]


## Papillon aux deux ailes mobiles (voir _battre) : +Z = vers le spectateur. Ne coûte que 5 appels de dessin.
func _grand_papillon(parent: Node3D, demi: float, mat: String, bord: String) -> void:
	var haut := PackedVector2Array()
	for p in _lisse(CONTOUR_HAUT, 0.05):
		haut.append(p * demi)
	var bas := PackedVector2Array()
	for p in _lisse(CONTOUR_BAS, 0.05):
		bas.append(p * demi)
	var aile := _fondre([[_eventail(haut, Vector2(0.02, 0.04) * demi, demi * 0.035), Transform3D()],
			[_eventail(bas, Vector2(0.02, 0.0) * demi, demi * 0.03), Transform3D(Basis(), Vector3(0, 0, -demi * 0.02))]])
	var ourlet := _fondre([[_tube(_en3(haut), demi * 0.014, Vector3.BACK, 6), Transform3D()],
			[_tube(_en3(bas, -demi * 0.02), demi * 0.014, Vector3.BACK, 6), Transform3D()]])
	for s: float in [1.0, -1.0]:
		var pivot := Node3D.new()
		parent.add_child(pivot)
		_objet(aile, mat, Transform3D(), pivot)
		_objet(ourlet, bord, Transform3D(), pivot)
		_ailes.append([pivot, s, parent])
	var corps := [[_sphere_fine, _t(Vector3(0, 0.04, 0.03) * demi, Vector3(0.12, 0.34, 0.12) * demi)],
			[_sphere_fine, _t(Vector3(0, -0.24, 0.02) * demi, Vector3(0.085, 0.46, 0.085) * demi)],
			[_sphere_fine, _t(Vector3(0, 0.24, 0.04) * demi, Vector3.ONE * 0.10 * demi)]]
	for s: float in [1.0, -1.0]:
		var antenne := _lisse([Vector2(s * 0.015, 0.27), Vector2(s * 0.06, 0.42), Vector2(s * 0.15, 0.55), Vector2(s * 0.22, 0.60)], 0.04)
		var pts := PackedVector3Array()
		for p in antenne:
			pts.append(Vector3(p.x, p.y, 0.04) * demi)
		corps.append([_tube(pts, demi * 0.008, Vector3.BACK, 5), Transform3D()])
		corps.append([_sphere_fine, _t(pts[pts.size() - 1], Vector3.ONE * demi * 0.035)])
	_objet(_fondre(corps), "or", Transform3D(), parent)


func _construire_papillons() -> void:
	for s: float in [1.0, -1.0]:
		var p := Node3D.new()
		p.name = "Monarque" if s > 0.0 else "MonarqueArriere"
		p.transform = Transform3D(_b * (_ry(0.0) if s > 0.0 else _ry(PI)), _l(0, MOYEU + 0.4, s * 4.75))
		add_child(p)
		_grand_papillon(p, 7.4, "roue_monarque", "bronze")
	_lueur_moyeu = _lueur(_l(0, MOYEU - 1.0, 7.5), Color("ff9a3c"), 3.0, 16.0)
	_lueur_moyeu.distance_fade_begin = 90.0
	_battre(0.0)


## Ouvre et ferme les ailes des papillons.
func _battre(t: float) -> void:
	for a: Array in _ailes:
		var gare: bool = a[2] == _papillon_gare
		var angle := 0.26 + 0.12 * sin(t * 1.1)
		if gare:
			angle = 0.35 + 0.18 * sin(t * 1.7) + _feu_gare * 0.55 * sin(t * 9.0)
		else:
			angle += _flamme * 0.30 * sin(t * 3.4)
		(a[0] as Node3D).transform = Transform3D(Basis(Vector3.UP, -float(a[1]) * angle) * Basis.from_scale(Vector3(a[1], 1, 1)), Vector3.ZERO)


# ---------------------------------------------------------------- nacelles

func _construire_nacelles() -> void:
	var trou := deg_to_rad(38.0)
	var verre := _coque(PackedVector2Array([Vector2(1.50, 0.42), Vector2(1.58, 0.8), Vector2(1.60, 1.15), Vector2(1.55, 1.6), Vector2(1.40, 2.05), Vector2(1.22, 2.32)]), 22, trou)
	# Coque, plancher, montants, bagues : or.
	var dore := [[_coque(PackedVector2Array([Vector2(0.02, -0.62), Vector2(0.45, -0.60), Vector2(0.90, -0.46), Vector2(1.22, -0.22), Vector2(1.36, -0.02)]), 24), Transform3D()],
			[_coque(PackedVector2Array([Vector2(1.36, -0.02), Vector2(1.46, 0.2), Vector2(1.50, 0.42)]), 22, trou), Transform3D()],
			[_boite_unite, _t(Vector3(0, -0.05, 1.30), Vector3(1.75, 0.09, 0.74))]]
	for y: Vector2 in [Vector2(1.50, 0.42), Vector2(1.61, 1.05), Vector2(1.24, 2.32)]:
		var arc := PackedVector3Array()
		for i in 25:
			var a := lerpf(trou, TAU - trou, i / 24.0)
			arc.append(Vector3(sin(a) * y.x, y.y, cos(a) * y.x))
		dore.append([_tube(arc, 0.045, Vector3.UP, 5), Transform3D()])
	for i in 9:
		var a := lerpf(trou, TAU - trou, i / 8.0)
		var pts := PackedVector3Array()
		for q: Vector2 in [Vector2(1.36, 0.0), Vector2(1.50, 0.42), Vector2(1.60, 1.0), Vector2(1.55, 1.6), Vector2(1.40, 2.05), Vector2(1.22, 2.34)]:
			pts.append(Vector3(sin(a) * q.x, q.y, cos(a) * q.x))
		dore.append([_tube(pts, 0.05 if i in [0, 8] else 0.032, Vector3(cos(a), 0, -sin(a)), 5), Transform3D()])
	for s: float in [-1.0, 1.0]:
		dore.append([_tube(PackedVector3Array([Vector3(0, 2.5, s * 1.2), Vector3(0, 2.95, s * 1.45)]), 0.07, Vector3.RIGHT, 6), Transform3D()])
	# Toit, large et plat.
	var toit := _coque(PackedVector2Array([Vector2(1.20, 2.30), Vector2(1.66, 2.36), Vector2(1.68, 2.42), Vector2(1.30, 2.62), Vector2(0.70, 2.78), Vector2(0.02, 2.82)]), 24)
	var sol := _cylindre(1.37, 1.37, 0.06, 24)
	sol.rings = 0
	var banc := _coque(PackedVector2Array([Vector2(1.36, 0.36), Vector2(1.0, 0.40), Vector2(0.98, 0.47), Vector2(1.40, 0.49)]), 14, PI * 0.55)
	_mm.clear()
	_lot_nacelles(_fondre(dore), "or")
	_lot_nacelles(toit, "bronze")
	_lot_nacelles(_fondre([[sol, Transform3D(Basis(), Vector3(0, -0.03, 0))], [banc, Transform3D()]]), "velours")
	_lot_nacelles(_fondre([[_sphere_unite, _t(Vector3(0, 2.28, 0), Vector3(0.5, 0.24, 0.5))],
			[_tore_mem(1.30, 0.03), Transform3D(Basis(), Vector3(0, 0.03, 0))]]), "flamme")
	_lot_nacelles(verre, "verre_nacelle")
	# Deux vantaux par porte, en un seul lot.
	var vantail := []
	for i in 5:
		vantail.append([_barre, _t(Vector3((i - 2) * 0.19, 0.52, 0), Vector3(0.035, 1.0, 0.035))])
	for y: float in [0.04, 0.55, 1.03]:
		vantail.append([_boite_unite, _t(Vector3(0, y, 0), Vector3(0.84, 0.05, 0.05))])
	_lot_nacelles(_fondre(vantail), "or", 2)
	_mm_portes = _mm.pop_back()

	# Corps solides. Plancher sur la couche 1 ; parois, porte, plafond et écrans du quai sur la couche « limite »,
	# que la caméra traverse.
	var f_sol := CylinderShape3D.new()
	f_sol.radius = 1.42
	f_sol.height = 0.2
	var f_seuil := BoxShape3D.new()
	f_seuil.size = Vector3(1.8, 0.2, 0.7)
	var f_paroi := BoxShape3D.new()
	f_paroi.size = Vector3(1.25, 2.7, 0.12)
	var f_plafond := BoxShape3D.new()
	f_plafond.size = Vector3(3.0, 0.2, 3.0)
	var f_porte := BoxShape3D.new()
	f_porte.size = Vector3(2.0, 2.7, 0.12)
	var f_ecran := BoxShape3D.new()
	f_ecran.size = Vector3(PAS * 0.5 - 0.9, 3.8, 0.12)
	for k in NACELLES:
		var sol_k := _plateforme("Nacelle%d" % k, 1)
		_forme(sol_k, f_sol, Transform3D(Basis(), Vector3(0, -0.1, 0)))
		_forme(sol_k, f_seuil, Transform3D(Basis(), Vector3(0, -0.1, BORD - 0.06 - 0.35)))
		_corps_nacelles.append(sol_k)
		var paroi := _plateforme("Parois%d" % k, Paysage.COUCHE_LIMITE)
		for i in 7:
			var a := TAU * (i + 1) / 8.0
			_forme(paroi, f_paroi, Transform3D(_ry(a), Vector3(sin(a), 0, cos(a)) * 1.46 + Vector3(0, 1.35, 0)))
		_forme(paroi, f_plafond, Transform3D(Basis(), Vector3(0, 2.75, 0)))
		_portes.append(_forme(paroi, f_porte, Transform3D(Basis(), Vector3(0, 1.35, 1.46))))
		for s: float in [-1.0, 1.0]:
			_ecrans.append(_forme(paroi, f_ecran, Transform3D(Basis(), Vector3(s * (0.9 + f_ecran.size.x * 0.5), 0.9, BORD - 0.09))))
		_corps_parois.append(paroi)
	_lueur_nacelle = _lueur(_l(0, 4, 0), Color("ffb86a"), 0.0, 6.0)


func _tore_mem(rayon: float, epaisseur: float) -> Mesh:
	var t := TorusMesh.new()
	t.inner_radius = rayon - epaisseur
	t.outer_radius = rayon + epaisseur
	t.rings = 24
	t.ring_segments = 5
	return t


func _plateforme(nom: String, couche: int) -> AnimatableBody3D:
	var c := AnimatableBody3D.new()
	c.name = nom
	c.sync_to_physics = false
	c.collision_layer = couche
	c.collision_mask = 0
	add_child(c)
	return c


func _forme(corps: CollisionObject3D, forme: Shape3D, t: Transform3D) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = forme
	c.transform = t
	corps.add_child(c)
	return c


## Un lot d'un exemplaire par nacelle (ou plusieurs), déplacé à chaque pas de physique.
func _lot_nacelles(maillage: Mesh, mat: String, par_nacelle := 1) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = maillage
	multi.instance_count = NACELLES * par_nacelle
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = multi
	mmi.material_override = _mat(mat)
	var r := RAYON + 4.0
	mmi.custom_aabb = AABB(_l(0, MOYEU, 0) - Vector3.ONE * r, Vector3.ONE * r * 2.0)
	if mat in ["verre_nacelle", "flamme"]:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta("lots", [[], []])
	add_child(mmi)
	_mm.append(multi)


## Angle de la nacelle k à l'instant t : 0 = au plus bas, elle part vers la droite (+X) en montant.
static func angle_nacelle(k: int, t: float) -> float:
	return wrapf(TAU * (float(k) / NACELLES + t / TOUR), -PI, PI)


## Centre du plancher de la nacelle à l'angle `a`, dans le repère local.
static func plancher(a: float) -> Vector3:
	return Vector3(sin(a) * RAYON, MOYEU - PIVOT - cos(a) * RAYON, 0)


## Place la roue, les nacelles, leurs portes et leurs écrans à l'instant `temps`.
func _placer() -> void:
	_roue.transform = Transform3D(_b * Basis(Vector3.BACK, TAU * temps / TOUR), _l(0, MOYEU, 0))
	var liste: Array[Transform3D] = []
	var vantaux: Array[Transform3D] = []
	for k in NACELLES:
		var a := angle_nacelle(k, temps)
		var p := plancher(a)
		var t := Transform3D(_b, _w + _b * p)
		liste.append(t)
		_corps_nacelles[k].transform = t
		_corps_parois[k].transform = t
		var bas := absf(a) < PI * 0.5
		_portes[k].disabled = bas and absf(p.x) < OUVERTURE
		var ecran := not (bas and absf(p.x) < ECRANS)
		_ecrans[k * 2].disabled = ecran
		_ecrans[k * 2 + 1].disabled = ecran
		# Les vantaux d'or s'effacent le long de la coque juste avant l'ouverture.
		var o := 1.0 - smoothstep(OUVERTURE - 0.1, OUVERTURE + 0.9, absf(p.x)) if bas else 0.0
		for s: float in [-1.0, 1.0]:
			vantaux.append(t * Transform3D(_ry(s * o * 0.75), Vector3(s * (0.45 + 0.78 * o), 0, 1.50 - 0.34 * o)))
	for multi in _mm:
		for k in NACELLES:
			multi.set_instance_transform(k, liste[k])
	for k in vantaux.size():
		_mm_portes.set_instance_transform(k, vantaux[k])
	if garder_lots:
		for n in find_children("*", "MultiMeshInstance3D", false, false):
			if (n as MultiMeshInstance3D).multimesh in _mm:
				n.set_meta("lots", [liste, []])
			elif (n as MultiMeshInstance3D).multimesh == _mm_portes:
				n.set_meta("lots", [vantaux, []])


# ---------------------------------------------------------------- quai

## Hauteur du quai et de la rampe en (x, z) : même arc que le plancher des nacelles, puis rampe jusqu'au sol.
static func hauteur_quai(x: float, z: float) -> float:
	var quai := QUAI + RAYON - sqrt(RAYON * RAYON - x * x)
	if z <= FIN_QUAI:
		return quai
	return lerpf(quai, 0.06, clampf((z - FIN_QUAI) / (BAS_RAMPE - FIN_QUAI), 0.0, 1.0))


func _construire_quai() -> void:
	var ici := Transform3D(_b, _w)
	var parts := []
	parts.append([_dessus(DEMI_QUAI, BORD, FIN_QUAI, 28, 3), Transform3D()])
	parts.append([_dessus(DEMI_RAMPE, FIN_QUAI, BAS_RAMPE, 20, 10), Transform3D()])
	# Côtés : jupes verticales jusqu'au sol.
	parts.append([_jupe(Vector2(-DEMI_QUAI, BORD), Vector2(DEMI_QUAI, BORD), 28), Transform3D()])
	for s: float in [-1.0, 1.0]:
		parts.append([_jupe(Vector2(s * DEMI_QUAI, BORD), Vector2(s * DEMI_QUAI, FIN_QUAI), 2), Transform3D()])
		parts.append([_jupe(Vector2(s * DEMI_RAMPE, FIN_QUAI), Vector2(s * DEMI_QUAI, FIN_QUAI), 6), Transform3D()])
		parts.append([_jupe(Vector2(s * DEMI_RAMPE, FIN_QUAI), Vector2(s * DEMI_RAMPE, BAS_RAMPE), 6), Transform3D()])
	var m := _fondre(parts)
	_objet(m, "quai", ici)
	var sommets: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for i: int in m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:
		faces.append(sommets[i])
	var forme := ConcavePolygonShape3D.new()
	forme.backface_collision = true
	forme.set_faces(faces)
	_solide(forme, ici)
	# Filet de lumière au bord et nez de quai doré.
	var p: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var uv: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var nez := PackedVector3Array()
	for i in 41:
		var x := lerpf(-DEMI_QUAI, DEMI_QUAI, i / 40.0)
		for j in 2:
			p[j].append(Vector3(x, hauteur_quai(x, 0) + 0.012, BORD + 0.06 + j * 0.16))
			uv[j].append(Vector2(asin(x / RAYON) * RAYON, j))
		nez.append(Vector3(x, hauteur_quai(x, 0) - 0.05, BORD))
	_objet(_nappe(p, uv), "roue_quai", ici)
	_objet(_tube(nez, 0.05, Vector3.BACK, 6), "or", ici)
	# Garde-corps : bouts du quai, retour jusqu'à la rampe, côtés de la rampe.
	for s: float in [-1.0, 1.0]:
		var bout := s * DEMI_QUAI
		var y := hauteur_quai(bout, 0)
		_garde(Vector3(bout, y, BORD + 0.1), Vector3(bout, y, FIN_QUAI))
		_garde(Vector3(bout, y, FIN_QUAI), Vector3(s * (DEMI_RAMPE + 0.1), hauteur_quai(DEMI_RAMPE, 0), FIN_QUAI))
		_garde(Vector3(s * DEMI_RAMPE, hauteur_quai(DEMI_RAMPE, 0), FIN_QUAI), Vector3(s * DEMI_RAMPE, 0.06, BAS_RAMPE))
		_lanterne_papillon(_l(bout - s * 0.45, y, FIN_QUAI - 0.45), 0.8, 0.0)
		for z: float in [7.5, 9.8, BAS_RAMPE]:
			_boule(Vector3.ONE * 0.2, _l(s * DEMI_RAMPE, hauteur_quai(DEMI_RAMPE, z) + 1.25, z), "flamme")
	# Enceinte invisible sous la roue, doublée d'une grille basse.
	var limites := StaticBody3D.new()
	limites.name = "Enceinte"
	limites.transform = ici
	limites.collision_layer = Paysage.COUCHE_LIMITE
	limites.collision_mask = 0
	add_child(limites)
	_mur(limites, Vector3(-10.9, 0, -2.45), Vector3(10.9, 0, -2.45), 8.0)
	for s: float in [-1.0, 1.0]:
		_mur(limites, Vector3(s * DEMI_QUAI, 0, 2.45), Vector3(s * 10.9, 0, 2.45), 8.0)
		_mur(limites, Vector3(s * 10.9, 0, -2.45), Vector3(s * 10.9, 0, 2.45), 3.4)
		_garde(Vector3(s * DEMI_QUAI, 0, 2.45), Vector3(s * 10.9, 0, 2.45), false)
		_garde(Vector3(s * 10.9, 0, -2.45), Vector3(s * 10.9, 0, 2.45), false)
		_garde(Vector3(0, 0, -2.45), Vector3(s * 10.9, 0, -2.45), false)
	_bloc(Vector3(21.6, 0.08, 4.8), _l(0, 0.04, 0), "marbre_dore", false, _b)
	for k: float in [-1.3, 1.3]:
		_bloc(Vector3(21.0, 0.03, 0.08), _l(0, 0.09, k), "filet_violet", false, _b)
	_lueur(_l(0, 4.3, 3.6), OR_CHAUD, 2.2, 9.0)


func _dessus(demi: float, z0: float, z1: float, nx: int, nz: int) -> ArrayMesh:
	var p: Array[PackedVector3Array] = []
	for j in nz + 1:
		var z := lerpf(z0, z1, float(j) / nz)
		var ligne := PackedVector3Array()
		for i in nx + 1:
			var x := lerpf(-demi, demi, float(i) / nx)
			ligne.append(Vector3(x, hauteur_quai(x, z), z))
		p.append(ligne)
	return _nappe(p, [])


func _jupe(a: Vector2, b: Vector2, n: int) -> ArrayMesh:
	var p: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		p[0].append(Vector3(q.x, -0.2, q.y))
		p[1].append(Vector3(q.x, hauteur_quai(q.x, q.y), q.y))
	return _nappe(p, [])


func _mur(corps: Node3D, a: Vector3, b: Vector3, hauteur: float) -> void:
	var f := BoxShape3D.new()
	f.size = Vector3(0.2, hauteur, a.distance_to(b) + 0.2)
	_forme(corps as CollisionObject3D, f, Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5 + Vector3(0, hauteur * 0.5, 0)))


## Garde-corps doré de a à b (repère local, pieds des barreaux), solide si demandé.
func _garde(a: Vector3, b: Vector3, solide := true, hauteur := 1.05) -> void:
	var wa := _l(a.x, a.y, a.z)
	var wb := _l(b.x, b.y, b.z)
	var h := Vector3(0, hauteur, 0)
	_tige(wa + h, wb + h, 0.09, "or")
	_tige(wa + h * 0.86, wb + h * 0.86, 0.04, "or")
	_tige(wa + h * 0.12, wb + h * 0.12, 0.05, "or")
	var longueur := wa.distance_to(wb)
	var n := maxi(2, roundi(longueur / 0.30))
	for i in n + 1:
		var q := wa.lerp(wb, float(i) / n)
		var poteau := i % 8 == 0 or i == n
		_lot(_barre, "or" if not poteau else "bronze", _t(q + h * (0.5 if not poteau else 0.56), Vector3(0.03, hauteur * 0.9, 0.03) if not poteau else Vector3(0.09, hauteur * 1.12, 0.09)))
		if poteau:
			_lot(_ampoule, "or", _t(q + h * 1.16, Vector3.ONE * 0.15))
	if solide:
		var base := Basis.looking_at((wb - wa).normalized(), Vector3.UP)
		_boite_solide(Vector3(0.12, hauteur + 0.3, longueur), Transform3D(base, (wa + wb) * 0.5 + h * 0.5))


# ---------------------------------------------------------------- gare

const NEF := 4.6                    # demi-largeur du toit de la nef
const NEF_BAS := 4.7
const NEF_HAUT := 6.9
const AILE := 3.35                  # demi-largeur du toit des pavillons latéraux
const AILE_X := 7.75
const AILE_BAS := 4.5
const AILE_FAITE := 6.7
const PORCHE := 5.0
const PORCHE_BAS := 4.9
const PORCHE_FAITE := 8.3
const PORCHE_Z := 23.0


static func _arc(x: float, demi: float, bas: float, haut: float) -> float:
	return bas + (haut - bas) * (1.0 - (x / demi) * (x / demi))


func _construire_gare() -> void:
	# Sol.
	_bloc(Vector3(9.8, 0.06, 19.0), _l(0, 0.03, 14.0), "dalles_claires", false, _b)
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(6.6, 0.06, 9.0), _l(s * AILE_X, 0.03, 14.0), "dalles_claires", false, _b)
	# Voûtes : porche, nef jusqu'au-dessus du quai, deux pavillons.
	_voute(0.0, PORCHE_Z, 18.0, PORCHE, PORCHE_BAS, PORCHE_FAITE, 1)
	_voute(0.0, 18.0, 6.0, NEF, NEF_BAS, NEF_HAUT, 3)
	_voute(0.0, 6.0, 3.2, NEF, NEF_BAS, NEF_HAUT, 1)
	for s: float in [-1.0, 1.0]:
		_voute(s * AILE_X, 18.4, 9.6, AILE, AILE_BAS, AILE_FAITE, 2)
		# Colonnes de la nef, partagées avec les pavillons, puis rang extérieur.
		_pilier(_l(s * 4.4, 0, 22.4), PORCHE_BAS, 0.62)
		for z: float in [18.0, 14.0, 10.0, 6.0]:
			_pilier(_l(s * 4.4, 0, z), NEF_BAS, 0.46)
			for d: float in [-1.0, 1.0]:
				_equerre(Vector3(s * 4.4, NEF_BAS, z), Vector3(0, 0, d), 1.5)
			_equerre(Vector3(s * 4.4, NEF_BAS, z), Vector3(-s, 0, 0), 1.3)
		for z: float in [18.0, 14.0, 10.0]:
			_pilier(_l(s * 10.8, 0, z), AILE_BAS, 0.46)
			_equerre(Vector3(s * 10.8, AILE_BAS, z), Vector3(-s, 0, 0), 1.5)
			_equerre(Vector3(s * 4.4, AILE_BAS, z), Vector3(s, 0, 0), 1.5)
			for d: float in [-1.0, 1.0]:
				_equerre(Vector3(s * 10.8, AILE_BAS, z), Vector3(0, 0, d), 1.5)
		_equerre(Vector3(s * 4.4, PORCHE_BAS, 22.4), Vector3(-s, 0, 0), 1.5)
		_equerre(Vector3(s * 4.4, PORCHE_BAS, 22.4), Vector3(0, 0, -1), 1.5)
		# Tympans en ailes de papillon.
		for z: float in [18.45, 9.55]:
			_tympan(s * AILE_X, z, AILE, AILE_BAS, AILE_FAITE)
		# Files d'attente et garde-corps.
		_garde(Vector3(s * 10.8, 0, 18.0), Vector3(s * 10.8, 0, 10.0))
		_garde(Vector3(s * 10.8, 0, 10.0), Vector3(s * 4.4, 0, 10.0))
		_garde(Vector3(s * 4.4, 0, 14.0), Vector3(s * 4.4, 0, 10.0))
		_garde(Vector3(s * 4.4, 0, 10.0), Vector3(s * DEMI_RAMPE, 0, BAS_RAMPE))
		_garde(Vector3(s * 8.6, 0, 18.0), Vector3(s * 10.8, 0, 18.0))
		_garde(Vector3(s * 6.4, 0, 12.2), Vector3(s * 6.4, 0, 16.2))
		_garde(Vector3(s * 8.6, 0, 18.0), Vector3(s * 8.6, 0, 13.8))
		# Lanternes : suspendues dans la nef et les pavillons, en applique sur les colonnes.
		for z: float in [16.0, 12.0]:
			_lanterne_suspendue(_l(s * AILE_X, AILE_FAITE - 0.1, z), 1.1, 0.62)
		for z: float in [22.4, 18.0, 14.0, 10.0, 6.0]:
			_applique(Vector3(s * 4.4, 3.3, z), Vector3(-s, 0, 0))
		for x: float in [4.4, 10.8]:
			_applique(Vector3(s * x, 3.2, 18.0), Vector3(0, 0, 1))
		_applique(Vector3(s * 4.4, 3.4, 22.4), Vector3(0, 0, 1.15))
		_lueur(_l(s * AILE_X, 4.6, 15.0), Color("ffa65a"), 2.0, 9.0)
	for z: float in [20.5, 16.0, 12.0]:
		_lanterne_suspendue(_l(0, _arc(0, NEF, NEF_BAS, NEF_HAUT) if z < 18.0 else PORCHE_FAITE, z), 1.2, 0.8)
	_lueur_gare = _lueur(_l(0, 5.0, 20.0), OR_CHAUD, 2.6, 11.0)
	_lueur(_l(0, 5.0, 11.5), Color("ffa65a"), 2.0, 10.0)
	for mat: String in _toits:
		_objet(_fondre(_toits[mat]), mat, Transform3D())
	_toits.clear()
	_enseigne()


## Colonne de marbre cannelée, posée sur un dé, chapiteau et bagues d'or. Solide.
func _pilier(pied: Vector3, hauteur: float, diametre: float) -> void:
	var cle := "pilier:%.2f:%.2f" % [hauteur, diametre]
	if not _meshes.has(cle):
		var r := diametre * 0.5
		var h := hauteur
		_meshes[cle] = tourner(PackedVector2Array([Vector2(r * 1.25, 0.95), Vector2(r * 1.3, 1.08), Vector2(r, 1.2), Vector2(r * 0.96, h * 0.6),
				Vector2(r * 0.86, h - 0.75), Vector2(r * 1.0, h - 0.6), Vector2(r * 1.5, h - 0.3), Vector2(r * 1.75, h - 0.1), Vector2(r * 1.75, h)]), 24, 12, 0.07)
	_lot(_meshes[cle], "marbre", Transform3D(_b, pied))
	_bloc(Vector3(diametre * 1.7, 0.95, diametre * 1.7), pied + Vector3(0, 0.475, 0), "marbre", false, _b)
	_bloc(Vector3(diametre * 1.95, 0.16, diametre * 1.95), pied + Vector3(0, 0.08, 0), "marbre", false, _b)
	for y: float in [0.17, 0.92]:
		_bloc(Vector3(diametre * 1.8, 0.05, diametre * 1.8), pied + Vector3(0, y, 0), "or", false, _b)
	_colonne(diametre * 1.12, 0.07, pied + Vector3(0, hauteur - 0.68, 0), "or")
	_colonne(diametre * 1.8, 0.06, pied + Vector3(0, hauteur - 0.03, 0), "or")
	_boite_solide(Vector3(diametre * 1.6, hauteur, diametre * 1.6), Transform3D(_b, pied + Vector3(0, hauteur * 0.5, 0)))


## Console courbe (quart d'arc) entre une colonne et la poutre : `haut` = tête de la colonne, `dir` = vers où elle part.
func _equerre(haut: Vector3, dir: Vector3, taille: float) -> void:
	if not _meshes.has("equerre"):
		var grand := PackedVector3Array()
		for i in 9:
			var a := PI * 0.5 * i / 8.0
			grand.append(Vector3(1.0 - cos(a), sin(a) - 1.0, 0))
		var rond := PackedVector3Array()
		for i in 11:
			rond.append(Vector3(0.22, -0.24, 0) + Vector3(cos(TAU * i / 10.0), sin(TAU * i / 10.0), 0) * 0.14)
		_meshes["equerre"] = _fondre([[_tube(grand, 0.05, Vector3.BACK, 6), Transform3D()], [_tube(rond, 0.02, Vector3.BACK, 5), Transform3D()]])
	var base := _b * Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	_lot(_meshes["equerre"], "or", Transform3D(base * Basis.from_scale(Vector3.ONE * taille), _l(haut.x, haut.y - 0.05, haut.z)))


## Petite lanterne d'applique sur une colonne.
func _applique(p: Vector3, dir: Vector3) -> void:
	var a := _l(p.x, p.y, p.z)
	var bout := a + _b * dir * 0.62
	_tige(a, bout + Vector3(0, 0.1, 0), 0.04, "bronze")
	_lanterne_suspendue(bout + Vector3(0, 0.12, 0), 0.08, 0.36)


## Voûte de vitrail de z0 à z1 : chaque travée a deux ailes de verre, des arcs blancs, un faîtage et des rives d'or.
func _voute(cx: float, z0: float, z1: float, demi: float, bas: float, haut: float, travees: int) -> void:
	var longueur := absf(z1 - z0) / travees
	var cle := "voute:%.2f:%.2f:%.2f:%.2f" % [demi, bas, haut, longueur]
	if not _meshes.has(cle):
		var parts := []
		for s: float in [-1.0, 1.0]:
			var p: Array[PackedVector3Array] = []
			var uv: Array[PackedVector2Array] = []
			for j in 9:
				var v := j / 8.0
				var ligne := PackedVector3Array()
				var luv := PackedVector2Array()
				for i in 9:
					var u := i / 8.0 - 0.5
					var x := s * v * demi
					ligne.append(Vector3(x, _arc(x, demi, bas, haut), u * longueur))
					luv.append(Vector2(atan2(v + 0.0001, u) / PI, maxf(absf(u) * 2.0, v)))
				p.append(ligne)
				uv.append(luv)
			parts.append([_nappe(p, uv, s), Transform3D()])
		_meshes[cle] = _fondre(parts)
		var arc := PackedVector3Array()
		var filet := PackedVector3Array()
		for i in 21:
			var x := lerpf(-demi, demi, i / 20.0)
			arc.append(Vector3(x, _arc(x, demi, bas, haut) + 0.04, 0))
			filet.append(Vector3(x, _arc(x, demi, bas, haut) + 0.2, 0))
		_meshes[cle + ":arc"] = _tube(arc, 0.15, Vector3.BACK, 8)
		_meshes[cle + ":filet"] = _tube(filet, 0.05, Vector3.BACK, 5)
	for k in travees:
		_toits["roue_toit"].append([_meshes[cle], Transform3D(_b, _l(cx, 0, lerpf(z0, z1, (k + 0.5) / travees)))])
	for k in travees + 1:
		var t := Transform3D(_b, _l(cx, 0, lerpf(z0, z1, float(k) / travees)))
		_toits["acier_blanc"].append([_meshes[cle + ":arc"], t])
		_toits["or"].append([_meshes[cle + ":filet"], t])
	var l := absf(z1 - z0) + 0.3
	var milieu := (z0 + z1) * 0.5
	_bloc(Vector3(0.14, 0.2, l), _l(cx, haut + 0.1, milieu), "or", false, _b)
	for s: float in [-1.0, 1.0]:
		for v: float in [0.36, 0.7]:     # pannes fines
			var x := s * v * demi
			_bloc(Vector3(0.07, 0.07, l), _l(cx + x, _arc(x, demi, bas, haut) + 0.03, milieu), "or", false, _b)
		_bloc(Vector3(0.42, 0.34, l), _l(cx + s * (demi - 0.12), bas, milieu), "acier_blanc", false, _b)
		_bloc(Vector3(0.48, 0.07, l), _l(cx + s * (demi - 0.12), bas + 0.19, milieu), "or", false, _b)
		_bloc(Vector3(0.48, 0.05, l), _l(cx + s * (demi - 0.12), bas - 0.17, milieu), "or", false, _b)


## Tympan : deux ailes de vitrail qui rayonnent depuis le milieu de la poutre.
func _tympan(cx: float, z: float, demi: float, bas: float, haut: float) -> void:
	if not _meshes.has("tympan"):
		var contour := PackedVector2Array()
		for i in 41:
			var x := lerpf(-demi, demi, i / 40.0)
			contour.append(Vector2(x, _arc(x, demi, 0.0, haut - bas) + 0.01))
		_meshes["tympan"] = _eventail(contour, Vector2(0, 0.0), 0.0, 8)
		var arc := PackedVector3Array()
		for i in 13:
			var a := PI * i / 12.0
			arc.append(Vector3(cos(a), sin(a) * 0.62, 0) * demi * 0.42)
		_meshes["tympan:arc"] = _tube(arc, 0.05, Vector3.BACK, 6)
	var t := Transform3D(_b, _l(cx, bas, z))
	_lot(_meshes["tympan"], "roue_tympan", t)
	_lot(_meshes["tympan:arc"], "or", t)
	for i in 5:      # nervures d'or
		var a := PI * (i + 1) / 6.0
		var d := Vector2(cos(a), sin(a))
		var r := _rayon_arc(d, demi, haut - bas)
		_tige(_l(cx, bas, z), _l(cx + d.x * r, bas + d.y * r, z), 0.06, "or")
	_bloc(Vector3(demi * 2.0, 0.3, 0.3), _l(cx, bas, z), "acier_blanc", false, _b)
	_bloc(Vector3(demi * 2.0, 0.06, 0.36), _l(cx, bas - 0.15, z), "or", false, _b)
	_boule(Vector3(0.5, 0.5, 0.3), _l(cx, bas + 0.08, z), "or")


## Distance du centre au bord de l'arc parabolique dans la direction d.
static func _rayon_arc(d: Vector2, demi: float, montee: float) -> float:
	# montee * (1 - (r dx / demi)²) = r dy
	var a := montee * d.x * d.x / (demi * demi)
	if a < 1e-6:
		return montee / d.y
	return (-d.y + sqrt(d.y * d.y + 4.0 * a * montee)) / (2.0 * a)


## Façade du porche : bandeau noir « LIFE », éventail de vitrail, papillon d'or au sommet.
func _enseigne() -> void:
	var z := PORCHE_Z + 0.1
	var bande: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var verre: Array[PackedVector3Array] = []
	var uv: Array[PackedVector2Array] = []
	var bas := PackedVector3Array()
	var milieu := PackedVector3Array()
	for i in 33:
		var x := lerpf(-PORCHE, PORCHE, i / 32.0)
		bas.append(Vector3(x, _arc(x, PORCHE, 4.55, 5.15), 0))
		milieu.append(Vector3(x, _arc(x, PORCHE, 4.95, 6.75), 0))
	bande[0] = bas
	bande[1] = milieu
	for j in 6:
		var k := j / 5.0
		var ligne := PackedVector3Array()
		var luv := PackedVector2Array()
		for i in 33:
			var x := milieu[i].x
			ligne.append(Vector3(x, lerpf(milieu[i].y, _arc(x, PORCHE, PORCHE_BAS, PORCHE_FAITE), k), 0))
			luv.append(Vector2(i / 32.0, 0.25 + 0.75 * maxf(k, absf(x) / PORCHE)))
		verre.append(ligne)
		uv.append(luv)
	var t := Transform3D(_b, _l(0, 0, z))
	_objet(_nappe(bande, [], -1.0), "enseigne", t)
	_objet(_nappe(verre, uv, -1.0), "roue_tympan", t)
	_objet(_fondre([[_tube(bas, 0.10, Vector3.BACK, 6), Transform3D()], [_tube(milieu, 0.09, Vector3.BACK, 6), Transform3D()]]), "or", t)
	for i in 7:
		var x := (i - 3) * 1.15
		_tige(_l(x * 0.8, _arc(x * 0.8, PORCHE, 4.95, 6.75), z), _l(x, _arc(x, PORCHE, PORCHE_BAS, PORCHE_FAITE), z), 0.06, "or")
	for cote: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "LIFE"
		l.font = load("res://polices/Cinzel.ttf")
		l.font_size = 190
		l.pixel_size = 0.0062
		l.outline_size = 10
		l.modulate = Color(1.9, 1.55, 0.95)
		l.outline_modulate = Color("7a4a14")
		l.double_sided = false
		l.transform = Transform3D(_b * (Basis() if cote > 0.0 else _ry(PI)), _l(0, 5.92, z + cote * 0.08))
		add_child(l)
	for s: float in [-1.0, 1.0]:     # fleurons aux naissances de l'arc
		_colonne(0.1, 1.1, _l(s * PORCHE, 5.5, z), "or")
		_boule(Vector3(0.24, 0.42, 0.24), _l(s * PORCHE, 6.2, z), "or")
		for k: float in [0.0, 1.0]:
			_boule(Vector3(0.2, 0.36, 0.2), _l(s * AILE_X, AILE_FAITE + 0.4, lerpf(18.45, 9.55, k)), "or")
	_boule(Vector3(0.75, 0.5, 0.6), _l(0, PORCHE_FAITE + 0.25, z), "or")
	_papillon_gare = Node3D.new()
	_papillon_gare.name = "PapillonGare"
	_papillon_gare.transform = Transform3D(_b, _l(0, PORCHE_FAITE + 1.35, z + 0.1))
	add_child(_papillon_gare)
	_grand_papillon(_papillon_gare, 1.75, "roue_papillon_or", "or")
	_battre(0.0)


# ---------------------------------------------------------------- parvis, bassin, jardins

func _construire_parvis() -> void:
	var c := _l(PLACE.x, 0, PLACE.y)
	for k in 2:
		_lot(_cylindre_mem(6.4 - k * 0.35, 0.1, 64), ["marbre", "dalles_claires"][k], Transform3D(Basis(), c + Vector3(0, 0.02 + k * 0.012, 0)))
	_lot(_anneau(6.1, 0.03), "liseuse", Transform3D(Basis(), c + Vector3(0, 0.085, 0)))
	# Médaillon de vitrail : il s'allume quand on marche dessus.
	_mat_medaillon = _vitrail(1, false)
	_mat_medaillon.set_shader_parameter("energie", 0.35)
	_m["medaillon"] = _mat_medaillon
	var p := PlaneMesh.new()
	p.size = Vector2.ONE * 4.2
	_objet(p, "medaillon", Transform3D(_b, c + Vector3(0, 0.095, 0)))
	_lot(_anneau(2.12, 0.05), "or", Transform3D(Basis(), c + Vector3(0, 0.085, 0)))
	# Allée courbe, raccordée au bord de l'Allée de la Roue.
	var allee := PackedVector2Array([Vector2(116.1, 50.1), Vector2(119.5, 49.2), Vector2(124.5, 49.6), Vector2(129.5, 52.0), _l2(0.6, 31.0)])
	_chemin(allee, 5.0)
	# Coin dallé entre le bout du chemin, coupé de biais, et le bord de l'allée.
	_plan_eau(PackedVector2Array([Vector2(115.3, 47.7), Vector2(115.6, 47.7), Vector2(116.9, 52.5), Vector2(116.95, 52.9), Vector2(115.3, 54.0)]), 0.045, "dalles_claires")
	var courbe := lisser(allee)
	for i in range(2, courbe.size() - 1, 3):
		var d := (courbe[i + 1] - courbe[i - 1]).normalized()
		var n := Vector2(-d.y, d.x)
		for s: float in [-1.0, 1.0]:
			var q := courbe[i] + n * s * 3.25
			if PlanLieux.distance_promenade(q) > 4.2:
				_lanterne_papillon(_v3(q), 1.15, atan2(n.x, n.y), false)
			for e: float in [4.3, 5.4]:
				var f := courbe[i] + n * s * e + d * _hasard.randf_range(-0.6, 0.6)
				if PlanLieux.distance_promenade(f) > 4.6:
					_hortensia(_v3(f), _hasard.randf_range(1.0, 1.35))
	# Étendards le long de l'allée et devant la gare.
	for q: Vector2 in [Vector2(118.6, 44.8), Vector2(126.5, 45.4), Vector2(119.5, 68.0)]:
		_etendard(_v3(q), _ry(atan2(-0.95, -0.2)), 5.6, 1.25)
	for x: float in [-12.6, 12.6]:
		_etendard(_l(x, 0, 19.2), _b, 5.2, 1.2)
	for s: float in [-1.0, 1.0]:
		_lanterne_papillon(_l(s * 6.4, 0, 22.0), 1.5, atan2(_b.z.x, _b.z.z), s < 0.0)


func _construire_bassin() -> void:
	var c := _l2(BASSIN.x, BASSIN.y)
	var contour := PackedVector2Array()
	var n := 40
	for i in n:
		var a := TAU * i / n
		contour.append(c + Vector2(_b.x.x, _b.x.z) * cos(a) * 5.4 + Vector2(_b.z.x, _b.z.z) * sin(a) * 4.0 * (1.0 + 0.10 * sin(2.0 * a + 0.6)))
	_plan_eau(contour, 0.42)
	var ferme := contour.duplicate()
	ferme.append(contour[0])
	ferme.append(contour[1])
	_ruban(ferme, -0.28, 0.28, 0.56, "marbre")
	var filet := PackedVector3Array()
	for q in ferme:
		filet.append(_v3(q + (q - c).normalized() * 0.29, 0.47))
	_objet(_tube(filet, 0.035, Vector3.UP, 5), "or", Transform3D())
	var tr := 0
	for i in range(0, n, 2):
		var a := contour[i]
		var b := contour[(i + 2) % n]
		var base := Basis.looking_at(_v3(b - a).normalized(), Vector3.UP)
		_boite_solide(Vector3(0.6, 0.56, a.distance_to(b) + 0.2), Transform3D(base, _v3((a + b) * 0.5, 0.28)))
		# Rochers et fleurs autour, en laissant la margelle libre du côté de la place.
		var dehors := (a - c).normalized()
		if dehors.dot(_l2(0, 25) - c) < 4.0:
			_rocher(_v3(a + dehors * 0.95), _hasard.randf_range(0.5, 0.85), false)
			if tr % 2 == 0:
				_hortensia(_v3(a + dehors * 1.9), _hasard.randf_range(1.0, 1.3))
			tr += 1
	for q: Vector3 in [Vector3(-2.6, 0.9, 5), Vector3(2.4, -1.4, 4), Vector3(3.0, 1.6, 3)]:
		for i in int(q.z):
			var d := Vector2.from_angle(_hasard.randf() * TAU) * _hasard.randf_range(0.0, 0.9)
			var t := _hasard.randf_range(0.5, 0.9)
			_lot_detail(_cylindre_mem(0.5, 0.03, 18), "nenuphar", _t(_l(BASSIN.x + q.x + d.x, 0.435 + 0.004 * i, BASSIN.y + q.y + d.y), Vector3(t, 1, t)))
		_lotus(_l(BASSIN.x + q.x, 0.46, BASSIN.y + q.y), 0.7)
	# Grand lotus d'or : il s'ouvre quand on s'arrête au bord de l'eau.
	_lotus_bassin = Node3D.new()
	_lotus_bassin.name = "GrandLotus"
	_lotus_bassin.transform = Transform3D(Basis.from_scale(Vector3(0.8, 1.2, 0.8)), _l(BASSIN.x, 0.44, BASSIN.y))
	add_child(_lotus_bassin)
	_dans(_lotus_bassin, func() -> void: _lotus(Vector3.ZERO, 1.8))
	_lueur(_l(BASSIN.x, 1.6, BASSIN.y), Color("ff9ad8"), 1.1, 7.0)
	_lanterne_papillon(_l(BASSIN.x - 3.4, 0, BASSIN.y + 5.6), 1.6, atan2(_b.z.x, _b.z.z), true)
	_banc(_l(-5.2, 0.05, 29.2), _b * _ry(2.88))     # au bord de la place, face à la roue


## Les bornes d'arcade de Méphisto, en arc à gauche de la place, tournées vers elle.
func _construire_arcade() -> void:
	var salle := JeuArcade.rangee()
	salle.transform = Transform3D(_b * _ry(PI * 0.5), _l(-10.2, 0.06, 29.6))
	add_child(salle)
	var dalle := PackedVector2Array()
	for q: Vector2 in [Vector2(-11.2, 24.6), Vector2(-6.4, 24.6), Vector2(-5.4, 29.6), Vector2(-6.4, 34.6), Vector2(-11.2, 34.6)]:
		dalle.append(_l2(q.x, q.y))
	_plan_eau(dalle, 0.055, "dalles_claires")
	for z: float in [24.3, 34.9]:
		_lanterne_papillon(_l(-10.6, 0, z), 1.6, atan2(_b.x.x, _b.x.z), false)


func _construire_jardins() -> void:
	# Massifs au pied de la roue et le long de la gare (repère local).
	for s: float in [-1.0, 1.0]:
		for q: Vector2 in [Vector2(6.6, 8.6), Vector2(11.6, 8.8), Vector2(12.2, 11.5), Vector2(12.2, 15.0), Vector2(11.6, 4.0), Vector2(7.6, 21.0), Vector2(9.4, 20.4), Vector2(13.0, 0.0), Vector2(6.0, -4.2)]:
			_hortensia(_l(s * q.x, 0, q.y), _hasard.randf_range(1.1, 1.5), ROSES if _hasard.randf() < 0.75 else BLANCS)
	# Le grand chêne de l'entrée encadre la vue ; les autres arbres ferment le fond.
	_chene(_v3(Vector2(130.5, 37.0)), 1.45)
	for q: Array in [[Vector2(19.0, -4.5), 1.3], [Vector2(-19.5, -4.0), 1.25], [Vector2(9.0, -14.5), 1.3]]:
		_chene(_l(q[0].x, -0.1, q[0].y), q[1])
	for q: Vector2 in [Vector2(-17.5, 20.0), Vector2(-8.0, -15.5)]:
		_cerisier(_l(q.x, -0.1, q.y), 1.15)
	# Une allée fait le tour de la roue.
	var tour := PackedVector2Array([_l2(5.6, 25.0), _l2(14.2, 19.2), _l2(15.4, 8.0), _l2(15.4, -4.0), _l2(9.0, -9.8), _l2(0, -11.0),
			_l2(-9.0, -9.8), _l2(-15.4, -4.0), _l2(-15.4, 8.0), _l2(-14.2, 19.2), _l2(-5.6, 25.0)])
	_chemin(tour, 2.2)
	for q: Vector2 in [Vector2(17.2, 2.0), Vector2(-17.2, 2.0), Vector2(5.0, -12.8), Vector2(-5.0, -12.8)]:
		_lanterne_papillon(_l(q.x, 0, q.y), 1.2, 0.4)
	# Vie : poussière d'or autour du papillon, petits papillons au-dessus des fleurs.
	_particules(46, 6.0, _l(0, MOYEU, 4.0), Vector3(8, 8, 4), _quad_maillage(0.16, _mat_halo(Color(1.9, 1.1, 0.5, 0.8))), Vector3(0, -0.15, 0), 0.5)
	_particules(16, 7.0, _l(4.0, 2.6, 27.0), Vector3(13, 1.4, 8), _quad_maillage(0.24, _mat_papillon(Color("ffb25a"), 2.4)), Vector3(0, 0.02, 0), 0.8)


# ---------------------------------------------------------------- vie

func _ready() -> void:
	temps = PlanLieux.horloge()
	_placer()


func _physics_process(delta: float) -> void:
	_avancer(delta)
	_placer()
	var j := _joueur()
	if j == null or not is_instance_valid(j):
		return
	var p := _b.inverse() * (j.global_position - _w)
	var dedans := nacelle_de(p)
	if dedans != _passager:
		_passager = dedans
		if dedans >= 0:
			_monter(j)
		else:
			_descendre()
	# Au sol sous la roue (chute impossible en principe) : on remonte sur le quai.
	if dedans < 0 and p.y < 0.9 and absf(p.x) < 10.7 and absf(p.z) < 1.6:
		j.global_position = _l(0, QUAI + 0.3, 3.4)
		if j is CharacterBody3D:
			(j as CharacterBody3D).velocity = Vector3.ZERO
		_son("double_saut", j.global_position)


## L'heure commune, lissée : la roue avance au rythme de la physique et rattrape doucement tout écart, pour que le
## plancher ne saute jamais sous un passager.
func _avancer(delta: float) -> void:
	if temps_libre:
		temps += delta
		return
	var ecart := wrapf(PlanLieux.horloge() - temps - delta, -TOUR * 0.5, TOUR * 0.5)
	if absf(ecart) > 1.0 and _passager < 0:
		temps += delta + ecart
	else:
		temps += delta * (1.0 + clampf(ecart * 0.5, -0.5, 1.5))
	temps = fposmod(temps, 86400.0)


## Numéro de la nacelle où se trouve le point p (repère local), -1 s'il n'est dans aucune.
func nacelle_de(p: Vector3) -> int:
	if absf(p.z) > 1.45 or absf(p.x) > RAYON + 1.5:
		return -1
	for k in NACELLES:
		var d := p - plancher(angle_nacelle(k, temps))
		if Vector2(d.x, d.z).length() < 1.45 and d.y > -0.35 and d.y < 2.6:
			return k
	return -1


## Vrai si `nom` n'a pas été déclenché depuis `duree` secondes (et le note).
func _pret(nom: String, duree: float) -> bool:
	var t := Time.get_ticks_msec() / 1000.0
	if t < float(_repos.get(nom, -1.0)):
		return false
	_repos[nom] = t + duree
	return true


func _monter(j: Node3D) -> void:
	_sommet_fait = false
	_lueur_nacelle.position = _position_passager() + Vector3(0, 2.0, 0)
	create_tween().tween_property(_lueur_nacelle, "light_energy", 2.6, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _pret("monter", 8.0):
		_envolee(j.global_position + Vector3(0, 0.6, 0), 18, 2.4)
		_son("ui_apparition", j.global_position)
		_son("attraper_irise", j.global_position, 0.9, -5.0)
		_embraser(0.75, 3.5)


func _descendre() -> void:
	create_tween().tween_property(_lueur_nacelle, "light_energy", 0.0, 0.6)


func _position_passager() -> Vector3:
	return _w + _b * plancher(angle_nacelle(_passager, temps))


## Le papillon du moyeu et les pétales s'embrasent, les ampoules font la fête, puis tout s'apaise.
func _embraser(force: float, duree: float) -> void:
	if _tween_flamme:
		_tween_flamme.kill()
	if _tween_fete:
		_tween_fete.kill()
	_tween_flamme = create_tween()
	_tween_flamme.tween_method(_regler_flamme, _flamme, force, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_flamme.tween_interval(duree)
	_tween_flamme.tween_method(_regler_flamme, force, 0.0, 2.2).set_trans(Tween.TRANS_SINE)
	_tween_fete = create_tween()
	_tween_fete.tween_method(_regler_fete, _fete, 1.0, 0.4)
	_tween_fete.tween_interval(duree + 0.6)
	_tween_fete.tween_method(_regler_fete, 1.0, 0.0, 1.5)
	var papillon := get_node_or_null("Monarque") as Node3D
	if papillon:
		var t := create_tween()
		var b := _b
		t.tween_method(func(e: float) -> void: papillon.basis = b.scaled(Vector3.ONE * e), 1.0, 1.0 + 0.10 * force, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_method(func(e: float) -> void: papillon.basis = b.scaled(Vector3.ONE * e), 1.0 + 0.10 * force, 1.0, 1.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _regler_flamme(v: float) -> void:
	_flamme = v
	for nom: String in ["roue_monarque", "roue_petale"]:
		(_m[nom] as ShaderMaterial).set_shader_parameter("flamme", v)
	_lueur_moyeu.light_energy = 3.0 + v * 5.0


func _regler_fete(v: float) -> void:
	_fete = v
	(_m["roue_ampoule"] as ShaderMaterial).set_shader_parameter("fete", v)


## Feu d'artifice : une gerbe ronde qui retombe. Se libère seule.
func _gerbe(pos: Vector3, couleur: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.97
	p.amount = 70
	p.lifetime = 1.9
	p.spread = 180.0
	p.gravity = Vector3(0, -2.6, 0)
	p.initial_velocity_min = 6.5
	p.initial_velocity_max = 9.0
	p.damping_min = 2.2
	p.damping_max = 3.2
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(0.6, 0.8))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.mesh = _quad_maillage(0.34, _mat_halo(couleur))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## Au sommet : tout s'embrase une fois par tour. Sauter là-haut tire un feu d'artifice (à découvrir).
func _au_sommet(j: Node3D) -> void:
	if not _sommet_fait:
		_sommet_fait = true
		_embraser(1.0, 6.0)
		_envolee(_l(0, MOYEU + 2.0, 6.0), 46, 9.0)
		_envolee(j.global_position + Vector3(0, 1.2, 0), 20, 3.0)
		_son("palier", j.global_position)
		_son("attraper_legendaire", j.global_position, 1.0, -4.0)
	var corps := j as CharacterBody3D
	_saut_fait -= get_process_delta_time()
	if corps and not corps.is_on_floor() and corps.velocity.y > 2.0 and _saut_fait <= 0.0:
		_saut_fait = 1.1
		var couleurs: Array[Color] = [Color(2.6, 1.7, 0.6), Color(2.2, 0.7, 1.9), Color(1.3, 0.8, 2.8)]
		var a := randf() * TAU
		_gerbe(j.global_position + Vector3(cos(a) * 9.0, randf_range(4.0, 8.0), sin(a) * 9.0), couleurs[randi() % 3])
		_gerbe(j.global_position + _b * Vector3(randf_range(-8, 8), randf_range(2.0, 6.0), 11.0), couleurs[randi() % 3])
		_son("feu_artifice", j.global_position, randf_range(0.9, 1.15), -2.0)
		if Juice.instance:
			Juice.instance.secousse(0.12)


func _process(delta: float) -> void:
	var t := PlanLieux.horloge()
	_battre(t)
	(_m["roue_quai"] as ShaderMaterial).set_shader_parameter("decalage", fposmod(temps / TOUR * NACELLES, 1.0) * PAS)
	_feu_gare = move_toward(_feu_gare, 0.0, delta * 0.35)
	var j := _joueur()
	if j == null:
		return
	if _passager >= 0:
		_lueur_nacelle.position = _position_passager() + Vector3(0, 2.0, 0)
		if absf(angle_nacelle(_passager, temps)) > PI - 0.16:
			_au_sommet(j)
		return
	var p := _b.inverse() * (j.global_position - _w)
	# Sous l'enseigne : le papillon d'or s'ébroue et la gare s'illumine.
	if absf(p.x) < 4.2 and absf(p.z - PORCHE_Z) < 1.6 and _pret("gare", 25.0):
		_feu_gare = 1.0
		_envolee(_papillon_gare.global_position, 22, 3.0)
		_son("ui_apparition", j.global_position, 1.15)
		var l := create_tween()
		l.tween_property(_lueur_gare, "light_energy", 6.5, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		l.tween_property(_lueur_gare, "light_energy", 2.6, 2.4).set_trans(Tween.TRANS_SINE)
		var e := create_tween()
		e.tween_property(_papillon_gare, "scale", Vector3.ONE * 1.35, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		e.tween_property(_papillon_gare, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	# Médaillon du parvis.
	if Vector2(p.x - PLACE.x, p.z - PLACE.y).length() < 2.1 and p.y < 0.6 and _pret("medaillon", 7.0):
		_son("note", j.global_position, 1.0)
		_envolee(_l(PLACE.x, 0.2, PLACE.y), 12, 2.0)
		if _tween_medaillon:
			_tween_medaillon.kill()
		_tween_medaillon = create_tween()
		_tween_medaillon.tween_method(_regler_medaillon, 0.35, 4.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween_medaillon.tween_method(_regler_medaillon, 4.0, 0.35, 3.5).set_trans(Tween.TRANS_SINE)
	# Au bord du bassin, immobile : le grand lotus s'ouvre.
	var corps := j as CharacterBody3D
	if corps and corps.velocity.length() < 0.3 and Vector2(p.x - BASSIN.x, p.z - BASSIN.y).length() < 8.0 and _pret("lotus", 14.0):
		_envolee(_lotus_bassin.global_position + Vector3(0, 0.4, 0), 16, 2.2)
		_son("eclaboussure", _lotus_bassin.global_position, 1.2, -6.0)
		var o := create_tween()
		o.tween_property(_lotus_bassin, "scale", Vector3(1.5, 1.15, 1.5), 1.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		o.tween_interval(6.0)
		o.tween_property(_lotus_bassin, "scale", Vector3(0.8, 1.2, 0.8), 2.0).set_trans(Tween.TRANS_SINE)


func _regler_medaillon(v: float) -> void:
	_mat_medaillon.set_shader_parameter("energie", v)
