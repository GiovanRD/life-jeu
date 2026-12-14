class_name LacPapillons
extends Lieu
## Le Lac des Papillons : un papillon géant d'or et de verre sur son île, des jets d'eau qui dansent, un quai de
## bois et son grand kiosque, trois gondoles qui font la ronde et qu'on prend en marchant.
##
## Le plan (x vers l'est, z vers le sud) :
##   - passerelle depuis la promenade (x = 114) jusqu'au quai, parallèle à la rive ouest (x 127,9 à 131,5) ;
##   - grand kiosque au bout nord du quai ; deux petits, au nord-est et au sud-est ; un sentier fait le tour ;
##   - pont arqué de la rive sud-est à l'île : les gondoles passent dessous ; petit pont sur le ruisseau, au nord.
## Les gondoles suivent toutes le même trajet (`trajet()`), à un tiers de tour d'écart, calées sur
## PlanLieux.horloge(). Leur plancher est au niveau du quai (PONT_Y) : on monte et on descend en marchant.
##
## Ce qui réagit : les jets montent quand on approche de l'île ; le papillon bat des ailes au départ d'une gondole
## et s'embrase quand on atteint l'île (ou qu'on passe à côté en gondole) ; les nénuphars géants du sud-ouest
## font rebondir jusqu'au grand lotus, qui s'ouvre quand on y arrive (à découvrir) ; l'eau fait des ronds.

## Niveau du quai, de la passerelle et du plancher des gondoles.
const PONT_Y := 0.08
const QUAI_O := 127.9
const QUAI_E := 131.5
const QUAI_N := -28.5
const QUAI_S := -6.0
## Où s'arrête le centre des gondoles.
const ARRET := Vector2(133.33, -16.0)
const TOUR := 135.0                 # durée d'un tour (s) ; divise 86400 : pas de saut à minuit
const PAUSE := 21.0                 # temps d'arrêt au quai, compris dans le tour
const NB_BARQUES := 3
const GRAND_KIOSQUE := Vector2(124, -38)
const PETIT_KIOSQUE_N := Vector2(173.4, -52.2)
const PETIT_KIOSQUE_S := Vector2(174.6, 7.2)
const STATUE_Y := 4.1               # attache des ailes
const STATUE_ANGLE := -1.29         # le papillon regarde le quai (ouest, un peu sud)
const PONT_ILE := Vector2(0.673, 0.739)      # direction du pont, depuis l'île
const PONT_ILE_DEBUT := 6.8
const PONT_ILE_FIN := 33.5
const PONT_ILE_H := 3.9
## Nénuphars géants (tremplins), puis le lotus à découvrir.
const FEUILLES := [Vector2(130.4, -3.3), Vector2(131.6, 0.2), Vector2(134.6, 2.6), Vector2(138.0, 4.6)]
const LOTUS := Vector2(141.8, 6.2)
const FEUILLE_Y := -0.36
const REBOND := 6.8

## Essais : heure imposée (secondes), au lieu de l'horloge commune.
static var heure_essai := -1.0

var _barques: Array[AnimatableBody3D] = []
var _barques_vue: Array[Node3D] = []
var _barques_lueur: Array[OmniLight3D] = []
var _barques_avant: Array[float] = []       # avancement au pas précédent (pour sentir le départ)
var _barques_pres: Array[bool] = []
var _dans_barque := -1
var _chemin_eau: Curve2D
var _heure := -1.0

var _ailes: Array[Node3D] = []
var _statue: Node3D
var _statue_lueur: OmniLight3D
var _feu := 0.0                     # 0 au repos, 1 embrasé
var _elan_ailes := 0.0              # amplitude des grands battements
var _phase_ailes := 0.0
var _repos_feu := 0.0
var _dernier_fort := false
var _sur_ile := false
var _tween_feu: Tween

var _jets_lueurs: Array[OmniLight3D] = []
var _montee := 0.55
var _montee_v := 0.0
var _quai_lueur: OmniLight3D

var _feuilles: Array[Node3D] = []
var _feuilles_repos: Array[float] = []
var _lotus_noeud: Node3D
var _lotus_lueur: OmniLight3D
var _lotus_ouvert := false
var _lotus_repos := 0.0

var _ronds := PackedVector4Array()
var _rond_suivant := 0
var _temps := 0.0
var _goutte := 1.0
var _pas_eau := 0.0
var _dans_eau := false


func construire() -> void:
	_preparer(2231)
	# Le lieu est chargé en petits cylindres et en boules : on les allège (ils sont propres à ce lieu).
	for c: CylinderMesh in [_cyl_unite, _cone_unite, _cone4_unite]:
		c.rings = 0
	_cyl_unite.radial_segments = 8
	_sphere_unite.radial_segments = 8
	_sphere_unite.rings = 4
	_sphere_fine.radial_segments = 14
	_sphere_fine.rings = 6
	_materiaux()
	_chemin_eau = trajet()
	_eau()
	_passerelle()
	_kiosques()
	_ile()
	_papillon_geant()
	_jets()
	_ponts()
	_flore()
	_feuilles_geantes()
	_gondoles()
	_vie()
	_terminer()


## Des paquets plus grands que dans Lieu (le lac tient en deux : côté quai, côté île et rive est) : moins d'appels de dessin.
func _lot_detail(maillage: Mesh, materiau: String, t: Transform3D, fin := PORTEE_DETAIL, couleur := Color.TRANSPARENT) -> void:
	var cellule := 0 if t.origin.x < 150.0 else 1
	var cle := "detail:%d:%s:%d:%s:%s" % [maillage.get_instance_id(), materiau, int(fin), cellule, couleur.a > 0.0]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": maillage, "materiau": materiau, "t": [], "c": [], "fin": fin, "sans_ombre": materiau in SANS_OMBRE}
	_lots[cle]["t"].append(t)
	if couleur.a > 0.0:
		_lots[cle]["c"].append(couleur.srgb_to_linear())


## Les cylindres de Batisseur sont découpés en cinq étages inutiles : un seul suffit.
func _cylindre(haut: float, bas: float, hauteur: float, segments: int) -> CylinderMesh:
	var c := super(haut, bas, hauteur, segments)
	c.rings = 0
	return c


## Boules de fleurs : fines près du quai, plus légères ailleurs.
func _fleur(p: Vector3, diametre: float, couleur: Color) -> void:
	_lot_detail(_sphere_fine if p.x < 127.0 and p.z > -30.0 else _sphere_unite, "fleur_boule", _t(p, Vector3(diametre, diametre * 0.82, diametre), _ry(_hasard.randf() * TAU)),
			PORTEE_DETAIL, couleur)


func _materiaux() -> void:
	_m["barque"] = _metal(Color("c8923e"), 0.9, 0.34)
	# Bois et tissus des gondoles : la texture suit l'objet et non le monde, la couleur vient des sommets (un seul appel de dessin).
	var garni := _pierre(Color.WHITE, 0.8, 0.4, 1.2)
	garni.uv1_world_triplanar = false
	garni.vertex_color_use_as_albedo = true
	garni.vertex_color_is_srgb = true
	_m["garni_mobile"] = garni
	_m["planche_claire"] = _pierre(Color("a5714a"), 0.5, 0.8, 0.9)
	var aile := ShaderMaterial.new()
	aile.shader = load("res://shaders/lieux/lac_aile.gdshader")
	aile.set_shader_parameter("energie", 1.5)
	_m["aile_geante"] = aile
	var jet := ShaderMaterial.new()
	jet.shader = load("res://shaders/lieux/lac_jet.gdshader")
	jet.set_shader_parameter("niveau", PlanLieux.EAU)
	_m["jet"] = jet
	var eau := ShaderMaterial.new()
	eau.shader = load("res://shaders/lieux/lac_eau.gdshader")
	var b := _ry(STATUE_ANGLE)
	eau.set_shader_parameter("papillon", _v3(PlanLieux.ILE, STATUE_Y))
	eau.set_shader_parameter("face", Vector2(b.z.x, b.z.z))
	_ronds.resize(8)
	eau.set_shader_parameter("ronds", _ronds)
	_m["eau_papillons"] = eau


# ---------------------------------------------------------------- le trajet des gondoles

## La boucle des gondoles, dans le sens quai, sud, pont, est, nord, quai. Le premier point est l'arrêt.
static func trajet() -> Curve2D:
	# Autour de l'arrêt, les points s'écartent un peu du quai : la courbe ne le mord jamais.
	var points := [ARRET, Vector2(133.9, -10.2), Vector2(139.5, -3.6), Vector2(149.5, 0.2), Vector2(162.0, -1.2), Vector2(175.5, -11.1),
			Vector2(181.5, -25.5), Vector2(174.0, -40.0), Vector2(158.5, -45.0), Vector2(143.5, -41.5), Vector2(135.2, -32.0), Vector2(133.55, -22.4)]
	var n := points.size()
	var c := Curve2D.new()
	c.bake_interval = 0.4
	for i in n + 1:
		var avant: Vector2 = points[(i - 1 + n) % n]
		var apres: Vector2 = points[(i + 1) % n]
		var p: Vector2 = points[i % n]
		var d := (apres - avant).normalized()
		if i % n == 0:
			d = Vector2.DOWN                       # à l'arrêt, bien parallèle au quai (+y = sud)
		elif i == 1:
			d = Vector2(0.13, 1.0).normalized()    # elle ne tourne qu'une fois la planche dégagée du quai
		c.add_point(p, -d * p.distance_to(avant) * 0.36, d * p.distance_to(apres) * 0.36)
	return c


## Avancement (0 à 1) sur la boucle à l'heure `t`, pour la gondole `k` : arrêt, départ et arrivée en douceur.
static func avancement(t: float, k: int) -> float:
	var u := fposmod(t + k * TOUR / NB_BARQUES, TOUR)
	if u <= PAUSE:
		return 0.0
	var x := (u - PAUSE) / (TOUR - PAUSE)
	var a := 0.07                                # part du trajet pour prendre ou perdre sa vitesse
	var v := 1.0 / (1.0 - a)
	if x < a:
		return v * x * x / (2.0 * a)
	if x > 1.0 - a:
		return 1.0 - v * (1.0 - x) * (1.0 - x) / (2.0 * a)
	return v * (x - a * 0.5)


## Position et cap d'une gondole (au niveau du plancher), pour un avancement donné.
static func place_barque(c: Curve2D, av: float) -> Transform3D:
	var longueur := c.get_baked_length()
	var s := av * longueur
	var p := c.sample_baked(s, true)
	var d := c.sample_baked(fposmod(s + 0.6, longueur), true) - c.sample_baked(fposmod(s - 0.6, longueur), true)
	return Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(p.x, PONT_Y, p.y))


# ---------------------------------------------------------------- petits outils de maillage

## Assemble plusieurs maillages en un seul par matériau (gondoles, ailes) : un objet mobile = peu d'appels de dessin.
class Fonte:
	class Tas:
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var c := PackedColorArray()
		var i := PackedInt32Array()

	var tas := {}

	func poser(a: Array, mat: String, t := Transform3D(), couleur := Color.WHITE, uv2 := Vector2.ZERO) -> void:
		if not tas.has(mat):
			tas[mat] = Tas.new()
		var g: Tas = tas[mat]
		var debut := g.p.size()
		var sommets: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nb := sommets.size()
		g.p.append_array(t * sommets)
		g.n.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		if a[Mesh.ARRAY_TEX_UV] != null:
			g.uv.append_array(a[Mesh.ARRAY_TEX_UV])
		else:
			var vide := PackedVector2Array()
			vide.resize(nb)
			g.uv.append_array(vide)
		var u2 := PackedVector2Array()
		u2.resize(nb)
		u2.fill(uv2)
		g.uv2.append_array(u2)
		var cs := PackedColorArray()
		cs.resize(nb)
		cs.fill(couleur)
		g.c.append_array(cs)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var miroir := t.basis.determinant() < 0.0
		for k in range(0, idx.size(), 3):
			g.i.append(debut + idx[k])
			g.i.append(debut + idx[k + (2 if miroir else 1)])
			g.i.append(debut + idx[k + (1 if miroir else 2)])

	func maillage(mat: String) -> ArrayMesh:
		var g: Tas = tas[mat]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g.p
		a[Mesh.ARRAY_NORMAL] = g.n
		a[Mesh.ARRAY_TEX_UV] = g.uv
		a[Mesh.ARRAY_TEX_UV2] = g.uv2
		a[Mesh.ARRAY_COLOR] = g.c
		a[Mesh.ARRAY_INDEX] = g.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## Surface tendue sur une grille de points (lignes × colonnes) ; côté visible : (ligne suivante) × (colonne suivante).
static func grille(points: Array[PackedVector3Array], uvs: Array[PackedVector2Array] = []) -> Array:
	var nl := points.size()
	var nc := points[0].size()
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in nl:
		p.append_array(points[j])
		if uvs.is_empty():
			for i in nc:
				uv.append(Vector2(float(i) / (nc - 1), float(j) / (nl - 1)))
		else:
			uv.append_array(uvs[j])
	var n := PackedVector3Array()
	n.resize(p.size())
	var idx := PackedInt32Array()
	for j in nl - 1:
		for i in nc - 1:
			var a := j * nc + i
			var b := a + nc
			for t: Array in [[a, a + 1, b], [a + 1, b + 1, b]]:
				var normale := (p[t[2]] - p[t[0]]).cross(p[t[1]] - p[t[0]])
				for k: int in t:
					n[k] += normale
					idx.append(k)
	for k in n.size():
		n[k] = n[k].normalized() if n[k].length_squared() > 1e-12 else Vector3.UP
	var res := []
	res.resize(Mesh.ARRAY_MAX)
	res[Mesh.ARRAY_VERTEX] = p
	res[Mesh.ARRAY_NORMAL] = n
	res[Mesh.ARRAY_TEX_UV] = uv
	res[Mesh.ARRAY_INDEX] = idx
	return res


## Tube le long d'une ligne de points, qui peut s'affiner de r0 à r1.
static func tube(points: PackedVector3Array, r0: float, r1 := -1.0, cotes := 6) -> Array:
	if r1 < 0.0:
		r1 = r0
	var lignes: Array[PackedVector3Array] = []
	var n := points.size()
	var appui := Vector3.UP
	for i in n:
		var d := (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var u := appui - d * appui.dot(d)
		if u.length() < 0.05:
			u = Vector3.RIGHT - d * d.x
		u = u.normalized()
		appui = u
		var v := u.cross(d)
		var r := lerpf(r0, r1, float(i) / (n - 1))
		var tour := PackedVector3Array()
		for k in cotes + 1:
			var a := TAU * k / cotes
			tour.append(points[i] + (u * cos(a) + v * sin(a)) * r)
		lignes.append(tour)
	return grille(lignes)


static func _tableaux(m: Mesh) -> Array:
	return (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(0)


## Courbe douce et serrée par des points (2D).
static func _courbe(points: Array, pas := 0.25) -> PackedVector2Array:
	var c := Curve2D.new()
	c.bake_interval = pas
	for i in points.size():
		var t: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		c.add_point(points[i], -t, t)
	return c.get_baked_points()


func _maillage(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# ---------------------------------------------------------------- eau

func _eau() -> void:
	var contour := PackedVector2Array()
	for i in 96:
		var a := TAU * i / 96.0
		contour.append(PlanLieux.LAC + Vector2.from_angle(a) * (PlanLieux.rayon_lac(a) + 1.0))
	# Un demi-centimètre sous l'eau du ruisseau : là où elles se recouvrent, rien ne scintille.
	_plan_eau(contour, PlanLieux.EAU - 0.005, "eau_papillons").name = "Eau"


# ---------------------------------------------------------------- passerelle et quai

func _passerelle() -> void:
	_planches(Vector2(114.3, -22), Vector2(QUAI_O, -22), 3.6)
	_planches(Vector2((QUAI_O + QUAI_E) * 0.5, QUAI_N), Vector2((QUAI_O + QUAI_E) * 0.5, QUAI_S), QUAI_E - QUAI_O)
	var vers := (Vector2(129.4, -29.6) - GRAND_KIOSQUE).normalized()
	_planches(Vector2(129.5, -28.9), GRAND_KIOSQUE + vers * 5.6, 3.3, 0.004)

	# Garde-corps de corde : côté lac (ouvert à l'arrêt), côté rive, et le long de la passerelle.
	_cordes(Vector2(QUAI_E - 0.15, -28.2), Vector2(QUAI_E - 0.15, -18.0))
	_cordes(Vector2(QUAI_E - 0.15, -14.0), Vector2(QUAI_E - 0.15, QUAI_S - 0.1))
	_cordes(Vector2(QUAI_O + 0.15, -27.4), Vector2(QUAI_O + 0.15, -23.9))
	_cordes(Vector2(QUAI_O + 0.15, -20.1), Vector2(QUAI_O + 0.15, QUAI_S - 0.1))
	_cordes(Vector2(QUAI_O - 0.2, -23.65), Vector2(119.0, -23.65))
	_cordes(Vector2(QUAI_O - 0.2, -20.35), Vector2(119.0, -20.35))

	# Marches au bout sud du quai : on ressort de l'eau par là (ou par n'importe quelle berge, en pente douce).
	for i in 9:
		_bloc(Vector3(1.7, 0.12, 0.36), Vector3(128.85, PONT_Y - 0.14 - 0.17 * i, QUAI_S + 0.16 + 0.31 * i), "bois_ponton", false)
	for x: float in [127.95, 129.75]:
		var haut := Vector3(x, PONT_Y - 0.1, QUAI_S)
		_segment(haut, haut + Vector3(0, -1.6, 2.9), 0.14, "bois_sombre")
	# La pente dépasse de 5 cm sur le quai, sinon le bord du plancher arrête le pied.
	_rampe(Vector3(128.85, PONT_Y + 0.055, QUAI_S - 0.1),Vector3(128.85, -1.55, QUAI_S + 2.9), 1.7)

	# Lanternes papillon posées sur le bois.
	for z: float in [-27.4, -19.0, -13.0, -6.6]:
		_lanterne_papillon(Vector3(QUAI_E - 0.62, PONT_Y, z), 1.15 if z > -14.0 else 0.95)
	for z: float in [-25.6, -18.4, -12.4, -6.6]:
		_lanterne_papillon(Vector3(QUAI_O + 0.62, PONT_Y, z), 1.0)
	for x: float in [115.6, 121.4]:
		for s: float in [-1.0, 1.0]:
			_lanterne_papillon(Vector3(x, PONT_Y, -22 + s * 1.35), 1.05)
	_quai_lueur = _lueur(Vector3(130.6, 1.5, -16.0), OR_CHAUD, 1.2, 9.0)

	# Étendards de part et d'autre de l'entrée, et sur la berge.
	for s: float in [-1.0, 1.0]:
		_etendard(Vector3(116.4, 0, -22 + s * 3.0), _ry(-PI * 0.5), 5.2)
	_etendard(Vector3(125.2, -0.1, -27.8), _ry(1.2), 5.4)


## Plancher de bois de a à b : planches en travers, longerons, pieux dans l'eau, dalle solide.
func _planches(a: Vector2, b: Vector2, largeur: float, plus := 0.0) -> void:
	var d := (b - a).normalized()
	var cote := Vector2(-d.y, d.x)
	var base := _ry(atan2(d.x, d.y))
	var longueur := a.distance_to(b)
	var n := roundi(longueur / 0.29)
	for i in n:
		var p := a + d * (i + 0.5) * longueur / n
		_bloc(Vector3(largeur, 0.07, longueur / n - 0.018), _v3(p, PONT_Y - 0.035 + plus - 0.004 * (i % 2)),
				"planche_claire" if _hasard.randf() < 0.35 else "bois_ponton", false, base)
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(0.16, 0.2, longueur), _v3((a + b) * 0.5 + cote * s * (largeur * 0.5 - 0.06), PONT_Y - 0.17), "bois_sombre", false, base)
	for i in int(longueur / 3.4) + 1:
		for s: float in [-1.0, 1.0]:
			var p := a + d * minf(i * 3.4 + 0.4, longueur - 0.3) + cote * s * (largeur * 0.5 - 0.2)
			if PlanLieux.distance_rive(p) < 0.0:
				_colonne(0.26, 1.6, _v3(p, -0.82), "bois_sombre")
	_boite_solide(Vector3(largeur, 0.3, longueur), Transform3D(base, _v3((a + b) * 0.5, PONT_Y - 0.15)))


## Pente invisible entre deux points (pour monter des marches en marchant : le personnage n'enjambe que 10 cm).
func _rampe(haut: Vector3, bas: Vector3, largeur: float) -> void:
	var d := bas - haut
	var base := Basis.looking_at(d.normalized(), Vector3.UP)
	_boite_solide(Vector3(largeur, 0.3, d.length()), Transform3D(base, (haut + bas) * 0.5 - base.y * 0.15))


## Poteaux reliés par deux cordes qui pendent.
func _cordes(a: Vector2, b: Vector2) -> void:
	var longueur := a.distance_to(b)
	var n := maxi(1, roundi(longueur / 2.3))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_colonne(0.2, 1.15, _v3(p, PONT_Y + 0.5), "bois_sombre")
		_colonne(0.24, 0.06, _v3(p, PONT_Y + 0.92), "or")
		_boule(Vector3(0.2, 0.16, 0.2), _v3(p, PONT_Y + 1.1), "bois_sombre")
		if i == n:
			break
		var q := a.lerp(b, float(i + 1) / n)
		for h: float in [0.82, 0.45]:
			var avant := _v3(p, PONT_Y + h)
			for k in 5:
				var u := (k + 1) / 5.0
				var suite := _v3(p.lerp(q, u), PONT_Y + h - 0.26 * 4.0 * u * (1.0 - u))
				_segment(avant, suite, 0.045, "corde")
				avant = suite
	var d := (b - a).normalized()
	_boite_solide(Vector3(0.12, 1.0, longueur), Transform3D(_ry(atan2(d.x, d.y)), _v3((a + b) * 0.5, PONT_Y + 0.5)))


# ---------------------------------------------------------------- kiosques

func _kiosques() -> void:
	var vers_quai := Vector2(129.4, -29.6) - GRAND_KIOSQUE
	_kiosque_rive(GRAND_KIOSQUE, 4.8, atan2(vers_quai.x, vers_quai.y))
	for p: Vector2 in [PETIT_KIOSQUE_N, PETIT_KIOSQUE_S]:
		var dehors := p - PlanLieux.LAC
		_kiosque_rive(p, 3.0, atan2(dehors.x, dehors.y))


func _kiosque_rive(p: Vector2, rayon: float, entree: float) -> void:
	_lot(_cylindre_mem(rayon + 1.35, 1.7, 32), "pierre_moussue", Transform3D(Basis(), _v3(p, -0.84)))
	var socle := CylinderShape3D.new()
	socle.radius = rayon + 1.35
	socle.height = 1.7
	_solide(socle, Transform3D(Basis(), _v3(p, -0.84)))
	_kiosque(_v3(p), rayon, entree)
	# Les marches font 15 cm : une pente invisible les rend praticables sans sauter.
	var d := _ry(entree).z
	_rampe(_v3(p, 0.45) + d * (rayon + 0.35), _v3(p, 0.0) + d * (rayon + 1.95), rayon * 0.7)
	# Glycines qui débordent de la corniche, de part et d'autre de l'entrée.
	for k in 8:
		var a := entree + TAU * (k + 0.5) / 8.0
		var c := _v3(p, 4.5) + Vector3(sin(a), 0, cos(a)) * (rayon + 0.25)
		for i in 5:
			_grappe(c + Vector3(_hasard.randf_range(-0.5, 0.5), _hasard.randf_range(-0.1, 0.3), _hasard.randf_range(-0.5, 0.5)),
					_hasard.randf_range(0.9, 2.1) * (1.0 if rayon > 4.0 else 0.7), _hasard.randf_range(0.3, 0.45))
		for i in 2:
			_feuillage(c + Vector3(_hasard.randf_range(-0.4, 0.4), 0.2, _hasard.randf_range(-0.4, 0.4)), 0.9, Vector3(sin(a), 0.5, cos(a)))
	for s: float in [-1.0, 1.0]:
		var b := _ry(entree + s * 0.36)
		_lanterne_papillon(_v3(p, 0.15) + b.z * (rayon + 1.0), 0.9, entree)


# ---------------------------------------------------------------- l'île

func _ile() -> void:
	var c := PlanLieux.ILE
	# La butte, ronde et douce (on y monte en marchant).
	var profil := PackedVector2Array([Vector2(6.2, -0.35), Vector2(5.6, 0.02), Vector2(4.6, 0.42), Vector2(3.4, 0.82), Vector2(2.2, 1.05), Vector2(0.01, 1.12)])
	var butte := tourner(profil, 28)
	_objet(butte, "mousse", Transform3D(Basis(), _v3(c)))
	var forme := ConvexPolygonShape3D.new()
	var coins := PackedVector3Array()
	for q in profil:
		for i in 14:
			var a := TAU * i / 14.0
			coins.append(Vector3(cos(a) * q.x, q.y, sin(a) * q.x))
	forme.points = coins
	_solide(forme, Transform3D(Basis(), _v3(c)))

	# Rochers en couronne, avec des passages (au pont et devant le papillon), pour ressortir de l'eau.
	var axe_pont := PONT_ILE.angle()
	for i in 34:
		var a := TAU * i / 34.0 + _hasard.randf_range(-0.04, 0.04)
		if absf(angle_difference(a, axe_pont)) < 0.34 or absf(angle_difference(a, Vector2(-1, 0.28).angle())) < 0.16:
			continue
		var q := c + Vector2.from_angle(a) * _hasard.randf_range(8.5, 9.3)
		_rocher(_v3(q, -0.25), _hasard.randf_range(0.9, 1.5), i % 2 == 0)
		var q2 := c + Vector2.from_angle(a + 0.09) * _hasard.randf_range(7.4, 8.1)
		if i % 2 == 0:
			_rocher(_v3(q2, 0.02), _hasard.randf_range(0.5, 0.8), false)
		else:
			_bougie(_v3(q2), _hasard.randf_range(0.22, 0.5))
	for i in 15:
		var a := TAU * i / 15.0 + 0.1
		if absf(angle_difference(a, axe_pont)) < 0.3:
			continue
		var q := c + Vector2.from_angle(a) * _hasard.randf_range(6.1, 6.9)
		_hortensia(_v3(q), _hasard.randf_range(0.75, 1.05), ROSES if i % 3 else BLANCS)
		_bougie(_v3(c + Vector2.from_angle(a + 0.2) * 5.4, 0.05), _hasard.randf_range(0.25, 0.45))
	for i in 12:
		var a := TAU * i / 12.0
		_bougie(_v3(c, 0.84) + Vector3(cos(a), 0, sin(a)) * 3.3, 0.2 + 0.12 * (i % 3))
		_nature(["fougere", "herbe_haute", "herbe"][i % 3] if ResourceLoader.exists(KIT + "fougere.res") else "herbe_haute",
				_v3(c + Vector2.from_angle(a + 0.22) * 4.3, 0.45), _hasard.randf_range(0.6, 0.95), a, 110.0)
	for s: float in [-1.0, 1.0]:
		var b := _ry(STATUE_ANGLE)
		_lanterne_papillon(_v3(c, 0.25) + b * Vector3(s * 3.4, 0, 3.6), 1.1, STATUE_ANGLE)


func _bougie(pied: Vector3, hauteur: float) -> void:
	_colonne_detail(0.13, hauteur, pied + Vector3(0, hauteur * 0.5, 0), "coussin")
	_boule_detail(Vector3(0.09, 0.2, 0.09), pied + Vector3(0, hauteur + 0.1, 0), "flamme")


# ---------------------------------------------------------------- le papillon géant

const AILE_HAUTE := [Vector2(0.35, 0.45), Vector2(0.95, 1.65), Vector2(2.05, 2.95), Vector2(3.5, 3.85), Vector2(4.95, 4.3), Vector2(6.0, 4.3),
		Vector2(6.0, 3.6), Vector2(5.3, 2.35), Vector2(4.6, 1.25), Vector2(3.85, 0.35), Vector2(3.3, 0.02), Vector2(1.9, 0.0), Vector2(0.45, 0.02)]
const AILE_BASSE := [Vector2(0.4, -0.05), Vector2(1.9, -0.08), Vector2(3.1, -0.22), Vector2(3.65, -0.95), Vector2(3.35, -1.85), Vector2(2.5, -2.35),
		Vector2(1.65, -2.1), Vector2(1.05, -1.4), Vector2(0.45, -0.5)]


func _papillon_geant() -> void:
	_statue = Node3D.new()
	_statue.name = "PapillonGeant"
	_statue.transform = Transform3D(_ry(STATUE_ANGLE), _v3(PlanLieux.ILE, STATUE_Y))
	add_child(_statue)

	for s: float in [-1.0, 1.0]:
		var aile := Node3D.new()
		aile.position = Vector3(s * 0.22, 0, 0)
		_statue.add_child(aile)
		_ailes.append(aile)
		var f := Fonte.new()
		var t := Transform3D(Basis.from_scale(Vector3(s, 1, 1)), Vector3.ZERO)
		for k in 2:
			_aile_geante(f, AILE_HAUTE if k == 0 else AILE_BASSE, float(k), t.translated(Vector3(0, 0, -0.10 * k)))
		for mat: String in f.tas:
			_objet(f.maillage(mat), mat, Transform3D(), aile)

	# Corps tourné dans l'or, tête, yeux, antennes en volute, et le cœur lumineux.
	var f := Fonte.new()
	var profil := PackedVector2Array([Vector2(0.02, -2.75), Vector2(0.13, -2.5), Vector2(0.2, -2.1), Vector2(0.17, -1.95), Vector2(0.25, -1.6), Vector2(0.21, -1.42),
			Vector2(0.3, -1.05), Vector2(0.25, -0.85), Vector2(0.33, -0.5), Vector2(0.24, -0.25), Vector2(0.4, 0.15), Vector2(0.42, 0.55), Vector2(0.3, 0.95), Vector2(0.17, 1.08),
			Vector2(0.28, 1.3), Vector2(0.24, 1.52), Vector2(0.02, 1.66)])
	f.poser(_tableaux(tourner(profil, 18)), "or")
	for s: float in [-1.0, 1.0]:
		var antenne := PackedVector3Array([Vector3(s * 0.1, 1.55, 0.05), Vector3(s * 0.28, 2.1, 0.12), Vector3(s * 0.62, 2.75, 0.18), Vector3(s * 1.12, 3.3, 0.2)])
		for k in 17:          # la volute du bout
			var a := PI - 0.3 - k * 0.45
			var r := 0.34 - k * 0.017
			antenne.append(Vector3(s * (1.47 + cos(a) * r), 3.36 + sin(a) * r, 0.2))
		f.poser(tube(antenne, 0.055, 0.025), "or")
		f.poser(_tableaux(_sphere_fine), "flamme", _t(antenne[antenne.size() - 1], Vector3.ONE * 0.16))
		f.poser(_tableaux(_sphere_fine), "flamme", _t(Vector3(s * 0.17, 1.4, 0.18), Vector3.ONE * 0.13))
		# Ferronnerie du socle : deux volutes qui portent les ailes.
		var volute := PackedVector3Array()
		for k in 20:
			var a := -PI * 0.5 + k * 0.36
			var r := 0.75 - k * 0.032
			volute.append(Vector3(s * (1.15 + cos(a) * r), -2.2 + sin(a) * r, -0.15))
		f.poser(tube(PackedVector3Array([Vector3(s * 0.1, -2.9, -0.15), Vector3(s * 0.6, -2.96, -0.15)]) + volute, 0.07, 0.03), "or")
	for y: float in [0.35, -0.02, -0.68, -1.23, -1.78]:
		f.poser(_tableaux(_sphere_fine), "flamme", _t(Vector3(0, y, 0.30 if y > -0.1 else 0.22), Vector3(0.2, 0.2, 0.14)))
	f.poser(_tableaux(_cylindre(0.9, 1.2, 0.34, 24)), "or", _t(Vector3(0, -2.95, 0), Vector3.ONE))
	f.poser(_tableaux(_anneau(1.06, 0.05)), "liseuse", _t(Vector3(0, -2.82, 0), Vector3.ONE))
	for mat: String in f.tas:
		_objet(f.maillage(mat), mat, Transform3D(), _statue)
	_boite_solide(Vector3(1.4, 4.0, 1.0), Transform3D(_ry(STATUE_ANGLE), _v3(PlanLieux.ILE, 2.6)))
	_statue_lueur = _lueur(Vector3(0, 0.6, 2.6), Color("ff9a3c"), 3.0, 17.0, _statue)
	_poser_ailes(0.28)


## Une aile : verre en éventail depuis le corps, contour et nervures d'or, petites lumières sur le bord.
func _aile_geante(f: Fonte, contour: Array, genre: float, t: Transform3D) -> void:
	var bord := _courbe(contour, 0.22)
	var racine: Vector2 = Vector2(0.12, 0.25) if genre < 0.5 else Vector2(0.12, -0.15)
	var bombe := func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, 0.16 * sin(minf(p.x / 6.0, 1.0) * PI) - 0.10 * genre)
	var longueurs := PackedFloat32Array([0.0])
	for i in range(1, bord.size()):
		longueurs.append(longueurs[i - 1] + bord[i].distance_to(bord[i - 1]))
	var total := longueurs[longueurs.size() - 1]
	var lignes: Array[PackedVector3Array] = []
	var uvs: Array[PackedVector2Array] = []
	for j in 9:
		var r := j / 8.0
		var l := PackedVector3Array()
		var u := PackedVector2Array()
		for i in bord.size():
			l.append(bombe.call(racine.lerp(bord[i], r)))
			u.append(Vector2(r, longueurs[i] / total))
		lignes.append(l)
		uvs.append(u)
	f.poser(grille(lignes, uvs), "aile_geante", t, Color.WHITE, Vector2(genre, 0))
	var contour3 := PackedVector3Array()
	for p in bord:
		contour3.append(bombe.call(p))
	f.poser(tube(contour3, 0.075), "or", t)
	# Nervures en relief, aux mêmes endroits que dans le verre.
	var n := 9 if genre < 0.5 else 7
	for k in range(1, n):
		var cible := total * k / n
		var i := 0
		while i < longueurs.size() - 2 and longueurs[i + 1] < cible:
			i += 1
		var p := bord[i].lerp(bord[i + 1], (cible - longueurs[i]) / maxf(longueurs[i + 1] - longueurs[i], 0.001))
		var ligne := PackedVector3Array()
		for j in 7:
			ligne.append((bombe.call(racine.lerp(p, j / 6.0)) as Vector3))
		f.poser(tube(ligne, 0.05, 0.028, 5), "or", t)
	# Petites lumières le long du bord.
	var suivante := 0.4
	for i in bord.size():
		if longueurs[i] >= suivante and bord[i].x > 0.7:
			suivante = longueurs[i] + 0.62
			f.poser(_tableaux(_sphere_unite), "flamme", t * _t(contour3[i] + Vector3(0, 0, 0.05), Vector3.ONE * 0.13))


func _poser_ailes(ouverture: float) -> void:
	_ailes[0].basis = Basis(Vector3.UP, ouverture)
	_ailes[1].basis = Basis(Vector3.UP, -ouverture)


# ---------------------------------------------------------------- jets d'eau

func _jets() -> void:
	var b := _ry(STATUE_ANGLE)
	var f := Fonte.new()
	var pieds := PackedVector4Array()
	var pied := func(u: float, v: float) -> Vector3: return _v3(PlanLieux.ILE, PlanLieux.EAU) + b * Vector3(u, 0, v)
	for s: float in [-1.0, 1.0]:
		var k := 0.0
		for j: Array in [[10.6, -1.6, 8.8], [12.8, -0.4, 7.2], [14.4, 1.4, 5.2]]:
			var p: Vector3 = pied.call(s * j[0], j[1])
			_jet_droit(f, p, j[2], k)
			pieds.append(Vector4(p.x, p.z, 1.5, 0))
			k += 0.17
		# L'éventail d'arcs, qui retombe de part et d'autre.
		for i in 7:
			var u := i / 6.0
			var depart: Vector3 = pied.call(s * 10.4, 1.4)
			var arrivee: Vector3 = pied.call(s * lerpf(7.2, 14.2, u), lerpf(4.0, 3.2, sin(u * PI)) - 0.6 * u)
			_jet_arc(f, depart, arrivee, lerpf(2.4, 3.9, sin(u * PI)), 0.3 + u * 0.3)
		_jets_lueurs.append(_lueur(pied.call(s * 11.0, 2.0) + Vector3(0, 1.3, 0), Color("ffb8a0"), 2.0, 12.0))
	# Petits jets dorés derrière le papillon.
	for u: float in [-6.4, -3.8, 3.8, 6.4]:
		var q := Vector2(u, -sqrt(10.0 * 10.0 - u * u))
		_jet_droit(f, pied.call(q.x, q.y), 4.2 - absf(u) * 0.2, 0.6 + absf(u) * 0.05)
	var mi := _objet(f.maillage("jet"), "jet", Transform3D())
	mi.name = "Jets"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(_m["eau_papillons"] as ShaderMaterial).set_shader_parameter("jets", pieds)


func _jet_droit(f: Fonte, pied: Vector3, hauteur: float, phase: float) -> void:
	var large := hauteur * 0.13 + 0.35
	for k in 3:
		var d := Vector3(cos(PI * k / 3.0), 0, sin(PI * k / 3.0)) * large
		var haut := pied + Vector3(0, hauteur, 0)
		f.poser(grille([PackedVector3Array([pied - d, pied + d]), PackedVector3Array([haut - d, haut + d])] as Array[PackedVector3Array]), "jet",
				Transform3D(), Color.WHITE, Vector2(phase, 0))


func _jet_arc(f: Fonte, a: Vector3, b: Vector3, hauteur: float, phase: float) -> void:
	var d := (b - a) * Vector3(1, 0, 1)
	var cote := Vector3(-d.z, 0, d.x).normalized() * 0.16
	var dessus := Vector3(0, 0.16, 0)
	for e: Vector3 in [cote, dessus]:
		var lignes: Array[PackedVector3Array] = []
		for i in 15:
			var u := i / 14.0
			var p := a.lerp(b, u) + Vector3(0, 4.0 * hauteur * u * (1.0 - u), 0)
			lignes.append(PackedVector3Array([p - e * (0.6 + u), p + e * (0.6 + u)]))
		f.poser(grille(lignes), "jet", Transform3D(), Color.WHITE, Vector2(phase, 1))


# ---------------------------------------------------------------- ponts et sentier

func _ponts() -> void:
	_pont(PlanLieux.ILE + PONT_ILE * PONT_ILE_DEBUT, PlanLieux.ILE + PONT_ILE * PONT_ILE_FIN, PONT_ILE_H, 8.2, 3.0, true)
	_pont(Vector2(149.2, -60.4), Vector2(163.2, -60.4), 1.6, 4.6, 2.6, false)

	# Le sentier du tour du lac, de la promenade au nord à la promenade au sud.
	var c := PlanLieux.LAC
	var nord := PackedVector2Array([Vector2(114.5, -51.0), Vector2(121.0, -51.5)])
	for a: float in [-2.42, -2.15, -1.95]:
		nord.append(c + Vector2.from_angle(a) * 40.0)
	nord.append(Vector2(149.4, -60.4))
	_chemin(nord, 2.4, "dalles_claires", false)
	var sud := PackedVector2Array([Vector2(163.0, -60.4)])
	for i in 13:
		sud.append(c + Vector2.from_angle(lerpf(-1.2, 2.55, i / 12.0)) * 40.6)
	sud.append(Vector2(117.5, 2.2))
	sud.append(Vector2(114.4, 3.0))
	_chemin(sud, 2.4, "dalles_claires", false)
	var bout := PlanLieux.ILE + PONT_ILE * PONT_ILE_FIN
	_chemin(PackedVector2Array([bout - PONT_ILE * 0.6, bout + PONT_ILE * 2.0, bout + PONT_ILE * 4.4]), 2.6, "dalles_claires", false)


## Pont arqué de pierre claire : tablier en dos d'âne, une grande arche, garde-corps blanc à croisillons et lisse d'or.
func _pont(a: Vector2, b: Vector2, hauteur: float, demi_arche: float, largeur: float, orne: bool) -> void:
	var longueur := a.distance_to(b)
	var d := (b - a) / longueur
	var base := _ry(atan2(d.x, d.y))                      # +Z du pont = de a vers b
	var centre := _v3((a + b) * 0.5)
	var dos := func(z: float) -> float: return PONT_Y - 0.04 + hauteur * 0.5 * (1.0 + cos(TAU * z / longueur))
	var voute := func(z: float) -> float:
		if absf(z) >= demi_arche:
			return -1.6
		return minf(PlanLieux.EAU - 0.2 + (hauteur - 0.45 + 0.7) * sqrt(1.0 - z * z / (demi_arche * demi_arche)), float(dos.call(z)) - 0.38)
	var zs := PackedFloat32Array()
	for i in 41:
		zs.append(longueur * (i / 40.0 - 0.5))
	for z: float in [-demi_arche - 0.01, -demi_arche + 0.01, -demi_arche * 0.97, demi_arche * 0.97, demi_arche - 0.01, demi_arche + 0.01]:
		zs.append(z)
	zs.sort()
	var dessus: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var dessous: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	var faces: Array[Array] = []
	var l := largeur * 0.5
	for s: float in [-1.0, 1.0]:
		var bas := PackedVector3Array()
		var haut := PackedVector3Array()
		for z in zs:
			bas.append(Vector3(s * l, voute.call(z), z))
			haut.append(Vector3(s * l, dos.call(z), z))
		# Le côté visible d'une grille est (ligne suivante) × (colonne suivante) : on choisit l'ordre des lignes.
		var lignes: Array[PackedVector3Array] = [bas, haut]
		if s < 0.0:
			lignes.reverse()
		faces.append(lignes)
	for z in zs:
		for k in 2:
			var s := -1.0 if k == 0 else 1.0
			dessus[1 - k].append(Vector3(s * l, dos.call(z), z))
			dessous[k].append(Vector3(s * l, voute.call(z), z))
	var f := Fonte.new()
	for lignes: Array in faces:
		f.poser(grille(lignes as Array[PackedVector3Array]), "marbre_dore")
	f.poser(grille(dessous), "marbre_dore")
	f.poser(grille(dessus), "planche_claire")
	# Archivolte et bandeau en or le long du tablier.
	for s: float in [-1.0, 1.0]:
		var arc := PackedVector3Array()
		var bandeau := PackedVector3Array()
		var lumiere := PackedVector3Array()
		for z in zs:
			if absf(z) < demi_arche:
				arc.append(Vector3(s * (l + 0.02), voute.call(z), z))
			bandeau.append(Vector3(s * (l + 0.03), float(dos.call(z)) - 0.02, z))
			lumiere.append(Vector3(s * (l - 0.16), float(dos.call(z)) + 0.03, z))
		f.poser(tube(arc, 0.09), "marbre")
		f.poser(tube(bandeau, 0.08), "marbre")
		f.poser(tube(lumiere, 0.028, -1.0, 5), "liseuse")
		# Garde-corps : potelets, croisillons, lisse d'or.
		var lisse := PackedVector3Array()
		var n := roundi(longueur / 1.25)
		for i in n + 1:
			var z := longueur * (float(i) / n - 0.5) * 0.985
			var y: float = dos.call(z)
			lisse.append(Vector3(s * (l - 0.04), y + 0.98, z))
			f.poser(_tableaux(_boite_unite), "acier_blanc", _t(Vector3(s * (l - 0.04), y + 0.48, z), Vector3(0.09, 0.98, 0.09)))
			if i > 0:
				var z0 := longueur * (float(i - 1) / n - 0.5) * 0.985
				var y0: float = dos.call(z0)
				for e: Array in [[0.12, 0.9], [0.9, 0.12]]:
					f.poser(tube(PackedVector3Array([Vector3(s * (l - 0.04), y0 + e[0], z0), Vector3(s * (l - 0.04), y + e[1], z)]), 0.025, -1.0, 4), "or")
				var milieu := Vector3(s * (l - 0.04), (y + y0) * 0.5 + 0.51, (z + z0) * 0.5)
				var rond := PackedVector3Array()
				for q in 11:
					rond.append(milieu + Vector3(0, sin(TAU * q / 10.0), cos(TAU * q / 10.0)) * 0.16)
				f.poser(tube(rond, 0.025, -1.0, 4), "or")
		f.poser(tube(lisse, 0.055), "or")
	for mat: String in f.tas:
		_objet(f.maillage(mat), mat, Transform3D(base, centre))

	# Solide : tablier et garde-corps en tronçons.
	var troncons := 14
	for i in troncons:
		var z0 := longueur * (float(i) / troncons - 0.5)
		var z1 := longueur * (float(i + 1) / troncons - 0.5)
		var p0 := Vector3(0, dos.call(z0), z0)
		var p1 := Vector3(0, dos.call(z1), z1)
		var bb := Basis.looking_at((p1 - p0).normalized(), Vector3.UP)
		var taille := (p1 - p0).length() + 0.05
		var t := Transform3D(base, centre)
		_boite_solide(Vector3(largeur, 0.36, taille), t * Transform3D(bb, (p0 + p1) * 0.5 - bb.y * 0.18))
		for s: float in [-1.0, 1.0]:
			_boite_solide(Vector3(0.12, 1.1, taille), t * Transform3D(bb, (p0 + p1) * 0.5 + Vector3(s * (l - 0.04), 0.5, 0)))
	# Les piles, sous l'eau et dans la berge (les gondoles et les nageurs ne les traversent pas).
	for s: float in [-1.0, 1.0]:
		var long := longueur * 0.5 - demi_arche
		_boite_solide(Vector3(largeur, 1.5, long), Transform3D(base, centre + base * Vector3(0, -0.85, s * (demi_arche + long * 0.5))))

	# Lanternes aux quatre bouts, papillon d'or au milieu, glycine sur la lisse.
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var p := centre + base * Vector3(s * (l + 0.25), 0, e * (longueur * 0.5 - 0.5))
			_bloc(Vector3(0.5, 1.15, 0.5), p + Vector3(0, 0.5, 0), "marbre", true, base)
			_bloc(Vector3(0.62, 0.1, 0.62), p + Vector3(0, 1.12, 0), "or", false, base)
			_lanterne_papillon(p + Vector3(0, 1.16, 0), 0.85, atan2(d.x, d.y))
		_papillon(centre + base * Vector3(s * (l + 0.12), float(dos.call(0.0)) + 0.45, 0), base * _ry(s * PI * 0.5), 1.9 if orne else 1.2, 0.15, false)
		if orne:
			if s > 0.0:
				_lueur(centre + Vector3(0, float(dos.call(0.0)) + 1.2, 0), OR_CHAUD, 1.6, 9.0)
			for e: float in [-1.0, 1.0]:
				var ligne := PackedVector3Array()
				for i in 6:
					var z := e * lerpf(5.5, longueur * 0.5 - 1.0, i / 5.0)
					ligne.append(centre + base * Vector3(s * (l + 0.05), float(dos.call(z)) + 0.95, z))
				_guirlande(ligne, 1.5, 0.6)


# ---------------------------------------------------------------- fleurs, arbres, nénuphars

func _flore() -> void:
	# Premier plan de la vue du quai : hortensias le long de la rive ouest.
	for z: float in [-18.6, -16.7, -14.9, -13.0, -11.2, -9.3, -7.4, -5.4, -26.0, -27.9]:
		var rive := PlanLieux.LAC.x - sqrt(pow(31.6, 2.0) - pow(z + 22.0, 2.0))
		_hortensia(Vector3(rive - 0.5 + _hasard.randf_range(-0.4, 0.3), _sol(rive - 0.5, z) - 0.1, z), _hasard.randf_range(1.0, 1.4))
	for z: float in [-18.2, -25.8]:
		_hortensia(Vector3(119.0, 0, z), 1.3, BLANCS)
		_hortensia(Vector3(121.6, 0, z + signf(z + 22.0) * 0.5), 1.1)
	# Au pied des kiosques.
	for e: Array in [[GRAND_KIOSQUE, 6.9, [2.5, 3.2, 3.9, -2.0, -2.6]], [PETIT_KIOSQUE_N, 5.1, [0.3, 1.5]], [PETIT_KIOSQUE_S, 5.1, [0.2, 2.2]]]:
		for a: float in e[2]:
			var p: Vector2 = e[0] + Vector2.from_angle(a) * float(e[1])
			if PlanLieux.distance_rive(p) > 0.3:
				_hortensia(_v3(p), _hasard.randf_range(1.0, 1.3))
	# Le reste de la rive : touffes basses, plus légères (pas de boules de fleurs en relief).
	for i in 46:
		var a := TAU * (i + _hasard.randf_range(-0.3, 0.3)) / 46.0
		var p := PlanLieux.LAC + Vector2.from_angle(a) * (PlanLieux.rayon_lac(a) + _hasard.randf_range(0.7, 1.6))
		if not _rive_libre(p, 1.6):
			continue
		for k in 5:
			var e := Vector3(_hasard.randf_range(-1.1, 1.1), _hasard.randf_range(0.15, 0.5), _hasard.randf_range(-1.1, 1.1))
			_feuillage(_v3(p) + e, _hasard.randf_range(0.9, 1.3), e, 1.0 if k % 2 else 0.0)
		if i % 3 == 0:
			_rocher(_v3(p + Vector2.from_angle(a + PI) * 1.8, -0.25), _hasard.randf_range(0.6, 1.1), false)
		elif i % 3 == 1:
			_nature("herbe_haute", _v3(p + Vector2.from_angle(a + PI) * 1.0, -0.2), _hasard.randf_range(0.8, 1.2), a, 110.0)

	# Arbres : glycines penchées près du quai (elles encadrent la vue), grands arbres tout autour.
	for e: Array in [[Vector2(123.2, -11.5), 7.6], [Vector2(121.2, -29.6), 7.2], [Vector2(126.2, 0.4), 8.2], [Vector2(142.8, 14.2), 7.4], [Vector2(184.6, 8.6), 7.8],
			[Vector2(192.6, -38.0), 7.6], [Vector2(181.8, -54.6), 7.0], [Vector2(138.2, -56.4), 7.6]]:
		_arbre_glycine(e[0], e[1])
	for i in 24:
		var a := TAU * i / 24.0 + 0.05
		var p := PlanLieux.LAC + Vector2.from_angle(a) * _hasard.randf_range(42.2, 43.4)
		if p.x < 119.0 or not _rive_libre(p, 2.6):
			continue
		_arbre_kit(["arbre_5"], _v3(p),_hasard.randf_range(7.0, 10.5), [Color.WHITE, Color("6f8a46"), Color("8f9a50"), Color("e7a3cf")][i % 4])

	# Étendards face au lac.
	for a: float in [-0.28, 0.98, 1.75, -1.95]:
		var p := PlanLieux.LAC + Vector2.from_angle(a) * (PlanLieux.rayon_lac(a) + 1.7)
		_etendard(_v3(p), _ry(atan2(PlanLieux.LAC.x - p.x, PlanLieux.LAC.y - p.y)), 5.0)

	# Nénuphars et lotus, hors du trajet des gondoles.
	for e: Array in nenuphars():
		_nenuphars(e[0], e[1], e[2])


## Bouquets de nénuphars : [centre, nombre de feuilles, lotus].
static func nenuphars() -> Array:
	return [[Vector2(134.2, -1.6), 4, 1], [Vector2(136.4, 1.4), 4, 2], [Vector2(134.4, 5.2), 5, 2], [Vector2(147.0, 6.0), 5, 2], [Vector2(138.4, -46.8), 5, 2],
			[Vector2(150.0, -51.0), 5, 2], [Vector2(186.0, -13.5), 4, 2], [Vector2(187.0, -33.0), 5, 2], [Vector2(163.0, 6.4), 4, 2], [Vector2(166.5, -50.8), 4, 1]]


## Vrai si p (sur la rive) est à `marge` m au moins de ce qu'on a construit.
func _rive_libre(p: Vector2, marge: float) -> bool:
	var bout := PlanLieux.ILE + PONT_ILE * (PONT_ILE_FIN + 4.5)
	var sentier := p.distance_to(PlanLieux.LAC)
	return PlanLieux.distance_promenade(p) > 2.6 + marge and PlanLieux.distance_rive(p) > 0.1 \
			and p.distance_to(GRAND_KIOSQUE) > 6.2 + marge and p.distance_to(PETIT_KIOSQUE_N) > 4.4 + marge and p.distance_to(PETIT_KIOSQUE_S) > 4.4 + marge \
			and p.distance_to(Geometry2D.get_closest_point_to_segment(p, PlanLieux.ILE, bout)) > 1.7 + marge \
			and not (p.x < QUAI_E + marge and p.y > -24.0 - marge and p.y < -20.0 + marge) \
			and (absf(sentier - 40.3) > 1.2 + marge * 0.4 or sentier < 38.0) \
			and not (p.y < -56.0 and absf(p.x - 156.0) < 9.0)


## Arbre tordu au feuillage mauve, chargé de grappes.
func _arbre_glycine(p: Vector2, hauteur: float) -> void:
	# Les beaux troncs tordus (10 000 triangles) sont gardés pour le côté du quai.
	_arbre_kit(["arbre_tordu_1"] if p.x < 130.0 else ["arbre_5"], _v3(p), hauteur,Color("b58ae0"))
	for i in 26:
		var a := _hasard.randf() * TAU
		var r := sqrt(_hasard.randf()) * hauteur * 0.36
		_grappe(_v3(p, hauteur * _hasard.randf_range(0.5, 0.72)) + Vector3(cos(a) * r, 0, sin(a) * r), _hasard.randf_range(0.9, 2.0), _hasard.randf_range(0.3, 0.45))
	for i in 12:
		var a := _hasard.randf() * TAU
		var r := hauteur * _hasard.randf_range(0.15, 0.36)
		var e := Vector3(cos(a) * r, 0, sin(a) * r)
		_feuillage(_v3(p, hauteur * _hasard.randf_range(0.58, 0.8)) + e, 1.4, e)


func _feuilles_geantes() -> void:
	var f := Fonte.new()
	f.poser(_tableaux(tourner(PackedVector2Array([Vector2(0.02, -0.1), Vector2(1.12, -0.06), Vector2(1.26, 0.18), Vector2(1.2, 0.18), Vector2(1.1, 0.0), Vector2(0.02, 0.02)]), 26)), "nenuphar")
	for k in 9:                # nervures
		var a := TAU * k / 9.0
		f.poser(tube(PackedVector3Array([Vector3(cos(a) * 0.1, 0.02, sin(a) * 0.1), Vector3(cos(a) * 1.1, 0.01, sin(a) * 1.1)]), 0.025, 0.012, 4), "nenuphar")
	f.poser(_tableaux(_anneau(1.24, 0.03)), "liseuse", _t(Vector3(0, 0.18, 0), Vector3(1, 0.6, 1)))
	var maillages := {}
	for mat: String in f.tas:
		maillages[mat] = f.maillage(mat)
	for p: Vector2 in FEUILLES + [LOTUS]:
		var n := Node3D.new()
		n.position = _v3(p, FEUILLE_Y)
		add_child(n)
		var taille := 1.0 if p != LOTUS else 1.5
		for mat: String in maillages:
			_objet(maillages[mat], mat, Transform3D(Basis.from_scale(Vector3(taille, 1, taille)), Vector3.ZERO), n)
		_feuilles.append(n)
		_feuilles_repos.append(0.0)
		var forme := CylinderShape3D.new()
		forme.radius = 1.12 * taille
		forme.height = 0.2
		_solide(forme, Transform3D(Basis(), _v3(p, FEUILLE_Y - 0.1)))
	_lotus(_v3(nenuphars()[0][0], PlanLieux.EAU + 0.04), 0.7)
	_lotus_noeud = Node3D.new()
	_lotus_noeud.position = _v3(LOTUS, FEUILLE_Y + 0.02)
	_lotus_noeud.scale = Vector3(0.42, 1.25, 0.42)            # en bouton : il s'ouvre quand on arrive
	add_child(_lotus_noeud)
	_objet(_meshes["lotus"], "lotus", Transform3D(Basis.from_scale(Vector3.ONE * 2.7), Vector3.ZERO), _lotus_noeud)
	_objet(_meshes["lotus"], "lotus", Transform3D(_ry(0.3).scaled(Vector3(1.7, 2.6, 1.7)), Vector3.ZERO), _lotus_noeud)
	_objet(_sphere_fine, "or_lumineux", _t(Vector3(0, 0.35, 0), Vector3(0.45, 0.4, 0.45)), _lotus_noeud)
	_lotus_lueur = _lueur(_v3(LOTUS, 1.0), Color("ff9ad8"), 0.7, 7.0)


# ---------------------------------------------------------------- les gondoles

## Demi-largeur de la coque, hauteur du bord et de la quille, à la place z (de -4,2 à l'arrière à 4,2 à l'avant).
static func _coque_large(z: float) -> float:
	return 1.36 * pow(maxf(0.0, 1.0 - pow(absf(z) / 4.2, 2.4)), 0.75)


static func _coque_bord(z: float, tribord: bool) -> float:
	var t := absf(z) / 4.2
	var y := 0.44 + (1.25 if z > 0.0 else 0.95) * pow(t, 3.4)
	return lerpf(0.0, y, smoothstep(0.92, 1.4, absf(z))) if tribord else y      # tribord (côté quai) : l'ouverture


func _gondoles() -> void:
	var f := Fonte.new()
	_dessiner_gondole(f)
	var maillages := {}
	for mat: String in f.tas:
		maillages[mat] = f.maillage(mat)
	for k in NB_BARQUES:
		var b := AnimatableBody3D.new()
		b.name = "Gondole_%d" % (k + 1)
		b.sync_to_physics = false
		b.transform = place_barque(_chemin_eau, avancement(heure_essai if heure_essai >= 0.0 else PlanLieux.horloge(), k))
		var vue := Node3D.new()
		b.add_child(vue)
		for mat: String in maillages:
			_objet(maillages[mat], mat, Transform3D(), vue)
		# Solide : plancher (jusqu'à la quille), planche d'accès, bords, bouts, banquettes.
		for s: Array in [[Vector3(2.2, 0.9, 5.4), Vector3(0, -0.45, 0)], [Vector3(1.3, 0.8, 2.2), Vector3(0, -0.3, 3.2)], [Vector3(1.3, 0.8, 2.2), Vector3(0, -0.3, -3.2)],
				[Vector3(0.7, 0.2, 1.8), Vector3(-1.36, -0.1, 0)],
				[Vector3(0.16, 0.75, 6.0), Vector3(1.24, 0.2, 0)], [Vector3(0.16, 0.75, 1.9), Vector3(-1.24, 0.2, 2.05)], [Vector3(0.16, 0.75, 1.9), Vector3(-1.24, 0.2, -2.05)],
				[Vector3(1.5, 1.3, 0.3), Vector3(0, 0.5, 3.35)], [Vector3(1.5, 1.2, 0.3), Vector3(0, 0.4, -3.35)],
				[Vector3(1.7, 0.42, 0.75), Vector3(0, 0.21, -2.5)], [Vector3(0.55, 0.42, 2.9), Vector3(0.86, 0.21, -0.3)], [Vector3(1.5, 0.42, 0.6), Vector3(0, 0.21, 2.6)]]:
			var forme := BoxShape3D.new()
			forme.size = s[0]
			var c := CollisionShape3D.new()
			c.shape = forme
			c.position = s[1]
			b.add_child(c)
		_barques_lueur.append(_lueur(Vector3(0, 1.75, 0), OR_CHAUD, 1.7, 7.0, vue))
		add_child(b)
		_barques.append(b)
		_barques_vue.append(vue)
		_barques_avant.append(0.0)
		_barques_pres.append(false)


func _dessiner_gondole(f: Fonte) -> void:
	var boule := _tableaux(_sphere_unite)
	var cube := _tableaux(_boite_unite)
	# Coque (dedans et dehors : le matériau est visible des deux côtés).
	(_m["barque"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	for s: float in [-1.0, 1.0]:
		var lignes: Array[PackedVector3Array] = []
		var lisse := PackedVector3Array()
		var filet := PackedVector3Array()
		for i in 35:
			var z := lerpf(-4.2, 4.2, i / 34.0)
			var l := _coque_large(z)
			var haut := _coque_bord(z, s < 0.0)
			var bas := -0.95 + 0.95 * pow(absf(z) / 4.2, 3.0)
			var ligne := PackedVector3Array()
			for j in 8:
				var q := j / 7.0 * PI * 0.5
				ligne.append(Vector3(s * l * pow(sin(q), 0.75), lerpf(bas, haut, 1.0 - cos(q)), z))
			lignes.append(ligne)
			lisse.append(Vector3(s * (l + 0.02), haut, z))
			if absf(z) > 1.3 or s > 0.0:
				filet.append(Vector3(s * (l * 0.985 + 0.02), lerpf(bas, haut, 0.72), z))
		if s > 0.0:
			lignes.reverse()
		f.poser(grille(lignes), "barque")
		f.poser(tube(lisse, 0.062), "or")
		if s > 0.0:
			f.poser(tube(filet, 0.03, -1.0, 5), "or")
		# Rinceaux d'or et emblème papillon sur les flancs, à l'avant et à l'arrière.
		for e: float in [-1.0, 1.0]:
			for k in 3:
				var zc := e * (1.75 + k * 0.62)
				var volute := PackedVector3Array()
				for q in 15:
					var a := q * 0.5 + k * 2.1
					var r := 0.24 - q * 0.013
					var z := zc + cos(a) * r * e
					var haut := _coque_bord(z, s < 0.0)
					volute.append(Vector3(s * (_coque_large(z) * 0.97 + 0.04), haut * 0.5 - 0.02 + sin(a) * r * 0.8, z))
				f.poser(tube(volute, 0.026, 0.012, 4), "or")
			var zp := e * 3.35
			var dehors := Vector3(s * 0.86, 0.05, e * 0.5).normalized()
			var base := Basis.looking_at(-dehors, Vector3.UP)
			var l := 0.46
			for aile: float in [-1.0, 1.0]:
				f.poser(_tableaux(_aile), "aile_or", Transform3D(base * Basis(Vector3.UP, -aile * 0.1) * Basis.from_scale(Vector3(aile * l, l * 1.2, 1.0)),
						Vector3(s * (_coque_large(zp) + 0.10), _coque_bord(zp, false) * 0.62, zp + e * 0.06)))

	# Proue et poupe en volute.
	for e: Array in [[1.0, 0.44 + 1.25, 0.40, 22], [-1.0, 0.44 + 0.95, 0.24, 18]]:
		var sens: float = e[0]
		var ligne := PackedVector3Array([Vector3(0, -0.35, sens * 3.86), Vector3(0, 0.1, sens * 4.12), Vector3(0, float(e[1]) * 0.55, sens * 4.26), Vector3(0, float(e[1]), sens * 4.42)])
		var rayon: float = e[2]
		var centre := Vector3(0, float(e[1]) + rayon * 0.9, sens * (4.44 - rayon))
		for k in int(e[3]):
			var a := k * 0.42
			var r := rayon * (1.0 - k / float(e[3]) * 0.85)
			ligne.append(centre + Vector3(0, sin(a) * r, sens * cos(a) * r))
		f.poser(tube(ligne, 0.12, 0.05, 8), "or")
		f.poser(boule, "or", _t(centre, Vector3.ONE * rayon * 0.5))

	# Plancher de bois, planche d'accès.
	var planches: Array[PackedVector3Array] = []
	for i in 15:
		var z := lerpf(-3.5, 3.5, i / 14.0)
		# Largeur de la coque à la hauteur du plancher (elle se resserre vers la quille).
		var bas := -0.95 + 0.95 * pow(absf(z) / 4.2, 3.0)
		var q := acos(1.0 + bas / (_coque_bord(z, false) - bas))
		var l := _coque_large(z) * pow(sin(q), 0.75) * 0.985
		planches.append(PackedVector3Array([Vector3(-l, 0, z), Vector3(l, 0, z)]))
	planches.reverse()
	var bois := Color("8a5a3a")
	var creme := Color("f1dcc4")
	var violet := Color("7a3390")
	f.poser(grille(planches), "garni_mobile", Transform3D(), bois)
	f.poser(cube, "garni_mobile", _t(Vector3(-1.4, -0.035, 0), Vector3(0.62, 0.07, 1.7)), bois)
	for z: float in [-0.87, 0.87]:
		f.poser(cube, "or", _t(Vector3(-1.4, -0.02, z), Vector3(0.64, 0.09, 0.05)))

	# Banquettes et coussins.
	for s: Array in [[Vector3(1.7, 0.3, 0.75), Vector3(0, 0.2, -2.5)], [Vector3(0.55, 0.3, 2.9), Vector3(0.86, 0.2, -0.3)], [Vector3(1.5, 0.3, 0.6), Vector3(0, 0.2, 2.6)]]:
		f.poser(cube, "garni_mobile", _t(s[1], s[0]), creme)
		f.poser(cube, "or", _t((s[1] as Vector3) * Vector3(1, 0, 1) + Vector3(0, 0.04, 0), (s[0] as Vector3) * Vector3(1.02, 0, 1.02) + Vector3(0, 0.07, 0)))
	f.poser(cube, "garni_mobile", _t(Vector3(0, 0.58, -2.84), Vector3(1.5, 0.5, 0.16)), creme)
	f.poser(cube, "garni_mobile", _t(Vector3(1.12, 0.52, -0.3), Vector3(0.14, 0.4, 2.8)), creme)
	var n := 0
	for p: Vector3 in [Vector3(-0.5, 0.55, -2.65), Vector3(0.0, 0.55, -2.65), Vector3(0.5, 0.55, -2.65), Vector3(0.95, 0.54, -1.3), Vector3(0.95, 0.54, -0.6),
			Vector3(0.95, 0.54, 0.1), Vector3(0.95, 0.54, 0.8), Vector3(-0.4, 0.54, 2.7), Vector3(0.2, 0.54, 2.7)]:
		var lateral := absf(p.x) > 0.9
		f.poser(_tableaux(_sphere_fine), "garni_mobile", _t(p, Vector3(0.46, 0.42, 0.22), _ry(PI * 0.5) if lateral else Basis()), violet if n % 2 == 0 else Color("e8b48c"))
		n += 1

	# Dais de vitrail violet sur quatre colonnettes, franges, lanternes aux coins, fleurs.
	var toit := func(x: float, z: float) -> Vector3:
		var u := absf(x)
		var v := absf(z)
		return Vector3(x * 1.42, 2.08 + 0.42 * (1.0 - pow(u, 1.7)) * (1.0 - v * v * 0.75) + 0.14 * pow(u * v, 3.0), z * 1.95)
	for px in 2:
		for pz in 3:
			var lignes: Array[PackedVector3Array] = []
			for j in 7:
				var z := lerpf(-1.0, 1.0, (pz + j / 6.0) / 3.0)
				var ligne := PackedVector3Array()
				for i in 7:
					ligne.append(toit.call(lerpf(-1.0, 1.0, (px + i / 6.0) / 2.0), z))
				lignes.append(ligne)
			lignes.reverse()
			f.poser(grille(lignes), "vitrail_dome")
	for z: float in [-1.0, -1.0 / 3.0, 1.0 / 3.0, 1.0]:
		var arc := PackedVector3Array()
		for i in 13:
			arc.append(toit.call(lerpf(-1.0, 1.0, i / 12.0), z) + Vector3(0, 0.01, 0))
		f.poser(tube(arc, 0.04, -1.0, 5), "or")
	for x: float in [-1.0, 0.0, 1.0]:
		var arc := PackedVector3Array()
		for i in 13:
			arc.append(toit.call(x, lerpf(-1.0, 1.0, i / 12.0)) + Vector3(0, 0.01, 0))
		f.poser(tube(arc, 0.04, -1.0, 5), "or")
	f.poser(boule, "or", _t(Vector3(0, 2.56, 0), Vector3(0.2, 0.2, 0.2)))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f.poser(_tableaux(_cyl_unite), "or", _t(Vector3(x * 1.12, 1.15, z * 1.5), Vector3(0.07, 2.1, 0.07)))
			var coin: Vector3 = toit.call(x, z)
			f.poser(_tableaux(_cyl_unite), "flamme", _t(coin - Vector3(0, 0.42, 0), Vector3(0.15, 0.22, 0.15)))
			f.poser(_tableaux(_cone_unite), "or", _t(coin - Vector3(0, 0.25, 0), Vector3(0.26, 0.14, 0.26)))
			f.poser(_tableaux(_cyl_unite), "or", _t(coin - Vector3(0, 0.55, 0), Vector3(0.22, 0.04, 0.22)))
			f.poser(_tableaux(_cyl_unite), "or", _t(coin - Vector3(0, 0.1, 0), Vector3(0.02, 0.2, 0.02)))
	for i in 22:
		var a := TAU * i / 22.0
		var p: Vector3 = toit.call(clampf(cos(a) * 1.25, -1.0, 1.0), clampf(sin(a) * 1.25, -1.0, 1.0))
		f.poser(boule, "fleur_boule", _t(p + Vector3(0, 0.03 - 0.1 * (i % 2), 0), Vector3.ONE * _hasard.randf_range(0.16, 0.3)), ROSES[i % ROSES.size()].srgb_to_linear())
	for i in 6:
		f.poser(boule, "fleur_boule", _t(toit.call(_hasard.randf_range(-0.2, 0.2), _hasard.randf_range(-0.35, 0.35)) + Vector3(0, 0.08, 0), Vector3.ONE * 0.32), ROSES[i % 4].srgb_to_linear())


# ---------------------------------------------------------------- vie du lieu

func _vie() -> void:
	# Quatre émetteurs : papillons d'or au-dessus du lac, lucioles, bruine des deux gerbes.
	var papillons := _particules(26, 9.0, _v3(PlanLieux.LAC, 2.2), Vector3(28, 1.6, 26), _quad_maillage(0.26, _mat_papillon(Color("ffc657"), 2.6)), Vector3(0, 0.02, 0), 0.7)
	papillons.name = "PapillonsDuLac"
	_particules(70, 6.0, _v3(PlanLieux.LAC, 1.0), Vector3(32, 1.2, 30), _quad_maillage(0.06, _mat_halo(Color(2.2, 1.5, 0.6))), Vector3(0, 0.05, 0), 0.25)
	for l in _jets_lueurs:
		var p := _particules(34, 2.2, l.position + Vector3(0, 0.4, 0), Vector3(2.4, 1.2, 2.4), _quad_maillage(1.5, _mat_halo(Color(1.0, 0.82, 0.78, 0.05), false)), Vector3(0, -0.35, 0), 0.6)
		p.direction = Vector3.UP


func _ready() -> void:
	_poser_barques(0.0)


func _physics_process(delta: float) -> void:
	_poser_barques(delta)
	_rebondir(delta)


## L'heure avance avec le jeu (mouvement régulier) et se recale doucement sur l'horloge commune.
func _poser_barques(delta: float) -> void:
	var vraie := heure_essai if heure_essai >= 0.0 else PlanLieux.horloge()
	if heure_essai >= 0.0:
		heure_essai += delta
	var ecart := vraie - _heure - delta
	if _heure < 0.0 or absf(ecart) > 1.5:
		_heure = vraie
	else:
		_heure += delta + ecart * 0.02
	for k in _barques.size():
		var av := avancement(_heure, k)
		var t := place_barque(_chemin_eau, av)
		var allure := clampf((avancement(_heure + 0.5, k) - av) * 120.0, 0.0, 1.0) if av > 0.0 else 0.0
		t.origin.y += 0.018 * allure * sin(_heure * 1.6 + k * 2.0)
		_barques[k].transform = t
		# Le roulis n'est que pour l'œil : le plancher solide reste plat.
		_barques_vue[k].rotation.z = deg_to_rad(0.9) * sin(_heure * 1.1 + k * 1.7)
		if delta > 0.0 and _barques_avant[k] == 0.0 and av > 0.0 and is_inside_tree():
			_depart(k)
		_barques_avant[k] = av


func _process(delta: float) -> void:
	_temps += delta
	_repos_feu = maxf(0.0, _repos_feu - delta)
	var j := _joueur()
	var pos := j.global_position if j else Vector3(0, -100, 0)
	_animer_papillon(delta, j, pos)
	_animer_jets(delta, j, pos)
	_animer_barques(j, pos)
	_animer_eau(delta, j, pos)
	_animer_lotus(delta, j, pos)


## Grand battement d'ailes, lumière, envolée. `fort` : on a atteint l'île (tout le lac répond).
func _embraser(fort: bool) -> void:
	# Un grand embrasement peut interrompre le petit salut du départ d'une gondole, pas l'inverse.
	if _repos_feu > 0.0 and (_dernier_fort or not fort):
		return
	_dernier_fort = fort
	_repos_feu = 24.0 if fort else 14.0
	_phase_ailes = 0.0
	if _tween_feu:
		_tween_feu.kill()
	_tween_feu = create_tween()
	_tween_feu.tween_property(self, "_feu", 1.0 if fort else 0.45, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_feu.parallel().tween_property(self, "_elan_ailes", 1.0 if fort else 0.5, 0.5).set_trans(Tween.TRANS_SINE)
	_tween_feu.tween_interval(2.4 if fort else 0.8)
	_tween_feu.tween_property(self, "_feu", 0.0, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween_feu.parallel().tween_property(self, "_elan_ailes", 0.0, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var p := _v3(PlanLieux.ILE, STATUE_Y)
	if fort:
		_envolee(p, 46, 6.0)
		_envolee(p - Vector3(0, 2.6, 0), 24, 4.0)
		_son("palier", p, 1.0, 2.0)
		_son("planer", p, 0.7)
	else:
		_son("planer", p, 0.62, -4.0)


func _animer_papillon(delta: float, j: Node3D, pos: Vector3) -> void:
	_phase_ailes += delta * 4.2
	_poser_ailes(0.28 + 0.05 * sin(_temps * 0.9) + _elan_ailes * 0.30 * sin(_phase_ailes))
	_statue.position.y = STATUE_Y + _elan_ailes * 0.05 * sin(_phase_ailes + 0.6)
	(_m["aile_geante"] as ShaderMaterial).set_shader_parameter("feu", maxf(0.0, _feu))
	_statue_lueur.light_energy = 3.0 + 5.0 * _feu
	var ici := j != null and pos.y > -0.45 and Vector2(pos.x, pos.z).distance_to(PlanLieux.ILE) < 8.2
	if ici and not _sur_ile:
		_embraser(true)
	_sur_ile = ici


func _animer_jets(delta: float, j: Node3D, pos: Vector3) -> void:
	var d := Vector2(pos.x, pos.z).distance_to(PlanLieux.ILE) if j else 60.0
	var cible := lerpf(0.60, 1.0, 1.0 - smoothstep(14.0, 38.0, d)) + 0.30 * _feu
	# Un ressort : les jets dépassent un peu avant de se poser.
	_montee_v += ((cible - _montee) * 7.0 - _montee_v * 2.6) * delta
	_montee += _montee_v * delta
	(_m["jet"] as ShaderMaterial).set_shader_parameter("montee", _montee)
	for i in _jets_lueurs.size():
		_jets_lueurs[i].light_energy = 1.2 + 1.6 * _montee + 0.3 * sin(_temps * 1.25)
	(_m["eau_papillons"] as ShaderMaterial).set_shader_parameter("lueur", 0.85 + 0.15 * sin(_temps * 1.1) + 0.9 * _feu)


func _depart(k: int) -> void:
	if not _joueur_pres(_v3(ARRET), 60.0):
		return
	_embraser(false)
	_son("eclaboussure", _barques[k].global_position, 0.6, -10.0)


func _animer_barques(j: Node3D, pos: Vector3) -> void:
	var sillages := PackedVector4Array()
	var avant := _dans_barque
	_dans_barque = -1
	var au_quai := false
	for k in _barques.size():
		var t := _barques[k].global_transform
		var av := _barques_avant[k]
		au_quai = au_quai or av == 0.0
		var allure := 0.0 if av == 0.0 else clampf(minf(av, 1.0 - av) * 22.0, 0.0, 1.0)
		sillages.append(Vector4(t.origin.x, t.origin.z, t.basis.z.x * allure, t.basis.z.z * allure))
		if j:
			var l := t.affine_inverse() * pos
			if absf(l.x) < 1.35 and absf(l.z) < 3.5 and l.y > -0.25 and l.y < 2.2:
				_dans_barque = k
		# En passant au plus près de l'île, la gondole d'un joueur embrase le papillon.
		var pres := Vector2(t.origin.x, t.origin.z).distance_to(PlanLieux.ILE) < 19.8
		if pres and not _barques_pres[k] and _dans_barque == k:
			_embraser(true)
		_barques_pres[k] = pres
	(_m["eau_papillons"] as ShaderMaterial).set_shader_parameter("barques", sillages)
	_quai_lueur.light_energy = lerpf(_quai_lueur.light_energy, 2.6 if au_quai else 0.9, 0.04)
	if _dans_barque >= 0 and avant == -1:
		# On monte à bord : la gondole s'enfonce un peu, ses lanternes s'éveillent.
		var vue := _barques_vue[_dans_barque]
		var lueur := _barques_lueur[_dans_barque]
		var tw := create_tween()
		tw.tween_property(vue, "position:y", -0.07, 0.14).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(lueur, "light_energy", 4.2, 0.2)
		tw.tween_property(vue, "position:y", 0.0, 1.1).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lueur, "light_energy", 1.7, 1.6)
		_envolee(vue.global_position + Vector3(0, 1.4, 0), 12, 2.0)
		_son("ui_apparition", vue.global_position, 0.9)
		_rond(_barques[_dans_barque].global_position, 0.9)


## Un rond dans l'eau en p.
func _rond(p: Vector3, force := 0.6) -> void:
	_ronds[_rond_suivant] = Vector4(p.x, p.z, _temps, force)
	_rond_suivant = (_rond_suivant + 1) % _ronds.size()
	(_m["eau_papillons"] as ShaderMaterial).set_shader_parameter("ronds", _ronds)


func _animer_eau(delta: float, j: Node3D, pos: Vector3) -> void:
	(_m["eau_papillons"] as ShaderMaterial).set_shader_parameter("temps", _temps)
	_goutte -= delta
	if _goutte <= 0.0:                       # un poisson, une goutte : l'eau n'est jamais tout à fait immobile
		_goutte = randf_range(1.6, 3.6)
		var p := PlanLieux.LAC + Vector2.from_angle(randf() * TAU) * sqrt(randf()) * 28.0
		if PlanLieux.distance_rive(p) < -1.0:
			_rond(_v3(p), randf_range(0.25, 0.5))
	if j == null:
		return
	var mouille := pos.y < PlanLieux.EAU - 0.08 and pos.y > -2.5 and Vector2(pos.x, pos.z).distance_to(PlanLieux.LAC) < 37.0
	if mouille and not _dans_eau:
		_son("eclaboussure", pos, 1.0, -2.0)
		_rond(pos, 1.0)
	_dans_eau = mouille
	_pas_eau -= delta
	if mouille and _pas_eau <= 0.0 and j is CharacterBody3D and (j as CharacterBody3D).velocity.length() > 0.8:
		_pas_eau = 0.42
		_rond(pos, 0.6)


## Nénuphars géants : ils plient sous le pied et relancent le joueur vers le suivant.
func _rebondir(delta: float) -> void:
	for i in _feuilles_repos.size():
		_feuilles_repos[i] = maxf(0.0, _feuilles_repos[i] - delta)
	var j := _joueur() as CharacterBody3D
	if j == null or not j.is_on_floor() or j.global_position.y > 0.0 or j.global_position.y < FEUILLE_Y - 0.12:
		return
	var p := Vector2(j.global_position.x, j.global_position.z)
	for i in FEUILLES.size():
		if _feuilles_repos[i] > 0.0 or p.distance_to(FEUILLES[i]) > 1.35:
			continue
		_feuilles_repos[i] = 0.35
		j.velocity.y = REBOND
		var n := _feuilles[i]
		var tw := create_tween()
		tw.tween_property(n, "position:y", FEUILLE_Y - 0.16, 0.07).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(n, "scale", Vector3(1.12, 0.7, 1.12), 0.07)
		tw.tween_property(n, "position:y", FEUILLE_Y, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(n, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_rond(n.global_position, 1.0)
		_envolee(n.global_position + Vector3(0, 0.3, 0), 6, 1.6)
		_son("double_saut", n.global_position, 1.0 + 0.12 * i)       # une note plus haute à chaque feuille
		return


## Au bout des nénuphars, le grand lotus s'ouvre quand on y arrive, et le papillon répond.
func _animer_lotus(delta: float, j: Node3D, pos: Vector3) -> void:
	_lotus_repos = maxf(0.0, _lotus_repos - delta)
	var ici := j != null and pos.y > -0.5 and Vector2(pos.x, pos.z).distance_to(LOTUS) < 2.0
	if ici and not _lotus_ouvert and _lotus_repos <= 0.0:
		_lotus_ouvert = true
		_lotus_repos = 20.0
		var tw := create_tween()
		tw.tween_property(_lotus_noeud, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_lotus_noeud, "rotation:y", 0.8, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(_lotus_lueur, "light_energy", 3.6, 0.6)
		_envolee(_lotus_noeud.global_position + Vector3(0, 0.6, 0), 40, 5.0)
		_son("attraper_legendaire", _lotus_noeud.global_position)
		_rond(_lotus_noeud.global_position, 1.4)
		_repos_feu = 0.0
		_embraser(true)
	elif _lotus_ouvert and _lotus_repos <= 0.0 and not ici:
		_lotus_ouvert = false
		_lotus_repos = 4.0
		var tw := create_tween().set_parallel()
		tw.tween_property(_lotus_noeud, "scale", Vector3(0.42, 1.25, 0.42), 2.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_lotus_noeud, "rotation:y", 0.0, 2.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_lotus_lueur, "light_energy", 0.7, 2.5)
