class_name Casino
extends Lieu
## Le Casino LIFE : palais de marbre et d'or au nord de la Cité, ouvert sur la Promenade du Nord.
##
## Dehors : tapis rouge, portique, enseigne à ampoules, bassins, toit-terrasse et grand dôme de vitrail.
## Dedans (aucun chargement) : sol de marbre noir aux reflets calculés (casino_sol.gdshader), voûte étoilée,
## lustre, cascade au fond à gauche, bar à droite, tables à gauche, machines au fond à droite, alcôve au bout du tapis.
## Vie : les portes de verre s'ouvrent devant le joueur, le lustre s'embrase à l'arrivée, les sept papillons du sol
## s'éveillent sous les pas, et celui de l'alcôve dessine une constellation dans la voûte.
##
## Repère : coordonnées autour de CENTRE (+X = est, +Z = sud, vers l'entrée) ; `_p` les passe dans le monde.
## Angles (degrés) des formes rondes : 0 = nord, 90 = est, sens horaire.
## Les positions du dôme, des lumières et des papillons du sol sont recopiées dans casino_sol.gdshader.

const CENTRE := Vector3(20, 0, -157)
const SOL := 0.06                     # dalle de la salle : on y monte sans marche
const DEMI := 22.0                    # demi-longueur est-ouest, murs compris
const NORD := -18.0
const SUD := 16.0
const MUR := 0.8
const PLAFOND := 8.8
const TOIT := 10.4
const DOME := Vector3(0, 0, -1)
const RAYON := 11.4                   # ouverture de la voûte étoilée
const BAR := Vector3(21.2, 0, 4.5)    # centre du comptoir rond
const COIN := Vector3(-21.2, 0, -17.2)# coin nord-ouest : la cascade
const DEMI_PORTE := 3.2
const HAUT_PORTE := 4.7
const ARC_MACHINES := 15.2            # mur courbe derrière les machines
const DEMI_TAPIS := 2.2

## Les jeux : [type, x, z, angle]. Le joueur se place du côté +Z de l'angle.
const JEUX := [
	["blackjack", -9.3, 6.4, 0.22],
	["blackjack", -15.8, 4.4, 0.45],
	["roulette", -7.9, -0.6, 0.12],
	["roue", 6.36, -13.48, -0.4712],
	["machine", 8.57, -12.58, -0.6370],
	["machine", 9.69, -11.65, -0.7383],
	["machine", 10.71, -10.62, -0.8395],
	["machine", 11.62, -9.50, -0.9407],
	["machine", 12.42, -8.28, -1.0420],
	["machine", 13.10, -6.98, -1.1432],
	["flipper", 16.7, -4.75, 0.0],
	["flipper", 18.7, -4.75, 0.0],
]
## Taille des blocs de réserve, si un jeu manque.
const RESERVES := {
	"roulette": Vector3(4.6, 1.0, 2.6), "blackjack": Vector3(3.4, 1.0, 2.4), "machine": Vector3(1.2, 2.3, 1.1),
	"flipper": Vector3(0.9, 1.9, 1.6), "roue": Vector3(2.2, 2.8, 0.8),
}
## Papillons du sol (les mêmes que dans casino_sol.gdshader).
const PAPILLONS: Array[Vector2] = [Vector2(4.3, 6.0),Vector2(9.4, 3.2), Vector2(6.2, -5.2), Vector2(-4.6, -7.4),
		Vector2(-13.4, 10.6), Vector2(-16.6, -2.2), Vector2(11.4, 11.4)]
const COLONNES: Array[float] = [17.0, 75.0, 105.0, 150.0, 210.0, 255.0, 285.0, 343.0]      # angles, sous la couronne
const GAMME: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.667, 2.0, 2.25]
const ROSES_CASINO: Array[Color] = [Color("e86fc0"), Color("d05fd6"), Color("ff9a4a"), Color("f2a6d8"), Color("ffd08a")]
const BOUTEILLES: Array[Color] = [Color("ffb347"), Color("b45cff"), Color("ff6fb0"), Color("8fd0ff"), Color("ffd98a"), Color("ff7a3c"), Color("9affc8")]
## Matériaux qui se règlent par instance (ou dont l'envers compte) : ils restent en lots.
const A_PART := ["ampoules", "cristaux", "neon", "neon_violet", "aile_or", "fleur_boule", "lueur", "lotus", "etendard_papillon"]
const REPOS := 25.0                  # secondes entre deux embrasements du lustre

var _dedans := false                  # on construit l'intérieur : lots à part, invisibles de loin
var _amas := {}
var _mats_ampoules: Array[ShaderMaterial] = []
var _mat_sol: ShaderMaterial
var _mat_ciel: ShaderMaterial
var _lum_lustre: OmniLight3D
var _lum_cascade: OmniLight3D
var _lum_alcove: OmniLight3D
var _battants: Array[Node3D] = []
var _ailes: Array[Node3D] = []
var _grand_papillon: Node3D

var _ouvert := false
var _present := false
var _repos := 0.0
var _repos_alcove := 0.0
var _alcove := false
var _eclat := 0.55                    # éclat du lustre, de 0 à 1 et plus
var _ouverture := 0.35                # ailes du papillon de l'alcôve
var _sous_pas := -1
var _eveilles := {}
var _tween_lustre: Tween
var _tween_portes: Tween
var _tween_alcove: Tween


func construire() -> void:
	_preparer(1977)
	_materiaux()
	_parvis()
	_facades()
	_portique()
	_toiture()
	_verdure_dehors()
	_cartes()
	_dedans = true
	_salle()
	_plafond_etoile()
	_lustre(_p(0, 8.5, -1), 1.0, 5.4)
	_alcove_du_fond()
	_mur_des_machines()
	_cascade_du_coin()
	_bar()
	_jeux_et_sieges()
	_salons()
	_verdure_dedans()
	_portes()
	_lumieres()
	_fondre_petits_lots()
	_fondre_amas()
	_occulteurs()
	_terminer()


# ---------------------------------------------------------------- repère, lots, formes

static func _p(x: float, y: float, z: float) -> Vector3:
	return CENTRE + Vector3(x, y, z)


static func _dir(angle: float) -> Vector3:
	var a := deg_to_rad(angle)
	return Vector3(sin(a), 0, -cos(a))


## Base dont +Z regarde dans la direction `_dir(angle)`.
static func _vers(angle: float) -> Basis:
	return Basis(Vector3.UP, PI - deg_to_rad(angle))


## Les objets de la salle ont leurs propres lots : cachés par les murs vus du dehors, et non dessinés de loin.
func _lot(maillage: Mesh, materiau: String, t: Transform3D) -> void:
	if not _dedans:
		super(maillage, materiau, t)
		return
	_ranger("dedans:%d:%s" % [maillage.get_instance_id(), materiau], maillage, materiau, t, 90.0, Color.TRANSPARENT)


## Sans découpage en paquets : le casino est petit, un lot par forme suffit.
func _lot_detail(maillage: Mesh, materiau: String, t: Transform3D, fin := PORTEE_DETAIL, couleur := Color.TRANSPARENT) -> void:
	if _dedans:
		fin = 90.0
	_ranger("%s:%d:%s:%d" % ["dedans" if _dedans else "dehors", maillage.get_instance_id(), materiau, int(fin)], maillage, materiau, t, fin, couleur)


func _ranger(cle: String, maillage: Mesh, materiau: String, t: Transform3D, fin: float, couleur: Color) -> void:
	if couleur.a > 0.0:
		cle += ":teinte"
	if not _lots.has(cle):
		_lots[cle] = {"maillage": maillage, "materiau": materiau, "t": [], "c": [], "fin": fin, "sans_ombre": _dedans}
	_lots[cle]["t"].append(t)
	if couleur.a > 0.0:
		_lots[cle]["c"].append(couleur.srgb_to_linear())


func _am(mat: String) -> Bibliotheque.Amas:
	var cle := ("dedans:" if _dedans else "dehors:") + mat
	if not _amas.has(cle):
		_amas[cle] = Bibliotheque.Amas.new()
	return _amas[cle]


func _fondre_amas() -> void:
	for cle: String in _amas:
		var a: Bibliotheque.Amas = _amas[cle]
		if a.p.is_empty():
			continue
		var mi := _objet(a.ajouter_a(ArrayMesh.new()), cle.get_slice(":", 1), Transform3D())
		if cle.begins_with("dedans"):
			_interieur(mi)
	_amas.clear()


## Objet unique de la salle : pas d'ombre portée (aucun soleil ici), et rien de loin.
func _interieur(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Portee.regler(mi, 90.0, mi.mesh.get_aabb().size.length() * 0.5)
	return mi


static func _rect(r0: float, r1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(r0, y0), Vector2(r1, y0), Vector2(r1, y1), Vector2(r0, y1)])


## Profil fermé (rayon, hauteur), sens trigonométrique, tourné de l'angle a0 à a1 autour de `c` (repère du casino).
func _secteur(mat: String, c: Vector3, profil: PackedVector2Array, a0: float, a1: float, pas := 5.0) -> void:
	var am := _am(mat)
	var o := CENTRE + c
	var nb := maxi(1, ceili(absf(a1 - a0) / pas))
	var dirs: Array[Vector3] = []
	for i in nb + 1:
		dirs.append(_dir(lerpf(a0, a1, float(i) / nb)))
	for j in profil.size():
		var p := profil[j]
		var q := profil[(j + 1) % profil.size()]
		var e := (q - p).normalized()
		for i in nb:
			var d0 := dirs[i]
			var d1 := dirs[i + 1]
			am.carre(o + d0 * p.x + Vector3(0, p.y, 0), o + d1 * p.x + Vector3(0, p.y, 0),
					o + d1 * q.x + Vector3(0, q.y, 0), o + d0 * q.x + Vector3(0, q.y, 0),
					d0 * e.y + Vector3(0, -e.x, 0), d1 * e.y + Vector3(0, -e.x, 0))
	if absf(a1 - a0) < 359.9:
		var idx := Geometry2D.triangulate_polygon(profil)
		for bout in 2:
			var d := dirs[0] if bout == 0 else dirs[nb]
			var n := (dirs[0] - dirs[1]).normalized() if bout == 0 else (dirs[nb] - dirs[nb - 1]).normalized()
			for k in range(0, idx.size(), 3):
				var t: Array[Vector3] = []
				for h in 3:
					t.append(o + d * profil[idx[k + h]].x + Vector3(0, profil[idx[k + h]].y, 0))
				am.tri(t[0], t[1], t[2], n, n, n, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)


## Cercle ou arc d'or (tube couché).
func _arc(mat: String, c: Vector3, rayon: float, y: float, epaisseur: float, a0 := 0.0, a1 := 360.0, pas := 5.0, cotes := 5) -> void:
	var ferme := absf(a1 - a0) > 359.9
	var nb := ceili(absf(a1 - a0) / pas)
	var pts := PackedVector3Array()
	for i in (nb if ferme else nb + 1):
		pts.append(CENTRE + c + _dir(lerpf(a0, a1, float(i) / nb)) * rayon + Vector3(0, y, 0))
	_am(mat).tube(pts, epaisseur, Vector3.UP, cotes, ferme)


## Morceaux d'anneau solides.
func _arc_solide(c: Vector3, r0: float, r1: float, a0: float, a1: float, y0: float, y1: float, nb: int) -> void:
	for i in nb:
		var pts := PackedVector3Array()
		for a: float in [lerpf(a0, a1, float(i) / nb), lerpf(a0, a1, float(i + 1) / nb)]:
			for r: float in [r0, r1]:
				for y: float in [y0, y1]:
					pts.append(CENTRE + c + _dir(a) * r + Vector3(0, y, 0))
		var f := ConvexPolygonShape3D.new()
		f.points = pts
		_solide(f, Transform3D())


func _boite(mat: String, taille: Vector3, x: float, y: float, z: float, base := Basis()) -> void:
	_am(mat).boite(_p(x, y, z), taille, base)


func _solide_en(taille: Vector3, x: float, y: float, z: float, base := Basis()) -> void:
	_boite_solide(taille, Transform3D(base, _p(x, y, z)))


func _cylindre_solide(pos: Vector3, rayon: float, hauteur: float) -> void:
	var f := CylinderShape3D.new()
	f.radius = rayon
	f.height = hauteur
	_solide(f, Transform3D(Basis(), pos + Vector3(0, hauteur * 0.5, 0)))


## Verse un maillage tout fait dans un amas.
func _verser(am: Bibliotheque.Amas, m: Mesh, t: Transform3D) -> void:
	_verser_tableaux(am, (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(0), t)


func _verser_tableaux(am: Bibliotheque.Amas, a: Array, t: Transform3D) -> void:
	var p: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	if a[Mesh.ARRAY_TEX_UV] != null:
		uv = a[Mesh.ARRAY_TEX_UV]
	uv.resize(p.size())
	var normales := t.basis.inverse().transposed()
	var idx := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null:
		idx = a[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		idx = PackedInt32Array(range(p.size()))
	for i in idx:
		am.p.append(p[i])
		am.n.append((normales * n[i]).normalized())
		am.uv.append(uv[i])


## Les petits lots (quelques pièces du même matériau) rejoignent le maillage commun : bien moins d'appels de dessin.
func _fondre_petits_lots() -> void:
	for cle: String in _lots.keys():
		var lot: Dictionary = _lots[cle]
		var mat: String = lot["materiau"]
		if not (lot.get("c", []) as Array).is_empty() or mat == "" or mat in A_PART:
			continue
		var m: Mesh = lot["maillage"]
		if m.get_surface_count() != 1:
			continue
		var a: Array = (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(0)
		var n: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		if n * (lot["t"] as Array).size() > 2400:
			continue
		_dedans = cle.begins_with("dedans")
		for t: Transform3D in lot["t"]:
			_verser_tableaux(_am(mat), a, t)
		_lots.erase(cle)
	_dedans = true


func _tourne(cle: String, profil: PackedVector2Array, segments := 16, cannelures := 0, creux := 0.06) -> Mesh:
	if not _meshes.has(cle):
		_meshes[cle] = tourner(profil, segments, cannelures, creux)
	return _meshes[cle]


func _quad_unite() -> Mesh:
	if not _meshes.has("quad"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_meshes["quad"] = q
	return _meshes["quad"]


## Papillon de lumière à plat (mur, dossier, enseigne).
func _neon(pos: Vector3, base: Basis, taille: float, mat := "neon") -> void:
	_lot(_quad_unite(), mat, _t(pos, Vector3(taille, taille, 1.0), base))


func _ampoule(pos: Vector3, taille := 0.11) -> void:
	_lot(_ampoule_unite, "ampoules", _t(pos, Vector3.ONE * taille))


var _ampoule_unite := SphereMesh.new()


## Lettres d'or en relief, centrées en `o`. `rayon` > 0 : enroulées sur un cylindre dont `o` est l'axe.
func _texte(chaine: String, hauteur: float, o: Vector3, b: Basis, mat := "or_texte", rayon := 0.0, y := 0.0) -> void:
	var texte := TextMesh.new()
	texte.text = chaine
	texte.font = load("res://polices/Cinzel.ttf")
	texte.font_size = 48
	texte.pixel_size = 0.01
	texte.depth = 0.05
	texte.curve_step = 3.0
	var t := texte.get_mesh_arrays()
	var pts: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	if pts.is_empty():
		return
	var boite := texte.get_aabb()
	var k := hauteur / boite.size.y
	for i in pts.size():
		var p := (pts[i] - boite.get_center()) * Vector3(k, k, 1.0)
		if rayon > 0.0:
			var a := p.x / rayon
			p = Vector3(sin(a) * (rayon + p.z), p.y, cos(a) * (rayon + p.z))
		pts[i] = p
	t[Mesh.ARRAY_VERTEX] = pts
	_verser_tableaux(_am(mat), t, Transform3D(b, o + Vector3(0, y, 0)))


# ---------------------------------------------------------------- matériaux

func _shader(nom: String, reglages := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lieux/casino_%s.gdshader" % nom)
	for r: String in reglages:
		m.set_shader_parameter(r, reglages[r])
	return m


func _materiaux() -> void:
	_ampoule_unite.radius = 0.5
	_ampoule_unite.height = 1.0
	_ampoule_unite.radial_segments = 6
	_ampoule_unite.rings = 2
	_sphere_fine.radial_segments = 10        # des centaines de fleurs : on reste léger
	_sphere_fine.rings = 4
	_mat_sol = _shader("sol")
	_mat_ciel = _shader("ciel")
	_m["sol"] = _mat_sol
	_m["ciel"] = _mat_ciel
	_m["tapis"] = _shader("tapis")
	_m["marbre_noir"] = _shader("marbre")
	_m["fond_enseigne"] = _pierre(Color("1c0f1c"), 0.25, 0.2, 0.6)      # uni : les lettres se lisent de loin
	_m["neon"] = _shader("neon")
	_m["neon_violet"] = _shader("neon", {"couleur": Color("c060ff"), "energie": 2.0})
	_m["onyx"] = _shader("onyx")
	_m["lueur"] = _shader("lueur")
	_m["ampoules"] = _shader("ampoules")
	_m["cristaux"] = _shader("ampoules", {"energie": 1.75, "pas": 23.0, "vitesse": 0.22, "relief": 0.5, "facettes": 1.0, "dore": Color("ffcd8a")})
	_mats_ampoules = [_m["ampoules"], _m["cristaux"]]
	_m["acajou"] = _pierre(Color("6b2417"), 0.35, 0.3, 0.8)
	_m["or_texte"] = _lumineux(Color("ffe0a0"), Color("ffc070"), 2.4)
	_m["filet"] = _lumineux(Color("ffdca0"), Color("ffa848"), 2.4)
	_m["filet_violet"] = _lumineux(Color("d9a0ff"), Color("a040ff"), 2.6)
	_m["globe"] = _lumineux(Color("ffe9bf"), Color("ffab4c"), 3.2)
	_m["fond_bar"] = _lumineux(Color("6a3416"), Color("ff9440"), 0.55)
	_m["plateau"] = _pierre(Color("4a3a3e"), 0.18, 0.15, 0.8)
	for v: Array in [["velours_orange", Color("cf6a1e"), Color("3a1404")], ["velours_rouge", Color("8f1420"), Color("2a0306")]]:
		var m := _pierre(v[1], 0.85, 0.25, 2.5)
		m.rim_enabled = true
		m.rim = 0.5
		m.rim_tint = 0.7
		m.emission_enabled = true            # le velours garde sa couleur dans la pénombre
		m.emission = v[2]
		m.emission_energy_multiplier = 0.9
		_m[v[0]] = m
	var feuille := StandardMaterial3D.new()
	feuille.albedo_color = Color("3f7a36")
	feuille.cull_mode = BaseMaterial3D.CULL_DISABLED
	feuille.roughness = 0.42
	feuille.backlight_enabled = true
	feuille.backlight = Color(0.20, 0.34, 0.10)
	_m["feuille"] = feuille
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(1.0, 0.80, 0.55, 0.14)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.cull_mode = BaseMaterial3D.CULL_DISABLED
	verre.roughness = 0.05
	verre.metallic = 0.2
	verre.emission_enabled = true
	verre.emission = Color("ffb45a")
	verre.emission_energy_multiplier = 0.12
	_m["verre_porte"] = verre
	var fenetre := _vitrail(2, false)
	fenetre.set_shader_parameter("energie", 1.15)
	fenetre.set_shader_parameter("cellules", 6.0)
	_m["verriere"] = fenetre
	var dome := _vitrail(2, false)
	dome.set_shader_parameter("energie", 1.0)
	dome.set_shader_parameter("cellules", 6.0)
	dome.set_shader_parameter("c_milieu", Color("d86bd0"))
	_m["verriere_dome"] = dome
	var toit := (_m["paves"] as ShaderMaterial).duplicate() as ShaderMaterial
	toit.set_shader_parameter("taille_dalle", 1.1)
	toit.set_shader_parameter("couleur_a", Color("a988b8"))
	toit.set_shader_parameter("couleur_b", Color("8a6aa0"))
	toit.set_shader_parameter("couleur_joint", Color("c99a58"))
	_m["terrasse"] = toit
	var chute := ShaderMaterial.new()
	chute.shader = load("res://shaders/cascade.gdshader")
	chute.set_shader_parameter("couleur", Color("d9c8ff"))
	chute.set_shader_parameter("lueur", 0.9)
	chute.set_shader_parameter("densite", 3.0)
	_m["chute"] = chute
	var jet := chute.duplicate() as ShaderMaterial
	jet.set_shader_parameter("couleur", Color("f2ecff"))
	jet.set_shader_parameter("lueur", 0.45)
	jet.set_shader_parameter("densite", 2.0)
	_m["jet"] = jet
	_m["roche_sombre"] = _pierre(Color("5d5058"), 0.8, 1.0, 0.5)


# ---------------------------------------------------------------- dehors : parvis, tapis, bassins

func _parvis() -> void:
	# Le bord du parvis suit la promenade, puis s'arrondit jusqu'aux angles du palais.
	var allee := lisser(PackedVector2Array(PlanLieux.PROMENADE[1][2]))
	var contour := PackedVector2Array()
	var rive := PackedVector2Array()
	for i in range(1, allee.size()):
		var d := (allee[i] - allee[i - 1]).normalized()
		var cote := Vector2(-d.y, d.x)
		if cote.y > 0.0:
			cote = -cote
		var p := allee[i] + cote * (PlanLieux.LARGEUR_PROMENADE * 0.5 + 0.28)
		if absf(p.x - CENTRE.x) < 7.6:
			rive.append(p)
	if rive[0].x > rive[rive.size() - 1].x:
		rive.reverse()
	contour.append_array(rive)
	var cotes := PackedVector2Array()
	for e: Vector2 in [Vector2(11.5, 26.2), Vector2(15.5, 24.0), Vector2(18.8, 21.2), Vector2(21.2, 18.2), Vector2(21.8, 15.9)]:
		cotes.append(Vector2(CENTRE.x + e.x, CENTRE.z + e.y))
	contour.append_array(cotes)
	var gauche := PackedVector2Array()
	for i in cotes.size():
		var q := cotes[cotes.size() - 1 - i]
		gauche.append(Vector2(2.0 * CENTRE.x - q.x, q.y))
	contour.append_array(gauche)
	_plan_eau(contour, 0.04, "dalles_claires")
	var droite := PackedVector2Array([rive[rive.size() - 1]])
	droite.append_array(cotes)
	gauche.append(rive[0])
	for bord: PackedVector2Array in [droite, gauche]:
		var l := lisser(bord)
		_ruban(l, -0.15, 0.15, 0.16, "marbre")
		_ruban(l, 0.16, 0.22, 0.10, "liseuse")

	# Tapis rouge, de la promenade à l'alcôve : un seul tissu, dehors puis dedans.
	_tapis(SUD - 0.4, 28.75, 0.085)
	for s: float in [-1.0, 1.0]:
		# Potelets d'or et cordons de velours.
		for k in 5:
			var z := 19.6 + 2.0 * k
			var pied := _p(s * 2.75, 0.04, z)
			_colonne_detail(0.36, 0.06, pied + Vector3(0, 0.03, 0), "or")
			_colonne_detail(0.07, 0.95, pied + Vector3(0, 0.5, 0), "or")
			_boule_detail(Vector3.ONE * 0.16, pied + Vector3(0, 1.02, 0), "or")
			if k < 4 and k != 1:          # le deuxième intervalle reste ouvert vers les bassins
				var corde := PackedVector3Array()
				for i in 7:
					var t := i / 6.0
					corde.append(pied + Vector3(0, 0.88 - 0.32 * sin(PI * t), 2.0 * t))
				_am("velours_rouge").tube(corde, 0.04, Vector3.RIGHT, 5)
		_bassin(Vector3(s * 11.0, 0, 21.4))
		# Étendards et lanternes à l'entrée du parvis.
		_etendard(_p(s * 4.9, 0.04, 26.6), Basis(), 5.6, 1.35)
		_etendard(_p(s * 7.6, 0.04, 17.6), Basis(), 5.6, 1.35)
		_lanterne_papillon(_p(s * 3.9, 0.04, 26.9), 1.25, 0.0)
		_lanterne_papillon(_p(s * 5.9, 0.04, 25.9), 0.9, 0.4)
		_lanterne_papillon(_p(s * 14.6, 0.04, 22.9), 1.1, 0.3)
		_lanterne_papillon(_p(s * 7.4, 0.04, 22.4), 1.0, -0.3)
		_cylindre_solide(_p(s * 4.9, 0, 26.6), 0.15, 5.0)
		_cylindre_solide(_p(s * 7.6, 0, 17.6), 0.15, 5.0)


func _tapis(z0: float, z1: float, y: float) -> void:
	var am := _am("tapis")
	var v0 := z0 + 13.4
	var v1 := z1 + 13.4
	am.carre(_p(-DEMI_TAPIS, y, z0), _p(DEMI_TAPIS, y, z0), _p(DEMI_TAPIS, y, z1), _p(-DEMI_TAPIS, y, z1), Vector3.UP, Vector3.UP,
			Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1))


## Bassin de marbre à deux vasques, eau qui déborde, papillon d'or au sommet.
func _bassin(c: Vector3) -> void:
	var pied := CENTRE + c + Vector3(0, 0.04, 0)
	_lot(_tourne("bassin", PackedVector2Array([Vector2(2.95, 0), Vector2(2.95, 0.12), Vector2(2.75, 0.18), Vector2(2.75, 0.46), Vector2(2.95, 0.52),
			Vector2(2.95, 0.62), Vector2(2.55, 0.62), Vector2(2.5, 0.2)]), 32), "marbre_dore", Transform3D(Basis(), pied))
	_lot(_anneau(2.97, 0.035), "or", Transform3D(Basis(), pied + Vector3(0, 0.57, 0)))
	_lot(_anneau(2.98, 0.025), "liseuse", Transform3D(Basis(), pied + Vector3(0, 0.07, 0)))
	_lot(_cylindre_mem(2.54, 0.04, 32), "eau_lac", Transform3D(Basis(), pied + Vector3(0, 0.45, 0)))
	var vasque := _tourne("vasque", PackedVector2Array([Vector2(0.34, 0.1), Vector2(0.20, 0.35), Vector2(0.18, 0.9), Vector2(0.28, 1.0), Vector2(1.0, 1.22), Vector2(1.06, 1.34),
			Vector2(0.95, 1.32), Vector2(0.0, 1.2)]), 24)
	_lot(vasque, "marbre_dore", Transform3D(Basis(), pied))
	_lot(vasque, "marbre_dore", _t(pied + Vector3(0, 1.15, 0), Vector3(0.55, 0.85, 0.55)))
	var nappe := _tourne("nappe", PackedVector2Array([Vector2(0.55, 1.0), Vector2(0.95, 1.02), Vector2(1.12, 0.85), Vector2(1.22, 0.5), Vector2(1.28, 0.0)]), 24)
	_lot(nappe, "jet", _t(pied + Vector3(0, 0.45, 0), Vector3(1.0, 0.92, 1.0)))
	_lot(nappe, "jet", _t(pied + Vector3(0, 1.32, 0), Vector3(0.55, 0.98, 0.55)))
	_papillon(pied + Vector3(0, 2.95, 0), Basis(), 1.5, 0.4, false)
	_boule(Vector3.ONE * 0.22, pied + Vector3(0, 2.36, 0), "or")
	_nenuphars_bassin(pied + Vector3(0, 0.48, 0))
	_cylindre_solide(pied, 2.95, 0.6)
	_cylindre_solide(pied, 0.5, 2.6)


func _nenuphars_bassin(p: Vector3) -> void:
	for i in 5:
		var d := _dir(72.0 * i + 20.0) * _hasard.randf_range(1.6, 2.1)
		_lot_detail(_cylindre_mem(0.5, 0.03, 14), "nenuphar", _t(p + d, Vector3(0.6, 1, 0.6)))
		if i % 2 == 0:
			_lotus(p + d + Vector3(0, 0.02, 0), 0.5)


# ---------------------------------------------------------------- dehors : murs et portique

## Contour d'une baie en plein cintre, de gauche à droite.
static func _contour_baie(r: float, naissance: float, nb := 14) -> PackedVector3Array:
	var pts := PackedVector3Array([Vector3(-r, 0, 0)])
	for i in nb + 1:
		var t := PI - PI * i / nb
		pts.append(Vector3(cos(t) * r, naissance + sin(t) * r, 0))
	pts.append(Vector3(r, 0, 0))
	return pts


func _vitre_baie(r: float, naissance: float) -> Mesh:
	var cle := "baie:%.2f:%.2f" % [r, naissance]
	if not _meshes.has(cle):
		var am := Bibliotheque.Amas.new()
		var pts := _contour_baie(r, naissance)
		var h := naissance + r
		var uv := func(p: Vector3) -> Vector2: return Vector2(p.x / r * 0.5 + 0.5, 1.0 - p.y / h)
		var c := Vector3(0, naissance * 0.5, 0)
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			am.tri(c, a, b, Vector3.BACK, Vector3.BACK, Vector3.BACK, uv.call(c), uv.call(a), uv.call(b))
		_meshes[cle] = am.ajouter_a(ArrayMesh.new())
	return _meshes[cle]


## Cadre d'or d'une baie : archivolte, montants, meneau et traverse.
func _cadre_baie(r: float, naissance: float, epaisseur := 0.09) -> Mesh:
	var cle := "cadre:%.2f:%.2f" % [r, naissance]
	if not _meshes.has(cle):
		var am := Bibliotheque.Amas.new()
		am.tube(_contour_baie(r, naissance), epaisseur, Vector3.BACK, 5)
		am.boite(Vector3(0, (naissance + r) * 0.5, 0), Vector3(0.07, naissance + r, 0.06))
		for y: float in [0.05, naissance * 0.5, naissance]:
			am.boite(Vector3(0, y, 0), Vector3(r * 2.0, 0.07, 0.06))
		var rayons := 4
		for i in range(1, rayons):
			var t := PI * i / rayons
			if i * 2 != rayons:
				am.tube(PackedVector3Array([Vector3(0, naissance, 0), Vector3(cos(t) * r, naissance + sin(t) * r, 0)]), 0.03, Vector3.BACK, 4)
		_meshes[cle] = am.ajouter_a(ArrayMesh.new())
	return _meshes[cle]


## Ceinture de quatre boîtes autour du palais (corniches, parapet).
func _ceinture(mat: String, y0: float, y1: float, debord: float, epaisseur: float) -> void:
	var h := y1 - y0
	var y := (y0 + y1) * 0.5
	var e := debord - epaisseur * 0.5
	var zc := (NORD + SUD) * 0.5
	for s: float in [-1.0, 1.0]:
		_boite(mat, Vector3(epaisseur, h, SUD - NORD + debord * 2.0), s * (DEMI + e), y, zc)
		_boite(mat, Vector3(DEMI * 2.0 + debord * 2.0 - epaisseur * 2.0, h, epaisseur), 0, y, zc + s * ((SUD - NORD) * 0.5 + e))


func _facades() -> void:
	var haut := TOIT - 0.8
	# Travées : [origine du mur, direction, largeur, nombre, base].
	var pans := []
	for s: float in [-1.0, 1.0]:
		pans.append([Vector3(s * 14.0, 0, SUD), Vector3.RIGHT, 16.0 / 3.0, 3, Basis()])
		pans.append([Vector3(s * DEMI, 0, -1.0), Vector3.BACK, 34.0 / 6.0, 6, Basis(Vector3.UP, s * PI * 0.5)])
	pans.append([Vector3(0, 0, NORD), Vector3.RIGHT, 5.5, 8, Basis(Vector3.UP, PI)])
	var fut := _tourne("pilastre", PackedVector2Array([Vector2(0.52, 0), Vector2(0.52, 0.5), Vector2(0.44, 0.58), Vector2(0.48, 0.68), Vector2(0.37, 0.8),
			Vector2(0.33, 8.3), Vector2(0.40, 8.4), Vector2(0.34, 8.5), Vector2(0.40, 8.8), Vector2(0.58, 9.3), Vector2(0.58, 9.5)]), 14)
	for pan: Array in pans:
		var b: Basis = pan[4]
		var l: float = pan[2]
		var arche: Mesh = _meshes.get("travee:%.2f" % l)
		if arche == null:
			arche = Formes.arcade(l, haut, 3.0, 4.6, 0.5, 20)
			_meshes["travee:%.2f" % l] = arche
		for k in int(pan[3]):
			var m: Vector3 = CENTRE + pan[0] + pan[1] * ((k - (pan[3] - 1) * 0.5) * l)
			var mur := m - b.z * 0.25
			_lot(arche, "marbre_dore", Transform3D(b, mur))
			_lot(_vitre_baie(1.55, 4.6), "verriere", Transform3D(b, m - b.z * 0.42))
			_lot(_cadre_baie(1.5, 4.6), "or", Transform3D(b, m + Vector3(0, 0.02, 0) - b.z * 0.10))
			_lot(_boite_unite, "marbre", _t(m + Vector3(0, 0.45, 0) + b.z * 0.02, Vector3(3.5, 0.9, 0.5), b))
			_lot(_boite_unite, "or", _t(m + Vector3(0, 0.93, 0) + b.z * 0.04, Vector3(3.6, 0.06, 0.5), b))
			_lot(_boite_unite, "marbre", _t(m + Vector3(0, 6.35, 0) + b.z * 0.05, Vector3(0.5, 0.75, 0.35), b))
			_papillon(m + Vector3(0, 7.55, 0) + b.z * 0.10, b, 1.5, 0.15, false)
		for k in int(pan[3]) + 1:
			var p: Vector3 = CENTRE + pan[0] + pan[1] * ((k - pan[3] * 0.5) * l) + b.z * 0.12
			_lot(fut, "marbre", Transform3D(b, p))
			_lot(_anneau(0.40, 0.06), "or", Transform3D(Basis(), p + Vector3(0, 8.42, 0)))
			_lot(_boite_unite, "or", _t(p + Vector3(0, 9.46, 0), Vector3(1.25, 0.12, 1.1), b))
	# Soubassement, architrave dorée, corniche.
	_ceinture("marbre", 0.0, 0.35, 0.18, 0.3)
	_ceinture("liseuse", 0.36, 0.40, 0.20, 0.06)
	_ceinture("or", haut, haut + 0.10, 0.16, 0.5)
	_ceinture("marbre", haut + 0.10, haut + 0.45, 0.30, 1.0)
	_ceinture("or", haut + 0.45, haut + 0.55, 0.50, 0.5)
	_ceinture("marbre", haut + 0.55, TOIT + 0.02, 0.75, 1.5)
	# Guirlande d'ampoules sous la corniche.
	for s: float in [-1.0, 1.0]:
		for i in 58:
			_ampoule(_p(-22.4 + 44.8 * i / 57.0, haut + 0.28, -1.0 + s * 17.38), 0.13)
		for i in 44:
			_ampoule(_p(s * 22.38, haut + 0.28, -18.0 + 34.0 * i / 43.0), 0.13)
	# Murs pleins : le fond des baies, dehors ; le marbre noir, dedans.
	_solide_en(Vector3(MUR, TOIT, 34.0), -DEMI + MUR * 0.5, TOIT * 0.5, -1.0)
	_solide_en(Vector3(MUR, TOIT, 34.0), DEMI - MUR * 0.5, TOIT * 0.5, -1.0)
	_solide_en(Vector3(44.0, TOIT, MUR), 0, TOIT * 0.5, NORD + MUR * 0.5)
	for s: float in [-1.0, 1.0]:
		_solide_en(Vector3(DEMI - DEMI_PORTE, TOIT, MUR), s * (DEMI + DEMI_PORTE) * 0.5, TOIT * 0.5, SUD - MUR * 0.5)
	_solide_en(Vector3(DEMI_PORTE * 2.0, TOIT - HAUT_PORTE, MUR), 0, (TOIT + HAUT_PORTE) * 0.5, SUD - MUR * 0.5)
	# Dalle de la salle et du portique.
	_solide_en(Vector3(43.0, 0.5, 33.0), 0, SOL - 0.25, -1.0)
	_solide_en(Vector3(14.4, 0.5, 5.4), 0, SOL - 0.25, 18.2)


func _portique() -> void:
	# Mur de l'entrée, grande arche.
	_lot(Formes.arcade(12.0, TOIT - 0.8, DEMI_PORTE * 2.0, 3.4, MUR, 28), "marbre_dore", Transform3D(Basis(), _p(0, 0, SUD - MUR * 0.5)))
	var arc := PackedVector3Array()
	var arc2 := PackedVector3Array()
	for q in _contour_baie(DEMI_PORTE, 3.4, 24):
		arc.append(_p(q.x, q.y, SUD + 0.04))
	for q in _contour_baie(DEMI_PORTE + 0.42, 3.4, 24):
		arc2.append(_p(q.x, q.y, SUD + 0.04))
	_am("or").tube(arc, 0.10, Vector3.BACK, 6)
	_am("acajou").tube(arc2, 0.22, Vector3.BACK, 6)
	for i in 34:
		var q := arc2[clampi(i, 0, arc2.size() - 1)] if i < arc2.size() else arc2[0]
		if i >= 1 and i < arc2.size() - 1:
			_ampoule(q + Vector3(0, 0, 0.24), 0.13)
	for s: float in [-1.0, 1.0]:
		for y: float in [0.6, 1.3, 2.0, 2.7]:
			_ampoule(_p(s * (DEMI_PORTE + 0.42), y, SUD + 0.28), 0.13)
	# Dallage du portique.
	_boite("dalles_claires", Vector3(14.6, 0.06, 5.0), 0, 0.03, 18.4)
	_boite("liseuse", Vector3(14.6, 0.03, 0.04), 0, 0.03, 20.93)
	# Huit colonnes cannelées.
	var fut := _tourne("colonne", PackedVector2Array([Vector2(0.50, 0.62), Vector2(0.46, 4.0), Vector2(0.42, 6.35)]), 40, 20, 0.10)
	var base := _tourne("base", PackedVector2Array([Vector2(0.72, 0), Vector2(0.72, 0.2), Vector2(0.64, 0.28), Vector2(0.68, 0.4), Vector2(0.56, 0.5), Vector2(0.54, 0.64)]), 20)
	var chapiteau := _tourne("chapiteau", PackedVector2Array([Vector2(0.44, 6.3), Vector2(0.50, 6.38), Vector2(0.43, 6.46), Vector2(0.50, 6.75), Vector2(0.74, 7.05), Vector2(0.74, 7.15)]), 20)
	for s: float in [-1.0, 1.0]:
		for e: Vector2 in [Vector2(3.75, 20.1), Vector2(6.3, 20.1), Vector2(6.3, 17.0)]:
			var p := _p(s * e.x, SOL, e.y)
			_lot(fut, "marbre", Transform3D(Basis(), p))
			_lot(base, "or", Transform3D(Basis(), p))
			_lot(chapiteau, "or", Transform3D(Basis(), p))
			_cylindre_solide(p, 0.6, 7.2)
			for i in 56:          # lierre serré qui s'enroule, piqué de glycine en haut
				var t := i / 55.0
				var a := t * TAU * 1.7 + s
				_feuillage(p + Vector3(cos(a) * 0.5, 0.5 + t * 6.3, sin(a) * 0.5), _hasard.randf_range(0.45, 0.75), Vector3(cos(a), 0, sin(a)), 1.0 if t > 0.8 else 0.0)
	# Entablement et plafond du portique.
	_boite("marbre_dore", Vector3(14.2, 0.75, 4.9), 0, 7.58, 18.4)
	_boite("or", Vector3(14.5, 0.12, 5.2), 0, 7.98, 18.4)
	_boite("marbre", Vector3(15.0, 0.4, 5.5), 0, 8.24, 18.5)
	_boite("or", Vector3(15.1, 0.08, 5.6), 0, 8.46, 18.5)
	_solide_en(Vector3(15.0, 1.3, 5.2), 0, 7.85, 18.6)
	for i in 30:
		_ampoule(_p(-7.1 + 14.2 * i / 29.0, 7.36, 20.9), 0.14)
	for s: float in [-1.0, 1.0]:
		for i in 9:
			_ampoule(_p(s * 7.14, 7.36, 16.5 + 4.4 * i / 8.0), 0.14)
		for z: float in [17.0, 18.5]:
			_lanterne_suspendue(_p(s * 5.0, 7.2, z + 0.8), 0.9, 0.8)
		_guirlande(PackedVector3Array([_p(s * 7.4, 8.5, 16.4), _p(s * 7.4, 8.5, 21.1), _p(s * 5.2, 8.5, 21.2)]), 4.0, 1.5)
	# L'enseigne, posée sur l'entablement.
	_cartouche(_p(0, 10.75, 20.6), Basis(), 5.1, 2.0)
	_boite("marbre_dore", Vector3(5.0, 1.6, 0.9), 0, 9.3, 20.0)
	_solide_en(Vector3(9.4, 4.6, 0.6), 0, 10.8, 20.4)
	for s: float in [-1.0, 1.0]:
		_segment(_p(s * 3.2, 11.2, 20.3), _p(s * 3.2, 10.2, 15.8), 0.10, "or")
	_papillon(_p(0, 13.85, 20.7), Basis(), 3.2, 0.35, false)


## Enseigne « Casino LIFE » : cartouche noir à volutes, double rang d'ampoules, papillons (+Z = face).
func _cartouche(o: Vector3, b: Basis, l: float, h: float) -> void:
	var nb := 72
	var contour := func(k: float, z: float) -> PackedVector3Array:
		var pts := PackedVector3Array()
		for i in nb:
			var t := TAU * i / nb
			var c := cos(t)
			var s := sin(t)
			var r := 1.0 + 0.055 * cos(t * 8.0)
			var x := signf(c) * pow(absf(c), 0.62) * l * r
			var y := signf(s) * pow(absf(s), 0.75) * h * r
			y += h * 0.30 * exp(-pow(x / (l * 0.26), 2.0)) * (1.0 if s > 0.0 else -0.35)
			pts.append(o + b * Vector3(x * k, y * k, z))
		return pts
	var face: PackedVector3Array = contour.call(1.0, 0.12)
	var dos: PackedVector3Array = contour.call(1.0, -0.12)
	var am := _am("fond_enseigne")
	for i in nb:
		var j := (i + 1) % nb
		am.tri(o + b.z * 0.12, face[i], face[j], b.z, b.z, b.z, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
		am.tri(o - b.z * 0.12, dos[i], dos[j], -b.z, -b.z, -b.z, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	var ep := h * 0.055
	var axe := b.z
	_am("or").tube(contour.call(1.0, 0.0), ep * 1.7, axe, 6, true)
	_am("or").tube(contour.call(0.86, 0.13), ep * 0.45, axe, 5, true)
	var feux: PackedVector3Array = contour.call(0.93, 0.18)
	for i in range(0, nb, 1 if l > 4.0 else 2):
		_ampoule(feux[i], h * 0.075)
	_texte("Casino", h * 0.50, o + b * Vector3(0, h * 0.40, 0.17), b)
	_texte("LIFE", h * 0.56, o + b * Vector3(0, -h * 0.34, 0.17), b)
	for s: float in [-1.0, 1.0]:
		_neon(o + b * Vector3(s * l * 0.69, -h * 0.18, 0.20), b * Basis(Vector3.BACK, -s * 0.25), h * 0.80)
	_neon(o - b.z * 0.2, b * _ry(PI), h * 1.6)


# ---------------------------------------------------------------- dehors : toit

## Plan percé d'un rond, du rayon `r` jusqu'au rectangle du palais ; renvoie ses triangles.
func _couronne(r: float, y: float, marge: float) -> PackedVector3Array:
	var angles: Array[float] = []
	for i in 48:
		angles.append(TAU * i / 48.0)
	var x1 := DEMI - marge
	var z0 := NORD + marge - DOME.z
	var z1 := SUD - marge - DOME.z
	for c: Vector2 in [Vector2(x1, z0), Vector2(x1, z1), Vector2(-x1, z1), Vector2(-x1, z0)]:
		angles.append(fposmod(atan2(c.x, -c.y), TAU))
	angles.sort()
	var tri := PackedVector3Array()
	var dans: Array[Vector3] = []
	var bord: Array[Vector3] = []
	for a in angles:
		var d := Vector3(sin(a), 0, -cos(a))
		var k := minf(x1 / maxf(absf(d.x), 0.0001), (z1 if d.z > 0.0 else -z0) / maxf(absf(d.z), 0.0001))
		var o := CENTRE + DOME + Vector3(0, y, 0)
		dans.append(o + d * r)
		bord.append(o + d * k)
	for i in angles.size():
		var j := (i + 1) % angles.size()
		tri.append_array([dans[i], bord[i], bord[j], dans[i], bord[j], dans[j]])
	return tri


func _calotte(r: float, montee: float, y: float, nb := 24, rangs := 6) -> PackedVector3Array:
	var o := CENTRE + DOME + Vector3(0, y, 0)
	var tri := PackedVector3Array()
	for k in nb:
		for j in rangs:
			var q: Array[Vector3] = []
			for e: Vector2i in [Vector2i(k, j), Vector2i(k + 1, j), Vector2i(k + 1, j + 1), Vector2i(k, j + 1)]:
				var t := PI * 0.5 * e.y / rangs
				q.append(o + _dir(360.0 * e.x / nb) * cos(t) * r + Vector3(0, sin(t) * montee, 0))
			tri.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	return tri


func _surface_solide(tri: PackedVector3Array) -> void:
	var f := ConcavePolygonShape3D.new()
	f.backface_collision = true
	f.set_faces(tri)
	_solide(f, Transform3D())


func _poser_triangles(mat: String, tri: PackedVector3Array, n: Vector3) -> void:
	var am := _am(mat)
	for i in range(0, tri.size(), 3):
		am.tri(tri[i], tri[i + 1], tri[i + 2], n, n, n, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)


const R_TAMBOUR := 12.9
const TAMBOUR := 1.9
const MONTEE := 8.4


func _toiture() -> void:
	var terrasse := _couronne(R_TAMBOUR - 0.3, TOIT, 0.2)
	_poser_triangles("terrasse", terrasse, Vector3.UP)
	_surface_solide(terrasse)
	# Filets d'or sur la terrasse : un cercle et des rayons.
	_secteur("or", DOME, _rect(14.6, 14.75, TOIT, TOIT + 0.03), 0, 360, 6.0)
	# Balustrade : balustres légers, main courante, piédestaux à boules d'or.
	for s: float in [-1.0, 1.0]:
		for e: Array in [[Vector3(-DEMI - 0.2, TOIT, -1.0 + s * 17.2), Vector3(DEMI + 0.2, TOIT, -1.0 + s * 17.2), 8], [Vector3(s * 22.2, TOIT, -18.2), Vector3(s * 22.2, TOIT, 16.2), 6]]:
			var a: Vector3 = e[0]
			var d: Vector3 = e[1] - a
			var base := Basis.looking_at(d.normalized(), Vector3.UP)
			var milieu: Vector3 = a + d * 0.5
			for y: Array in [[0.10, 0.2, 0.42], [0.98, 0.14, 0.36]]:
				_boite("marbre", Vector3(y[2], y[1], d.length()), milieu.x, TOIT + y[0], milieu.z, base)
			_boite("or", Vector3(0.10, 0.06, d.length()), milieu.x, TOIT + 1.08, milieu.z, base)
			for i in int(d.length() / 0.62):
				var q := a + d * ((i + 0.5) / int(d.length() / 0.62))
				_lot(_balustre(), "marbre", _t(CENTRE + q + Vector3(0, 0.55, 0), Vector3(0.2, 0.74, 0.2)))
			for i in int(e[2]) + 1:
				var q: Vector3 = CENTRE + a + d * (float(i) / int(e[2]))
				_lot(_boite_unite, "marbre", _t(q + Vector3(0, 0.62, 0), Vector3(0.7, 1.24, 0.7)))
				_boule(Vector3(0.5, 0.55, 0.5), q + Vector3(0, 1.5, 0), "or")
			_solide_en(Vector3(0.45, 1.3, d.length()), milieu.x, TOIT + 0.6, milieu.z, base)
	# Tambour du grand dôme, hublots de lumière, corniche et ampoules.
	_secteur("marbre_dore", DOME, PackedVector2Array([Vector2(12.2, TOIT), Vector2(13.3, TOIT), Vector2(13.3, TOIT + 0.25), Vector2(R_TAMBOUR, TOIT + 0.35),
			Vector2(R_TAMBOUR, TOIT + TAMBOUR - 0.35), Vector2(13.25, TOIT + TAMBOUR - 0.2), Vector2(13.25, TOIT + TAMBOUR), Vector2(12.2, TOIT + TAMBOUR)]), 0, 360, 7.5)
	_arc("or", DOME, 13.27, TOIT + TAMBOUR - 0.08, 0.09, 0, 360, 7.5)
	for i in 72:
		_ampoule(CENTRE + DOME + _dir(5.0 * i) * 13.1 + Vector3(0, TOIT + TAMBOUR - 0.42, 0), 0.15)
	for k in 24:
		var a := 15.0 * k + 7.5
		var q := CENTRE + DOME + _dir(a) * (R_TAMBOUR + 0.03) + Vector3(0, TOIT + 0.92, 0)
		_lot(_boite_unite, "filet", _t(q, Vector3(1.3, 0.55, 0.06), _vers(a)))
		_lot(_boite_unite, "or", _t(CENTRE + DOME + _dir(a + 7.5) * (R_TAMBOUR + 0.05) + Vector3(0, TOIT + 0.92, 0), Vector3(0.5, 1.2, 0.2), _vers(a + 7.5)))
	var y0 := TOIT + TAMBOUR
	_lot(_dome(R_TAMBOUR, MONTEE, 16), "verriere_dome", Transform3D(Basis(), CENTRE + DOME + Vector3(0, y0, 0)))
	var o := CENTRE + DOME + Vector3(0, y0, 0)
	for k in 16:
		var d := _dir(22.5 * k)
		var nerf := PackedVector3Array()
		for j in 11:
			var t := (PI * 0.5 - 0.09) * j / 10.0
			nerf.append(o + d * cos(t) * (R_TAMBOUR + 0.04) + Vector3(0, sin(t) * (MONTEE + 0.03), 0))
		_am("or").tube(nerf, 0.13 if k % 2 == 0 else 0.07, d.cross(Vector3.UP), 5)
	for t: float in [0.34, 0.72, 1.08]:
		_arc("or", DOME, cos(t) * (R_TAMBOUR + 0.04), y0 + sin(t) * (MONTEE + 0.03), 0.07, 0, 360, 11.25)
	# Lanternon : petite rotonde dorée et papillon géant.
	var h := y0 + MONTEE - 0.15
	_secteur("marbre_dore", DOME, _rect(0.0, 1.7, h - 0.3, h + 0.25), 0, 360, 15.0)
	_arc("or", DOME, 1.7, h + 0.2, 0.10, 0, 360, 15.0)
	for k in 8:
		_colonne(0.16, 1.5, CENTRE + DOME + _dir(45.0 * k) * 1.25 + Vector3(0, h + 1.0, 0), "or")
	_colonne(1.5, 1.3, CENTRE + DOME + Vector3(0, h + 0.95, 0), "globe")
	_lot(_dome(1.5, 1.1, 8), "or", Transform3D(Basis(), CENTRE + DOME + Vector3(0, h + 1.75, 0)))
	_papillon(CENTRE + DOME + Vector3(0, h + 4.3, 0), Basis(), 5.6, 0.35, false)
	_papillon(CENTRE + DOME + Vector3(0, h + 4.3, 0), _ry(PI), 5.6, 0.35, false)
	_segment(CENTRE + DOME + Vector3(0, h + 2.7, 0), CENTRE + DOME + Vector3(0, h + 3.2, 0), 0.22, "or")
	_surface_solide(_calotte(13.2, MONTEE, y0))
	_arc_solide(DOME, 12.2, 13.3, 0, 360, TOIT, y0 + 0.05, 16)
	# Quatre petits dômes aux angles.
	for sx: float in [-1.0, 1.0]:
		for c: Vector3 in [Vector3(sx * 18.7, 0, -14.8), Vector3(sx * 18.7, 0, 12.8)]:
			_petit_dome(c)
	# Jardin suspendu : massifs en croissant dans les quatre angles, haies le long des balustrades.
	for e: Array in [[0.0, 14.75, 8.0], [0.0, -16.6, 26.0]]:
		_boite("marbre", Vector3(e[2], 0.5, 0.8), e[0], TOIT + 0.25, e[1])
		for i in int(e[2] / 0.55):
			_massif_toit(_p(e[0] - e[2] * 0.5 + 0.3 + 0.55 * i, TOIT + 0.6, e[1]), i)
	for a: float in [45.0, 135.0, 225.0, 315.0]:
		_secteur("marbre", DOME, _rect(15.3, 16.9, TOIT, TOIT + 0.4), a - 13.0, a + 13.0, 4.0)
		_arc("liseuse", DOME, 15.28, TOIT + 0.3, 0.03, a - 13.0, a + 13.0)
		for i in 44:
			var q := _dir(a + _hasard.randf_range(-12.4, 12.4)) * _hasard.randf_range(15.5, 16.7)
			_massif_toit(CENTRE + DOME + q + Vector3(0, TOIT + 0.5, 0), i)
	for s: float in [-1.0, 1.0]:
		_boite("marbre", Vector3(0.8, 0.5, 14.0), s * 21.2, TOIT + 0.25, -1.0)
		for i in 26:
			_massif_toit(_p(s * 21.2, TOIT + 0.6, -7.9 + 0.55 * i), i)
		for x: float in [-0.5, 0.0, 0.5]:      # filets d'or rayonnants
			_boite("or", Vector3(0.08, 0.03, 6.0), s * 17.5, TOIT + 0.015, -1.0 + x * 8.0, _ry(PI * 0.5))


func _massif_toit(q: Vector3, i: int) -> void:
	_feuillage(q, _hasard.randf_range(0.8, 1.1), Vector3(0, 1, 0.3), 0.0)
	if i % 2 == 0:
		_fleur(q + Vector3(0, _hasard.randf_range(0.15, 0.35), 0), _hasard.randf_range(0.35, 0.55), ROSES_CASINO[i % ROSES_CASINO.size()])


func _balustre() -> Mesh:
	if not _meshes.has("balustre"):
		var c := _cylindre(0.32, 0.5, 1.0, 5)
		c.rings = 0
		_meshes["balustre"] = c
	return _meshes["balustre"]


func _petit_dome(c: Vector3) -> void:
	var o := CENTRE + c
	_secteur("marbre_dore", c, _rect(0.0, 2.5, TOIT, TOIT + 0.4), 0, 360, 22.5)
	for k in 8:
		var p := o + _dir(45.0 * k + 22.5) * 1.95
		_colonne(0.34, 2.3, p + Vector3(0, TOIT + 1.5, 0), "marbre")
		_lot(_boite_unite, "or", _t(p + Vector3(0, TOIT + 2.6, 0), Vector3(0.5, 0.14, 0.5), _vers(45.0 * k + 22.5)))
	_colonne(1.5, 1.5, o + Vector3(0, TOIT + 1.5, 0), "globe")
	_secteur("marbre", c, _rect(0.0, 2.45, TOIT + 2.66, TOIT + 3.0), 0, 360, 22.5)
	_arc("or", c, 2.45, TOIT + 2.95, 0.07, 0, 360, 22.5)
	_lot(_dome(2.25, 2.3, 8), "verriere_dome", Transform3D(Basis(), o + Vector3(0, TOIT + 3.0, 0)))
	for k in 8:
		var d := _dir(45.0 * k)
		var nerf := PackedVector3Array()
		for j in 6:
			var t := PI * 0.5 * j / 5.0
			nerf.append(o + d * cos(t) * 2.28 + Vector3(0, TOIT + 3.0 + sin(t) * 2.33, 0))
		_am("or").tube(nerf, 0.05, d.cross(Vector3.UP), 4)
	_boule(Vector3(0.4, 0.6, 0.4), o + Vector3(0, TOIT + 5.5, 0), "or")
	_papillon(o + Vector3(0, TOIT + 6.3, 0), Basis(), 1.5, 0.4, false)
	_cylindre_solide(o + Vector3(0, TOIT, 0), 2.3, 4.2)


func _verdure_dehors() -> void:
	for s: float in [-1.0, 1.0]:
		# Glycine sur la corniche de façade, qui retombe entre les fenêtres.
		_guirlande(PackedVector3Array([_p(s * 7.8, TOIT, 16.8), _p(s * 22.6, TOIT, 16.8), _p(s * 22.7, TOIT, 10.0)]), 3.2, 1.3)
		for x: float in [11.33, 16.67, 21.7]:
			_guirlande(PackedVector3Array([_p(s * (x - 1.0), 9.7, 16.7), _p(s * (x + 0.9), 9.7, 16.7)]), 8.0, 2.0)
			for i in 24:          # plantes grimpantes le long des pilastres
				var t := i / 23.0
				_feuillage(_p(s * (x + sin(t * 8.0) * 0.35), 0.3 + t * 9.0, 16.62), _hasard.randf_range(0.5, 0.95), Vector3(0, 0.2, 1), 0.0)
		for z: float in [-12.3, -1.0, 10.3]:
			_guirlande(PackedVector3Array([_p(s * 22.7, 9.7, z - 1.2), _p(s * 22.7, 9.7, z + 1.2)]), 6.0, 1.8)
			for i in 18:
				var t := i / 17.0
				_feuillage(_p(s * 22.62, 0.3 + t * 9.0, z + sin(t * 7.0) * 0.4), _hasard.randf_range(0.5, 0.95), Vector3(s, 0.2, 0), 0.0)
		# Massifs au pied de la façade et autour des bassins.
		for x: float in [9.4, 11.3, 14.0, 16.7, 19.4]:
			_hortensia(_p(s * x, 0.05, 17.15), _hasard.randf_range(0.95, 1.25), ROSES_CASINO)
		for e: Vector2 in [Vector2(15.6, 20.9), Vector2(13.8, 24.2), Vector2(8.6, 24.9)]:
			_hortensia(_p(s * e.x, 0.05, e.y), 1.15, ROSES_CASINO)
		for z: float in [-15.0, -9.5, -4.0, 1.5, 7.0, 12.5]:
			_hortensia(_p(s * 23.1, 0.0, z), 1.2, ROSES)
		# Topiaires de part et d'autre du portique.
		for e: Vector2 in [Vector2(8.9, 19.2), Vector2(18.2, 18.9)]:
			var p := _p(s * e.x, 0.04, e.y)
			_lot(_vase(), "marbre_dore", _t(p, Vector3.ONE * 0.8))
			for q: Vector2 in [Vector2(1.45, 1.3), Vector2(2.45, 1.0), Vector2(3.2, 0.7)]:      # buis en trois boules
				_boule(Vector3.ONE * q.y, p + Vector3(0, q.x, 0), "haie")
				for i in 26:
					var d := Vector3(_hasard.randfn(), _hasard.randfn(), _hasard.randfn()).normalized()
					_feuillage(p + Vector3(0, q.x, 0) + d * q.y * 0.47, 0.5 * q.y + 0.1, d, 0.0)
			_boule(Vector3.ONE * 0.26, p + Vector3(0, 3.68, 0), "or")
			_cylindre_solide(p, 0.55, 3.0)
	for x: float in [-16.5, -11.0, -5.5, 0.0, 5.5, 11.0, 16.5]:
		_hortensia(_p(x, 0.0, -19.2), 1.2, ROSES)


func _vase() -> Mesh:
	return _tourne("vase", PackedVector2Array([Vector2(0.40, 0), Vector2(0.40, 0.08), Vector2(0.20, 0.18), Vector2(0.18, 0.28), Vector2(0.46, 0.46),
			Vector2(0.58, 0.72), Vector2(0.54, 0.92), Vector2(0.68, 1.0), Vector2(0.68, 1.06), Vector2(0.52, 1.04), Vector2(0.0, 0.92)]), 16)


# ---------------------------------------------------------------- dedans : sol, murs, colonnes

func _salle() -> void:
	var am := _am("sol")
	var x := DEMI - MUR
	am.carre(_p(-x, SOL, NORD + MUR), _p(x, SOL, NORD + MUR), _p(x, SOL, SUD), _p(-x, SOL, SUD), Vector3.UP, Vector3.UP)
	_tapis(-13.4, SUD - 0.4, SOL + 0.02)
	# Murs de marbre noir. L'entrée garde son arche claire.
	for s: float in [-1.0, 1.0]:
		_boite("marbre_noir", Vector3(0.3, PLAFOND, 33.0), s * (x + 0.15), PLAFOND * 0.5, -1.0)
		_boite("marbre_noir", Vector3(x - 6.0, PLAFOND, 0.3), s * (x + 6.0) * 0.5, PLAFOND * 0.5, SUD - MUR + 0.15)
	_boite("marbre_noir", Vector3(x * 2.0, PLAFOND, 0.3), 0, PLAFOND * 0.5, NORD + MUR - 0.15)
	# Lambris : plinthe, cimaise et corniche d'or, filets de lumière.
	for e: Array in [[0.14, 0.28, 0.10, "or"], [1.22, 0.08, 0.10, "or"], [1.36, 0.03, 0.05, "filet"], [7.75, 0.12, 0.14, "or"], [8.5, 0.6, 0.35, "marbre_dore"], [8.15, 0.05, 0.10, "filet"]]:
		for s: float in [-1.0, 1.0]:
			_boite(e[3], Vector3(e[2], e[1], 32.4), s * (x - e[2] * 0.5), SOL + e[0], -1.0)
			_boite(e[3], Vector3(x - 6.6, e[1], e[2]), s * (x + 6.6) * 0.5, SOL + e[0], SUD - MUR - e[2] * 0.5)
	# Verrières éclairées et pilastres, à l'ouest, au sud et au-dessus du bar.
	for e: Array in [[-21.2, 12.0, PI * 0.5], [-21.2, 6.6, PI * 0.5], [-21.2, 1.2, PI * 0.5], [-9.6, 15.2, PI], [-14.6, 15.2, PI], [9.6, 15.2, PI], [14.6, 15.2, PI]]:
		var b := _ry(e[2])
		var m := _p(e[0], 1.5, e[1])
		_lot(_vitre_baie(1.55, 4.6), "verriere", _t(m + b.z * 0.06, Vector3(0.95, 0.88, 1.0), b))
		_lot(_cadre_baie(1.5, 4.6), "or", _t(m + b.z * 0.08, Vector3(0.95, 0.88, 1.0), b))
	for e: Array in [[-21.2, 14.6, PI * 0.5], [-21.2, 9.3, PI * 0.5], [-21.2, 3.9, PI * 0.5], [-21.2, -1.5, PI * 0.5], [-12.1, 15.2, PI], [-17.2, 15.2, PI], [-7.2, 15.2, PI],
			[12.1, 15.2, PI], [17.2, 15.2, PI], [7.2, 15.2, PI], [21.2, 12.2, -PI * 0.5], [21.2, -3.4, -PI * 0.5]]:
		_pilastre(_p(e[0], SOL, e[1]), _ry(e[2]))
	# Huit colonnes sous la couronne.
	for a in COLONNES:
		_colonne_salle(CENTRE + DOME + _dir(a) * 12.0 + Vector3(0, SOL, 0), a)
	# Papillons de lumière sur les murs.
	for e: Array in [[-21.05, 3.9, 9.3, PI * 0.5, 1.5], [-21.05, 3.9, 3.9, PI * 0.5, 1.5], [-12.1, 3.9, 15.05, PI, 1.5], [12.1, 3.9, 15.05, PI, 1.5],
			[21.05, 5.4, 13.4, -PI * 0.5, 1.6], [21.05, 5.2, -4.6, -PI * 0.5, 1.4]]:
		_neon(_p(e[0], e[1], e[2]) + _ry(e[3]).z * 0.35, _ry(e[3]), e[4])


## Pilastre doré et son applique.
func _pilastre(p: Vector3, b: Basis) -> void:
	_lot(_boite_unite, "marbre_dore", _t(p + b.z * 0.09 + Vector3(0, 4.1, 0), Vector3(0.75, 7.6, 0.18), b))
	for x: float in [-0.2, 0.2]:
		_lot(_boite_unite, "filet", _t(p + b * Vector3(x, 4.4, 0.19), Vector3(0.035, 5.2, 0.03), b))
	for y: float in [0.25, 7.3]:
		_lot(_boite_unite, "or", _t(p + b.z * 0.13 + Vector3(0, y, 0), Vector3(0.95, 0.35, 0.30), b))
	_lot(_boite_unite, "or", _t(p + b * Vector3(0, 2.35, 0.24), Vector3(0.12, 0.5, 0.2), b))
	_lot(_cyl_unite, "globe", _t(p + b * Vector3(0, 2.75, 0.36), Vector3(0.16, 0.42, 0.16), b))
	_lot(_cone_unite, "or", _t(p + b * Vector3(0, 3.02, 0.36), Vector3(0.24, 0.14, 0.24), b))


func _colonne_salle(p: Vector3, a: float) -> void:
	var fut := _tourne("colonne_salle", PackedVector2Array([Vector2(0.50, 0.6), Vector2(0.48, 3.5), Vector2(0.45, 6.6)]), 32, 16, 0.09)
	_lot(fut, "marbre_dore", Transform3D(_vers(a), p))
	_lot(_tourne("base", PackedVector2Array()), "or", Transform3D(Basis(), p))
	_lot(_tourne("chapiteau", PackedVector2Array()), "or", _t(p + Vector3(0, 0.45, 0), Vector3(1.0, 1.0, 1.0)))
	for i in 8:
		var d := _dir(a + 45.0 * i + 11.25)
		_lot(_boite_unite, "filet", _t(p + d * 0.465 + Vector3(0, 3.6, 0), Vector3(0.045, 5.4, 0.03), _vers(a + 45.0 * i + 11.25)))
	for i in 10:
		_ampoule(p + _dir(36.0 * i) * 0.60 + Vector3(0, 6.62, 0), 0.10)
	_cylindre_solide(p, 0.62, PLAFOND)


# ---------------------------------------------------------------- dedans : plafond étoilé, lustre

func _plafond_etoile() -> void:
	_poser_triangles("plafond", _couronne(RAYON, PLAFOND, MUR), Vector3.DOWN)
	var plafond := _pierre(Color("4a2c4c"), 0.6, 0.3, 0.6)
	plafond.emission_enabled = true          # lueur des ampoules qui remonte : pas de trou noir au-dessus des murs
	plafond.emission = Color("3a1a30")
	plafond.emission_energy_multiplier = 0.8
	_m["plafond"] = plafond
	var tri := _couronne(RAYON, PLAFOND, 0.1)
	tri.append_array(_calotte(RAYON, 5.2, PLAFOND))
	_surface_solide(tri)
	# Voûte : sommets en mètres autour du centre du dôme, le shader y place les étoiles.
	var voute := MeshInstance3D.new()
	voute.mesh = _dome(RAYON, 5.2, 12)
	voute.material_override = _m["ciel"]
	voute.position = CENTRE + DOME + Vector3(0, PLAFOND, 0)
	add_child(voute)
	_interieur(voute)
	# Couronne moulurée, ampoules au-dessus et au-dessous.
	_secteur("marbre_dore", DOME, PackedVector2Array([Vector2(11.5, 7.7), Vector2(12.5, 7.7), Vector2(12.5, 7.95), Vector2(12.75, 8.15), Vector2(12.75, 8.55), Vector2(12.95, PLAFOND),
			Vector2(RAYON - 0.05, PLAFOND + 0.15), Vector2(RAYON - 0.05, 8.5), Vector2(11.15, 8.35), Vector2(11.15, 8.1), Vector2(11.5, 7.95)]), 0, 360, 5.0)
	for e: Array in [[11.48, 7.72, 0.07], [12.52, 7.72, 0.07], [11.13, 8.22, 0.06], [12.78, 8.35, 0.05]]:
		_arc("or", DOME, e[0], e[1], e[2])
	_arc("filet", DOME, RAYON - 0.12, PLAFOND + 0.1, 0.05)
	for i in 96:
		var d := _dir(3.75 * i)
		_ampoule(CENTRE + DOME + d * 11.16 + Vector3(0, 7.98, 0), 0.14)
		if i % 2 == 0:
			_ampoule(CENTRE + DOME + d * 12.66 + Vector3(0, 7.95, 0), 0.13)
	# Nervures d'or du plafond, de la couronne aux murs.
	for i in 24:
		var d := _dir(15.0 * i + 7.5)
		var k := minf(20.9 / maxf(absf(d.x), 0.001), (15.9 if d.z > 0.0 else 15.9) / maxf(absf(d.z), 0.001))
		if k > 13.6:
			var m := DOME + d * (12.9 + k) * 0.5
			_boite("or", Vector3(0.14, 0.10, k - 12.9), m.x, PLAFOND - 0.05, m.z, _vers(15.0 * i + 7.5))


## Lustre : cercles d'or et pendeloques de cristal, en coupe renversée. `haut` : cercle du haut.
func _lustre(haut: Vector3, k: float, chaine: float) -> void:
	if not _meshes.has("pendeloque"):
		_meshes["pendeloque"] = tourner(PackedVector2Array([Vector2(0.02, -0.5), Vector2(0.5, -0.28), Vector2(0.42, 0.35), Vector2(0.05, 0.5)]), 4)
	var pend: Mesh = _meshes["pendeloque"]
	# [rayon, hauteur, nombre, longueur des pendeloques]
	for e: Array in [[2.9, 0.0, 72, 0.62], [2.62, -0.06, 60, 1.0], [2.15, -0.75, 52, 0.75], [1.65, -1.25, 42, 0.65], [1.15, -1.65, 30, 0.55], [0.66, -1.95, 18, 0.50], [0.22, -2.2, 7, 0.55]]:
		var r: float = e[0] * k
		var c := haut + Vector3(0, e[1] * k, 0)
		_lot(_anneau(1.0, 0.03), "or", _t(c, Vector3(r, maxf(r, 1.2 * k), r)))
		for i in int(e[2]):
			_lot(pend, "cristaux", _t(c + _dir(360.0 * i / e[2]) * r - Vector3(0, e[3] * k * 0.5, 0), Vector3(0.13 * k, e[3] * k, 0.13 * k)))
	for i in 24:
		_ampoule(haut + _dir(15.0 * i) * 2.9 * k + Vector3(0, 0.14 * k, 0), 0.17 * k)
	# Bras, coupelle du haut et chaîne.
	for i in 8:
		var d := _dir(45.0 * i)
		_segment(haut + d * 2.9 * k, haut + Vector3(0, 0.9 * k, 0), 0.06 * k, "or")
		_segment(haut + d * 2.15 * k - Vector3(0, 0.75 * k, 0), haut + d * 2.62 * k, 0.04 * k, "or")
	_boule(Vector3(0.7, 0.5, 0.7) * k, haut + Vector3(0, 0.95 * k, 0), "or")
	_segment(haut + Vector3(0, 0.9 * k, 0), haut + Vector3(0, chaine, 0), 0.09 * k, "or")
	_boule(Vector3(1.9, 0.9, 1.9) * k, haut - Vector3(0, 0.75 * k, 0), "globe")
	_boule(Vector3.ONE * 0.22 * k, haut - Vector3(0, 2.8 * k, 0), "or")


# ---------------------------------------------------------------- dedans : alcôve du fond, machines

func _alcove_du_fond() -> void:
	# Deux retours de mur et la grande arche d'acajou, l'enseigne suspendue devant.
	for s: float in [-1.0, 1.0]:
		var l := 1.95
		_boite("marbre_noir", Vector3(l, PLAFOND, 2.7), s * (4.0 + l * 0.5), PLAFOND * 0.5, -15.85)
		_solide_en(Vector3(l, PLAFOND, 2.7), s * (4.0 + l * 0.5), PLAFOND * 0.5, -15.85)
		_boite("or", Vector3(0.12, 7.0, 0.12), s * 4.0, 3.5, -14.48)
	var arche := Formes.arcade(8.0, PLAFOND, 6.8, 3.3, 0.45, 24)
	_lot(arche, "marbre_noir", Transform3D(Basis(), _p(0, 0, -14.6)))
	_solide_en(Vector3(8.0, PLAFOND - 5.4, 0.45), 0, (PLAFOND + 5.4) * 0.5, -14.6)
	for s: float in [-1.0, 1.0]:
		_solide_en(Vector3(0.6, PLAFOND, 0.45), s * 3.7, PLAFOND * 0.5, -14.6)
	for e: Array in [[3.4, 0.10, "or"], [3.72, 0.20, "acajou"], [4.0, 0.07, "or"]]:
		var pts := PackedVector3Array()
		for q in _contour_baie(e[0], 3.3, 22):
			pts.append(_p(q.x, q.y + SOL, -14.33))
		_am(e[2]).tube(pts, e[1], Vector3.BACK, 6)
	for q in _contour_baie(3.72, 3.3, 22):
		_ampoule(_p(q.x, maxf(q.y, 0.5), -14.1), 0.12)
	# Fond : trois verrières, pilastres, petit lustre, papillon géant sur son socle.
	for x: float in [-2.65, 0.0, 2.65]:
		var m := _p(x, 1.2, -17.15)
		_lot(_vitre_baie(1.55, 4.6), "verriere", _t(m, Vector3(0.72, 0.9, 1.0)))
		_lot(_cadre_baie(1.5, 4.6), "or", _t(m + Vector3(0, 0, 0.03), Vector3(0.72, 0.9, 1.0)))
	for s: float in [-1.0, 1.0]:
		_lanterne_papillon(_p(s * 3.1, SOL, -16.4), 1.5, 0.0)
		_lot(_boite_unite, "filet", _t(_p(s * 3.97, 3.6, -15.9), Vector3(0.05, 6.0, 0.05)))
		_neon(_p(s * 3.9, 3.4, -15.3), _ry(-s * PI * 0.5), 1.3)
	_lustre(_p(0, 7.6, -15.9), 0.32, 1.2)
	var socle := _p(0, SOL, -15.9)
	_lot(_tourne("socle", PackedVector2Array([Vector2(1.0, 0), Vector2(1.0, 0.14), Vector2(0.86, 0.2), Vector2(0.80, 0.62), Vector2(0.92, 0.7), Vector2(0.92, 0.8), Vector2(0.0, 0.8)]), 28), "marbre_dore", Transform3D(Basis(), socle))
	_arc("filet", Vector3(0, 0, -15.9), 0.9, SOL + 0.74, 0.03, 0, 360, 12.0)
	_arc("or", Vector3(0, 0, -15.9), 1.0, SOL + 0.1, 0.04, 0, 360, 12.0)
	_cylindre_solide(socle, 0.95, 3.0)
	_grand_papillon = Node3D.new()
	_grand_papillon.name = "PapillonDeMinuit"
	_grand_papillon.position = socle + Vector3(0, 2.15, 0)
	add_child(_grand_papillon)
	for s: float in [-1.0, 1.0]:
		var aile := _objet(_aile, "aile_or", Transform3D(Basis.from_scale(Vector3(s * 1.45, 1.75, 1.0)), Vector3.ZERO), _grand_papillon)
		aile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ailes.append(aile)
	var corps := _objet(_sphere_fine, "or", _t(Vector3.ZERO, Vector3(0.14, 1.0, 0.14)), _grand_papillon)
	corps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_regler_ailes(0.35)
	# L'enseigne, portée par deux tiges.
	_cartouche(_p(0, 6.0, -12.75), Basis(), 3.4, 1.38)
	for s: float in [-1.0, 1.0]:
		_segment(_p(s * 2.1, 7.1, -12.75), _p(s * 2.1, PLAFOND, -12.75), 0.07, "or")


func _mur_des_machines() -> void:
	# Mur courbe : il ferme l'angle nord-est derrière la roue et les machines.
	var a0 := 23.2
	var a1 := 73.0
	_secteur("marbre_noir", DOME, _rect(ARC_MACHINES, ARC_MACHINES + 0.4, 0.0, PLAFOND), a0, a1, 4.0)
	_arc_solide(DOME, ARC_MACHINES, ARC_MACHINES + 0.8, a0, a1, 0.0, PLAFOND, 7)
	var fin := DOME + _dir(a1) * ARC_MACHINES
	_boite("marbre_noir", Vector3(21.2 - fin.x, PLAFOND, 0.4), (21.2 + fin.x) * 0.5, PLAFOND * 0.5, fin.z - 0.2)
	_solide_en(Vector3(21.2 - fin.x, PLAFOND, 0.8), (21.2 + fin.x) * 0.5, PLAFOND * 0.5, fin.z - 0.4)
	for e: Array in [[0.16, 0.10, "or"], [1.25, 0.05, "or"], [3.15, 0.10, "or"], [3.30, 0.04, "filet_violet"], [5.9, 0.04, "filet_violet"], [6.05, 0.10, "or"], [7.75, 0.08, "or"]]:
		_arc(e[2], DOME, ARC_MACHINES - 0.04, SOL + e[0], e[1], a0, a1, 4.0)
		_boite(e[2], Vector3(21.2 - fin.x, e[1] * 2.0, 0.1), (21.2 + fin.x) * 0.5, SOL + e[0], fin.z + 0.04)
	_secteur("marbre_dore", DOME, _rect(ARC_MACHINES - 0.35, ARC_MACHINES, 8.2, PLAFOND), a0, a1, 4.0)
	for i in 34:
		var a := lerpf(a0 + 0.8, a1 - 0.8, i / 33.0)
		_ampoule(CENTRE + DOME + _dir(a) * (ARC_MACHINES - 0.16) + Vector3(0, SOL + 3.15, 0), 0.12)
		_ampoule(CENTRE + DOME + _dir(a) * (ARC_MACHINES - 0.16) + Vector3(0, SOL + 6.05, 0), 0.12)
	for i in 8:
		_ampoule(_p(lerpf(fin.x + 0.4, 20.9, i / 7.0), SOL + 3.15, fin.z + 0.18), 0.12)
		_ampoule(_p(lerpf(fin.x + 0.4, 20.9, i / 7.0), SOL + 6.05, fin.z + 0.18), 0.12)
	# Entre les machines : filets violets ; au-dessus : papillons et lettres d'or.
	for i in 7:
		var a := 33.6 + 5.8 * i
		_lot(_boite_unite, "filet_violet", _t(CENTRE + DOME + _dir(a) * (ARC_MACHINES - 0.04) + Vector3(0, 1.7, 0), Vector3(0.05, 2.8, 0.05), _vers(a)))
	_texte("Machines à sous", 0.62, CENTRE + DOME + _dir(48.5) * (ARC_MACHINES - 0.75) + Vector3(0, 4.65, 0), _vers(228.5))
	for e: Array in [[30.0, 1.5], [66.5, 1.5]]:
		_neon(CENTRE + DOME + _dir(e[0]) * (ARC_MACHINES - 0.15) + Vector3(0, 4.7, 0), _vers(e[0] + 180.0), e[1])
	_neon(_p(17.7, 4.6, fin.z + 0.12), Basis(), 1.5, "neon_violet")


# ---------------------------------------------------------------- dedans : cascade

## Rocher du kit (léger, une seule fois chargé), teinté par la lumière violette de la cascade.
func _roc(p: Vector3, h: float) -> void:
	var m := maillage_modele(KIT + KIT_ROCHERS[_hasard.randi() % 3] + ".res")
	if m == null:
		_boule(Vector3(h * 1.3, h, h * 1.2), p + Vector3(0, h * 0.4, 0), "roche_sombre")
		return
	var s := h / maxf(m.get_aabb().size.y, 0.01)
	var t := Transform3D(_ry(_hasard.randf() * TAU).scaled(Vector3(s * 1.15, s, s * 1.15)), p - Vector3(0, h * 0.15, 0))
	var boite := t * m.get_aabb()          # jamais au travers des murs ni du plafond
	t.origin += Vector3(maxf(0.0, CENTRE.x + COIN.x - 0.2 - boite.position.x), minf(0.0, PLAFOND + 0.3 - boite.end.y), maxf(0.0, CENTRE.z + COIN.z - 0.2 - boite.position.z))
	_lot(m, "roche_sombre", t)


func _cascade_du_coin() -> void:
	var b := _ry(PI * 0.25)          # +Z vers la salle
	var o := CENTRE + COIN
	# Gradins de rochers : [distance au coin, hauteur du pied, demi-largeur, hauteur des rochers, nombre].
	for e: Array in [[10.4, 0.0, 6.2, 1.6, 8], [9.2, 0.3, 7.2, 2.8, 8], [8.3, 2.3, 6.6, 2.8, 7], [7.6, 4.5, 6.0, 2.9, 6]]:
		for i in int(e[4]):
			var x: float = lerpf(-e[2], e[2], i / (e[4] - 1.0)) + _hasard.randf_range(-0.3, 0.3)
			var vide := 3.0 if e[1] < 2.0 else 2.5
			if absf(x) < vide:
				continue
			_roc(o + b * Vector3(x, e[1], e[0] + _hasard.randf_range(-0.25, 0.25) - absf(x) * 0.10), e[3] * _hasard.randf_range(0.85, 1.2))
	# Trois chutes, de ressaut en ressaut.
	for e: Array in [[7.9, 7.3, 3.5, 4.2], [8.7, 4.0, 2.2, 5.0], [9.5, 1.95, 1.55, 5.6]]:
		var haut := o + b * Vector3(0, e[1], e[0])
		_lot(_quad_unite(), "chute", _t(haut - Vector3(0, e[2] * 0.5, 0), Vector3(e[3], e[2], 1.0), b * Basis(Vector3.RIGHT, -0.10)))
		_am("roche_sombre").boite(haut + b * Vector3(0, -e[2] * 0.5 - 0.1, -0.45), Vector3(e[3] + 0.5, e[2], 0.5), b)
		_am("eau_lac").boite(haut + b * Vector3(0, -0.02, -0.35), Vector3(e[3], 0.04, 0.9), b)
	# Bassin de marbre noir cerclé d'or.
	var c := COIN + b * Vector3(0, 0, 9.4)
	_secteur("marbre_noir", c, PackedVector2Array([Vector2(3.5, SOL), Vector2(4.0, SOL), Vector2(4.0, 0.42), Vector2(4.12, 0.48), Vector2(4.12, 0.58), Vector2(3.5, 0.58)]), 0, 360, 10.0)
	_arc("or", c, 4.12, 0.55, 0.045, 0, 360, 10.0)
	_arc("filet", c, 4.03, SOL + 0.03, 0.03, 0, 360, 10.0)
	_lot(_cylindre_mem(3.55, 0.04, 36), "eau_lac", Transform3D(Basis(), CENTRE + c + Vector3(0, 0.44, 0)))
	for i in 6:
		var d := _dir(95.0 + 18.0 * i) * _hasard.randf_range(2.2, 3.1)
		_lot_detail(_cylindre_mem(0.5, 0.03, 14), "nenuphar", _t(CENTRE + c + d + Vector3(0, 0.47, 0), Vector3(0.65, 1, 0.65)))
		if i % 2 == 0:
			_lotus(CENTRE + c + d + Vector3(0, 0.49, 0), 0.55)
	_cylindre_solide(CENTRE + c, 4.1, 0.5)
	# Les rochers : un pan plein en biais, du sol au plafond, pour que personne ne passe derrière.
	_boite_solide(Vector3(17.0, PLAFOND, 4.0), Transform3D(b, o + b * Vector3(0, PLAFOND * 0.5, 7.0)))
	for s: float in [-1.0, 1.0]:
		_boite_solide(Vector3(3.2, 2.4, 2.6), Transform3D(b, o + b * Vector3(s * 5.7, 1.2, 9.6)))
	_neon(o + b * Vector3(-3.6, 6.9, 8.6), b, 1.7)
	# Brume au pied de la chute.
	var brume := _particules(16, 2.6, CENTRE + c + b * Vector3(0, 0.7, 0.6), Vector3(1.8, 0.15, 0.6), _quad_maillage(1.2, _mat_halo(Color(0.75, 0.6, 1.0, 0.10))), Vector3(0, 0.12, 0), 0.35)
	brume.visibility_range_end = 45.0


# ---------------------------------------------------------------- dedans : bar

func _bar() -> void:
	var a0 := 200.0
	var a1 := 340.0
	var r := 6.0
	# Façade d'onyx éclairé, plateau de marbre, filets d'or.
	var onyx := _am("onyx")
	var nb := 28
	for i in nb:
		var d0 := _dir(lerpf(a0, a1, float(i) / nb))
		var d1 := _dir(lerpf(a0, a1, float(i + 1) / nb))
		var u0 := deg_to_rad((a1 - a0) * i / nb) * r
		var u1 := deg_to_rad((a1 - a0) * (i + 1) / nb) * r
		onyx.carre(CENTRE + BAR + d0 * r + Vector3(0, SOL + 0.12, 0), CENTRE + BAR + d1 * r + Vector3(0, SOL + 0.12, 0),
				CENTRE + BAR + d1 * r + Vector3(0, 1.08, 0), CENTRE + BAR + d0 * r + Vector3(0, 1.08, 0), d0, d1,
				Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1))
	_secteur("acajou", BAR, _rect(5.35, 5.98, SOL, 1.08), a0, a1, 5.0)
	_secteur("plateau", BAR, PackedVector2Array([Vector2(5.2, 1.08), Vector2(6.28, 1.08), Vector2(6.34, 1.13), Vector2(6.28, 1.18), Vector2(5.2, 1.18)]), a0 - 1.0, a1 + 1.0, 5.0)
	_arc("or", BAR, 6.33, 1.13, 0.035, a0 - 1.0, a1 + 1.0)
	_arc("or", BAR, 6.04, SOL + 0.09, 0.07, a0, a1)
	_arc("filet", BAR, 6.12, 1.05, 0.022, a0, a1)
	_arc("filet", BAR, 6.14, SOL + 0.03, 0.022, a0, a1)
	_arc("or", BAR, 6.42, 0.34, 0.03, a0, a1)
	for i in 9:
		var a := lerpf(a0 + 2.0, a1 - 2.0, i / 8.0)
		_lot(_boite_unite, "or", _t(CENTRE + BAR + _dir(a) * 6.2 + Vector3(0, 0.34, 0), Vector3(0.04, 0.04, 0.45), _vers(a)))
	_arc_solide(BAR, 5.25, 6.2, a0, a1, 0.0, 1.16, 10)
	# Tabourets de velours orange.
	for i in 8:
		var a := lerpf(a0 + 14.0, a1 - 14.0, i / 7.0)
		_siege(CENTRE + BAR + _dir(a) * 7.05 + Vector3(0, SOL, 0), _vers(a + 180.0), true)
	# Verres et cocktails.
	var coupe := _tourne("coupe", PackedVector2Array([Vector2(0.07, 0), Vector2(0.012, 0.02), Vector2(0.012, 0.15), Vector2(0.10, 0.28)]), 10)
	var verre := _tourne("verre", PackedVector2Array([Vector2(0.045, 0), Vector2(0.06, 0.22), Vector2(0.0, 0.2)]), 8)
	for i in 13:
		var a := lerpf(a0 + 6.0, a1 - 6.0, i / 12.0)
		var p := CENTRE + BAR + _dir(a) * _hasard.randf_range(5.7, 6.1) + Vector3(0, 1.18, 0)
		_lot_detail(coupe if i % 2 == 0 else verre, "lueur", _t(p, Vector3.ONE * 1.15), 90.0, BOUTEILLES[(i * 3) % BOUTEILLES.size()])
	# Fond du bar : trois niches à étagères, bouteilles éclairées.
	_boite("acajou", Vector3(0.5, 5.2, 10.6), 20.95, 2.6, 4.5)
	_solide_en(Vector3(0.8, 5.2, 10.6), 20.9, 2.6, 4.5)
	var bouteille := _tourne("bouteille", PackedVector2Array([Vector2(0.07, 0), Vector2(0.075, 0.2), Vector2(0.03, 0.27), Vector2(0.026, 0.38), Vector2(0.0, 0.39)]), 7)
	var flacon := _tourne("flacon", PackedVector2Array([Vector2(0.06, 0), Vector2(0.10, 0.09), Vector2(0.08, 0.17), Vector2(0.025, 0.22), Vector2(0.025, 0.31), Vector2(0.045, 0.34), Vector2(0.0, 0.36)]), 7)
	var est := _ry(-PI * 0.5)
	for k in 3:
		var z := 1.1 + 3.4 * k
		_lot(_vitre_baie(1.55, 4.6), "fond_bar", _t(_p(20.68, 1.15, z), Vector3(0.92, 0.6, 1.0), est))
		var arc := PackedVector3Array()
		for q in _contour_baie(1.43, 2.76, 14):
			arc.append(_p(20.62, 1.15 + q.y * 1.0, z + q.x))
		_am("or").tube(arc, 0.07, Vector3.RIGHT, 5)
		for n in 4:
			var y := 1.35 + 0.72 * n
			var l := 2.7 if n < 3 else 2.2
			_boite("or", Vector3(0.34, 0.05, l), 20.5, y, z)
			_boite("filet", Vector3(0.03, 0.03, l), 20.34, y - 0.03, z)
			for i in 9:
				_lot_detail(bouteille if (i + n + k) % 3 else flacon, "lueur",
						_t(_p(20.48 + _hasard.randf_range(-0.06, 0.06), y + 0.025, z + (i - 4) * l / 9.6), Vector3.ONE * _hasard.randf_range(1.05, 1.35)), 90.0,
						BOUTEILLES[(i * 2 + n + k * 3) % BOUTEILLES.size()])
	_boite("plateau", Vector3(0.75, 0.08, 10.6), 20.6, 1.08, 4.5)
	_boite("or", Vector3(0.7, 0.14, 10.8), 20.9, 5.25, 4.5)
	# Bandeau rond « Bar LIFE », porté par le plafond.
	var b0 := 196.0
	var b1 := 344.0
	_secteur("fond_enseigne", BAR, _rect(5.85, 6.0, 4.35, 6.35), b0, b1, 4.0)
	_secteur("marbre_noir", BAR, _rect(0.4, 5.85, 6.25, 6.35), b0, b1, 8.0)
	for y: float in [4.35, 6.35]:
		_arc("or", BAR, 5.98, y, 0.10, b0, b1, 4.0)
		_arc("filet", BAR, 6.02, y + (0.22 if y < 5.0 else -0.22), 0.02, b0, b1, 4.0)
		for i in 46:
			_ampoule(CENTRE + BAR + _dir(lerpf(b0, b1, i / 45.0)) * 6.1 + Vector3(0, y, 0), 0.12)
	for a: float in [215.0, 245.0, 275.0, 305.0, 330.0]:
		_segment(CENTRE + BAR + _dir(a) * 5.5 + Vector3(0, 6.3, 0), CENTRE + BAR + _dir(a) * 5.5 + Vector3(0, PLAFOND, 0), 0.06, "or")
	_texte("Bar LIFE", 1.0, CENTRE + BAR, _vers(256.0), "or_texte", 6.04, 5.35)
	for e: Array in [[222.0, 1.35], [290.0, 1.35], [318.0, 1.2]]:
		_neon(CENTRE + BAR + _dir(e[0]) * 6.12 + Vector3(0, 5.35, 0), _vers(e[0]), e[1])
	# Globes suspendus au-dessus du comptoir.
	for i in 8:
		var a := lerpf(a0 + 8.0, a1 - 8.0, i / 7.0)
		var p := CENTRE + BAR + _dir(a) * 5.5
		var y := 3.0 + 0.45 * (i % 2)
		_segment(p + Vector3(0, y, 0), p + Vector3(0, 6.3, 0), 0.02, "or")
		_lot(_sphere_unite, "globe", _t(p + Vector3(0, y, 0), Vector3(0.34, 0.40, 0.34)))
		_lot(_cone_unite, "or", _t(p + Vector3(0, y + 0.25, 0), Vector3(0.24, 0.16, 0.24)))


# ---------------------------------------------------------------- dedans : sièges, jeux, salons

## Fauteuil ou tabouret de velours : coque ronde, pieds de bois sombre, papillon au dos. `b` : +Z = devant.
func _siege(p: Vector3, b: Basis, haut := false) -> void:
	var cle := "siege_haut" if haut else "siege"
	var h := 0.82 if haut else 0.56
	if not _meshes.has(cle):
		var v := Bibliotheque.Amas.new()
		_verser(v, tourner(PackedVector2Array([Vector2(0.0, h - 0.16), Vector2(0.29, h - 0.16), Vector2(0.34, h - 0.10), Vector2(0.34, h - 0.03), Vector2(0.27, h + 0.02), Vector2(0.0, h + 0.035)]), 14), Transform3D())
		var demi := 1.15 if haut else 1.75
		var nb := 12
		var rangs: Array[PackedVector3Array] = []
		var dehors: Array[Vector3] = []
		for i in nb + 1:
			var a := lerpf(-demi, demi, float(i) / nb)
			var d := Vector3(sin(a), 0, -cos(a))
			var creux := pow(absf(a) / demi, 2.5)
			var sommet := h + lerpf(0.34 if haut else 0.50, 0.12 if haut else 0.20, creux)
			dehors.append(d)
			rangs.append(PackedVector3Array([d * 0.37 + Vector3(0, h - 0.14, 0), d * 0.45 + Vector3(0, sommet - 0.04, 0), d * 0.41 + Vector3(0, sommet, 0),
					d * 0.34 + Vector3(0, sommet - 0.04, 0), d * 0.30 + Vector3(0, h - 0.02, 0)]))
		for i in nb:
			for j in 4:
				var vers: float = [1.0, 0.5, -0.5, -1.0][j]
				var leve := Vector3(0, 0.9 if j in [1, 2] else 0.0, 0)
				var n0 := dehors[i] * vers + leve
				var n1 := dehors[i + 1] * vers + leve
				v.carre(rangs[i][j], rangs[i + 1][j], rangs[i + 1][j + 1], rangs[i][j + 1], n0.normalized(), n1.normalized())
		_meshes[cle] = v.ajouter_a(ArrayMesh.new())
		var pieds := Bibliotheque.Amas.new()
		for k in 4:
			var d := Vector3(sin(PI * 0.25 + PI * 0.5 * k), 0, cos(PI * 0.25 + PI * 0.5 * k))
			pieds.tube(PackedVector3Array([d * (0.36 if haut else 0.31), d * 0.22 + Vector3(0, h - 0.14, 0)]), 0.022, Vector3(-d.z, 0, d.x), 5)
		if haut:
			var cercle := PackedVector3Array()
			for k in 12:
				cercle.append(Vector3(sin(TAU * k / 12.0) * 0.31, 0.28, cos(TAU * k / 12.0) * 0.31))
			pieds.tube(cercle, 0.014, Vector3.UP, 4, true)
		_meshes[cle + "_pieds"] = pieds.ajouter_a(ArrayMesh.new())
	var t := Transform3D(b, p)
	_lot(_meshes[cle], "velours_orange", t)
	_lot(_meshes[cle + "_pieds"], "bronze", t)
	_neon(p + b * Vector3(0, h + (0.10 if haut else 0.17), -0.475), b * _ry(PI) * Basis(Vector3.RIGHT, -0.12), 0.36 if haut else 0.46)
	_cylindre_solide(p, 0.28, h + 0.2)


func _jeux_et_sieges() -> void:
	var existe := ResourceLoader.exists("res://scripts/casino/jeu_casino.gd")
	for e: Array in JEUX:
		var b := _ry(e[3])
		var p := _p(e[1], SOL, e[2])
		var jeu: Node3D = JeuCasino.creer(e[0]) if existe else null
		if jeu:
			jeu.transform = Transform3D(b, p)
			add_child(jeu)
		else:
			var taille: Vector3 = RESERVES[e[0]]
			_bloc(taille, p + Vector3(0, taille.y * 0.5, 0), "acajou", true, b)
		# Sièges : le milieu du côté +Z reste libre pour le joueur.
		var places := []
		match e[0]:
			"blackjack":
				places = [Vector3(-1.2, 1.75, -0.30), Vector3(1.2, 1.75, 0.30), Vector3(-2.2, 0.75, -1.1), Vector3(2.2, 0.75, 1.1)]
			"roulette":
				places = [Vector3(-1.45, 1.95, -0.1), Vector3(1.45, 1.95, 0.1), Vector3(-2.85, 0.7, -1.35), Vector3(2.85, 0.7, 1.35)]
		for s: Vector3 in places:
			_siege(p + b * Vector3(s.x, 0, s.y), b * _ry(PI + s.z))


func _salons() -> void:
	# Canapé rouge devant la cascade, tables basses et lanternes.
	var b := _ry(0.70)
	var p := _p(-9.6, SOL, -8.7)
	_canape_rouge(p, b)
	var t := p + b * Vector3(0, 0, 1.55)
	_table_basse(t, 0.55)
	_lanterne_papillon(t + Vector3(0, 0.45, 0), 0.42)
	# Petit salon au sud-ouest : deux fauteuils autour d'un guéridon.
	for e: Array in [[-18.2, 11.8, 0.6], [12.6, 13.2, -2.6]]:
		var q := _p(e[0], SOL, e[1])
		var r := _ry(e[2])
		_table_basse(q, 0.45)
		_lanterne_papillon(q + Vector3(0, 0.45, 0), 0.40)
		for s: float in [-1.0, 1.0]:
			_siege(q + r * Vector3(s * 1.1, 0, -0.35), r * _ry(-s * 1.25))
	# Bannière « LIFE » sous la couronne, à gauche en entrant.
	_banniere(CENTRE + DOME + _dir(228.0) * 11.3 + Vector3(0, 7.55, 0), _ry(0.35), 1.9, 4.3)
	# Lanternes au sol.
	for e: Vector3 in [Vector3(-4.7, 12.6, 1.2), Vector3(4.7, 12.6, 1.2), Vector3(-5.3, 13.2, 0.8), Vector3(5.3, 13.2, 0.8), Vector3(-4.9, -13.3, 1.2), Vector3(-19.6, -1.0, 1.1),
			Vector3(-18.9, 14.0, 1.2), Vector3(18.6, 13.2, 1.3), Vector3(17.8, 13.9, 0.85), Vector3(-5.6, -11.4, 0.75), Vector3(15.2, -3.9, 0.9)]:
		_lanterne_papillon(_p(e.x, SOL, e.y), e.z, _hasard.randf())


func _banniere(haut: Vector3, b: Basis, l: float, h: float) -> void:
	_drapeau(haut, b, l, h)
	for x: float in [-0.5, 0.5]:
		_segment(haut + b * Vector3(x * l, 0, 0), haut + b * Vector3(x * l, 0.5, 0), 0.03, "or")
	_texte("LIFE", l * 0.20, haut + b * Vector3(0, -h * 0.70, 0.08), b)


func _table_basse(p: Vector3, r: float) -> void:
	_lot(_tourne("table_basse", PackedVector2Array([Vector2(0.6, 0), Vector2(0.6, 0.05), Vector2(0.12, 0.12), Vector2(0.10, 0.36), Vector2(0.95, 0.40), Vector2(1.0, 0.42), Vector2(1.0, 0.45), Vector2(0.0, 0.45)]), 20),
			"or", _t(p, Vector3(r, 1.0, r)))
	_lot(_cylindre_mem(1.0, 0.02, 24), "plateau", _t(p + Vector3(0, 0.45, 0), Vector3(r * 0.93, 1, r * 0.93)))
	_cylindre_solide(p, r, 0.46)


## Grand canapé capitonné de velours rouge (`b` : +Z = devant).
func _canape_rouge(p: Vector3, b: Basis) -> void:
	var l := 4.2
	_bloc(Vector3(l, 0.34, 1.0), p + b * Vector3(0, 0.25, 0), "velours_rouge", false, b)
	_bloc(Vector3(l, 0.62, 0.24), p + b * Vector3(0, 0.68, -0.45), "velours_rouge", false, b)
	_bloc(Vector3(l + 0.5, 0.08, 1.05), p + b * Vector3(0, 0.06, 0), "or", false, b)
	for i in 3:
		_lot(_sphere_fine, "velours_rouge", _t(p + b * Vector3((i - 1) * l / 3.0, 0.46, 0.08), Vector3(l / 2.85, 0.28, 1.0), b))
	for i in 6:
		_lot(_sphere_fine, "velours_rouge", _t(p + b * Vector3((i - 2.5) * l / 6.0, 0.82, -0.36), Vector3(l / 5.4, 0.72, 0.34), b))
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(0.3, 0.6, 1.05), p + b * Vector3(s * (l * 0.5 + 0.1), 0.38, 0.02), "velours_rouge", false, b)
		_lot(_cyl_unite, "velours_rouge", _t(p + b * Vector3(s * (l * 0.5 + 0.12), 0.68, 0.02), Vector3(0.42, 1.08, 0.42), b * Basis(Vector3.RIGHT, PI * 0.5)))
		_lot(_sphere_unite, "or", _t(p + b * Vector3(s * (l * 0.5 + 0.12), 0.68, 0.56), Vector3(0.24, 0.24, 0.06), b))
		for x: float in [0.28, 0.40]:
			_lot(_sphere_unite, "coussin" if x < 0.3 else "or", _t(p + b * Vector3(s * x * l, 0.80, -0.10), Vector3(0.48, 0.44, 0.20), b * Basis(Vector3.BACK, s * 0.3) * Basis(Vector3.RIGHT, -0.3)))
	_boite_solide(Vector3(l + 0.5, 0.5, 1.05), Transform3D(b, p + Vector3(0, 0.25, 0)))
	_boite_solide(Vector3(l + 0.5, 1.1, 0.3), Transform3D(b, p + b * Vector3(0, 0.55, -0.45)))


# ---------------------------------------------------------------- dedans : plantes

## Feuille arquée, de 1 m de long, qui part de l'origine vers +Z et retombe.
func _feuille_longue(fine: bool) -> Mesh:
	var cle := "palme" if fine else "feuille"
	if not _meshes.has(cle):
		var am := Bibliotheque.Amas.new()
		var nb := 6
		var axe := PackedVector3Array()
		var larg := PackedFloat32Array()
		for i in nb + 1:
			var t := float(i) / nb
			axe.append(Vector3(0, sin(t * 2.1) * 0.62, t * 0.35 + t * t * 0.45))
			larg.append((0.075 if fine else 0.17) * pow(sin(PI * clampf(t * 0.93 + 0.06, 0.0, 1.0)), 0.7))
		for i in nb:
			for s: float in [-1.0, 1.0]:
				var a := axe[i] + Vector3(s * larg[i], larg[i] * 0.35, 0)
				var b := axe[i + 1] + Vector3(s * larg[i + 1], larg[i + 1] * 0.35, 0)
				var d := (axe[i + 1] - axe[i]).normalized()
				var n := d.cross(Vector3.RIGHT) * -1.0 + Vector3(-s * 0.35, 0, 0)
				n = n.normalized() if n.y > 0.0 else (-n).normalized()
				am.carre(axe[i], axe[i + 1], b, a, n, n)
		_meshes[cle] = am.ajouter_a(ArrayMesh.new())
	return _meshes[cle]


## Grande plante en pot doré, fleurie au pied.
func _plante(p: Vector3, taille := 1.0, pot := true, fleurs := true) -> void:
	var y := 0.0
	if pot:
		_lot(_vase(), "marbre_dore", _t(p, Vector3.ONE * 0.62))
		_lot(_anneau(0.42, 0.025), "or", Transform3D(Basis(), p + Vector3(0, 0.64, 0)))
		_cylindre_solide(p, 0.42, 1.2)
		y = 0.55
	for i in 11:
		var a := TAU * i / 11.0 * 2.618 + _hasard.randf() * 0.4
		var s := taille * _hasard.randf_range(1.0, 1.6)
		_lot(_feuille_longue(false), "feuille", Transform3D(_ry(a) * Basis(Vector3.RIGHT, lerpf(-0.45, 0.35, (i % 4) / 3.0)).scaled(Vector3.ONE * s), p + Vector3(0, y, 0)))
	if fleurs:
		_bouquet(p + Vector3(0, y, 0), 0.5 * maxf(taille, 0.8), 6)


func _bouquet(p: Vector3, r: float, nb: int) -> void:
	for i in nb:
		var a := TAU * i / nb + _hasard.randf()
		var d := Vector3(cos(a), 0, sin(a)) * r * _hasard.randf_range(0.7, 1.15)
		_lotus(p + d + Vector3(0, _hasard.randf_range(0.10, 0.42), 0), _hasard.randf_range(0.32, 0.5))
		_feuillage(p + d * 0.9 + Vector3(0, 0.12, 0), _hasard.randf_range(0.4, 0.65), d + Vector3(0, 0.4, 0), 0.0)


func _palmier(p: Vector3, h: float) -> void:
	var haut := p + Vector3(_hasard.randf_range(-0.3, 0.3), h, _hasard.randf_range(-0.3, 0.3))
	var milieu := p.lerp(haut, 0.5) + Vector3(0.15, 0, -0.1)
	_segment(p, milieu, 0.24, "ecorce")
	_segment(milieu, haut, 0.18, "ecorce")
	for i in 15:
		var a := TAU * i / 15.0 * 2.618
		_lot(_feuille_longue(true), "feuille", Transform3D(_ry(a) * Basis(Vector3.RIGHT, lerpf(-0.35, 0.75, (i % 5) / 4.0)).scaled(Vector3(1.6, 1.5, 1.9) * _hasard.randf_range(0.9, 1.2)), haut))


func _verdure_dedans() -> void:
	# Glycines et lierre sur toute la couronne.
	for i in 24:
		var a := 15.0 * i
		var pts := PackedVector3Array()
		for k in 3:
			pts.append(CENTRE + DOME + _dir(a + 7.0 * k) * 12.85 + Vector3(0, 8.35, 0))
		_guirlande(pts, 3.4, 1.0)
		for k in 12:
			var d := _dir(a + 1.25 * k)
			_feuillage(CENTRE + DOME + d * _hasard.randf_range(12.6, 13.9) + Vector3(0, _hasard.randf_range(7.8, 8.6), 0), _hasard.randf_range(0.9, 1.5), d, 0.0)
		for k in 3:          # quelques touffes passent par-dessus la couronne, sous les étoiles
			var d := _dir(a + 5.0 * k)
			_feuillage(CENTRE + DOME + d * 11.25 + Vector3(0, _hasard.randf_range(8.6, 9.1), 0), _hasard.randf_range(0.7, 1.2), -d, 0.0)
			if k == 1:
				_grappe(CENTRE + DOME + d * 11.0 + Vector3(0, 8.7, 0), _hasard.randf_range(0.7, 1.4), 0.36)
	# Longues grappes près des colonnes, du bar et de la cascade.
	for a in COLONNES:
		var c := CENTRE + DOME + _dir(a) * 12.0
		for i in 18:
			var d := _dir(_hasard.randf() * 360.0) * _hasard.randf_range(0.6, 1.15)
			_grappe(c + d + Vector3(0, 7.8, 0), _hasard.randf_range(1.0, 2.3), _hasard.randf_range(0.34, 0.50))
			_feuillage(c + d * 1.05 + Vector3(0, _hasard.randf_range(7.4, 8.2), 0), _hasard.randf_range(0.8, 1.3), d, 0.0)
		for i in 26:
			var t := i / 25.0
			var d := _dir(a + 200.0 + 420.0 * t) * 0.56
			_feuillage(c + d + Vector3(0, 7.6 - 4.6 * t, 0), _hasard.randf_range(0.55, 0.95) * (1.1 - 0.5 * t), d, 0.0)
	for e: Array in [[196.0, 344.0, 6.1, 6.45]]:
		for i in 60:
			var a := lerpf(e[0], e[1], i / 59.0)
			var d := _dir(a)
			_feuillage(CENTRE + BAR + d * _hasard.randf_range(5.3, 6.2) + Vector3(0, e[3] + _hasard.randf_range(0.0, 0.5), 0), _hasard.randf_range(0.7, 1.2), d, 0.0)
			if i % 3 == 0:
				_grappe(CENTRE + BAR + d * 6.22 + Vector3(0, 6.5, 0), _hasard.randf_range(0.5, 1.1), 0.3)
	# Mur végétal de part et d'autre de la cascade, lierre qui retombe du plafond.
	var b := _ry(PI * 0.25)
	for i in 150:
		var x := _hasard.randf_range(2.9, 8.4) * (1.0 if i % 2 == 0 else -1.0)
		var y := _hasard.randf_range(0.8, 8.5)
		_feuillage(CENTRE + COIN + b * Vector3(x, y, 9.4 - 0.08 * absf(x) - 0.16 * y), _hasard.randf_range(0.9, 1.6), b * Vector3(0, 0.3, 1), 0.0)
	_guirlande(PackedVector3Array([CENTRE + COIN + b * Vector3(-7.6, 8.4, 8.4), CENTRE + COIN + b * Vector3(7.6, 8.4, 8.4)]), 5.0, 1.7)
	for e: Array in [[-5.6, 9.9, 3.6], [5.4, 10.4, 4.2], [-7.2, 8.8, 4.6], [7.0, 9.2, 3.2]]:
		_palmier(CENTRE + COIN + b * Vector3(e[0], 0.2, e[1]), e[2])
	for x: float in [-5.2, -4.6, 4.5, 5.3, 6.2]:
		_plante(CENTRE + COIN + b * Vector3(x, 0.3, 11.2 - absf(x) * 0.1), 1.0, false)
	# Plantes en pot.
	for e: Array in [[-20.2, 14.1, 1.5], [-20.2, -3.2, 1.3], [20.0, 14.0, 1.5], [15.3, 14.2, 1.1], [20.3, -4.5, 1.2], [-12.4, 14.2, 1.1], [10.9, 14.3, 0.9]]:
		_plante(_p(e[0], SOL, e[1]), e[2])
	# Grands massifs fleuris de part et d'autre de l'entrée, au pied des premières colonnes.
	for s: float in [-1.0, 1.0]:
		for e: Vector3 in [Vector3(7.6, 12.6, 1.35), Vector3(6.4, 13.6, 1.0)]:
			_plante(_p(s * e.x, SOL, e.y), e.z)
		_bouquet(_p(s * 6.9, 0.25, 11.7), 0.75, 9)
		_bouquet(_p(s * 8.5, 0.2, 13.2), 0.7, 8)
		_cylindre_solide(_p(s * 7.6, 0, 12.4), 1.0, 0.9)
	# Lierre en haut des murs.
	for s: float in [-1.0, 1.0]:
		_guirlande(PackedVector3Array([_p(s * 6.8, 8.1, 14.8), _p(s * 20.8, 8.1, 14.8), _p(s * 20.8, 8.1, 11.0 if s > 0.0 else -3.0)]), 2.6, 1.1)
	for i in 40:
		var a := lerpf(24.0, 72.0, i / 39.0)
		_feuillage(CENTRE + DOME + _dir(a) * (ARC_MACHINES - 0.4) + Vector3(0, _hasard.randf_range(7.6, 8.6), 0), _hasard.randf_range(0.8, 1.3), _dir(a + 180.0), 0.0)
		if i % 2 == 0:
			_grappe(CENTRE + DOME + _dir(a) * (ARC_MACHINES - 0.45) + Vector3(0, 8.0, 0), _hasard.randf_range(0.6, 1.5), 0.32)


# ---------------------------------------------------------------- portes, lumières, occlusion

## Deux battants de verre qui glissent de côté ; ils ne retiennent personne (pas de collision).
func _portes() -> void:
	var z := SUD - MUR - 0.12
	for s: float in [-1.0, 1.0]:
		var n := Node3D.new()
		n.name = "Battant%d" % (0 if s < 0.0 else 1)
		n.position = _p(s * DEMI_PORTE * 0.5, SOL, z)
		add_child(n)
		_battants.append(n)
		var l := DEMI_PORTE
		var h := HAUT_PORTE - SOL
		var cadre := Bibliotheque.Amas.new()
		for x: float in [-l * 0.5 + 0.06, l * 0.5 - 0.06]:
			cadre.boite(Vector3(x, h * 0.5, 0), Vector3(0.12, h, 0.08))
		for y: float in [0.1, 1.15, h - 0.08]:
			cadre.boite(Vector3(0, y, 0), Vector3(l, 0.16 if y != 1.15 else 0.06, 0.07))
		cadre.boite(Vector3(0, h * 0.5, 0), Vector3(0.04, h, 0.04))
		cadre.boite(Vector3(-s * (l * 0.5 - 0.28), 1.35, 0), Vector3(0.06, 1.1, 0.22))
		_interieur(_objet(cadre.ajouter_a(ArrayMesh.new()), "or", Transform3D(), n))
		_interieur(_quad(Vector2(l, h), "verre_porte", Transform3D(Basis(), Vector3(0, h * 0.5, 0)), n))
		_interieur(_quad(Vector2(1.5, 1.5), "neon", Transform3D(Basis(), Vector3(0, 2.6, 0.03)), n))
	# Imposte en éventail au-dessus des battants.
	var eventail := PackedVector3Array()
	for i in 17:
		var t := PI - PI * i / 16.0
		var q := Vector3(cos(t) * DEMI_PORTE, 3.4 + sin(t) * DEMI_PORTE, 0)
		if q.y > HAUT_PORTE:
			eventail.append(q)
	var verre := _am("verre_porte")
	var c := Vector3(0, HAUT_PORTE, 0)
	for i in eventail.size() - 1:
		verre.tri(_p(0, HAUT_PORTE, z), CENTRE + eventail[i] + Vector3(0, 0, z), CENTRE + eventail[i + 1] + Vector3(0, 0, z), Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE)
	for i in range(0, eventail.size(), 2):
		_am("or").tube(PackedVector3Array([CENTRE + c + Vector3(0, 0, z), CENTRE + eventail[i] + Vector3(0, 0, z)]), 0.035, Vector3.BACK, 4)
	_boite("or", Vector3(DEMI_PORTE * 2.0, 0.22, 0.24), 0, HAUT_PORTE + 0.08, z)


func _lumieres() -> void:
	_lum_lustre = _lueur(_p(0, 5.6, -1), Color("ffbe72"), 3.4 * _eclat, 17.0)
	_lueur(_p(15.4, 3.4, 4.5), Color("ffa04a"), 2.6, 9.0)
	_lum_cascade = _lueur(_p(-13.2, 3.4, -9.2), Color("a884ff"), 3.0, 9.5)
	_lueur(_p(-11.8, 4.2, 4.6), OR_CHAUD, 2.2, 9.5)
	_lueur(_p(10.0, 3.8, -8.4), Color("e070ff"), 2.2, 8.0)
	_lum_alcove = _lueur(_p(0, 4.2, -14.2), OR_CHAUD, 1.8, 7.0)
	_lueur(_p(0, 5.6, 19.4), OR_CHAUD, 2.6, 11.0)


func _occulteur(taille: Vector3, x: float, y: float, z: float, base := Basis()) -> void:
	var o := OccluderInstance3D.new()
	var boite := BoxOccluder3D.new()
	boite.size = taille
	o.occluder = boite
	o.transform = Transform3D(base, _p(x, y, z))
	add_child(o)


## Murs et toit cachent la salle du dehors, et la Cité du dedans. Seule l'entrée reste ouverte au regard.
func _occulteurs() -> void:
	for s: float in [-1.0, 1.0]:
		_occulteur(Vector3(0.2, 9.8, 33.4), s * 21.4, 4.95, -1.0)
		_occulteur(Vector3(18.0, 9.8, 0.2), s * 12.5, 4.95, 15.5)
	_occulteur(Vector3(43.0, 9.8, 0.2), 0, 4.95, -17.5)
	_occulteur(Vector3(6.8, 3.0, 0.2), 0, 8.3, 15.6)
	_occulteur(Vector3(43.0, 0.2, 33.0), 0, TOIT - 0.3, -1.0)


# ---------------------------------------------------------------- vie (une fois dans la scène)

func _process(delta: float) -> void:
	var t := PlanLieux.horloge()
	if _grand_papillon:
		_regler_ailes(_ouverture + 0.16 * sin(t * 1.5))
		_grand_papillon.position.y = SOL + 2.2 + 0.08 * sin(t * 0.9)
	var j := _joueur()
	if j == null:
		return
	_repos -= delta
	_repos_alcove -= delta
	var p := j.global_position - CENTRE
	_surveiller_portes(p)
	_surveiller_salle(j, p)
	if _present:
		_surveiller_sol(j, p)
		_surveiller_alcove(p)


func _regler_ailes(ouverture: float) -> void:
	for i in _ailes.size():
		var s := -1.0 if i == 0 else 1.0
		_ailes[i].basis = Basis(Vector3.UP, -s * ouverture) * Basis.from_scale(Vector3(s * 1.45, 1.75, 1.0))


func _surveiller_portes(p: Vector3) -> void:
	var pres := absf(p.x) < 6.5 and absf(p.z - SUD) < (7.5 if _ouvert else 6.0) and p.y < 7.0
	if pres == _ouvert:
		return
	_ouvert = pres
	if _tween_portes:
		_tween_portes.kill()
	_tween_portes = create_tween().set_parallel(true)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var x := CENTRE.x + s * (DEMI_PORTE * (1.46 if _ouvert else 0.5))
		_tween_portes.tween_property(_battants[i], "position:x", x, 0.55 if _ouvert else 0.9) \
				.set_trans(Tween.TRANS_BACK if _ouvert else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_son("ui_apparition", _p(0, 2.5, SUD), 0.8 if _ouvert else 0.65, -8.0)


func _regler_lustre(v: float) -> void:
	_eclat = v
	_lum_lustre.light_energy = 3.4 * v
	_mat_sol.set_shader_parameter("feu", 0.45 + 0.6 * v)
	(_m["cristaux"] as ShaderMaterial).set_shader_parameter("energie", 1.0 + 1.35 * v)


func _regler_fete(v: float) -> void:
	for m in _mats_ampoules:
		m.set_shader_parameter("fete", v)
	_mat_sol.set_shader_parameter("fete", v)


func _surveiller_salle(_j: Node3D, p: Vector3) -> void:
	var dedans := absf(p.x) < DEMI and p.z > NORD and p.z < (SUD - 1.0 if not _present else SUD + 3.0) and p.y > -1.0 and p.y < PLAFOND + 5.0
	if dedans == _present:
		return
	_present = dedans
	if _tween_lustre:
		_tween_lustre.kill()
	_tween_lustre = create_tween()
	if not dedans:
		_mat_sol.set_shader_parameter("joueur", Vector2(9999, 9999))
		_tween_lustre.tween_method(_regler_lustre, _eclat, 0.55, 2.0).set_trans(Tween.TRANS_SINE)
		return
	# Le lustre s'embrase, puis retrouve son éclat doré.
	_tween_lustre.tween_method(_regler_lustre, _eclat, 1.0, 1.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	if _repos <= 0.0:
		_repos = REPOS
		_embraser(2.4)
		_son("lumiere_vers_monument", _p(0, 5, 0), 1.0, -2.0)
		_envolee(_p(0, 5.2, -1), 26, 3.0)


## Les ampoules scintillent en or et violet pendant `duree` secondes.
func _embraser(duree: float) -> void:
	var t := create_tween()
	t.tween_method(_regler_fete, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(duree)
	t.tween_method(_regler_fete, 1.0, 0.0, 1.2).set_trans(Tween.TRANS_SINE)


## Les papillons du sol brillent sous les pas ; les sept réveillés, toute la salle s'illumine.
func _surveiller_sol(j: Node3D, p: Vector3) -> void:
	_mat_sol.set_shader_parameter("joueur", Vector2(j.global_position.x, j.global_position.z))
	var ici := -1
	if p.y < 0.6:
		for i in PAPILLONS.size():
			if PAPILLONS[i].distance_to(Vector2(p.x, p.z)) < 1.0:
				ici = i
	if ici == _sous_pas:
		return
	_sous_pas = ici
	if ici < 0:
		return
	var nouveau := not _eveilles.has(ici)
	_eveilles[ici] = true
	var o := _p(PAPILLONS[ici].x, SOL + 0.2, PAPILLONS[ici].y)
	_son("note", o, GAMME[ici], -4.0 if nouveau else -10.0)
	if nouveau:
		_envolee(o, 12, 2.0)
	if _eveilles.size() == PAPILLONS.size():
		_eveilles.clear()
		_son("record", o, 1.0, -2.0)
		_embraser(5.0)
		_envolee(_p(0, 4.8, -1), 40, 4.0)


func _surveiller_alcove(p: Vector3) -> void:
	var pres := Vector2(p.x, p.z + 15.9).length() < (4.0 if not _alcove else 7.0)
	if pres == _alcove or (pres and _repos_alcove > 0.0):
		return
	_alcove = pres
	if _tween_alcove:
		_tween_alcove.kill()
	_tween_alcove = create_tween().set_parallel(true)
	_tween_alcove.tween_property(self, "_ouverture", 0.05 if pres else 0.35, 1.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween_alcove.tween_property(_lum_alcove, "light_energy", 4.0 if pres else 1.8, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween_alcove.tween_property(_lum_alcove, "light_color", Color("d080ff") if pres else OR_CHAUD, 1.0)
	if pres:
		_repos_alcove = 12.0
		_son("attraper_irise", _grand_papillon.global_position, 0.8, -4.0)
		_envolee(_grand_papillon.global_position, 30, 3.4)
		_tween_alcove.tween_method(_regler_constellation, 0.0, 1.0, 3.0).set_trans(Tween.TRANS_SINE)
	else:
		# La constellation reste un moment dans la voûte, le temps de lever les yeux.
		_tween_alcove.tween_method(_regler_constellation, 1.0, 0.0, 4.0).set_delay(20.0)


func _regler_constellation(v: float) -> void:
	_mat_ciel.set_shader_parameter("constellation", v)
