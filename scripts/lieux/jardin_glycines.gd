class_name JardinGlycines
extends Lieu
## Jardin des Glycines : un chemin de pierre bordé de lumière fait le tour de l'étang, sous neuf arches d'or
## couvertes de glycines ; un pont d'or ajouré au papillon enjambe l'eau et mène au kiosque de vitrail, posé sur
## un talus de rochers d'où tombent des cascades.
##
## Ce qui réagit au joueur :
##   - chaque arche traversée s'illumine, ses cristaux se balancent et tintent, une note plus haut à chaque fois ;
##   - les lotus s'ouvrent quand on s'approche, des papillons s'envolent des massifs, le kiosque s'éveille ;
##   - à découvrir : les neuf arches d'affilée font sortir de l'étang un grand papillon de lumière.

signal arche_traversee(numero: int)
signal grand_papillon_eveille

# ---- le plan (coordonnées du monde, x et z)
const KIOSQUE := Vector2(144, -128)
const KIOSQUE_ENTREE := 0.95              # vers le belvédère
const TALUS_H := 1.1
const PONT_A := Vector2(133, -96.0)       # bout sud du grand pont
const PONT_B := Vector2(136.5, -116.0)    # bout nord
const PASSERELLE_A := Vector2(147.6, -83.4)
const PASSERELLE_B := Vector2(155.8, -84.2)
const BELVEDERE := Vector2(167.0, -115.6)
const SOURCE := Vector2(126.4, -105.4)    # petit talus de l'ouest, derrière le pont

const LARGEUR := 3.2
const ALLEES := [
	# De la promenade au grand pont, puis jusqu'à la passerelle.
	[Vector2(118.7, -95.2), Vector2(123.5, -94.0), Vector2(128.5, -93.0), Vector2(133.0, -92.9), Vector2(138.5, -91.2),
			Vector2(143.5, -86.8), Vector2(147.6, -83.4)],
	# De la passerelle au kiosque par la rive est, jusqu'au bout nord du pont.
	[Vector2(155.8, -84.2), Vector2(159.6, -86.6), Vector2(162.0, -92.0), Vector2(161.6, -98.5), Vector2(159.6, -104.5),
			Vector2(158.4, -110.5), Vector2(155.6, -116.6), Vector2(151.0, -120.2), Vector2(145.5, -121.0),
			Vector2(141.0, -120.6), Vector2(137.2, -118.4)],
	# Du bout nord du pont à la promenade.
	[Vector2(137.2, -118.4), Vector2(132.0, -117.2), Vector2(127.5, -113.8), Vector2(122.5, -109.4), Vector2(115.6, -105.4)],
	# Le belvédère, d'où l'on voit tout le jardin.
	[Vector2(167.0, -115.6), Vector2(164.6, -112.2), Vector2(162.2, -107.6), Vector2(161.2, -102.0), Vector2(161.7, -97.0)],
	# Raccord du pont sud.
	[Vector2(132.6, -92.6), Vector2(133.0, -96.0)],
]
## Là où les bordures s'ouvrent (carrefours, bouts de pont, promenade) : [centre, rayon].
const OUVERTURES := [
	[Vector2(132.8, -94.6), 2.6], [Vector2(136.9, -117.3), 2.9], [Vector2(161.2, -101.2), 2.4], [Vector2(151.1, -122.6), 1.9],
	[Vector2(161.7, -96.8), 1.9], [Vector2(167.3, -116.0), 2.7], [Vector2(159.9, -103.6), 1.0],
]
## Arches : [centre, direction du chemin]. Dans l'ordre de la promenade.
const ARCHES := [
	[Vector2(122.4, -94.3), Vector2(5.0, 1.1)],
	[Vector2(128.2, -93.05), Vector2(5.0, 0.6)],
	[Vector2(139.0, -90.9), Vector2(5.0, 3.0)],
	[Vector2(144.3, -86.1), Vector2(4.6, 3.8)],
	[Vector2(160.4, -87.9), Vector2(2.6, -5.0)],
	[Vector2(162.1, -93.2), Vector2(0.3, -5.0)],
	[Vector2(161.5, -98.9), Vector2(-0.9, -5.0)],
	[Vector2(130.2, -116.1), Vector2(-5.0, 3.0)],
	[Vector2(123.4, -110.2), Vector2(-5.0, 3.9)],
]
const ARCHE_DEMI := 2.45
const ARCHE_NAISSANCE := 2.5
const ARCHE_PROFONDEUR := 1.3

## Cascades : [angle sur l'étang, angle de plus vers l'est, largeur, hauteur du bord].
const CASCADES := [
	[-1.80, 0.62, 2.3, 1.1],
	[-1.33, 0.95, 2.1, 1.1],
	[-0.98, 1.25, 1.6, 1.0],
	[3.12, 0.0, 1.8, 0.9],
]

## Lotus qui s'ouvrent : [position, taille].
const LOTUS := [
	[Vector2(152.0, -106.6), 1.15], [Vector2(150.4, -108.4), 0.9], [Vector2(151.4, -104.0), 1.0], [Vector2(149.0, -110.8), 0.8],
	[Vector2(147.2, -101.2), 0.95], [Vector2(145.6, -98.4), 0.8], [Vector2(140.4, -98.6), 0.9], [Vector2(138.6, -100.4), 0.75],
	[Vector2(139.4, -112.6), 0.85], [Vector2(146.4, -107.2), 0.8], [Vector2(150.0, -101.4), 0.7], [Vector2(132.8, -103.6), 0.8],
	[Vector2(133.2, -109.4), 0.75], [Vector2(148.4, -95.4), 0.7], [Vector2(151.2, -89.6), 0.65], [Vector2(153.6, -76.6), 0.7],
]
const PENTATONIQUE := [0, 2, 4, 7, 9, 12, 14, 16, 19]
## Temps laissé entre deux arches pour les enchaîner (secondes).
const DELAI_ARCHES := 40.0

# ---- état (une fois dans la scène)
var arches_allumees := 0
var grands_papillons := 0

var _courbes: Array[PackedVector2Array] = []
var _arches: Array[Dictionary] = []
var _derniere := 0.0                      # secondes depuis la dernière arche
var _fete := 0.0
var _lueur_arche: OmniLight3D
var _lueur_kiosque: OmniLight3D
var _energie_kiosque := 2.4
var _dans_kiosque := false
var _repos_kiosque := 0.0
var _lotus_multi: MultiMesh
var _ouverture: PackedFloat32Array = []
var _elan: PackedFloat32Array = []
var _eveil: PackedFloat32Array = []
var _repos_lotus := 0.0
var _massifs: Array[Dictionary] = []
var _geant: Node3D
var _ailes: Array[Node3D] = []
var _trainee: CPUParticles3D
var _temps := 0.0
var _grain := SphereMesh.new()


func construire() -> void:
	_preparer(138104)
	_sphere_fine.radial_segments = 10        # beaucoup de fleurs et de papillons ici : sphères plus légères
	_sphere_fine.rings = 4
	_sphere_unite.rings = 4
	_grain.radius = 0.5
	_grain.height = 1.0
	_grain.radial_segments = 6
	_grain.rings = 3
	_cyl_unite.rings = 0                     # colonnes et chaînes : pas besoin d'anneaux intermédiaires
	_m["herbe_talus"] = _pierre(Color("5a7440"), 0.95, 0.9, 0.8)
	for a: Array in ALLEES:
		_courbes.append(lisser(PackedVector2Array(a)))
	_eau()
	_talus_maillage(Rect2(129, -141, 34, 27))
	_talus_maillage(Rect2(121, -110, 13, 10))
	_allees()
	_pont(PONT_A, PONT_B, 3.4, 1.7, true)
	_pont(PASSERELLE_A, PASSERELLE_B, 3.0, 0.7, false)
	_kiosque_du_jardin()
	_les_arches()
	_cascades()
	_rives()
	_lanternes()
	_plantations()
	_arbres()
	_belvedere()
	_lotus_vivants()
	_reflets()
	_vie()
	_terminer()


# ---------------------------------------------------------------- sol

## Distance de p au segment [a, b].
static func _ds(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Hauteur du talus du kiosque et de celui de la source, sans tenir compte de la berge (0 = rien).
static func _talus_brut(p: Vector2) -> float:
	var k := TALUS_H * maxf(1.0 - smoothstep(0.0, 4.0, p.distance_to(KIOSQUE) - 6.2),
			1.0 - smoothstep(0.0, 6.0, _ds(p, Vector2(142.5, -120.4), Vector2(150.4, -119.6)) - 1.8))
	return maxf(k, 0.9 * (1.0 - smoothstep(0.0, 2.2, _ds(p, SOURCE, Vector2(131.4, -105.8)) - 1.2)))


## Niveau du dessus des talus : plonge sous l'eau à la ligne de rive. -10 hors des talus.
static func talus(p: Vector2) -> float:
	var brut := _talus_brut(p)
	if brut <= 0.0:
		return -10.0
	return lerpf(-1.4, brut, smoothstep(-1.7, -0.8, PlanLieux.distance_rive(p))) - 0.02


func _sol(x: float, z: float) -> float:
	return maxf(super(x, z), talus(Vector2(x, z)))


## Maillage et collision d'un talus (grille de 50 cm).
func _talus_maillage(cadre: Rect2) -> void:
	var pas := 0.5
	var nx := int(cadre.size.x / pas)
	var nz := int(cadre.size.y / pas)
	var h := PackedFloat32Array()
	h.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			h[j * (nx + 1) + i] = talus(cadre.position + Vector2(i, j) * pas)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sommets := {}
	var faces := PackedVector3Array()
	for j in nz:
		for i in nx:
			var c := [j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1]
			if h[c[0]] < -5.0 and h[c[1]] < -5.0 and h[c[2]] < -5.0 and h[c[3]] < -5.0:
				continue
			for k: int in [0, 1, 2, 1, 3, 2]:
				var n: int = c[k]
				var p := Vector3(cadre.position.x + (n % (nx + 1)) * pas, h[n] if h[n] > -5.0 else -0.06, cadre.position.y + (n / (nx + 1)) * pas)
				faces.append(p)
				if not sommets.has(n):
					sommets[n] = sommets.size()
					st.set_uv(Vector2(p.x, p.z) * 0.25)
					st.add_vertex(p)
				st.add_index(sommets[n])
	st.generate_normals()
	_objet(st.commit(), "herbe_talus", Transform3D())
	var forme := ConcavePolygonShape3D.new()
	forme.backface_collision = true
	forme.set_faces(faces)
	_solide(forme, Transform3D())


## Point de la rive de l'étang dans la direction `angle`, à la distance `rive` (négatif = dans l'eau).
static func point_rive(angle: float, rive := 0.0) -> Vector2:
	var r := PlanLieux.ETANG_RAYON * (1.0 + 0.08 * sin(3.0 * angle + 0.6)) + rive
	return PlanLieux.ETANG + Vector2.from_angle(angle) * r


## Étang et ruisseau, jusqu'à l'eau du lac (z = -54).
func _eau() -> void:
	var etang := PackedVector2Array()
	for i in 56:
		etang.append(point_rive(TAU * i / 56.0, -0.35))
	var fil := PackedVector2Array([PlanLieux.RUISSEAU[0], PlanLieux.RUISSEAU[1], PlanLieux.RUISSEAU[2], PlanLieux.RUISSEAU[3]])
	var ruisseau := Geometry2D.offset_polyline(fil, PlanLieux.RUISSEAU_DEMI - 0.35, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT)
	var tout := Geometry2D.merge_polygons(etang, ruisseau[0])
	var coupe := Geometry2D.intersect_polygons(tout[0], PackedVector2Array([Vector2(120, -130), Vector2(170, -130), Vector2(170, -54), Vector2(120, -54)]))
	_plan_eau(coupe[0]).name = "Eau"


# ---------------------------------------------------------------- petits outils de maillage

## Triangle dont la face visible est du côté des normales, données sommet par sommet.
static func _tri(st: SurfaceTool, a: Vector3, na: Vector3, b: Vector3, nb: Vector3, c: Vector3, nc: Vector3) -> void:
	var s := [[a, na], [b, nb], [c, nc]]
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		s = [[a, na], [c, nc], [b, nb]]
	for q: Array in s:
		st.set_normal(q[1])
		st.set_uv(Vector2(q[0].x + q[0].z, q[0].y) * 0.25)
		st.add_vertex(q[0])


## Tube le long de `points`. `repere` : direction à peu près perpendiculaire au tube.
static func _tube(st: SurfaceTool, points: PackedVector3Array, rayon: float, cotes := 6, repere := Vector3.BACK) -> void:
	var n := points.size()
	var avant := PackedVector3Array()
	var avant_n := PackedVector3Array()
	for i in n:
		var d := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var u := d.cross(repere).normalized()
		var v := d.cross(u).normalized()
		var rang := PackedVector3Array()
		var rang_n := PackedVector3Array()
		for k in cotes + 1:
			var a := TAU * k / cotes
			var m := u * cos(a) + v * sin(a)
			rang.append(points[i] + m * rayon)
			rang_n.append(m)
		if i > 0:
			for k in cotes:
				_tri(st, avant[k], avant_n[k], avant[k + 1], avant_n[k + 1], rang[k], rang_n[k])
				_tri(st, avant[k + 1], avant_n[k + 1], rang[k + 1], rang_n[k + 1], rang[k], rang_n[k])
		avant = rang
		avant_n = rang_n


static func _outil() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _fermer(st: SurfaceTool) -> ArrayMesh:
	st.index()
	return st.commit()


# ---------------------------------------------------------------- allées

## Toutes les allées dans trois maillages : dalles, bordures de marbre (ouvertes aux carrefours), filets de lumière.
func _allees() -> void:
	var dalles := _outil()
	var marbre := _outil()
	var filet := _outil()
	var d := LARGEUR * 0.5
	for n in _courbes.size():
		var c := _courbes[n]
		for k in (4 if n == 1 or n == 2 else 1):      # sur le talus bombé, plusieurs bandes pour épouser le sol
			var nb := 4.0 if n == 1 or n == 2 else 1.0
			_bande(dalles, c, lerpf(-d, d, k / nb), lerpf(-d, d, (k + 1) / nb), 0.07 - 0.004 * n, false)
		for s: float in [-1.0, 1.0]:
			_bande(marbre, c, s * d, s * (d + 0.3), 0.16, true)
			_bande(filet, c, s * (d - 0.07), s * d, 0.11, true)
	# Place ronde du belvédère.
	for k in 24:
		var a := _v3(BELVEDERE + Vector2.from_angle(TAU * k / 24.0) * 2.5, 0.055)
		var b := _v3(BELVEDERE + Vector2.from_angle(TAU * (k + 1) / 24.0) * 2.5, 0.055)
		_tri(dalles, _v3(BELVEDERE, 0.055), Vector3.UP, a, Vector3.UP, b, Vector3.UP)
	# Seuil du kiosque.
	var seuil := KIOSQUE + Vector2(sin(KIOSQUE_ENTREE), cos(KIOSQUE_ENTREE)) * 4.6
	var bas := KIOSQUE + Vector2(sin(KIOSQUE_ENTREE), cos(KIOSQUE_ENTREE)) * 8.9
	var marches := PackedVector2Array()
	for k in 6:
		marches.append(seuil.lerp(bas, k / 5.0))
	for k in 4:
		_bande(dalles, marches, -1.4 + 0.7 * k, -0.7 + 0.7 * k, 0.045, false)
	_objet(_fermer(dalles), "dalles_claires", Transform3D())
	_objet(_fermer(marbre), "marbre", Transform3D())
	_objet(_fermer(filet), "liseuse", Transform3D())


## Bande posée sur le sol entre les décalages `a` et `b`, avec ses deux joues. `ouvrir` : s'arrête aux carrefours.
func _bande(st: SurfaceTool, courbe: PackedVector2Array, a: float, b: float, y: float, ouvrir: bool) -> void:
	var n := courbe.size()
	var fins := PackedVector2Array()
	for i in n - 1:                               # deux fois plus de points que lisser() : bords bien ronds
		fins.append(courbe[i])
		fins.append((courbe[i] + courbe[i + 1]) * 0.5)
	fins.append(courbe[n - 1])
	n = fins.size()
	var avant: Array = []
	for i in n:
		var d := (fins[mini(i + 1, n - 1)] - fins[maxi(i - 1, 0)]).normalized()
		var cote := Vector2(-d.y, d.x)
		var pa := fins[i] + cote * a
		var pb := fins[i] + cote * b
		var milieu := (pa + pb) * 0.5
		if ouvrir and _ouvert(milieu):
			avant = []
			continue
		var ya := _sol(pa.x, pa.y)
		var yb := _sol(pb.x, pb.y)
		var rang := [_v3(pa, ya - 0.4), _v3(pa, ya + y), _v3(pb, yb + y), _v3(pb, yb - 0.4)]
		if not avant.is_empty():
			var dehors := _v3(cote) * signf(b - a)
			for q: Array in [[0, 1, -dehors], [1, 2, Vector3.UP], [2, 3, dehors]]:
				var u: int = q[0]
				var v: int = q[1]
				_tri(st, avant[u], q[2], avant[v], q[2], rang[u], q[2])
				_tri(st, avant[v], q[2], rang[v], q[2], rang[u], q[2])
		avant = rang


func _ouvert(p: Vector2) -> bool:
	if PlanLieux.distance_promenade(p) < PlanLieux.LARGEUR_PROMENADE * 0.5 + 0.3:
		return true
	for o: Array in OUVERTURES:
		if p.distance_to(o[0]) < o[1]:
			return true
	# Une bordure ne traverse jamais une autre allée.
	for c in _courbes:
		if _distance_courbe(p, c) < LARGEUR * 0.5 - 0.12:
			return true
	return false


static func _distance_courbe(p: Vector2, c: PackedVector2Array) -> float:
	var d := INF
	for i in c.size() - 1:
		d = minf(d, _ds(p, c[i], c[i + 1]))
	return d


func _distance_allees(p: Vector2) -> float:
	var d := INF
	for c in _courbes:
		d = minf(d, _distance_courbe(p, c))
	return d


## Vrai si l'on peut poser en p un décor d'emprise `marge` : ni chemin, ni eau, ni ponts, ni kiosque.
func _libre(p: Vector2, marge: float, rive := 0.4) -> bool:
	return p.distance_to(PlanLieux.centre("jardin")) < 35.6 - marge \
			and PlanLieux.distance_rive(p) > rive + marge \
			and _distance_allees(p) > LARGEUR * 0.5 + 0.35 + marge \
			and PlanLieux.distance_promenade(p) > 3.6 + marge \
			and p.distance_to(KIOSQUE) > 5.4 + marge \
			and p.distance_to(KIOSQUE + Vector2(sin(KIOSQUE_ENTREE), cos(KIOSQUE_ENTREE)) * 6.6) > 2.0 + marge \
			and _ds(p, PONT_A, PONT_B) > 2.3 + marge and _ds(p, PASSERELLE_A, PASSERELLE_B) > 2.0 + marge \
			and p.distance_to(BELVEDERE) > 2.7 + marge


# ---------------------------------------------------------------- ponts

## Hauteur du tablier à `x` du milieu (x le long du pont).
static func tablier(x: float, longueur: float, fleche: float) -> float:
	return fleche * (1.0 - pow(2.0 * x / longueur, 2.0)) + 0.06


## Pont arqué de a à b : voûte de marbre, garde-corps d'or ajourés, filet de lumière sous l'arc.
func _pont(a: Vector2, b: Vector2, largeur: float, fleche: float, grand: bool) -> void:
	var longueur := a.distance_to(b)
	var d := _v3((b - a).normalized())
	var base := Basis(d, Vector3.UP, d.cross(Vector3.UP))
	var t := Transform3D(base, _v3((a + b) * 0.5))
	var dalle := _outil()
	var marbre := _outil()
	var dore := _outil()
	var filet := _outil()
	var demi := longueur * 0.5
	var voute := demi - (1.5 if grand else 1.0)
	var z := largeur * 0.5
	var sommet := tablier(0.0, longueur, fleche) - (0.36 if grand else 0.26)
	var n := 32
	var haut := PackedVector2Array()
	var bas := PackedVector2Array()
	for i in n + 1:
		var x := -demi + longueur * i / n
		var y := tablier(x, longueur, fleche)
		haut.append(Vector2(x, y))
		var k := absf(x) / voute
		bas.append(Vector2(x, minf(y - 0.2, -1.3 + (sommet + 1.3) * sqrt(maxf(0.0, 1.0 - k * k)))))
	for i in n:
		var p := [haut[i], haut[i + 1]]
		var q := [bas[i], bas[i + 1]]
		var nd := Vector3(p[0].y - p[1].y, p[1].x - p[0].x, 0).normalized()
		Formes._quad(dalle, _xy(p[0], -z), _xy(p[1], -z), _xy(p[1], z), _xy(p[0], z), nd)
		Formes._quad(marbre, _xy(q[0], -z), _xy(q[1], -z), _xy(q[1], z), _xy(q[0], z), -nd)
		for s: float in [-1.0, 1.0]:
			Formes._quad(marbre, _xy(p[0], s * (z + 0.12)), _xy(p[1], s * (z + 0.12)), _xy(q[1], s * (z + 0.12)), _xy(q[0], s * (z + 0.12)), Vector3(0, 0, s))
			var l := Vector2(0, 0.07)
			Formes._quad(marbre, _xy(p[0] + l, s * z), _xy(p[1] + l, s * z), _xy(p[1] + l, s * (z + 0.12)), _xy(p[0] + l, s * (z + 0.12)), nd)
			Formes._quad(marbre, _xy(p[0] + l, s * (z + 0.12)), _xy(p[1] + l, s * (z + 0.12)), _xy(p[1], s * (z + 0.12)), _xy(p[0], s * (z + 0.12)), Vector3(0, 0, s))
	var garde := 1.0 if grand else 0.85
	for s: float in [-1.0, 1.0]:
		var zz := s * (z + 0.06)
		var main := PackedVector3Array()
		var pied := PackedVector3Array()
		var arc := PackedVector3Array()
		for i in n + 1:
			main.append(Vector3(haut[i].x, haut[i].y + garde, zz))
			pied.append(Vector3(haut[i].x, haut[i].y - 0.02, s * (z + 0.14)))
			if absf(bas[i].x) < voute and bas[i].y > -0.5:
				arc.append(Vector3(bas[i].x, bas[i].y + 0.07, s * (z + 0.14)))
		_tube(dore, main, 0.06, 8)
		_tube(dore, pied, 0.045, 6)
		_tube(filet, arc, 0.035, 4)
		var filant := PackedVector3Array()
		for p in main:
			filant.append(p - Vector3(0, garde - 0.10, s * 0.10))
		_tube(filet, filant, 0.018, 4)
		# Panneaux ajourés, penchés selon la pente.
		var nb := roundi(longueur / 1.05)
		for i in nb:
			var x0 := -demi + longueur * i / nb
			var x1 := -demi + longueur * (i + 1) / nb
			var y0 := tablier(x0, longueur, fleche)
			var y1 := tablier(x1, longueur, fleche)
			var b2 := base * Basis(Vector3(x1 - x0, y1 - y0, 0), Vector3(0, garde - 0.12, 0), Vector3.BACK)
			_lot(_filigrane(), "or", Transform3D(b2, t * Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 0.08, zz)))
			if i > 0:
				_lot(_cyl_unite, "or", _t(t * Vector3(x0, y0 + garde * 0.5, zz), Vector3(0.07, garde, 0.07)))
		# Garde-corps : on ne tombe pas à l'eau.
		var pas := 8 if grand else 4
		for i in pas:
			var p0 := Vector2(-demi + longueur * i / pas, 0)
			var p1 := Vector2(-demi + longueur * (i + 1) / pas, 0)
			p0.y = tablier(p0.x, longueur, fleche)
			p1.y = tablier(p1.x, longueur, fleche)
			var incline := base * Basis(Vector3.BACK, (p1 - p0).angle())
			_boite_solide(Vector3(p0.distance_to(p1) + 0.05, garde + 0.2, 0.16), Transform3D(incline, t * Vector3((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5 + garde * 0.5, zz)))
		# Piles des bouts, avec leurs lanternes.
		for e: float in [-1.0, 1.0]:
			var pile := t * Vector3(e * (demi + 0.05), 0, s * (z + 0.28))
			var h := 1.15 if grand else 0.85
			_bloc(Vector3(0.56, h + 0.4, 0.56), pile + Vector3(0, h * 0.5 - 0.2, 0), "marbre_dore", true, base)
			_bloc(Vector3(0.7, 0.09, 0.7), pile + Vector3(0, h + 0.02, 0), "or", false, base)
			_bloc(Vector3(0.7, 0.14, 0.7), pile + Vector3(0, 0.07, 0), "or", false, base)
			_lanterne_papillon(pile + Vector3(0, h + 0.05, 0), 1.15 if grand else 0.8, atan2(d.x, d.z))
		if grand:
			# Médaillon au papillon, au milieu du garde-corps, vu depuis l'étang.
			var centre := t * Vector3(0, tablier(0.0, longueur, fleche) + 0.42, s * (z + 0.24))
			var face := Basis(d * s, Vector3.UP, (d * s).cross(Vector3.UP))
			_lot(_anneau(0.62, 0.05), "or", Transform3D(face * Basis(Vector3.RIGHT, PI * 0.5), centre))
			_papillon(centre + face * Vector3(0, 0.02, 0.08), face, 1.75, 0.18, false)
	_objet(_fermer(dalle), "dalles_claires", t)
	_objet(_fermer(marbre), "marbre_dore", t)
	_objet(_fermer(dore), "or", t)
	_objet(_fermer(filet), "liseuse", t)
	# Tablier solide, en tronçons inclinés.
	var troncons := 16 if grand else 10
	for i in troncons:
		var p0 := Vector2(-demi + longueur * i / troncons, 0)
		var p1 := Vector2(-demi + longueur * (i + 1) / troncons, 0)
		p0.y = tablier(p0.x, longueur, fleche)
		p1.y = tablier(p1.x, longueur, fleche)
		var angle := (p1 - p0).angle()
		var m := (p0 + p1) * 0.5 - Vector2(-sin(angle), cos(angle)) * 0.2
		_boite_solide(Vector3(p0.distance_to(p1) + 0.06, 0.4, largeur + 0.2), Transform3D(base * Basis(Vector3.BACK, angle), t * Vector3(m.x, m.y, 0)))


static func _xy(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## Panneau de garde-corps ajouré, 1 m × 1 m (x centré, y de 0 à 1) : cercle, volutes et cœur, en rubans plats.
func _filigrane() -> Mesh:
	if _meshes.has("filigrane"):
		return _meshes["filigrane"]
	var st := _outil()
	_trait_rond(st, Vector2(0, 0.5), 0.27, 0.0, TAU, 14)
	_trait_rond(st, Vector2(0, 0.5), 0.11, 0.0, TAU, 8)
	for x: float in [-1.0, 1.0]:
		for y: float in [0.0, 1.0]:
			var coin := Vector2(x * 0.5, y)
			var vers := (Vector2(0, 0.5) - coin).angle()
			_trait_rond(st, coin, 0.36, vers - 0.8, vers + 0.8, 6)
			_trait_rond(st, Vector2(x * 0.34, 0.5 + (y - 0.5) * 0.52), 0.10, 0.0, TAU, 7)
	_meshes["filigrane"] = _fermer(st)
	return _meshes["filigrane"]


func _trait_rond(st: SurfaceTool, c: Vector2, r: float, a0: float, a1: float, n: int, demi := 0.020) -> void:
	for i in n:
		var u := Vector2.from_angle(lerpf(a0, a1, float(i) / n))
		var v := Vector2.from_angle(lerpf(a0, a1, float(i + 1) / n))
		for f: float in [-1.0, 1.0]:
			Formes._quad(st, _xy(c + u * (r - demi), f * 0.012), _xy(c + v * (r - demi), f * 0.012),
					_xy(c + v * (r + demi), f * 0.012), _xy(c + u * (r + demi), f * 0.012), Vector3(0, 0, f))


# ---------------------------------------------------------------- kiosque

func _kiosque_du_jardin() -> void:
	var pied := _v3(KIOSQUE, TALUS_H)
	_kiosque(pied, 4.0, KIOSQUE_ENTREE)
	for i in range(get_child_count() - 1, -1, -1):
		if get_child(i) is OmniLight3D:
			_lueur_kiosque = get_child(i)
			break
	# Rampe invisible devant l'entrée : on monte les trois marches sans sauter.
	var b := _ry(KIOSQUE_ENTREE)
	var dehors := 5.95
	var dedans := 4.35
	var angle := atan2(0.45, dehors - dedans)
	_boite_solide(Vector3(2.6, 0.3, Vector2(dehors - dedans, 0.45).length()), Transform3D(b * Basis(Vector3.RIGHT, angle),
			pied + b * Vector3(0, 0.225 - 0.15 * cos(angle), (dehors + dedans) * 0.5 - 0.15 * sin(angle))))
	for s: float in [-1.0, 1.0]:
		_lanterne_papillon(pied + b * Vector3(s * 2.1, 0, 6.3), 1.0, KIOSQUE_ENTREE)


# ---------------------------------------------------------------- arches

## Contour de l'arche (plan x, y), décalé de `retrait` vers l'intérieur.
static func _contour(retrait: float, n := 26) -> PackedVector2Array:
	var r := ARCHE_DEMI - retrait
	var c := PackedVector2Array([Vector2(-r, 0.5), Vector2(-r, 1.5)])
	for i in n + 1:
		var a := PI - PI * i / n
		# Très légère pointe au sommet.
		c.append(Vector2(cos(a) * r, ARCHE_NAISSANCE + sin(a) * r * (1.0 + 0.06 * pow(sin(a), 6.0))))
	c.append(Vector2(r, 1.5))
	c.append(Vector2(r, 0.5))
	return c


static func _en_3d(c: PackedVector2Array, z: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for q in c:
		p.append(Vector3(q.x, q.y, z))
	return p


func _les_arches() -> void:
	var zf := ARCHE_PROFONDEUR * 0.5
	# La structure d'or, la même pour toutes.
	var st := _outil()
	var dehors := _contour(0.0)
	var dedans := _contour(0.34)
	for s: float in [-1.0, 1.0]:
		_tube(st, _en_3d(dehors, s * zf), 0.085, 7)
		_tube(st, _en_3d(dedans, s * zf), 0.05, 6)
		for i in dehors.size() - 1:
			_tube(st, PackedVector3Array([_xy(dehors[i], s * zf), _xy(dedans[i + 1], s * zf)]), 0.022, 4)
			_tube(st, PackedVector3Array([_xy(dedans[i], s * zf), _xy(dehors[i + 1], s * zf)]), 0.022, 4)
	for i in range(0, dehors.size(), 3):
		_tube(st, PackedVector3Array([_xy(dehors[i], -zf), _xy(dehors[i], zf)]), 0.04, 5, Vector3.UP if absf(dehors[i].x) > 1.0 else Vector3.RIGHT)
	var structure := _fermer(st)
	# Le filet de lumière.
	st = _outil()
	for s: float in [-1.0, 1.0]:
		_tube(st, _en_3d(_contour(0.17), s * zf), 0.032, 4)
	var filet := _fermer(st)
	var cristaux := _maillage_cristaux()
	var medaillon := _maillage_papillon()

	for i in ARCHES.size():
		var p: Vector2 = ARCHES[i][0]
		var dir := (ARCHES[i][1] as Vector2).normalized()
		var base := _ry(atan2(dir.x, dir.y))
		var pied := _v3(p, _sol(p.x, p.y))
		var t := Transform3D(base, pied)
		_lot(structure, "or", t)
		for s: float in [-1.0, 1.0]:
			var socle := t * Vector3(s * (ARCHE_DEMI - 0.12), 0, 0)
			_bloc(Vector3(0.62, 0.9, 1.75), socle + Vector3(0, 0.25, 0), "marbre", true, base)
			_bloc(Vector3(0.74, 0.1, 1.87), socle + Vector3(0, 0.70, 0), "or", false, base)
			_bloc(Vector3(0.74, 0.16, 1.87), socle + Vector3(0, 0.08, 0), "marbre_dore", false, base)
			_boite_solide(Vector3(0.45, 2.4, 1.5), Transform3D(base, socle + Vector3(0, 1.8, 0)))
		var mat_filet := (_m["liseuse"] as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat_filet.emission_energy_multiplier = 1.3
		var f := _objet(filet, "liseuse", t)
		f.material_override = mat_filet
		f.visibility_range_end = 150.0
		var mat_cristal := (_m["cristal"] as StandardMaterial3D).duplicate() as StandardMaterial3D
		var c := _objet(cristaux, "cristal", t * Transform3D(Basis(), Vector3(0, 4.55, 0)))
		c.material_override = mat_cristal
		c.visibility_range_end = 90.0
		for o: GeometryInstance3D in [f, c]:
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var medaille := _objet(medaillon, "aile_or", t * Transform3D(Basis(), Vector3(0, 5.15, 0)))
		medaille.visibility_range_end = 150.0
		_arches.append({"pos": pied, "dir": dir, "filet": mat_filet, "cristal": mat_cristal, "pendule": c, "base": base, "medaille": medaille,
				"angle": 0.0, "vitesse": 0.0, "allumee": false, "repos": 0.0})
		_lanterne_suspendue(t * Vector3(0, 4.6, 0.25), 0.55, 0.62)
		_lanterne_suspendue(t * Vector3(-1.75, 4.2, -0.35), 0.35, 0.4)
		# Glycines : épaisses sur le dessus, plus légères le long d'un montant.
		for s: float in [-1.0, 1.0]:
			var ligne := PackedVector3Array()
			for k in range(3, 28, 4):
				ligne.append(t * Vector3(dehors[k].x * 1.05, dehors[k].y + 0.12, s * (zf + 0.1)))
			_guirlande(ligne, 3.4, 0.95)
			var montant := PackedVector3Array()
			for y: float in [0.7, 1.6, 2.6]:
				montant.append(t * Vector3(s * (ARCHE_DEMI + 0.2), y, s * zf))
			_guirlande(montant, 2.2, 0.55)
		for k in range(2, 29, 2):
			var q := t * Vector3(dehors[k].x * 1.07, dehors[k].y + 0.15, _hasard.randf_range(-0.6, 0.6))
			_feuillage(q, _hasard.randf_range(0.7, 1.05), base * Vector3(dehors[k].x, 1.5, 0), 0.0 if k % 4 == 0 else 1.0)
		for s: float in [-1.0, 1.0]:
			for k: float in [0.9 if (i % 2 == 0) == (s > 0.0) else -0.9]:
				var h := t * Vector3(s * (ARCHE_DEMI + 0.85), 0, k)
				if _libre(Vector2(h.x, h.z), 0.0):
					_hortensia(h, _hasard.randf_range(0.85, 1.15))


## Cristaux suspendus (pivot en haut) : longues pointes à six faces, perles et fils.
func _maillage_cristaux() -> ArrayMesh:
	var st := _outil()
	for q: Array in [[-1.35, -0.55, 0.45, 0.62], [-0.72, -0.12, -0.3, 0.8], [0.78, -0.12, 0.35, 0.7], [1.4, -0.62, -0.4, 0.85], [1.05, -0.35, -0.1, 0.45]]:
		var haut := Vector3(q[0], q[1], q[2])
		var l: float = q[3]
		var fil := 0.35
		_tube(st, PackedVector3Array([haut, haut - Vector3(0, fil, 0)]), 0.008, 3)
		_pointe(st, haut - Vector3(0, fil + 0.05, 0), 0.05, 0.05, 0.05)
		_pointe(st, haut - Vector3(0, fil + 0.1 + l * 0.22, 0), l * 0.17, l * 0.22, l * 0.78)
	return _fermer(st)


## Double pyramide à six faces, centrée sur sa plus grande largeur.
static func _pointe(st: SurfaceTool, c: Vector3, r: float, haut: float, bas: float) -> void:
	for k in 6:
		var a := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0))
		var b := Vector3(cos(TAU * (k + 1) / 6.0), 0, sin(TAU * (k + 1) / 6.0))
		var m := (a + b).normalized()
		var nh := (m * haut + Vector3.UP * r).normalized()
		var nb := (m * bas - Vector3.UP * r).normalized()
		_tri(st, c + a * r, nh, c + b * r, nh, c + Vector3(0, haut, 0), nh)
		_tri(st, c + a * r, nb, c + b * r, nb, c - Vector3(0, bas, 0), nb)


## Papillon d'une seule pièce (quatre quads : deux ailes sur chaque face de l'arche).
func _maillage_papillon() -> ArrayMesh:
	var st := _outil()
	for f: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var b := _ry(0.0 if f > 0.0 else PI) * Basis(Vector3.UP, -s * 0.3) * Basis.from_scale(Vector3(s * 0.85, 1.0, 1.0))
			var o := Vector3(0, 0, f * 0.78)
			var coins := [[Vector3(0, 0.5, 0), Vector2(0, 0)], [Vector3(1, 0.5, 0), Vector2(1, 0)], [Vector3(1, -0.5, 0), Vector2(1, 1)], [Vector3(0, -0.5, 0), Vector2(0, 1)]]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3(0, 0, f))
				st.set_uv(coins[k][1])
				st.add_vertex(o + b * (coins[k][0] as Vector3))
	return st.commit()


# ---------------------------------------------------------------- cascades et rives

## L'eau sourd du talus, glisse sur une lèvre de pierre et tombe dans l'étang entre les rochers.
func _cascades() -> void:
	var chute := _outil()
	var source := _outil()
	var ecume := _outil()
	for c: Array in CASCADES:
		var angle: float = c[0]
		var largeur: float = c[2]
		var h: float = c[3]
		var bord := point_rive(angle, -1.45)
		# La cascade regarde l'étang, un peu tournée vers le belvédère.
		var dehors := (PlanLieux.ETANG - bord).normalized().rotated(-float(c[1]))
		var face := _ry(atan2(dehors.x, dehors.y))
		var t := Transform3D(face, _v3(bord))
		var l := largeur * 0.5
		# Profil : à plat, arrondi sur la lèvre, puis presque vertical jusqu'à l'eau.
		var profil := PackedVector2Array([Vector2(-1.9, h - 0.02), Vector2(-0.2, h), Vector2(0.1, h - 0.05), Vector2(0.3, h - 0.22)])
		for k in 5:
			var y := lerpf(h - 0.22, PlanLieux.EAU - 0.05, (k + 1) / 5.0)
			profil.append(Vector2(0.3 + 0.16 * sqrt((k + 1) / 5.0), y))
		for k in profil.size() - 1:
			var a := profil[k]
			var b := profil[k + 1]
			var st := source if k == 0 else chute
			var v0 := clampf((h - a.y) / (h - PlanLieux.EAU), 0.0, 1.0)
			var v1 := clampf((h - b.y) / (h - PlanLieux.EAU), 0.0, 1.0)
			var nn := t.basis * Vector3(0, b.x - a.x, a.y - b.y).normalized()
			for e in 8:
				var x0 := -l + largeur * e / 8.0
				var x1 := -l + largeur * (e + 1) / 8.0
				var gros := func(x: float) -> float: return 0.07 * sin(x * 5.0 + angle * 9.0)
				var q := [[Vector3(x0, a.y, a.x + gros.call(x0)), Vector2(e / 8.0, v0)], [Vector3(x1, a.y, a.x + gros.call(x1)), Vector2((e + 1) / 8.0, v0)],
						[Vector3(x1, b.y, b.x + gros.call(x1)), Vector2((e + 1) / 8.0, v1)], [Vector3(x0, b.y, b.x + gros.call(x0)), Vector2(e / 8.0, v1)]]
				for k2 in [0, 1, 2, 0, 2, 3]:
					st.set_normal(nn)
					st.set_uv(q[k2][1])
					st.add_vertex(t * (q[k2][0] as Vector3))
		# Mur de roche derrière le rideau d'eau, et lèvre.
		_bloc(Vector3(largeur + 0.5, 1.7, 0.7), t * Vector3(0, h - 0.95, -0.42), "pierre_moussue", false, face)
		_bloc(Vector3(largeur + 0.3, 0.16, 0.5), t * Vector3(0, h - 0.12, -0.12), "pierre_moussue", false, face)
		# Épaulements de rochers.
		for s: float in [-1.0, 1.0]:
			# (les rochers du kit sont une fois et demie plus larges que hauts : rester à l'écart du rideau d'eau)
			_rocher(t * Vector3(s * (l + 1.0), -0.6, -0.1), 1.5 + _hasard.randf_range(0.0, 0.2))
			_rocher(t * Vector3(s * (l + 0.75), h - 0.62, -0.55), 0.95 + _hasard.randf_range(0.0, 0.15), false)
			_rocher(t * Vector3(s * (l + 2.0), -0.5, -0.3), 1.2 + _hasard.randf_range(0.0, 0.2), false)
			_rocher(t * Vector3(s * (l + 0.85), -0.55, 0.95), 0.6 + _hasard.randf_range(0.0, 0.2), false)
			var pf := t * Vector3(s * (l + 1.15), 0, -1.2)
			_nature("fougere", Vector3(pf.x, _sol(pf.x, pf.z) - 0.05, pf.z), 0.85, _hasard.randf() * TAU, 110.0)
			_hortensia(Vector3(pf.x, _sol(pf.x, pf.z), pf.z) + t.basis * Vector3(s * 0.9, 0, -0.1), 0.95)
		var centre := t * Vector3(0, PlanLieux.EAU + 0.03, 0.75)
		for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
			ecume.set_normal(Vector3.UP)
			ecume.set_uv(Vector2(q[0], q[1]) * 0.5 + Vector2(0.5, 0.5))
			ecume.add_vertex(centre + t.basis * Vector3(q[0] * (l + 0.8), 0, q[1] * 1.7))
	_objet(chute.commit(), "cascade", Transform3D()).name = "Cascades"
	_objet(source.commit(), "eau_lac", Transform3D()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lieux/jardin_ecume.gdshader")
	_m["ecume"] = mat
	_objet(ecume.commit(), "ecume", Transform3D()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pres_cascade(p: Vector2, rayon: float) -> bool:
	for c: Array in CASCADES:
		if p.distance_to(point_rive(c[0], -1.3)) < rayon:
			return true
	return false


## Rochers à fleur d'eau, nénuphars.
func _rives() -> void:
	var n := 34
	for i in n:
		var a := TAU * (i + _hasard.randf_range(-0.3, 0.3)) / n
		var p := point_rive(a, _hasard.randf_range(-1.5, -0.7))
		if PlanLieux.distance_rive(p) < -1.7 or _pres_cascade(p, 3.0) or _ds(p, PONT_A, PONT_B) < 2.6:
			continue
		_rocher(_v3(p, -0.45), _hasard.randf_range(0.45, 1.05), false)
		if i % 4 == 0:
			_rocher(_v3(point_rive(a + 0.06, -0.3), -0.2), _hasard.randf_range(0.7, 1.0))
	# Berges du ruisseau.
	for i in 2:
		var u: Vector2 = PlanLieux.RUISSEAU[i]
		var v: Vector2 = PlanLieux.RUISSEAU[i + 1]
		var cote := (v - u).normalized().orthogonal()
		for k in 9:
			for s: float in [-1.0, 1.0]:
				var p := u.lerp(v, (k + _hasard.randf()) / 9.0) + cote * s * _hasard.randf_range(1.7, 2.6)
				if PlanLieux.distance_rive(p) > -1.7 and p.y < -72.5 and _ds(p, PASSERELLE_A, PASSERELLE_B) > 2.2:
					_rocher(_v3(p, -0.45), _hasard.randf_range(0.4, 0.85), false)
	# Feuilles de nénuphar autour des lotus, et quelques îlots de feuilles seules.
	for l: Array in LOTUS:
		_feuilles(l[0], 4, 1.15)
	for p: Vector2 in [Vector2(137.0, -107.2), Vector2(152.6, -84.8)]:      # laisser de l'eau libre pour les reflets
		_feuilles(p, 5, 1.3)


## Feuilles rondes fendues, à plat sur l'eau.
func _feuilles(p: Vector2, nombre: int, rayon: float) -> void:
	if not _meshes.has("feuille_nenuphar"):
		var st := _outil()
		for k in 16:
			var a := lerpf(0.22, TAU - 0.22, k / 16.0)
			var b := lerpf(0.22, TAU - 0.22, (k + 1) / 16.0)
			var u := Vector3(cos(a), 0, sin(a)) * 0.5
			var v := Vector3(cos(b), 0, sin(b)) * 0.5
			_tri(st, Vector3.ZERO, Vector3.UP, u, (Vector3.UP - u * 0.5).normalized(), v, (Vector3.UP - v * 0.5).normalized())
			_tri(st, u, -u, v, -v, v * 1.04 + Vector3(0, 0.045, 0), -v)
			_tri(st, u, -u, u * 1.04 + Vector3(0, 0.045, 0), -u, v * 1.04 + Vector3(0, 0.045, 0), -v)
		_meshes["feuille_nenuphar"] = _fermer(st)
	for i in nombre:
		var a := TAU * (i + _hasard.randf() * 0.5) / nombre
		var t := _hasard.randf_range(0.75, 1.3)
		var q := p + Vector2.from_angle(a) * rayon * _hasard.randf_range(0.55, 1.0)
		if PlanLieux.distance_rive(q) < -1.8:
			_lot_detail(_meshes["feuille_nenuphar"], "nenuphar", _t(_v3(q, PlanLieux.EAU + 0.015 + 0.006 * i), Vector3(t, 1, t), _ry(_hasard.randf() * TAU)))


# ---------------------------------------------------------------- lanternes, plantations, arbres

func _lanternes() -> void:
	# Petites lanternes au ras des bordures, d'un côté puis de l'autre.
	for n in 4:
		var c := _courbes[n]
		var fait := 2.0
		var cote := 1.0
		for i in range(1, c.size() - 1):
			fait += c[i].distance_to(c[i - 1])
			if fait < 4.6:
				continue
			var d := (c[i + 1] - c[i - 1]).normalized()
			var p := c[i] + Vector2(-d.y, d.x) * cote * (LARGEUR * 0.5 + 0.55)
			if _libre(p, -0.1) and not _pres_arche(p, 1.6):
				_lanterne_papillon(_v3(p, _sol(p.x, p.y)), 0.78, atan2(d.x, d.y))
				fait = 0.0
				cote = -cote
	# Grandes lanternes sur piédestal, aux carrefours et au belvédère.
	for q: Array in [[Vector2(120.4, -97.2), 0.2], [Vector2(130.0, -95.5), 0.1], [Vector2(135.8, -95.0), 0.1], [Vector2(164.7, -105.6), 0.35],
			[Vector2(158.3, -101.2), 0.2], [Vector2(170.1, -113.8), 0.75], [Vector2(165.2, -118.2), 0.75], [Vector2(133.6, -115.2), 0.4], [Vector2(118.4, -110.4), 0.6]]:
		var p := _v3(q[0], _sol(q[0].x, q[0].y))
		var b := _ry(q[1])
		_bloc(Vector3(0.62, 0.8, 0.62), p + Vector3(0, 0.3, 0), "marbre_dore", true, b)
		_bloc(Vector3(0.74, 0.08, 0.74), p + Vector3(0, 0.70, 0), "or", false, b)
		_lanterne_papillon(p + Vector3(0, 0.74, 0), 1.35, q[1])
	# Vraies lumières : avec celle du kiosque et celle des arches, 11 en tout.
	var pm := (PONT_A + PONT_B) * 0.5
	for q: Array in [[_v3(pm, 3.4), 1.8, 10.0], [_v3(PONT_A, 2.2), 1.4, 8.0], [Vector3(166, 2.4, -113.5), 1.6, 9.0], [Vector3(124.5, 3.6, -94.0), 1.8, 10.0],
			[Vector3(141.5, 3.6, -89.0), 1.8, 10.0], [Vector3(161.0, 3.6, -91.5), 1.8, 10.0], [Vector3(126.5, 3.6, -113.5), 1.6, 10.0],
			[Vector3(143.5, 1.6, -114.5), 1.5, 9.0], [Vector3(151.5, 1.2, -84.0), 1.2, 7.0]]:
		_lueur(q[0], OR_CHAUD, q[1], q[2])


func _pres_arche(p: Vector2, rayon: float) -> bool:
	for a: Array in ARCHES:
		var d := (a[1] as Vector2).normalized().orthogonal() * ARCHE_DEMI
		if p.distance_to(a[0] + d) < rayon or p.distance_to(a[0] - d) < rayon:
			return true
	return false


## Plates-bandes des deux côtés des allées : tapis de fleurs mauves, hortensias, fougères, buissons.
func _plantations() -> void:
	for n in 4:
		var c := _courbes[n]
		var rang := n
		var fait := 0.0
		for i in range(1, c.size() - 1):
			fait += c[i].distance_to(c[i - 1])
			var d := (c[i + 1] - c[i - 1]).normalized()
			for s: float in [-1.0, 1.0]:
				var cote := Vector2(-d.y, d.x) * s
				for k in 3:
					var p := c[i] + cote * (LARGEUR * 0.5 + 0.55 + 0.45 * k + _hasard.randf_range(-0.1, 0.1)) + d * _hasard.randf_range(-0.7, 0.7)
					if _libre(p, -0.1, -0.7):
						var y := _sol(p.x, p.y)
						var t := _hasard.randf_range(0.5, 0.8)
						_feuillage(_v3(p, y + t * 0.28), t, Vector3(_hasard.randf_range(-0.6, 0.6), 1, _hasard.randf_range(-0.6, 0.6)), 0.0 if _hasard.randf() < 0.3 else 1.0)
			if fait < 2.9:
				continue
			fait = 0.0
			rang += 1
			var cote2 := Vector2(-d.y, d.x) * (1.0 if rang % 2 == 0 else -1.0)
			var h := c[i] + cote2 * (LARGEUR * 0.5 + 1.25)
			if _libre(h, 0.15, 0.0):
				_hortensia(_v3(h, _sol(h.x, h.y)), _hasard.randf_range(1.0, 1.45))
			var g := c[i] + cote2 * (LARGEUR * 0.5 + 2.5)
			if _libre(g, 0.4, 0.1):
				if rang % 3 != 2:
					_nature("fougere", _v3(g, _sol(g.x, g.y) - 0.03), _hasard.randf_range(0.6, 0.85), _hasard.randf() * TAU, 110.0)
				else:
					_hortensia(_v3(g, _sol(g.x, g.y)), _hasard.randf_range(1.1, 1.6))
	# Bord de l'étang : touffes fleuries et fougères qui débordent sur les pierres.
	for i in 90:
		var a := TAU * (i + _hasard.randf()) / 90.0
		var p := point_rive(a, _hasard.randf_range(-0.8, 0.5))
		if _ds(p, PONT_A, PONT_B) < 2.3 or PlanLieux.distance_rive(p) < -0.9 or _pres_cascade(p, 1.7):
			continue
		var t := _hasard.randf_range(0.5, 0.9)
		_feuillage(_v3(p, maxf(_sol(p.x, p.y), -0.4) + t * 0.25), t, Vector3(cos(a) * -0.5, 1, sin(a) * -0.5), 0.0 if i % 3 == 0 else 1.0)
		if i % 9 == 4 and _libre(p, 0.0, -0.7):
			_nature("fougere", _v3(p, _sol(p.x, p.y) - 0.03), _hasard.randf_range(0.5, 0.8), _hasard.randf() * TAU, 110.0)
	# Pelouses : nappes de fleurs basses, par taches (deux triangles par touffe).
	for i in 46:
		var foyer := PlanLieux.centre("jardin") + Vector2.from_angle(_hasard.randf() * TAU) * 34.0 * sqrt(_hasard.randf())
		for k in 11:
			var p := foyer + Vector2.from_angle(_hasard.randf() * TAU) * 2.2 * sqrt(_hasard.randf())
			if _libre(p, 0.1, -0.3):
				var t := _hasard.randf_range(0.4, 0.75)
				_feuillage(_v3(p, _sol(p.x, p.y) + t * 0.22), t, Vector3(0, 1, 0), 0.0 if k % 4 == 0 else 1.0)
	# Le petit talus de la source.
	for k in 4:
		var p := SOURCE + Vector2.from_angle(PI * 0.5 + PI * (k + 0.5) / 4.0) * 1.6
		if k % 2 == 0:
			_hortensia(_v3(p, _sol(p.x, p.y)), 1.25)
		else:
			_nature("fougere", _v3(p, _sol(p.x, p.y) - 0.03), 0.8, _hasard.randf() * TAU, 110.0)
	# L'îlot entre le belvédère et la rive est.
	_hortensia(Vector3(160.5, 0, -107.9), 1.1)
	_hortensia(Vector3(161.0, 0, -110.0), 1.3)
	for i in 8:
		_feuillage(Vector3(160.7 + _hasard.randf_range(-0.7, 0.7), 0.15, -109.2 + _hasard.randf_range(-2.2, 2.0)), 0.6, Vector3.UP, 1.0 if i % 3 else 0.0)
	# Massifs d'où s'envolent des papillons.
	for p: Vector2 in [Vector2(125.6, -97.6), Vector2(136.6, -88.6), Vector2(164.9, -100.2), Vector2(153.6, -123.4), Vector2(129.6, -119.4), Vector2(119.8, -112.6)]:
		var y := _sol(p.x, p.y)
		for k in 3:
			var q := p + Vector2.from_angle(TAU * k / 3.0 + p.x) * 0.75
			if _libre(q, 0.2, 0.2):
				_hortensia(_v3(q, _sol(q.x, q.y)), 1.35)
		_massifs.append({"pos": _v3(p, y + 1.0), "repos": 0.0})


func _arbres() -> void:
	var c := PlanLieux.centre("jardin")
	var cathedrale := Vector2(0, -60)
	# Couronne d'arbres : sombres derrière, en fleurs devant ; on garde la vue sur la cathédrale et sur le lac.
	for i in 44:
		var dehors := i % 2 == 0
		var a := TAU * (i + _hasard.randf_range(-0.25, 0.25)) / 44.0
		var p := c + Vector2.from_angle(a) * (_hasard.randf_range(31.5, 33.2) if dehors else _hasard.randf_range(25.5, 28.5))
		if not _libre(p, 1.5, 2.0) or _ds(p, Vector2(166, -115), cathedrale) < 5.0 or _ds(p, Vector2(166, -115), KIOSQUE) < 6.5 or _ds(p, Vector2(154, -70), Vector2(150, -90)) < 6.0 \
				or p.distance_to(BELVEDERE) < 5.2 or _distance_allees(p) < 4.0:
			continue
		var pied := _v3(p, _sol(p.x, p.y))
		if dehors:
			_arbre_kit(["arbre_1"], pied, _hasard.randf_range(8.5, 11.5), Color("4c6b34") if i % 4 == 0 else Color("5d7a38"))
		else:
			_arbre_kit(["arbre_5"], pied, _hasard.randf_range(5.0, 6.8), Color("d98be0") if i % 4 == 1 else Color("f0a3cf"))
	_chene(Vector3(153.8, _sol(153.8, -130.0), -130.0), 1.15)
	_cerisier(Vector3(133.2, _sol(133.2, -125.4), -125.4), 1.0)
	_arbre_kit(["arbre_5"], Vector3(146.0, 0, -77.6), 7.0, Color("f0a3cf"))
	_arbre_kit(["arbre_5"], Vector3(127.0, 0, -86.4), 7.0, Color("d98be0"))
	# Guirlandes de petites lumières d'arbre en arbre, au fond.
	for q: Array in [[Vector3(133.2, 5.4, -125.4), Vector3(124.0, 5.0, -120.0)], [Vector3(127.0, 5.2, -86.4), Vector3(137.0, 5.0, -80.0)],
			[Vector3(137.0, 5.0, -80.0), Vector3(146.0, 5.2, -77.6)], [Vector3(153.8, 5.8, -130.0), Vector3(160.6, 5.2, -122.4)]]:
		for k in 15:
			var u := (k + 0.5) / 15.0
			var p: Vector3 = (q[0] as Vector3).lerp(q[1], u) - Vector3(0, sin(u * PI) * 1.2, 0)
			_lot_detail(_boite_unite, "flamme", _t(p, Vector3.ONE * 0.11, Basis.from_euler(Vector3(0.8, k, 0.6))))


## Rond-point d'observation, avec banc et treille basse de glycine.
func _belvedere() -> void:
	var vers := (Vector2(140, -106) - BELVEDERE).normalized()
	var b := _ry(atan2(vers.x, vers.y))
	var t := Transform3D(b, _v3(BELVEDERE))
	# Banc de marbre courbe aux pieds d'or.
	for k: float in [-1.0, 0.0, 1.0]:
		var bb := b * _ry(-k * 0.45)
		var pb := t * Vector3(k * 0.98, 0.05, -1.75 + absf(k) * 0.22)
		_bloc(Vector3(1.04, 0.12, 0.5), pb + Vector3(0, 0.46, 0), "marbre", true, bb)
		_bloc(Vector3(0.14, 0.4, 0.4), pb + Vector3(0, 0.2, 0), "or", false, bb)
	# Une treille en demi-cercle derrière le banc, grappes au-dessus de la tête.
	var ligne := PackedVector3Array()
	for k in 7:
		var a := lerpf(-1.25, 1.25, k / 6.0)
		var p := t * Vector3(sin(a) * 2.75, 0, -cos(a) * 2.75)
		ligne.append(p + Vector3(0, 3.5, 0))
		if k % 2 == 0:
			_colonne(0.14, 3.5, p + Vector3(0, 1.75, 0), "or", true)
			_boule(Vector3.ONE * 0.26, p + Vector3(0, 3.62, 0), "or")
	for k in 6:
		_segment(ligne[k], ligne[k + 1], 0.09, "or")
	_guirlande(ligne, 4.0, 1.0)
	_papillon(ligne[3] + Vector3(0, 0.65, 0) + b * Vector3(0, 0, 0.1), b, 1.5, 0.3, false)


# ---------------------------------------------------------------- lotus vivants, reflets, vie

func _maillage_lotus() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [pétales, longueur, levée de la pointe, demi-largeur, rang]
	for r: Array in [[10, 0.56, 0.10, 0.115, 0.0], [9, 0.47, 0.24, 0.11, 0.4], [7, 0.34, 0.34, 0.095, 0.75], [5, 0.20, 0.36, 0.07, 1.0]]:
		for i in r[0]:
			var a: float = TAU * (i + 0.5 * r[4]) / r[0]
			var d := Vector3(cos(a), 0, sin(a))
			var t := Vector3(-d.z, 0, d.x)
			# Cinq points par bord : étroit à la base, large au milieu, pointu au bout, creusé en cuillère.
			var bords := []
			for k in 5:
				var u := k / 4.0
				var l: float = r[3] * (0.25 + 0.9 * sin(minf(u * 1.35, 1.0) * PI * 0.5)) * (1.0 - smoothstep(0.55, 1.0, u))
				var axe: Vector3 = d * r[1] * u + Vector3(0, 0.02 + r[2] * u * u, 0)
				bords.append([axe - t * l + Vector3(0, l * 0.35, 0), axe, axe + t * l + Vector3(0, l * 0.35, 0), u])
			for k in 4:
				for m in 2:
					for q: Array in [[k, m], [k + 1, m], [k, m + 1], [k, m + 1], [k + 1, m], [k + 1, m + 1]]:
						st.set_uv(Vector2(q[1] * 0.5, bords[q[0]][3]))
						st.set_uv2(Vector2(a, r[4]))
						st.add_vertex(bords[q[0]][q[1]])
	st.generate_normals()
	st.index()
	return st.commit()


func _lotus_vivants() -> void:
	_lotus_multi = MultiMesh.new()
	_lotus_multi.transform_format = MultiMesh.TRANSFORM_3D
	_lotus_multi.use_custom_data = true
	_lotus_multi.mesh = _maillage_lotus()
	_lotus_multi.instance_count = LOTUS.size()
	var liste := []
	for i in LOTUS.size():
		var t := _t(_v3(LOTUS[i][0], PlanLieux.EAU + 0.05), Vector3.ONE * float(LOTUS[i][1]) * 1.15, _ry(_hasard.randf() * TAU))
		liste.append(t)
		_lotus_multi.set_instance_transform(i, t)
		_lotus_multi.set_instance_custom_data(i, Color(0.25, 0, 0, 0))
		_ouverture.append(0.25)
		_elan.append(0.0)
		_eveil.append(0.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lieux/jardin_lotus.gdshader")
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Lotus"
	mmi.multimesh = _lotus_multi
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 120.0
	if garder_lots:
		var rose: Array[Color] = []
		rose.resize(liste.size())
		rose.fill(Color(1.5, 0.75, 1.1))
		mmi.set_meta("lots", [liste, rose])
	add_child(mmi)


## Traînées de lumière sur l'eau sous les lanternes, les ponts, le kiosque et les arches.
func _reflets() -> void:
	var lampes := []      # [x, z, hauteur au-dessus de l'eau, largeur, rose]
	for k in 8:
		var a := KIOSQUE_ENTREE + TAU * k / 8.0
		lampes.append([KIOSQUE.x + sin(a) * 4.0, KIOSQUE.y + cos(a) * 4.0, 4.6, 1.1, 0.0 if k % 2 == 0 else 0.6])
	for u: float in [0.0, 0.2, 0.35, 0.5, 0.65, 0.8, 1.0]:
		var p := PONT_A.lerp(PONT_B, u)
		lampes.append([p.x, p.y, 1.7 if u > 0.1 and u < 0.9 else 2.2, 1.6 if u == 0.5 else 0.9, 0.0])
	for a: Array in ARCHES:
		lampes.append([a[0].x, a[0].y, 4.2, 2.2, 0.35])
	for c: Array in CASCADES:
		var p := point_rive(c[0], -0.8)
		lampes.append([p.x, p.y, 1.0, 1.5, 0.7])
	for i in 16:
		var p := point_rive(TAU * (i + 0.3) / 16.0, 1.2)
		lampes.append([p.x, p.y, 1.1, 0.6, 0.0 if i % 3 else 0.8])
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	multi.mesh = q
	multi.instance_count = lampes.size()
	for i in lampes.size():
		var l: Array = lampes[i]
		multi.set_instance_transform(i, Transform3D(Basis(), Vector3(l[0], PlanLieux.EAU + 0.012, l[1])))
		multi.set_instance_custom_data(i, Color(l[2] / 10.0, l[3] / 4.0, l[4], _hasard.randf()))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/lieux/jardin_reflets.gdshader")
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Reflets"
	mmi.multimesh = multi
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 120.0
	mmi.custom_aabb = AABB(Vector3(104, -1, -140), Vector3(68, 2, 76))     # les traînées se déplacent avec la caméra
	add_child(mmi)


func _vie() -> void:
	# Pétales qui tombent et papillons au-dessus de l'eau.
	var petale := StandardMaterial3D.new()
	petale.albedo_color = Color("eba6ea")
	petale.cull_mode = BaseMaterial3D.CULL_DISABLED
	petale.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	petale.billboard_keep_scale = true
	var quad := _quad_maillage(0.10, petale)
	quad.size = Vector2(0.11, 0.07)
	var pluie := _particules(110, 13.0, Vector3(140, 7.5, -104), Vector3(26, 1.0, 24), quad, Vector3(0.03, -0.05, 0.02), 0.35)
	pluie.name = "Petales"
	pluie.angle_max = 360.0
	pluie.angular_velocity_min = -90.0
	pluie.angular_velocity_max = 90.0
	var vol := _particules(16, 9.0, Vector3(142, 1.4, -105), Vector3(11, 1.0, 10), _quad_maillage(0.2, _mat_papillon(Color("ffc657"), 2.6)), Vector3(0, 0.02, 0), 0.7)
	vol.name = "Papillons"

	_lueur_arche = _lueur(Vector3(0, 3.2, 0), OR_CHAUD, 0.0, 9.0)
	_lueur_arche.visible = false

	# Le grand papillon de lumière, endormi sous l'étang.
	_geant = Node3D.new()
	_geant.name = "GrandPapillon"
	_geant.visible = false
	add_child(_geant)
	var mat := (_m["aile_or"] as ShaderMaterial).duplicate() as ShaderMaterial
	mat.set_shader_parameter("energie", 4.0)
	_m["aile_geante"] = mat
	for s: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		_geant.add_child(pivot)
		_objet(_aile, "aile_geante", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3(s * 1.9, 2.2, 1.0)), Vector3.ZERO), pivot)
		_ailes.append(pivot)
	_objet(_sphere_fine, "or_lumineux", Transform3D(Basis.from_scale(Vector3(0.16, 0.16, 1.2)), Vector3.ZERO), _geant)
	_trainee = _particules(60, 1.8, Vector3.ZERO, Vector3(0.8, 0.1, 0.3), _quad_maillage(0.14, _mat_halo(Color(2.4, 1.5, 0.6))), Vector3(0, -0.5, 0), 0.3)
	_trainee.name = "Trainee"
	remove_child(_trainee)
	_geant.add_child(_trainee)
	_trainee.emitting = false


# ---------------------------------------------------------------- une fois dans la scène

func _process(delta: float) -> void:
	_temps += delta
	var j := _joueur()
	var p := j.global_position if j else Vector3(INF, INF, INF)
	_vivre_arches(p, j != null, delta)
	_vivre_lotus(p, j != null, delta)
	_vivre_massifs(p, j != null, delta)
	_vivre_kiosque(p, j != null, delta)
	if _geant.visible:
		var battement := sin(_temps * 7.0) * 0.55 + 0.35
		_ailes[0].rotation.z = -battement
		_ailes[1].rotation.z = battement


func _vivre_arches(p: Vector3, present: bool, delta: float) -> void:
	_derniere += delta
	_fete = maxf(0.0, _fete - delta)
	for i in _arches.size():
		var a := _arches[i]
		a["repos"] = maxf(0.0, a["repos"] - delta)
		# Cristaux : petit pendule amorti, jamais tout à fait immobile.
		a["vitesse"] += (-26.0 * a["angle"] - 1.5 * a["vitesse"]) * delta
		a["angle"] += a["vitesse"] * delta
		var balance: float = a["angle"] + sin(_temps * 1.2 + i) * 0.025
		(a["pendule"] as Node3D).basis = (a["base"] as Basis) * Basis(Vector3.RIGHT, balance)
		if not present or a["repos"] > 0.0 or _fete > 0.0:
			continue
		var d := Vector2(p.x, p.z) - Vector2(a["pos"].x, a["pos"].z)
		if absf(d.dot(a["dir"])) < 0.9 and absf(d.cross(a["dir"])) < ARCHE_DEMI and p.y < a["pos"].y + 4.0:
			_traverser(i)
	if arches_allumees > 0 and _derniere > DELAI_ARCHES and _fete <= 0.0:
		_eteindre()


func _traverser(i: int) -> void:
	var a := _arches[i]
	a["repos"] = 2.5
	a["vitesse"] += 2.6
	_derniere = 0.0
	if not a["allumee"]:
		a["allumee"] = true
		arches_allumees += 1
		_envolee(a["pos"] + Vector3(0, 3.4, 0), 14, 2.2)
	var note := pow(2.0, (PENTATONIQUE[clampi(arches_allumees - 1, 0, 8)] - 5) / 12.0)
	_son("note", a["pos"] + Vector3(0, 3.5, 0), note)
	_son("note", a["pos"] + Vector3(0, 3.5, 0), note * 1.5, -7.0)
	_eclat(a, 7.0, 3.2)
	arche_traversee.emit(i)
	# La lumière saute d'une arche à l'autre avec le joueur.
	_lueur_arche.visible = true
	_lueur_arche.position = a["pos"] + Vector3(0, 3.2, 0)
	_lueur_arche.light_energy = 0.0
	var t := create_tween()
	t.tween_property(_lueur_arche, "light_energy", 5.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_lueur_arche, "light_energy", 1.6, 1.6).set_trans(Tween.TRANS_SINE)
	if arches_allumees == _arches.size():
		_fete = 26.0
		create_tween().tween_callback(_surprise).set_delay(0.9)


## Le filet, les cristaux et le papillon d'une arche s'embrasent puis restent à `repos`.
func _eclat(a: Dictionary, fort: float, repos: float) -> void:
	var t := create_tween().set_parallel()
	t.tween_property(a["filet"], "emission_energy_multiplier", fort, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(a["filet"], "emission_energy_multiplier", repos, 1.4).set_trans(Tween.TRANS_SINE).set_delay(0.2)
	t.tween_property(a["cristal"], "emission_energy_multiplier", fort * 0.8, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(a["cristal"], "emission_energy_multiplier", maxf(repos, 1.6), 1.6).set_delay(0.25)
	var m := a["medaille"] as Node3D
	m.scale = Vector3.ONE * 0.7
	t.tween_property(m, "scale", Vector3.ONE, 1.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Trop longtemps sans nouvelle arche : elles s'éteignent doucement, on peut recommencer.
func _eteindre() -> void:
	arches_allumees = 0
	var t := create_tween().set_parallel()
	for a in _arches:
		if a["allumee"]:
			a["allumee"] = false
			t.tween_property(a["filet"], "emission_energy_multiplier", 1.3, 2.5)
			t.tween_property(a["cristal"], "emission_energy_multiplier", 1.6, 2.5)
	t.tween_property(_lueur_arche, "light_energy", 0.0, 2.5)


## Les neuf arches d'affilée : elles se répondent en vague, les lotus s'ouvrent, le grand papillon sort de l'étang.
func _surprise() -> void:
	grands_papillons += 1
	grand_papillon_eveille.emit()
	_son("palier", _v3(PlanLieux.ETANG, 2.0))
	var t := create_tween()
	for tour in 2:
		for i in _arches.size():
			t.tween_callback(_vague.bind(i, tour)).set_delay(0.16)
	for i in _ouverture.size():
		_eveil[i] = 14.0
	for k in 3:
		var p := _v3(point_rive(TAU * k / 3.0 + 0.4, -5.0), PlanLieux.EAU + 0.3)
		t.parallel().tween_callback(_gerbe.bind(p)).set_delay(0.5 + 0.35 * k)
	_geant.visible = true
	_geant.scale = Vector3.ONE * 0.05
	_trainee.emitting = true
	_voler(0.0)
	var g := create_tween()
	g.tween_property(_geant, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var v := create_tween()
	v.tween_method(_voler, 0.0, 1.0, 17.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	v.tween_property(_geant, "scale", Vector3.ONE * 0.05, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	v.tween_callback(_rendormir)


func _vague(i: int, tour: int) -> void:
	var a := _arches[i]
	a["vitesse"] += 1.8
	_eclat(a, 8.0, 3.2)
	_son("note", a["pos"] + Vector3(0, 3.5, 0), pow(2.0, (PENTATONIQUE[i] - 5 + 5 * tour) / 12.0), -4.0)


func _gerbe(p: Vector3) -> void:
	_son("eclaboussure", p)
	_envolee(p, 26, 5.0)


## Le vol du grand papillon, de 0 à 1 : une spirale au-dessus de l'étang, un passage sur le pont, puis le dôme du kiosque.
func _voler(u: float) -> void:
	var avant := _geant.position
	var a := u * TAU * 2.0 + 0.6
	var r := 8.5 * sin(minf(u * 3.0, 1.0) * PI * 0.5)
	var p := _v3(PlanLieux.ETANG + Vector2.from_angle(a) * r, lerpf(-0.4, 5.4, smoothstep(0.0, 0.35, u)) + sin(u * 30.0) * 0.35)
	p = p.lerp(_v3(KIOSQUE, 10.6), smoothstep(0.78, 1.0, u))
	_geant.position = p
	var d := p - avant
	if Vector2(d.x, d.z).length() > 0.002:
		_geant.rotation.y = lerp_angle(_geant.rotation.y, atan2(d.x, d.z), 0.15)


func _rendormir() -> void:
	_geant.visible = false
	_trainee.emitting = false
	_envolee(_v3(KIOSQUE, 9.6), 40, 4.0)
	_son("lumiere_vers_monument", _v3(KIOSQUE, 9.0))
	_fete = 0.0
	_eteindre()


## Chaque lotus est un petit ressort : il s'ouvre quand on approche, dépasse un peu, puis se referme lentement.
func _vivre_lotus(p: Vector3, present: bool, delta: float) -> void:
	_repos_lotus = maxf(0.0, _repos_lotus - delta)
	var dt := minf(delta, 0.05)
	for i in _ouverture.size():
		var pos: Vector2 = LOTUS[i][0]
		var pres := present and Vector2(p.x, p.z).distance_to(pos) < 6.0
		if pres:
			if _eveil[i] <= 0.0 and _repos_lotus <= 0.0:
				_repos_lotus = 0.35
				_son("note", _v3(pos, 0.0), pow(2.0, (PENTATONIQUE[i % 5] + 7) / 12.0), -9.0)
				_envolee(_v3(pos, 0.1), 5, 1.2)
			_eveil[i] = maxf(_eveil[i], 4.0)
		_eveil[i] = maxf(0.0, _eveil[i] - delta)
		var ouvert := _eveil[i] > 0.0
		var cible := 1.0 if ouvert else 0.25
		var raideur := 34.0 if ouvert else 5.0
		_elan[i] += ((cible - _ouverture[i]) * raideur - _elan[i] * (4.6 if ouvert else 4.0)) * dt
		if absf(_elan[i]) < 0.0005 and absf(cible - _ouverture[i]) < 0.0005:
			continue
		_ouverture[i] += _elan[i] * dt
		_lotus_multi.set_instance_custom_data(i, Color(_ouverture[i], clampf((_ouverture[i] - 0.25) * 1.3, 0.0, 1.3), 0, 0))


## Des papillons s'envolent des massifs quand on passe à côté, pas plus d'une fois toutes les 25 s.
func _vivre_massifs(p: Vector3, present: bool, delta: float) -> void:
	for m in _massifs:
		m["repos"] = maxf(0.0, m["repos"] - delta)
		if present and m["repos"] <= 0.0 and p.distance_to(m["pos"]) < 4.6:
			m["repos"] = 25.0
			_envolee(m["pos"], 16, 3.0)
			_son("planer", m["pos"], 1.5, -4.0)


## En entrant dans le kiosque, sa lumière s'épanouit et les papillons du dôme s'envolent.
func _vivre_kiosque(p: Vector3, present: bool, delta: float) -> void:
	_repos_kiosque = maxf(0.0, _repos_kiosque - delta)
	var dedans := present and Vector2(p.x, p.z).distance_to(KIOSQUE) < 4.0 and p.y > TALUS_H
	if dedans == _dans_kiosque:
		return
	_dans_kiosque = dedans
	if _lueur_kiosque:
		var t := create_tween()
		if dedans:
			t.tween_property(_lueur_kiosque, "light_energy", _energie_kiosque * 2.2, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			t.tween_property(_lueur_kiosque, "light_energy", _energie_kiosque, 2.0).set_trans(Tween.TRANS_SINE)
	if dedans and _repos_kiosque <= 0.0:
		_repos_kiosque = 30.0
		_son("ui_apparition", _v3(KIOSQUE, 3.0), 0.9)
		_envolee(_v3(KIOSQUE, 4.2), 20, 2.0)


# ---------------------------------------------------------------- regroupement

## Comme dans Lieu, mais par quarts de jardin au lieu de carrés de 32 m : le jardin tient dans 72 m,
## on garde ainsi peu d'appels de dessin.
func _lot_detail(maillage: Mesh, materiau: String, t: Transform3D, fin := PORTEE_DETAIL, couleur := Color.TRANSPARENT) -> void:
	if maillage == _sphere_fine and materiau == "or":      # corps des petits papillons : quelques centimètres
		maillage = _grain
	var quart := (0 if t.origin.x < 142.0 else 1) + (0 if t.origin.z < -106.0 else 2)
	var cle := "jardin:%d:%s:%d:%d" % [maillage.get_instance_id(), materiau, int(fin), quart]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": maillage, "materiau": materiau, "t": [], "c": [], "fin": fin, "sans_ombre": materiau in SANS_OMBRE}
	_lots[cle]["t"].append(t)
	if couleur.a > 0.0:
		_lots[cle]["c"].append(couleur.srgb_to_linear())
