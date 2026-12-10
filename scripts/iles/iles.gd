class_name Iles
extends Batisseur
## L'archipel du ciel : chaque lieu (Cité, Forêt, Jardins) est une île flottante (voir Relief.ILES).
## Ici, tout ce qui n'est pas le dessus des îles (le terrain s'en charge) :
##   - le dessous de chaque île : un grand cône de roche aux strates violettes, une lèvre moussue
##     qui borde le terrain, des cristaux dorés et des rochers qui pendent ;
##   - un papillon doré géant sous chaque île, qui la porte ;
##   - des murets invisibles au bord des îles (sauf au départ des ponts) : on ne peut pas tomber ;
##   - quelques rochers qui flottent près des bords, des îlots lointains, une mer de nuages tout en bas.

const SEGMENTS := 180            # points sur le tour d'une île
const ANNEAUX_CONE := 14         # anneaux du cône, sous la falaise
const PAS_MURET := 2.0           # longueur d'un morceau de muret invisible
const LARGEUR_PONTS := 3.9       # demi-largeur dégagée dans les murets au départ des ponts
const NUAGES_Y := -330.0

var _flottants: Array[Node3D] = []    # rochers et îlots qui ondulent doucement
var _bases_y: Array[float] = []
var _nuages: Array[StandardMaterial3D] = []
var _temps := 0.0
var _bruit := FastNoiseLite.new()


func construire() -> void:
	_preparer(909)
	_bruit.seed = 13
	_bruit.frequency = 1.0
	_bruit.fractal_octaves = 3
	var roche := StandardMaterial3D.new()
	roche.vertex_color_use_as_albedo = true
	roche.albedo_texture = _bruit_couleur
	roche.uv1_triplanar = true
	roche.uv1_world_triplanar = true
	roche.uv1_scale = Vector3.ONE * 0.05
	roche.normal_enabled = true
	roche.normal_texture = _bruit_relief
	roche.normal_scale = 1.2
	roche.roughness = 1.0
	roche.cull_mode = BaseMaterial3D.CULL_DISABLED
	_m["roche_ile"] = roche
	var herbe := StandardMaterial3D.new()
	herbe.vertex_color_use_as_albedo = true
	herbe.albedo_texture = _bruit_couleur
	herbe.uv1_triplanar = true
	herbe.uv1_world_triplanar = true
	herbe.uv1_scale = Vector3.ONE * 0.1
	herbe.roughness = 0.95
	_m["herbe_ilot"] = herbe

	for nom: String in Relief.ILES:
		_ile(nom)
	_ilots()
	_terminer()
	_mer_de_nuages()


func _process(delta: float) -> void:
	_temps += delta
	for i in _flottants.size():
		var n := _flottants[i]
		n.position.y = _bases_y[i] + sin(_temps * 0.35 + i * 1.3) * (0.6 + (i % 3) * 0.4)
		n.rotation.y += delta * (0.01 if i % 2 == 0 else -0.012)
	for k in _nuages.size():
		_nuages[k].uv1_offset.x = _temps * (0.0015 + k * 0.001)
		_nuages[k].uv1_offset.y = _temps * 0.0008


# ---------------------------------------------------------------- une île

func _ile(nom: String) -> void:
	var donnees: Dictionary = Relief.ILES[nom]
	var c: Vector2 = donnees["centre"]
	var prof: float = donnees["profondeur"]
	var rayon: float = donnees["rayon"]

	# Bord : rayon et hauteur du terrain tout le long du tour.
	var rayons := PackedFloat32Array()
	var hauteurs := PackedFloat32Array()
	var moyenne := 0.0
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		var r := Relief.rayon_ile(nom, a)
		var q := c + Vector2(cos(a), sin(a)) * (r - 1.5)
		var h := Relief.hauteur(q.x, q.y)
		rayons.append(r)
		hauteurs.append(h)
		moyenne += h
	moyenne /= SEGMENTS
	var pointe := Vector3(c.x, moyenne - prof, c.y)

	_objet(_maillage_dessous(c, rayons, hauteurs, prof, rayon * 0.02), "roche_ile", Transform3D())
	_cristaux_et_rochers(c, rayons, hauteurs, prof, rayon)
	_murets(nom)
	_rochers_flottants(c, rayons, hauteurs, rayon)

	var papillon := PapillonPorteur.new()
	papillon.name = "Papillon_" + nom
	papillon.envergure = rayon * 1.05
	papillon.phase = rayon
	papillon.position = pointe
	papillon.rotation.y = rayon * 0.37
	add_child(papillon)


## Le dessous d'une île : lèvre moussue qui couvre le bord du terrain, falaise, puis grand cône
## jusqu'à la pointe. `rayons` et `hauteurs` décrivent le bord (un point par segment).
func _maillage_dessous(c: Vector2, rayons: PackedFloat32Array, hauteurs: PackedFloat32Array, prof: float,
		rugosite: float) -> ArrayMesh:
	var n := rayons.size()
	var moyenne := 0.0
	for h in hauteurs:
		moyenne += h
	moyenne /= n
	var y_pointe := moyenne - prof
	var anneaux: Array[PackedVector3Array] = []
	var couleurs: Array[PackedColorArray] = []
	var total := 5 + ANNEAUX_CONE
	for k in total:
		var ligne := PackedVector3Array()
		var teintes := PackedColorArray()
		for i in n:
			var a := TAU * i / n
			var d := Vector2(cos(a), sin(a))
			var r := rayons[i]
			var y := hauteurs[i]
			var bruit := _bruit.get_noise_3d(d.x * 2.5, d.y * 2.5, k * 0.45)
			var R := r
			var Y := y
			var teinte := Color("7a6878")
			match k:
				0:      # sous le terrain (caché), pour fermer le bord
					R = r - 2.5
					Y = y - 0.6
					teinte = Color("4f6a36")
				1:      # lèvre moussue, au ras du terrain
					R = r + 1.0 + bruit * 0.6
					Y = y + 0.3 + bruit * 0.25
					teinte = Color("5f5a3e")
				2:
					R = r + 2.2 + bruit * 1.2
					Y = y - 1.2
					teinte = Color("5b4a3a")
				3:      # falaise de terre et de roche
					R = r + 1.6 + bruit * rugosite
					Y = y - 6.0 + bruit * 1.5
					teinte = Color("6e5545")
				4:
					R = r * 0.97 + bruit * rugosite * 1.5
					Y = y - 13.0 + bruit * 2.0
					teinte = Color("75636f")
				_:      # le cône, effilé vers la pointe
					var s := float(k - 4) / ANNEAUX_CONE
					s = minf(s, 0.985)
					var f := pow(1.0 - s, 1.45)
					var bruit_fin := _bruit.get_noise_3d(d.x * 9.0, d.y * 9.0, k * 1.7)
					R = r * 0.97 * f * (1.0 + bruit * 0.14 + bruit_fin * 0.06)
					Y = lerpf(y - 13.0, y_pointe, s) + bruit * 3.0 * (1.0 - s)
					# Strates violettes et grises, puis l'or près de la pointe (la lueur du papillon).
					var strate := 0.5 + 0.5 * sin(Y * 0.35 + bruit * 2.0)
					teinte = Color("7a6878").lerp(Color("5e4b6e"), strate * 0.6)
					teinte = teinte.lerp(Color("c9973f"), smoothstep(0.7, 0.98, s) * 0.7)
			ligne.append(Vector3(c.x + d.x * R, Y, c.y + d.y * R))
			teintes.append(teinte)
		anneaux.append(ligne)
		couleurs.append(teintes)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in anneaux.size():
		for i in n:
			st.set_color(couleurs[k][i])
			st.add_vertex(anneaux[k][i])
	st.set_color(Color("d9a441"))
	st.add_vertex(Vector3(c.x, y_pointe - 4.0, c.y))
	var pointe := anneaux.size() * n
	for k in anneaux.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var a := k * n + i
			var b := k * n + j
			var cc := (k + 1) * n + j
			var dd := (k + 1) * n + i
			st.add_index(a)
			st.add_index(cc)
			st.add_index(b)
			st.add_index(a)
			st.add_index(dd)
			st.add_index(cc)
	var dernier := (anneaux.size() - 1) * n
	for i in n:
		st.add_index(dernier + i)
		st.add_index(pointe)
		st.add_index(dernier + (i + 1) % n)
	st.generate_normals()
	return st.commit()


## Cristaux dorés plantés dans la roche, rochers qui pendent sous l'île.
func _cristaux_et_rochers(c: Vector2, rayons: PackedFloat32Array, hauteurs: PackedFloat32Array, prof: float, rayon: float) -> void:
	var n := rayons.size()
	var echelle := rayon / 200.0
	for i in int(30 * echelle):
		var k := _hasard.randi() % n
		var a := TAU * k / n
		var d := Vector3(cos(a), 0, sin(a))
		var s := _hasard.randf_range(0.08, 0.6)
		var r := rayons[k] * 0.97 * pow(1.0 - s, 1.45)
		var y := lerpf(hauteurs[k] - 13.0, hauteurs[k] - prof, s)
		var pied := Vector3(c.x, y, c.y) + d * (r - 1.5)
		var axe := (d * 0.8 + Vector3(0, -0.6, 0)).normalized()
		var t := _hasard.randf_range(2.0, 5.0) * echelle * 1.5
		for m in 3:
			var ecart := Vector3(_hasard.randf_range(-1, 1), _hasard.randf_range(-1, 1), _hasard.randf_range(-1, 1)) * t * 0.5
			var axe2 := (axe + ecart.normalized() * 0.35).normalized()
			var hauteur := t * _hasard.randf_range(1.5, 3.0)
			_cone(Vector3(t * 0.5, hauteur, t * 0.5), pied + ecart * 0.4 + axe2 * hauteur * 0.5, "or_lumineux", true, _selon(axe2))
	for i in int(22 * echelle):
		var k := _hasard.randi() % n
		var a := TAU * k / n
		var d := Vector3(cos(a), 0, sin(a))
		var s := _hasard.randf_range(0.1, 0.75)
		var r := rayons[k] * 0.97 * pow(1.0 - s, 1.45)
		var y := lerpf(hauteurs[k] - 13.0, hauteurs[k] - prof, s)
		var longueur := _hasard.randf_range(8.0, 22.0) * echelle
		var pied := Vector3(c.x, y, c.y) + d * (r - longueur * 0.15)
		_cone(Vector3(longueur * 0.45, longueur, longueur * 0.45), pied - Vector3(0, longueur * 0.5, 0), "roche",
				false, Basis(Vector3.RIGHT, PI))


## Murets invisibles au bord de l'île, ouverts au départ des ponts : on ne tombe pas.
func _murets(nom: String) -> void:
	var c: Vector2 = Relief.ILES[nom]["centre"]
	var perimetre := TAU * float(Relief.ILES[nom]["rayon"])
	var n := int(perimetre / PAS_MURET)
	var points := Relief.contour_ile(nom, n, 0.8)
	for i in n:
		var a := points[i]
		var b := points[(i + 1) % n]
		var m := (a + b) * 0.5
		var d := b - a
		var sol := Relief.hauteur(m.x, m.y)
		var haut := sol + 5.5
		var bas := sol - 1.5
		# Sous un pont : le muret s'arrête sous le tablier (ou disparaît si le pont part au ras du sol).
		var pont := Relief.hauteur_pont(m.x, m.y, LARGEUR_PONTS)
		if not is_nan(pont):
			haut = minf(haut, pont - 2.5)
			if haut < sol + 1.2:
				continue
		var base := Basis.looking_at(Vector3(d.x, 0, d.y).normalized(), Vector3.UP)
		_boite_solide(Vector3(0.6, haut - bas, d.length() + 0.4), Transform3D(base, Vector3(m.x, (haut + bas) * 0.5, m.y)))
	# Un rien de vie au bord : quelques touffes et pierres sur la lèvre (pas devant les ponts).
	if kit_present():
		var bord := Relief.contour_ile(nom, int(perimetre / 7.0), -0.2)
		for p in bord:
			if Relief.distance_ponts(p.x, p.y) < 8.0 or _hasard.randf() < 0.35:
				continue
			var pied := Vector3(p.x, Relief.hauteur(p.x - (p.x - c.x) * 0.01, p.y - (p.y - c.y) * 0.01) + 0.2, p.y)
			if _hasard.randf() < 0.3:
				_nature(KIT_ROCHERS[_hasard.randi() % KIT_ROCHERS.size()], pied, _hasard.randf_range(0.6, 1.4), _hasard.randf() * TAU)
			else:
				_nature("herbe_haute", pied, _hasard.randf_range(0.6, 1.0), _hasard.randf() * TAU, 90.0)


## Rochers qui flottent près des bords de l'île, en ondulant.
func _rochers_flottants(c: Vector2, rayons: PackedFloat32Array, hauteurs: PackedFloat32Array, rayon: float) -> void:
	var n := rayons.size()
	for i in int(10 * rayon / 200.0):
		var k := _hasard.randi() % n
		var a := TAU * k / n
		var d := Vector2(cos(a), sin(a))
		var p := c + d * (rayons[k] + _hasard.randf_range(14.0, 45.0))
		if Relief.distance_ponts(p.x, p.y) < 25.0:
			continue
		var taille := _hasard.randf_range(2.5, 7.0)
		var noeud := Node3D.new()
		noeud.position = Vector3(p.x, hauteurs[k] + _hasard.randf_range(-25.0, 6.0), p.y)
		add_child(noeud)
		_objet(_rocher(taille), "roche_ile", Transform3D(), noeud)
		_flottants.append(noeud)
		_bases_y.append(noeud.position.y)


## Petit rocher flottant : dessus moussu, dessous en pointe.
func _rocher(taille: float) -> ArrayMesh:
	var rayons := PackedFloat32Array()
	var hauteurs := PackedFloat32Array()
	var ph := _hasard.randf() * TAU
	for i in 24:
		var a := TAU * i / 24.0
		rayons.append(taille * (1.0 + 0.18 * sin(3.0 * a + ph) + 0.08 * sin(7.0 * a)))
		hauteurs.append(0.0)
	return _maillage_dessous(Vector2.ZERO, rayons, hauteurs, taille * 2.2, taille * 0.05)


# ---------------------------------------------------------------- îlots lointains et nuages

## Une douzaine d'îlots au loin, à des altitudes variées : un arbre, une ruine, un petit bosquet.
func _ilots() -> void:
	var chene := maillage_modele(CHENE_LOIN)
	var cerisier := maillage_modele(CERISIER_LOIN)
	var centre_archipel := Vector2(-300, -150)
	var essais := 0
	var poses := 0
	while poses < 14 and essais < 200:
		essais += 1
		var a := _hasard.randf() * TAU
		var p := centre_archipel + Vector2(cos(a), sin(a)) * _hasard.randf_range(650.0, 1300.0)
		var libre := true
		for nom: String in Relief.ILES:
			if p.distance_to(Relief.ILES[nom]["centre"]) < float(Relief.ILES[nom]["rayon"]) + 220.0:
				libre = false
		if not libre:
			continue
		poses += 1
		var r := _hasard.randf_range(12.0, 38.0)
		var y := _hasard.randf_range(-70.0, 150.0)
		var noeud := Node3D.new()
		noeud.position = Vector3(p.x, y, p.y)
		add_child(noeud)
		_flottants.append(noeud)
		_bases_y.append(y)
		var rayons := PackedFloat32Array()
		var hauteurs := PackedFloat32Array()
		var ph := _hasard.randf() * TAU
		for i in 48:
			var ang := TAU * i / 48.0
			rayons.append(r * (1.0 + 0.15 * sin(3.0 * ang + ph) + 0.07 * sin(8.0 * ang + ph)))
			hauteurs.append(0.0)
		_objet(_maillage_dessous(Vector2.ZERO, rayons, hauteurs, r * 1.7, r * 0.03), "roche_ile", Transform3D(), noeud)
		_objet(_dessus_ilot(rayons), "herbe_ilot", Transform3D(), noeud)
		# Un ou plusieurs arbres sur le dessus.
		var arbres := 1 + int(r / 14.0)
		for k in arbres:
			var m: Mesh = cerisier if (poses + k) % 3 == 0 else chene
			if m == null:
				continue
			var boite := m.get_aabb()
			var hauteur := _hasard.randf_range(7.0, 11.0)
			var s := hauteur / boite.size.y
			var q := Vector2.from_angle(_hasard.randf() * TAU) * _hasard.randf_range(0.0, r * 0.5)
			var b := _ry(_hasard.randf() * TAU).scaled(Vector3.ONE * s)
			var decal := Vector3(boite.get_center().x, boite.position.y, boite.get_center().z)
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.transform = Transform3D(b, Vector3(q.x, 0.2, q.y) - b * decal)
			noeud.add_child(mi)


## Dessus d'un îlot : disque d'herbe légèrement bombé.
func _dessus_ilot(rayons: PackedFloat32Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := rayons.size()
	st.set_color(Color("6f8f45"))
	st.add_vertex(Vector3(0, 0.8, 0))
	for i in n:
		var a := TAU * i / n
		st.set_color(Color("5d7a3c"))
		st.add_vertex(Vector3(cos(a) * (rayons[i] + 0.8), 0.35, sin(a) * (rayons[i] + 0.8)))
	for i in n:
		st.add_index(0)
		st.add_index(1 + (i + 1) % n)
		st.add_index(1 + i)
	st.generate_normals()
	return st.commit()


## Tout en bas, une mer de nuages roses qui dérive lentement (deux couches).
func _mer_de_nuages() -> void:
	for k in 2:
		var bruit := FastNoiseLite.new()
		bruit.seed = 21 + k
		bruit.frequency = 0.012
		bruit.fractal_octaves = 4
		var degrade := Gradient.new()
		degrade.set_color(0, Color(1, 0.85, 0.9, 0.0))
		degrade.set_color(1, Color(1, 0.9, 0.95, 0.95))
		degrade.add_point(0.45, Color(1, 0.86, 0.92, 0.0))
		var texture := NoiseTexture2D.new()
		texture.width = 512
		texture.height = 512
		texture.seamless = true
		texture.noise = bruit
		texture.color_ramp = degrade
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = texture
		mat.albedo_color = Color("f6c9d8") if k == 0 else Color("e2b8e8")
		mat.uv1_scale = Vector3(7, 7, 1) * (1.0 + k * 0.6)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var plan := PlaneMesh.new()
		plan.size = Vector2(9000, 9000)
		var mi := MeshInstance3D.new()
		mi.mesh = plan
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(-300, NUAGES_Y + k * 28.0, -150)
		add_child(mi)
		_nuages.append(mat)
