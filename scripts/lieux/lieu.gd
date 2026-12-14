class_name Lieu
extends Batisseur
## Base commune des cinq lieux autour de la Cité (voir PlanLieux) : les objets qui se répètent d'un lieu
## à l'autre (papillons d'or, lanternes, étendards, hortensias, glycines, kiosques, nénuphars, chemins, eau)
## sont faits ici, pour que la carte ait une seule et même patte.
##
## Un lieu :
##   - surcharge `construire()` : `_preparer(graine)`, les objets, puis `_terminer()` ;
##     c'est appelé dans un autre fil, hors de l'arbre : ni get_tree(), ni global_transform, ni Tween ici ;
##   - anime dans `_process(delta)` (appelé seulement quand le joueur est à moins de PORTEE_VIE du lieu) ;
##   - travaille en coordonnées du monde (le nœud reste à l'origine) ; le sol d'un lieu est à y = 0,
##     l'eau à PlanLieux.EAU ; ailleurs, `_sol(x, z)`.

const PORTEE_VIE := 170.0
## Au-delà, les petits objets (fleurs, lanternes…) ne sont plus dessinés.
const PORTEE_DETAIL := 110.0

const OR_CHAUD := Color("ffb45a")
const ROSES: Array[Color] = [Color("e86fc0"), Color("c85fd6"), Color("f2a6d8"), Color("9a6be0"), Color("f7d3ea")]
const BLANCS: Array[Color] = [Color("fbf3e4"), Color("efe6ff"), Color("f7d9ee")]

## Identifiant dans PlanLieux.LIEUX (posé par la classe du lieu).
var id := ""

var _feuillages: Array[Transform3D] = []
var _feuillages_c: Array[Color] = []
var _grappes: Array[Transform3D] = []
var _grappes_c: Array[Color] = []
var _aile: QuadMesh
var _sphere_fine: SphereMesh
var _meshes := {}


func _preparer(graine: int) -> void:
	super(graine)
	_aile = QuadMesh.new()
	_aile.size = Vector2.ONE
	_aile.center_offset = Vector3(0.5, 0, 0)      # le bord intérieur de l'aile est sur l'axe du corps
	_sphere_fine = SphereMesh.new()
	_sphere_fine.radius = 0.5
	_sphere_fine.height = 1.0
	_sphere_fine.radial_segments = 20
	_sphere_fine.rings = 10

	_m["marbre"] = _marbre_poli(Color(1.0, 0.95, 0.88), 0.34)
	_m["marbre_dore"] = _marbre_poli(Color(1.0, 0.84, 0.64), 0.4)
	_m["or"] = _metal(Color("f0bd5a"), 1.0, 0.22)
	_m["bronze"] = _metal(Color("9a6a35"), 0.9, 0.38)
	_m["acier_blanc"] = _metal(Color("f3e9dc"), 0.35, 0.3)
	_m["bois_sombre"] = _pierre(Color("3e2518"), 0.55, 0.6, 0.9)
	_m["bois_ponton"] = _pierre(Color("8a5a3a"), 0.6, 0.8, 0.7)
	_m["velours"] = _pierre(Color("6a2a7a"), 0.9, 0.3, 2.0)
	_m["coussin"] = _pierre(Color("f1dcc4"), 0.9, 0.3, 2.0)
	_m["corde"] = _pierre(Color("b89a6a"), 0.95, 1.2, 4.0)
	_m["pierre_moussue"] = _pierre(Color("b3a78e"), 0.9, 1.0, 0.5)
	_m["liseuse"] = _lumineux(Color("ffe2b0"), Color("ffb45a"), 3.0)     # filets de lumière au ras du sol
	_m["flamme"] = _lumineux(Color("ffe9bf"), Color("ffa43c"), 5.5)
	_m["cristal"] = _lumineux(Color("f3e4ff"), Color("c99cff"), 1.6)
	var aile := _vitrail(0, false)
	aile.set_shader_parameter("energie", 2.6)
	aile.set_shader_parameter("cellules", 7.0)
	aile.set_shader_parameter("c_bord", Color("e8792c"))
	aile.set_shader_parameter("c_rose", Color("ffc46a"))
	_m["aile_or"] = aile                            # ailes des papillons d'or, lumineuses
	var dome := _vitrail(2, false)
	dome.set_shader_parameter("energie", 1.3)
	dome.set_shader_parameter("cellules", 5.0)
	dome.set_shader_parameter("c_milieu", Color("d86bd0"))
	_m["vitrail_dome"] = dome                       # toits de verre rose et violet
	var fleur := ShaderMaterial.new()
	fleur.shader = load("res://shaders/lieux/fleur.gdshader")
	_m["fleur_boule"] = fleur
	var etendard := ShaderMaterial.new()
	etendard.shader = load("res://shaders/lieux/etendard.gdshader")
	_m["etendard_papillon"] = etendard
	var eau := ShaderMaterial.new()
	eau.shader = load("res://shaders/eau.gdshader")
	eau.set_shader_parameter("agitation", 0.45)
	eau.set_shader_parameter("couleur_fond", Color("16303c"))
	eau.set_shader_parameter("couleur_ciel", Color("f7a9b8"))
	eau.set_shader_parameter("echelle", 0.6)
	eau.set_shader_parameter("centre", Vector2(9999, 9999))
	_m["eau_lac"] = eau
	var voile := StandardMaterial3D.new()
	voile.albedo_color = Color(1.0, 0.92, 0.80)
	voile.cull_mode = BaseMaterial3D.CULL_DISABLED
	voile.roughness = 0.9
	voile.backlight_enabled = true
	voile.backlight = Color(0.8, 0.6, 0.4)
	_m["voile"] = voile
	var dalles := (_m["paves"] as ShaderMaterial).duplicate() as ShaderMaterial
	dalles.set_shader_parameter("taille_dalle", 1.3)
	dalles.set_shader_parameter("couleur_a", Color("ead9c6"))
	dalles.set_shader_parameter("couleur_b", Color("cdb8a6"))
	_m["dalles_claires"] = dalles
	var lotus := StandardMaterial3D.new()
	lotus.vertex_color_use_as_albedo = true
	lotus.vertex_color_is_srgb = true
	lotus.cull_mode = BaseMaterial3D.CULL_DISABLED
	lotus.roughness = 0.5
	lotus.emission_enabled = true
	lotus.emission = Color("ff8fd0")
	lotus.emission_energy_multiplier = 0.25
	_m["lotus"] = lotus


func _terminer() -> void:
	super()
	_cartes()


## Marbre de la Grande Place (« marble_01 », Poly Haven), en coordonnées monde.
func _marbre_poli(teinte: Color, rugosite: float) -> ORMMaterial3D:
	var m := ORMMaterial3D.new()
	m.albedo_texture = load("res://textures/place/marble_01_diffuse.jpg")
	m.albedo_color = teinte
	m.orm_texture = load("res://textures/place/marble_01_arm.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://textures/place/marble_01_nor_gl.jpg")
	m.normal_scale = 0.8
	m.roughness = rugosite
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.36
	return m


# ---------------------------------------------------------------- outils

func _v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)


## Comme _lot, pour un petit objet qui n'est plus dessiné au-delà de `fin` mètres.
## `couleur` : teinte de l'instance (seulement pour les matériaux qui s'en servent, comme « fleur_boule »).
func _lot_detail(maillage: Mesh, materiau: String, t: Transform3D, fin := PORTEE_DETAIL, couleur := Color.TRANSPARENT) -> void:
	# Par paquets de 32 m : la distance se mesure au paquet, et ce qui est hors champ est coupé.
	var cellule := Vector2i(floori(t.origin.x / 32.0), floori(t.origin.z / 32.0))
	var cle := "detail:%d:%s:%d:%s:%s" % [maillage.get_instance_id(), materiau, int(fin), cellule, couleur.a > 0.0]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": maillage, "materiau": materiau, "t": [], "c": [], "fin": fin, "sans_ombre": materiau in SANS_OMBRE}
	_lots[cle]["t"].append(t)
	if couleur.a > 0.0:
		_lots[cle]["c"].append(couleur.srgb_to_linear())


func _bloc_detail(taille: Vector3, pos: Vector3, mat: String, base := Basis(), fin := PORTEE_DETAIL) -> void:
	_lot_detail(_boite_unite, mat, _t(pos, taille, base), fin)


func _boule_detail(taille: Vector3, pos: Vector3, mat: String, base := Basis(), fin := PORTEE_DETAIL) -> void:
	_lot_detail(_sphere_unite, mat, _t(pos, taille, base), fin)


func _colonne_detail(diametre: float, hauteur: float, pos: Vector3, mat: String, fin := PORTEE_DETAIL) -> void:
	_lot_detail(_cyl_unite, mat, _t(pos, Vector3(diametre, hauteur, diametre)), fin)


## Vraie lumière : 12 par lieu au plus. Elle s'éteint en fondu au-delà d'une cinquantaine de mètres.
func _lueur(pos: Vector3, couleur := OR_CHAUD, energie := 1.6, portee := 9.0, parent: Node3D = self) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = couleur
	l.light_energy = energie
	l.omni_range = portee
	l.omni_attenuation = 1.3
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	l.distance_fade_length = 20.0
	l.position = pos
	parent.add_child(l)
	return l


## Solide de révolution. `profil` : points (rayon, hauteur) de bas en haut. `cannelures` creuse des sillons.
static func tourner(profil: PackedVector2Array, segments := 24, cannelures := 0, creux := 0.06) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in profil.size():
		for i in segments + 1:
			var a := TAU * i / segments
			var r := profil[j].x * (1.0 - (creux * absf(sin(a * cannelures * 0.5)) if cannelures > 0 else 0.0))
			st.set_uv(Vector2(float(i) / segments, float(j) / maxi(profil.size() - 1, 1)))
			st.add_vertex(Vector3(cos(a) * r, profil[j].y, sin(a) * r))
	for j in profil.size() - 1:
		for i in segments:
			var a := j * (segments + 1) + i
			var b := a + segments + 1
			for k in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- papillons, lanternes, étendards

## Papillon d'or lumineux. `base` : -Z regarde vers l'arrière du papillon, +Z vers le spectateur, +Y vers le haut.
## `envergure` en mètres ; `ouverture` : angle des ailes (0 = à plat, 0,5 = relevées vers le spectateur).
## `detail` : faux pour un grand papillon visible de loin.
func _papillon(pos: Vector3, base: Basis, envergure: float, ouverture := 0.35, detail := true) -> void:
	var l := envergure * 0.5
	for s: float in [-1.0, 1.0]:
		var b := base * Basis(Vector3.UP, -s * ouverture) * Basis.from_scale(Vector3(s * l, l * 1.15, 1.0))
		if detail:
			_lot_detail(_aile, "aile_or", Transform3D(b, pos))
		else:
			_lot(_aile, "aile_or", Transform3D(b, pos))
	var corps := Vector3(l * 0.09, l * 0.62, l * 0.09)
	_lot_detail(_sphere_fine, "or", _t(pos, corps, base), PORTEE_DETAIL if detail else 400.0)


## Lanterne de bronze aux papillons, posée au sol. `lumiere` : y met une vraie lumière (à compter !).
func _lanterne_papillon(pied: Vector3, hauteur := 0.9, angle := 0.0, lumiere := false) -> void:
	var b := _ry(angle)
	var l := hauteur * 0.42
	_bloc_detail(Vector3(l * 1.25, hauteur * 0.10, l * 1.25), pied + Vector3(0, hauteur * 0.05, 0), "bronze", b)
	_bloc_detail(Vector3(l * 0.78, hauteur * 0.52, l * 0.78), pied + Vector3(0, hauteur * 0.37, 0), "flamme", b)
	for x: float in [-0.46, 0.46]:
		for z: float in [-0.46, 0.46]:
			_bloc_detail(Vector3(l * 0.1, hauteur * 0.56, l * 0.1), pied + b * Vector3(x * l, hauteur * 0.37, z * l), "bronze", b)
	for k in 4:
		var f := b * _ry(PI * 0.5 * k)
		_papillon(pied + f * Vector3(0, hauteur * 0.38, l * 0.45), f, l * 0.72, 0.0)
	_bloc_detail(Vector3(l * 1.2, hauteur * 0.06, l * 1.2), pied + Vector3(0, hauteur * 0.67, 0), "bronze", b)
	_lot_detail(_cone4_unite, "bronze", _t(pied + Vector3(0, hauteur * 0.80, 0), Vector3(l * 1.5, hauteur * 0.2, l * 1.5), b * _ry(PI * 0.25)))
	_boule_detail(Vector3.ONE * l * 0.22, pied + Vector3(0, hauteur * 0.93, 0), "or")
	if lumiere:
		_lueur(pied + Vector3(0, hauteur * 0.9, 0), OR_CHAUD, 1.5, 7.0)


## Lanterne suspendue : `accroche` est le point d'attache, `chute` la longueur de la chaîne.
func _lanterne_suspendue(accroche: Vector3, chute := 0.6, taille := 0.5) -> void:
	_colonne_detail(0.025, chute, accroche - Vector3(0, chute * 0.5, 0), "bronze")
	var c := accroche - Vector3(0, chute + taille * 0.6, 0)
	_lot_detail(_cone_unite, "bronze", _t(c + Vector3(0, taille * 0.5, 0), Vector3(taille * 0.75, taille * 0.3, taille * 0.75)))
	_colonne_detail(taille * 0.5, taille * 0.7, c, "flamme")
	for k in 6:
		var a := TAU * k / 6.0
		_colonne_detail(0.02, taille * 0.74, c + Vector3(cos(a), 0, sin(a)) * taille * 0.29, "or")
	_colonne_detail(taille * 0.66, taille * 0.06, c - Vector3(0, taille * 0.38, 0), "bronze")
	_boule_detail(Vector3.ONE * taille * 0.14, c - Vector3(0, taille * 0.48, 0), "or")


## Étendard violet au papillon d'or sur son mât. `base` : +Z = côté visible.
func _etendard(pied: Vector3, base: Basis, hauteur := 5.0, largeur := 1.1) -> void:
	_lot(_cyl_unite, "bronze", _t(pied + Vector3(0, hauteur * 0.5, 0), Vector3(0.1, hauteur, 0.1)))
	_boule(Vector3(0.2, 0.34, 0.2), pied + Vector3(0, hauteur + 0.12, 0), "or")
	_drapeau(pied + base * Vector3(0, hauteur - 0.35, 0.10), base, largeur, largeur * 2.3)


## Le tissu seul, accroché par le haut en `haut` (à un mur, un balcon, une branche).
func _drapeau(haut: Vector3, base: Basis, largeur := 1.1, longueur := 2.6) -> void:
	if not _meshes.has("drapeau"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.center_offset = Vector3(0, -0.5, 0)
		var p := PlaneMesh.new()
		p.size = Vector2.ONE
		p.orientation = PlaneMesh.FACE_Z
		p.subdivide_depth = 12
		p.subdivide_width = 4
		p.center_offset = Vector3(0, -0.5, 0)
		_meshes["drapeau"] = p
	_lot(_meshes["drapeau"], "etendard_papillon", _t(haut, Vector3(largeur, longueur, 1.0), base))
	_lot(_cyl_unite, "or", _t(haut, Vector3(0.06, largeur * 1.2, 0.06), base * Basis(Vector3.BACK, PI * 0.5)))


# ---------------------------------------------------------------- fleurs et feuillages

## Massif d'hortensias. `couleurs` : ROSES, BLANCS ou une liste à toi.
func _hortensia(p: Vector3, taille := 1.0, couleurs: Array[Color] = ROSES) -> void:
	for i in 4:
		var d := Vector3(_hasard.randf_range(-0.5, 0.5), _hasard.randf_range(0.2, 0.45), _hasard.randf_range(-0.5, 0.5)) * taille
		_feuillage(p + d, taille * _hasard.randf_range(1.0, 1.4), d, 0.0)
	var n := 6 + _hasard.randi() % 4
	var teinte := couleurs[_hasard.randi() % couleurs.size()]
	for i in n:
		var a := TAU * i / n + _hasard.randf_range(-0.3, 0.3)
		var r := 0.0 if i == 0 else _hasard.randf_range(0.35, 0.62)
		var c := teinte if _hasard.randf() < 0.75 else couleurs[_hasard.randi() % couleurs.size()]
		_fleur(p + Vector3(cos(a) * r, 0.72 - r * 0.45 + _hasard.randf_range(-0.06, 0.1), sin(a) * r) * taille,
				_hasard.randf_range(0.34, 0.5) * taille, c)


## Une seule boule de fleurs.
func _fleur(p: Vector3, diametre: float, couleur: Color) -> void:
	_lot_detail(_sphere_fine, "fleur_boule", _t(p, Vector3(diametre, diametre * 0.82, diametre), _ry(_hasard.randf() * TAU)), PORTEE_DETAIL, couleur)


## Touffe de feuilles (carte). `dehors` : direction vers l'extérieur du buisson ; `fleuri` : 0 vert … 1 glycine.
func _feuillage(p: Vector3, taille: float, dehors: Vector3, fleuri := 1.0) -> void:
	var d := (dehors + Vector3(0, 0.3, 0)).normalized()
	var b := Basis.from_euler(Vector3(_hasard.randf_range(-1.2, 1.2), _hasard.randf() * TAU, _hasard.randf_range(-0.6, 0.6)))
	# Le feuillage vert est rangé à part (matériau sans fleurs).
	var liste := _feuillages if fleuri > 0.5 else _verts
	var couleurs := _feuillages_c if fleuri > 0.5 else _verts_c
	liste.append(Transform3D(b.scaled(Vector3.ONE * taille), p))
	couleurs.append(Color(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5, d.z * 0.5 + 0.5, _hasard.randf()))


var _verts: Array[Transform3D] = []
var _verts_c: Array[Color] = []


## Grappe de glycine qui pend depuis `haut`.
func _grappe(haut: Vector3, longueur := 1.0, largeur := 0.34) -> void:
	_grappes.append(Transform3D(_ry(_hasard.randf() * TAU).scaled(Vector3(largeur, longueur, largeur)), haut - Vector3(0, longueur * 0.5, 0)))
	_grappes_c.append(Color(0, 0, 0, _hasard.randf()))


## Guirlande de glycine le long d'une ligne de points (arche, poutre, balcon, branche).
func _guirlande(points: PackedVector3Array, densite := 3.0, longueur := 0.9) -> void:
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) * densite))
		for k in n:
			var p := a.lerp(b, (k + _hasard.randf()) / n) + Vector3(_hasard.randf_range(-0.15, 0.15), _hasard.randf_range(0.0, 0.15), _hasard.randf_range(-0.15, 0.15))
			if k % 2 == 0:
				_feuillage(p, _hasard.randf_range(0.55, 0.85), Vector3(_hasard.randf_range(-1, 1), 0.6, _hasard.randf_range(-1, 1)))
			_grappe(p, longueur * _hasard.randf_range(0.55, 1.2), _hasard.randf_range(0.24, 0.36))


func _cartes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_semer("Feuillages", quad, _mat_glycine(0, 1.0), _feuillages, _feuillages_c)
	_semer("Verts", quad, _mat_glycine(0, 0.0), _verts, _verts_c)
	_semer("Grappes", _croix(), _mat_glycine(1, 1.0), _grappes, _grappes_c)


func _mat_glycine(mode: int, floraison: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/glycine.gdshader")
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("floraison", floraison)
	return m


func _semer(nom: String, maillage: Mesh, mat: Material, t: Array[Transform3D], c: Array[Color]) -> void:
	if t.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = maillage
	multi.instance_count = t.size()
	for i in t.size():
		multi.set_instance_transform(i, t[i])
		multi.set_instance_custom_data(i, c[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nom
	mmi.multimesh = multi
	mmi.material_override = mat
	mmi.visibility_range_end = 230.0
	if garder_lots:
		mmi.set_meta("lots", [t.duplicate(), []])
	add_child(mmi)
	t.clear()
	c.clear()


## Deux quads croisés (grappes vues de partout).
func _croix() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a: float in [0.0, PI * 0.5]:
		var u := Vector3(cos(a), 0, sin(a)) * 0.5
		var h := Vector3(0, 0.5, 0)
		var coins := [[-u + h, Vector2(0, 0)], [u + h, Vector2(1, 0)], [u - h, Vector2(1, 1)], [-u - h, Vector2(0, 1)]]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(-sin(a), 0, cos(a)))
			st.set_uv(coins[k][1])
			st.add_vertex(coins[k][0])
	return st.commit()


# ---------------------------------------------------------------- kiosque, rideaux, canapés

## Kiosque au dôme de vitrail : marches, colonnes, arches, balustrades, rideaux, canapés, lanternes, papillon.
## `pied` : centre, au niveau du sol ; `entree` : direction (radians, atan2(x, z)) du côté ouvert.
func _kiosque(pied: Vector3, rayon := 4.0, entree := 0.0, meuble := true) -> void:
	var nb := 8
	var sol := pied + Vector3(0, 0.45, 0)
	for k in 3:
		var r := rayon + 1.2 - k * 0.4
		_lot(_cylindre_mem(r, 0.15, 32), "marbre", Transform3D(Basis(), pied + Vector3(0, 0.075 + 0.15 * k, 0)))
		_lot(_anneau(r + 0.01, 0.025), "liseuse", Transform3D(Basis(), pied + Vector3(0, 0.145 + 0.15 * k, 0)))
		var marche := CylinderShape3D.new()
		marche.radius = r
		marche.height = 0.15
		_solide(marche, Transform3D(Basis(), pied + Vector3(0, 0.075 + 0.15 * k, 0)))
	var h := 3.4
	var cote := 2.0 * rayon * sin(PI / nb)
	var arcade: Mesh = _meshes.get("arcade:%.2f" % cote)
	if arcade == null:
		arcade = Formes.arcade(cote, h + 0.5, cote - 0.5, h - cote * 0.5 + 0.35, 0.16, 20)
		_meshes["arcade:%.2f" % cote] = arcade
	for k in nb:
		var a := entree + TAU * (k + 0.5) / nb
		var p := sol + Vector3(sin(a), 0, cos(a)) * rayon
		_colonne(0.34, h, p + Vector3(0, h * 0.5, 0), "marbre", true)
		for y: float in [0.08, h - 0.1]:
			_colonne(0.5, 0.16, p + Vector3(0, y, 0), "or")
		_lanterne_suspendue(p * Vector3(1, 0, 1) + (pied - p) * Vector3(0.12, 0, 0.12) + Vector3(0, sol.y + h - 0.05, 0), 0.25, 0.42)
		# Le côté k va de la colonne k-1 à la colonne k ; le côté 0 est l'entrée.
		var m := entree + TAU * k / nb
		var b := _ry(m)
		var milieu := sol + b * Vector3(0, 0, rayon * cos(PI / nb))
		_lot(arcade, "marbre", Transform3D(b, milieu))
		_lot(_boite_unite, "or", _t(milieu + Vector3(0, h + 0.53, 0), Vector3(cote + 0.1, 0.1, 0.26), b))
		if k != 0:
			_lot(_boite_unite, "or", _t(milieu + Vector3(0, 0.85, 0), Vector3(cote - 0.3, 0.07, 0.1), b))
			for i in 7:
				_colonne_detail(0.05, 0.82, milieu + b * Vector3((i - 3) * cote / 8.0, 0.41, 0), "or")
			_boite_solide(Vector3(cote, 1.1, 0.2), Transform3D(b, milieu + Vector3(0, 0.55, 0)))
			for s: float in [-1.0, 1.0]:
				_tenture(milieu + b * Vector3(s * (cote * 0.5 - 0.42), h - 0.3, -0.12), b, 0.55, h - 0.35)
		_guirlande(PackedVector3Array([milieu + b * Vector3(-cote * 0.5, h + 0.6, 0.15), milieu + b * Vector3(cote * 0.5, h + 0.6, 0.15)]), 2.2, 0.7)
	# Dôme de vitrail, nervures d'or, papillon au sommet.
	var base := sol + Vector3(0, h + 0.55, 0)
	var montee := rayon * 0.72
	_lot(_dome(rayon + 0.25, montee, nb), "vitrail_dome", Transform3D(_ry(entree + PI / nb), base))
	for k in nb:
		var a := entree + TAU * (k + 0.5) / nb
		for j in 7:
			var t0 := PI * 0.5 * j / 7.0
			var t1 := PI * 0.5 * (j + 1) / 7.0
			var d := Vector3(sin(a), 0, cos(a)) * (rayon + 0.28)
			_segment(base + d * cos(t0) + Vector3(0, sin(t0) * (montee + 0.03), 0), base + d * cos(t1) + Vector3(0, sin(t1) * (montee + 0.03), 0), 0.11, "or")
	_lot(_anneau(rayon + 0.3, 0.09), "or", Transform3D(Basis(), base))
	_boule(Vector3(0.6, 0.45, 0.6), base + Vector3(0, montee + 0.15, 0), "or")
	_papillon(base + Vector3(0, montee + 0.95, 0), _ry(entree), 1.9, 0.4, false)
	_papillon(sol + _ry(entree) * Vector3(0, h + 0.35, rayon * cos(PI / nb) + 0.2), _ry(entree), 1.3, 0.2)
	_lueur(sol + Vector3(0, h - 0.4, 0), OR_CHAUD, 2.4, rayon * 2.4)
	if meuble:
		for s: float in [-1.0, 0.0, 1.0]:
			var b := _ry(entree + PI + s * PI * 0.29)
			_canape(sol + b * Vector3(0, 0, rayon * 0.66), b * _ry(PI), rayon * 0.5)
		_colonne(1.1, 0.06, sol + Vector3(0, 0.45, 0), "bois_sombre")
		_colonne(0.2, 0.45, sol + Vector3(0, 0.22, 0), "or")
		_lanterne_papillon(sol + Vector3(0, 0.48, 0), 0.4)


## Canapé à coussins : `base` +Z = devant.
func _canape(pied: Vector3, base: Basis, largeur := 2.0) -> void:
	_bloc(Vector3(largeur, 0.32, 0.8), pied + base * Vector3(0, 0.2, 0), "coussin", true, base)
	_bloc(Vector3(largeur, 0.55, 0.2), pied + base * Vector3(0, 0.55, -0.36), "coussin", false, base)
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(0.18, 0.5, 0.8), pied + base * Vector3(s * (largeur * 0.5 + 0.05), 0.32, 0), "bois_sombre", false, base)
	var n := maxi(2, int(largeur / 0.5))
	for i in n:
		_boule_detail(Vector3(0.44, 0.4, 0.2), pied + base * Vector3((i + 0.5 - n * 0.5) * largeur / n, 0.56, -0.17),
				["velours", "coussin"][i % 2], base * Basis(Vector3.RIGHT, -0.25))


## Rideau froncé et retenu, accroché en `haut`, large de `largeur`.
func _tenture(haut: Vector3, base: Basis, largeur := 0.6, longueur := 3.0, mat := "voile") -> void:
	if not _meshes.has("tenture"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nx := 24
		var ny := 10
		for j in ny + 1:
			var v := float(j) / ny
			var serre := 1.0 - 0.45 * exp(-pow((v - 0.62) / 0.16, 2.0))     # l'embrasse
			for i in nx + 1:
				var u := float(i) / nx - 0.5
				st.set_uv(Vector2(u + 0.5, v))
				st.add_vertex(Vector3(u * serre, -v, sin(u * TAU * 4.0) * 0.10 * serre))
		for j in ny:
			for i in nx:
				var a := j * (nx + 1) + i
				var b := a + nx + 1
				for k in [a, a + 1, b, a + 1, b + 1, b]:
					st.add_index(k)
		st.generate_normals()
		_meshes["tenture"] = st.commit()
	_lot_detail(_meshes["tenture"], mat, _t(haut, Vector3(largeur, longueur, largeur), base))


func _cylindre_mem(rayon: float, hauteur: float, segments: int) -> Mesh:
	var cle := "cyl:%.2f:%.2f:%d" % [rayon, hauteur, segments]
	if not _meshes.has(cle):
		_meshes[cle] = _cylindre(rayon, rayon, hauteur, segments)
	return _meshes[cle]


## Anneau couché (tore) de rayon moyen `rayon`, d'épaisseur `epaisseur`.
func _anneau(rayon: float, epaisseur: float) -> Mesh:
	var cle := "anneau:%.2f:%.3f" % [rayon, epaisseur]
	if not _meshes.has(cle):
		var t := TorusMesh.new()
		t.inner_radius = rayon - epaisseur
		t.outer_radius = rayon + epaisseur
		t.rings = 48
		t.ring_segments = 8
		_meshes[cle] = t
	return _meshes[cle]


## Dôme en `nb` panneaux de vitrail (chaque panneau a ses propres UV de 0 à 1).
func _dome(rayon: float, montee: float, nb: int) -> Mesh:
	var cle := "dome:%.2f:%.2f:%d" % [rayon, montee, nb]
	if _meshes.has(cle):
		return _meshes[cle]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 4
	var ny := 10
	var n := 0
	for k in nb:
		for j in ny + 1:
			var t := PI * 0.5 * j / ny
			for i in nx + 1:
				var a := TAU * (k + float(i) / nx) / nb
				var d := Vector3(sin(a) * cos(t), sin(t), cos(a) * cos(t))
				st.set_normal(Vector3(d.x / rayon, d.y / montee, d.z / rayon).normalized())
				st.set_uv(Vector2(float(i) / nx, 1.0 - float(j) / ny))
				st.add_vertex(Vector3(d.x * rayon, d.y * montee, d.z * rayon))
		for j in ny:
			for i in nx:
				var a := n + j * (nx + 1) + i
				var b := a + nx + 1
				for q in [a, b, a + 1, a + 1, b, b + 1]:
					st.add_index(q)
		n += (nx + 1) * (ny + 1)
	_meshes[cle] = st.commit()
	return _meshes[cle]


# ---------------------------------------------------------------- eau, nénuphars, rochers

## Surface d'eau : polygone du monde (x, z) au niveau `y`.
func _plan_eau(contour: PackedVector2Array, y := PlanLieux.EAU, mat := "eau_lac") -> MeshInstance3D:
	var indices := Geometry2D.triangulate_polygon(contour)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var t := [contour[indices[i]], contour[indices[i + 1]], contour[indices[i + 2]]]
		if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:
			t.reverse()
		for p: Vector2 in t:
			st.set_normal(Vector3.UP)
			st.set_uv(p * 0.1)
			st.add_vertex(Vector3(p.x, y, p.y))
	var mi := _objet(st.commit(), mat, Transform3D())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Feuilles de nénuphar autour de p (niveau de l'eau), avec ou sans lotus en fleur.
func _nenuphars(p: Vector2, nombre := 5, lotus := 1) -> void:
	for i in nombre:
		var q := p + Vector2.from_angle(_hasard.randf() * TAU) * _hasard.randf_range(0.0, 0.35 * nombre)
		var t := _hasard.randf_range(0.6, 1.1)
		_lot_detail(_cylindre_mem(0.5, 0.03, 18), "nenuphar", _t(_v3(q, PlanLieux.EAU + 0.02 + 0.004 * i), Vector3(t, 1, t)))
		if i < lotus:
			_lotus(_v3(q, PlanLieux.EAU + 0.04), _hasard.randf_range(0.5, 0.8))


func _lotus(p: Vector3, taille := 0.6) -> void:
	if not _meshes.has("lotus"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for rang: Array in [[10, 0.5, 0.12], [8, 0.38, 0.30], [6, 0.22, 0.42]]:
			for i in rang[0]:
				var a: float = TAU * (i + 0.5 * (rang[0] % 4)) / rang[0]
				var d := Vector3(cos(a), 0, sin(a))
				var t := Vector3(-d.z, 0, d.x) * 0.09
				var bout: Vector3 = d * rang[1] + Vector3(0, rang[2], 0)
				var milieu: Vector3 = d * rang[1] * 0.6 + Vector3(0, rang[2] * 0.35, 0)
				for q: Array in [[Vector3.ZERO, Color("fff0d0")], [milieu + t, Color("ffc0e4")], [milieu - t, Color("ffc0e4")],
						[milieu + t, Color("ffc0e4")], [bout, Color("f070c0")], [milieu - t, Color("ffc0e4")]]:
					st.set_color(q[1])
					st.add_vertex(q[0])
		st.generate_normals()
		_meshes["lotus"] = st.commit()
	_lot_detail(_meshes["lotus"], "lotus", _t(p, Vector3.ONE * taille, _ry(_hasard.randf() * TAU)))
	_boule_detail(Vector3.ONE * taille * 0.16, p + Vector3(0, taille * 0.12, 0), "or_lumineux")


## Rocher du kit nature, enfoncé d'un cinquième ; solide si demandé.
func _rocher(p: Vector3, hauteur := 1.0, solide := true) -> void:
	_nature(KIT_ROCHERS[_hasard.randi() % 3], p - Vector3(0, hauteur * 0.2, 0), hauteur, _hasard.randf() * TAU, 170.0)
	if solide:
		var f := SphereShape3D.new()
		f.radius = hauteur * 0.55
		_solide(f, Transform3D(Basis(), p + Vector3(0, hauteur * 0.2, 0)))


## Rideau d'eau vertical : `haut` = milieu du bord supérieur, `base` +Z = côté où l'eau tombe.
func _cascade(haut: Vector3, base: Basis, largeur: float, chute: float) -> void:
	_quad(Vector2(largeur, chute), "cascade", Transform3D(base, haut - Vector3(0, chute * 0.5, 0)))


# ---------------------------------------------------------------- chemins

## Ruban posé sur le sol le long de `points`, avec bordure de marbre et filet de lumière si demandé.
func _chemin(points: PackedVector2Array, largeur := 3.5, mat := "dalles_claires", bordure := true) -> void:
	var courbe := lisser(points)
	_ruban(courbe, -largeur * 0.5, largeur * 0.5, 0.05, mat)
	if bordure:
		for s: float in [-1.0, 1.0]:
			var a := s * largeur * 0.5
			_ruban(courbe, minf(a, a + s * 0.3), maxf(a, a + s * 0.3), 0.16, "marbre")
			_ruban(courbe, a - 0.03 - s * 0.03, a + 0.03 - s * 0.03, 0.10, "liseuse")


## Courbe douce qui passe par les points, un point tous les 1,5 m environ.
static func lisser(points: PackedVector2Array) -> PackedVector2Array:
	var c := Curve2D.new()
	for i in points.size():
		var t := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		c.add_point(points[i], -t, t)
	c.bake_interval = 1.5
	return c.get_baked_points()


func _ruban(courbe: PackedVector2Array, a: float, b: float, y: float, mat: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := courbe.size()
	for i in n:
		var d := (courbe[mini(i + 1, n - 1)] - courbe[maxi(i - 1, 0)]).normalized()
		var cote := Vector2(-d.y, d.x)
		# Deux points en haut, deux jupes qui descendent dans le sol.
		for q: Array in [[a, -0.5], [a, y], [b, y], [b, -0.5]]:
			var p := courbe[i] + cote * float(q[0])
			st.set_uv(p * 0.25)
			st.add_vertex(Vector3(p.x, _sol(p.x, p.y) + float(q[1]), p.y))
	for i in n - 1:
		for k in 3:
			var u := i * 4 + k
			var v := u + 4
			for q in [u, v, u + 1, u + 1, v, v + 1]:
				st.add_index(q)
	st.deindex()
	st.generate_normals()
	_objet(st.commit(), mat, Transform3D())


# ---------------------------------------------------------------- vie (une fois dans la scène)

## Le joueur de ce poste, ou null (essais sans joueur).
func _joueur() -> Node3D:
	return get_tree().get_first_node_in_group("joueur_local") as Node3D if is_inside_tree() else null


## Vrai si le joueur est à moins de `rayon` m de p (à plat).
func _joueur_pres(p: Vector3, rayon: float) -> bool:
	var j := _joueur()
	return j != null and Vector2(j.global_position.x - p.x, j.global_position.z - p.z).length() < rayon


## Effet sonore placé dans le monde (noms : voir docs/DEMO.md).
func _son(nom: String, pos: Vector3, hauteur := 1.0, volume_db := 0.0) -> void:
	if Son.instance:
		Son.instance.jouer(nom, pos, hauteur, volume_db)


## Envolée de petits papillons d'or et de poussière : à jouer quand quelque chose s'éveille. Se libère seule.
func _envolee(pos: Vector3, nombre := 24, hauteur := 3.0) -> void:
	for genre in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 0.85
		p.amount = nombre if genre == 0 else nombre * 2
		p.lifetime = 2.6 if genre == 0 else 1.2
		p.direction = Vector3.UP
		p.spread = 55.0
		p.gravity = Vector3(0, 0.4 if genre == 0 else -1.5, 0)
		p.initial_velocity_min = hauteur * 0.3
		p.initial_velocity_max = hauteur * 0.8
		p.damping_min = 0.6
		p.damping_max = 1.4
		var c := Curve.new()
		c.add_point(Vector2(0, 0.2))
		c.add_point(Vector2(0.2, 1))
		c.add_point(Vector2(1, 0))
		p.scale_amount_curve = c
		p.mesh = _quad_maillage(0.22, _mat_papillon(Color("ffc657"), 3.0)) if genre == 0 else _quad_maillage(0.07, _mat_halo(Color(2.4, 1.6, 0.6)))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.global_position = pos
		p.emitting = true
		p.finished.connect(p.queue_free)
