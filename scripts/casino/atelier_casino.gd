class_name AtelierCasino
extends RefCounted
## L'atelier des meubles du casino : chaque forme ajoutée est fondue dans un seul maillage, une surface par
## matériau (laque, or, marbre, lueur, nuit). Un meuble entier coûte ainsi trois à cinq appels de dessin, et les
## meubles identiques partagent maillage et matériaux.
##
## Les couleurs sont portées par les sommets. Utilisable dans un autre fil, hors de l'arbre.

const OR := Color("f2c063")
const OR_VIF := Color("ffcf6b")
const LAQUE := Color("1d1226")
const VIOLET := Color("4a1f72")
const FEUTRE := Color("0f5237")
const IVOIRE := Color("f4ead8")

static var _materiaux := {}
static var _verrou := Mutex.new()

## Forme des ovales, voir `bord`.
var carrure := 1.0
## matériau -> [points, normales, couleurs, UV, indices]
var _surfaces := {}


# ---------------------------------------------------------------- matériaux partagés

static func materiau(nom: String) -> Material:
	_verrou.lock()
	if _materiaux.is_empty():
		var laque := StandardMaterial3D.new()
		laque.vertex_color_use_as_albedo = true
		laque.vertex_color_is_srgb = true
		laque.roughness = 0.42
		_materiaux["laque"] = laque
		var tissu := laque.duplicate() as StandardMaterial3D
		tissu.roughness = 0.95
		_materiaux["tissu"] = tissu
		var or_ := laque.duplicate() as StandardMaterial3D
		or_.metallic = 0.9
		or_.roughness = 0.22
		# Un peu de lumière propre : l'or reste doré même sans reflets autour de lui.
		or_.emission_enabled = true
		or_.emission = Color("c9822a")
		or_.emission_energy_multiplier = 0.16
		_materiaux["or"] = or_
		var marbre := StandardMaterial3D.new()
		marbre.albedo_texture = load("res://textures/place/marble_01_diffuse.jpg")
		marbre.albedo_color = Color(1.0, 0.96, 0.93)
		marbre.vertex_color_use_as_albedo = true
		marbre.vertex_color_is_srgb = true
		marbre.roughness = 0.24
		marbre.uv1_scale = Vector3(0.7, 0.7, 0.7)
		_materiaux["marbre"] = marbre
		var lueur := ShaderMaterial.new()
		lueur.shader = load("res://shaders/casino/lueur.gdshader")
		_materiaux["lueur"] = lueur
		var nuit := ShaderMaterial.new()
		nuit.shader = load("res://shaders/casino/nuit.gdshader")
		_materiaux["nuit"] = nuit
		var costume := ShaderMaterial.new()
		costume.shader = load("res://shaders/casino/costume.gdshader")
		_materiaux["costume"] = costume
	var m: Material = _materiaux[nom]
	_verrou.unlock()
	return m


# ---------------------------------------------------------------- assemblage

func _surface(mat: String) -> Array:
	if not _surfaces.has(mat):
		_surfaces[mat] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]
	return _surfaces[mat]


## Ajoute une grille de points (`lignes` × `colonnes`). Les normales sont déduites ; `dehors` est la direction
## extérieure au premier point de la grille : elle fixe l'endroit et l'envers.
func grille(mat: String, p: PackedVector3Array, colonnes: int, couleurs: PackedColorArray, uv: PackedVector2Array, dehors: Vector3) -> void:
	var lignes := p.size() / colonnes
	var n := PackedVector3Array()
	n.resize(p.size())
	var t := PackedInt32Array()
	for j in lignes - 1:
		for i in colonnes - 1:
			var a := j * colonnes + i
			for tri: Array in [[a, a + 1, a + colonnes], [a + 1, a + colonnes + 1, a + colonnes]]:
				var f := (p[tri[2]] - p[tri[0]]).cross(p[tri[1]] - p[tri[0]])
				if f.length_squared() < 1e-16:
					continue
				t.append_array(tri)
				for k: int in tri:
					n[k] += f
	# Bords qui se rejoignent (solides de révolution) : même normale des deux côtés.
	if colonnes > 3 and p[0].distance_squared_to(p[colonnes - 1]) < 1e-8:
		for j in lignes:
			var s := n[j * colonnes] + n[j * colonnes + colonnes - 1]
			n[j * colonnes] = s
			n[j * colonnes + colonnes - 1] = s
	var sens := -1.0 if n[0].dot(dehors) < 0.0 else 1.0
	for i in n.size():
		n[i] = n[i].normalized() * sens if n[i].length_squared() > 0.0 else Vector3.UP
	if sens < 0.0:
		for i in range(0, t.size(), 3):
			var x := t[i + 1]
			t[i + 1] = t[i + 2]
			t[i + 2] = x
	_verser(mat, p, n, couleurs, uv, t)


func _verser(mat: String, p: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, t: PackedInt32Array) -> void:
	var s := _surface(mat)
	var base: int = s[0].size()
	s[0].append_array(p)
	s[1].append_array(n)
	s[2].append_array(c)
	if uv.size() != p.size():
		uv = PackedVector2Array()
		for i in p.size():      # à plat selon la normale dominante (marbre)
			var a := n[i].abs()
			uv.append(Vector2(p[i].z, p[i].y) if a.x > a.y and a.x > a.z else (Vector2(p[i].x, p[i].z) if a.y > a.z else Vector2(p[i].x, p[i].y)))
	s[3].append_array(uv)
	var decale := PackedInt32Array()
	decale.resize(t.size())
	for i in t.size():
		decale[i] = t[i] + base
	s[4].append_array(decale)


func _unie(couleur: Color, n: int) -> PackedColorArray:
	var c := PackedColorArray()
	c.resize(n)
	c.fill(couleur)
	return c


## Quadrilatère a, b, c, d (dans l'ordre du tour), visible du côté de `n`.
func quad(mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, couleur: Color, uv := PackedVector2Array()) -> void:
	var t := PackedInt32Array([0, 1, 2, 0, 2, 3]) if (c - a).cross(b - a).dot(n) > 0.0 else PackedInt32Array([0, 2, 1, 0, 3, 2])
	_verser(mat, PackedVector3Array([a, b, c, d]), _normales(n.normalized(), 4), _unie(couleur, 4), uv, t)


func _normales(n: Vector3, nombre: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	r.resize(nombre)
	r.fill(n)
	return r


func boite(mat: String, taille: Vector3, t: Transform3D, couleur: Color) -> void:
	var h := taille * 0.5
	for axe in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axe] = s
			var u := Vector3.ZERO
			u[(axe + 1) % 3] = h[(axe + 1) % 3]
			var v := Vector3.ZERO
			v[(axe + 2) % 3] = h[(axe + 2) % 3]
			var c := n * h[axe]
			quad(mat, t * (c - u - v), t * (c + u - v), t * (c + u + v), t * (c - u + v), t.basis * n, couleur)


## Solide de révolution autour de l'axe Y de `t`. `profil` : (rayon, hauteur). Les arêtes vives se font en
## doublant un point du profil. `couleurs` : une par point du profil, ou une seule.
func tour(mat: String, profil: PackedVector2Array, t: Transform3D, couleurs: Array, segments := 24, ellipse := Vector2.ONE) -> void:
	# Chaque morceau entre deux points doublés a ses propres normales.
	var debut := 0
	for j in profil.size():
		if j == profil.size() - 1 or profil[j].is_equal_approx(profil[j + 1]):
			if j > debut:
				_tour(mat, profil.slice(debut, j + 1), t, couleurs.slice(debut, j + 1) if couleurs.size() > 1 else couleurs, segments, ellipse)
			debut = j + 1


func _tour(mat: String, profil: PackedVector2Array, t: Transform3D, couleurs: Array, segments: int, ellipse: Vector2) -> void:
	var p := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	for j in profil.size():
		for i in segments + 1:
			var a := TAU * i / segments
			var b := bord(ellipse + Vector2.ONE * (profil[j].x - 1.0), a)
			p.append(t * Vector3(b.x, profil[j].y, b.y))
			c.append(couleurs[j] if couleurs.size() > 1 else couleurs[0])
			uv.append(Vector2(float(i) / segments * 3.0, profil[j].y))
	# Vers l'extérieur du profil : à droite quand il monte.
	var d := profil[1] - profil[0]
	grille(mat, p, segments + 1, c, uv, t.basis.x.normalized() * d.y - t.basis.y.normalized() * d.x)


## Plateau ou bandeau ovale : comme `tour`, mais `profil.x` est un écart au bord de l'ovale (demi-axes `axes`).
func ovale(mat: String, axes: Vector2, profil: PackedVector2Array, couleurs: Array, segments := 64, t := Transform3D.IDENTITY) -> void:
	var decale := PackedVector2Array()
	for q in profil:
		decale.append(Vector2(q.x + 1.0, q.y))
	tour(mat, decale, t, couleurs, segments, axes)


## Point du bord d'un ovale, à l'angle `a`. `carrure` 1 = ellipse ; plus petit = plus rectangulaire.
func bord(axes: Vector2, a: float) -> Vector2:
	var c := Vector2(cos(a), sin(a))
	if carrure != 1.0:
		c = Vector2(signf(c.x) * pow(absf(c.x), carrure), signf(c.y) * pow(absf(c.y), carrure))
	return c * axes


## Disque ovale plein, tourné vers le haut de `t`.
func disque(mat: String, axes: Vector2, t: Transform3D, centre: Color, couleur_bord: Color, segments := 48) -> void:
	var p := PackedVector3Array([t.origin])
	var c := PackedColorArray([centre])
	var idx := PackedInt32Array()
	for i in segments:
		var a := TAU * i / segments
		var b := bord(axes, a)
		p.append(t * Vector3(b.x, 0, b.y))
		c.append(couleur_bord)
		idx.append_array([0, 1 + i, 1 + (i + 1) % segments])
	_verser(mat, p, _normales(t.basis.y.normalized(), p.size()), c, PackedVector2Array(), idx)


func cylindre(mat: String, rayon: float, hauteur: float, t: Transform3D, couleur: Color, segments := 16) -> void:
	tour(mat, PackedVector2Array([Vector2(0, 0), Vector2(rayon, 0), Vector2(rayon, 0), Vector2(rayon, hauteur), Vector2(rayon, hauteur), Vector2(0, hauteur)]), t, [couleur], segments)


func boule(mat: String, rayon: float, centre: Vector3, couleur: Color, segments := 12, etirement := Vector3.ONE) -> void:
	var p := PackedVector2Array()
	var n := maxi(4, segments / 2)
	for i in n + 1:
		var a := PI * i / n - PI * 0.5
		p.append(Vector2(cos(a) * rayon, sin(a) * rayon))
	tour(mat, p, Transform3D(Basis.from_scale(etirement), centre), [couleur], segments)


## Tube de rayon `r` le long d'un chemin.
func tube(mat: String, chemin: PackedVector3Array, r: float, couleur: Color, cotes := 6, ferme := false) -> void:
	var p := PackedVector3Array()
	var n := chemin.size()
	var repere := Vector3.UP
	var tours := n + 1 if ferme else n
	for j in tours:
		var i := j % n
		var avant := chemin[posmod(i - 1, n)] if ferme else chemin[maxi(i - 1, 0)]
		var apres := chemin[(i + 1) % n] if ferme else chemin[mini(i + 1, n - 1)]
		var d := (apres - avant).normalized()
		if j == 0 and absf(d.dot(repere)) > 0.9:
			repere = Vector3.RIGHT
		var u := (repere - d * repere.dot(d)).normalized()
		repere = u
		var v := d.cross(u)
		# Dans un angle, le tube garde son épaisseur.
		var coupe := clampf(1.0 / maxf((chemin[i] - avant).normalized().dot(d), 0.5), 1.0, 1.6) if i > 0 or ferme else 1.0
		for k in cotes + 1:
			var a := TAU * k / cotes
			p.append(chemin[i] + (u * cos(a) + v * sin(a)) * r * coupe)
	grille(mat, p, cotes + 1, _unie(couleur, p.size()), PackedVector2Array(), p[0] - chemin[0])


## Volume plat : contour (x, y) épaissi selon Z de `t` (de -epaisseur/2 à +epaisseur/2). `face` : couleur avant.
func decoupe(mat: String, contour: PackedVector2Array, epaisseur: float, t: Transform3D, couleur: Color, tranche := Color.TRANSPARENT) -> void:
	var idx := Geometry2D.triangulate_polygon(contour)
	for s: float in [1.0, -1.0]:
		var p := PackedVector3Array()
		for q in contour:
			p.append(t * Vector3(q.x, q.y, epaisseur * 0.5 * s))
		_polygone(mat, p, idx, t.basis.z * s, _unie(couleur, p.size()))
	var c := couleur if tranche.a == 0.0 else tranche
	var aire := 0.0
	for i in contour.size():
		aire += contour[i].cross(contour[(i + 1) % contour.size()])
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i + 1) % contour.size()]
		var n := Vector3(b.y - a.y, a.x - b.x, 0) * signf(aire)
		var z := Vector3(0, 0, epaisseur * 0.5)
		var pa := Vector3(a.x, a.y, 0)
		var pb := Vector3(b.x, b.y, 0)
		quad(mat, t * (pa - z), t * (pb - z), t * (pb + z), t * (pa + z), t.basis * n, c)


func _polygone(mat: String, p: PackedVector3Array, idx: PackedInt32Array, n: Vector3, c: PackedColorArray, uv := PackedVector2Array()) -> void:
	var t := idx.duplicate()
	for i in range(0, t.size(), 3):
		if (p[t[i + 2]] - p[t[i]]).cross(p[t[i + 1]] - p[t[i]]).dot(n) < 0.0:
			var x := t[i + 1]
			t[i + 1] = t[i + 2]
			t[i + 2] = x
	_verser(mat, p, _normales(n.normalized(), p.size()), c, uv, t)


## Pose un dessin à plat : X de `t` vers la droite, Y vers le haut, visible du côté de Z. `teinte` le multiplie.
## `courber` (facultatif) : fonction Vector2 -> Vector3 qui remplace la pose à plat (rouleaux).
func dessin(mat: String, trace: TraceCasino, t: Transform3D, teinte := Color.WHITE, courber := Callable()) -> void:
	var p := PackedVector3Array()
	var c := PackedColorArray()
	# Les formes superposées sont écartées d'un cheveu, sinon elles scintilleraient.
	var dehors := t.basis.z.normalized()
	var pas := minf(0.00025, 0.006 / maxi(trace.nombre_couches(), 1))
	for i in trace.points.size():
		var q := trace.points[i]
		p.append((courber.call(q) if courber.is_valid() else t * Vector3(q.x, -q.y, 0)) + dehors * pas * trace.couches[i])
		c.append(trace.couleurs[i] * teinte)
	_polygone(mat, p, trace.indices, t.basis.z, c)


## Texte en relief nul, centré sur l'origine de `t` (X à droite, Y en haut, visible du côté de Z).
func texte(mat: String, contenu: String, hauteur: float, t: Transform3D, couleur: Color, titre := false) -> void:
	var m := TextMesh.new()
	# Les polices variables du jeu ont des contours qui se croisent (A, 4, 6, 8…) : TextMesh n'en veut pas. Cinzel
	# reste pour les titres sans ces lettres, la police de base de Godot sert pour tout le reste.
	m.font = ThemeLife.police_titre() if titre else ThemeDB.fallback_font
	m.font_size = 16
	m.pixel_size = hauteur / 16.0 * 1.35
	m.depth = 0.0
	m.curve_step = 3.0
	m.text = contenu
	var a := m.get_mesh_arrays()
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
		return
	var p := PackedVector3Array()
	for q: Vector3 in a[Mesh.ARRAY_VERTEX]:
		p.append(t * q)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(p.size()))
	_polygone(mat, p, idx, t.basis.z, _unie(couleur, p.size()))


## Rangée d'ampoules le long d'un chemin (petites pyramides lumineuses, 4 triangles chacune).
func ampoules(chemin: PackedVector3Array, ecart: float, rayon: float, dehors: Vector3, couleur := OR_VIF, ferme := false) -> void:
	var points := chemin.duplicate()
	if ferme:
		points.append(chemin[0])
	var reste := 0.0
	var numero := 0
	for i in points.size() - 1:
		var a := points[i]
		var d := points[i + 1] - a
		var l := d.length()
		while reste <= l and l > 0.0:
			var c := a + d * (reste / l)
			var u := d.normalized()
			var v := u.cross(dehors).normalized()
			var p := PackedVector3Array([c + dehors * rayon, c + u * rayon, c + v * rayon, c - u * rayon, c - v * rayon])
			# La transparence du sommet sert de phase au scintillement (voir lueur.gdshader).
			var teinte := Color(couleur, 0.25 + 0.5 * (numero % 3) / 2.0)
			_polygone("lueur", p, PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 3, 4, 0, 4, 1]), dehors, _unie(teinte, 5))
			numero += 1
			reste += ecart
		reste -= l


# ---------------------------------------------------------------- résultat

func maillage() -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat: String in _surfaces:
		var s: Array = _surfaces[mat]
		var t := []
		t.resize(Mesh.ARRAY_MAX)
		t[Mesh.ARRAY_VERTEX] = s[0]
		t[Mesh.ARRAY_NORMAL] = s[1]
		t[Mesh.ARRAY_COLOR] = s[2]
		t[Mesh.ARRAY_TEX_UV] = s[3]
		t[Mesh.ARRAY_INDEX] = s[4]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
		m.surface_set_material(m.get_surface_count() - 1, materiau(mat))
	return m


func triangles() -> int:
	var n := 0
	for mat: String in _surfaces:
		n += _surfaces[mat][4].size() / 3
	return n
