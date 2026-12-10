extends SceneTree
## Donne un squelette et des animations aux modèles générés (Meshy) qui n'en ont pas, sans logiciel externe :
##   - le cheval réaliste reprend le squelette et les animations du cheval low-poly (cheval_blanc.glb) ;
##   - le chat ailé reprend ceux du chat tigré (chat_tigre.glb) ; ses ailes deviennent des pièces à part
##     (aile_chat.res) qui battent par programme, et que le serpent ailé porte aussi ;
##   - le cobra (déjà riggé, sans animation) est allégé en gardant son squelette ; il est animé par programme ;
##   - le papillon Amberwing devient le papillon doré de l'intro (corps + deux ailes sur charnière).
##
## Principe du transfert : le modèle est recalé sur l'animal donneur (même boîte en hauteur et en longueur),
## puis chaque sommet prend les poids d'os des sommets les plus proches du donneur.
##
## Lancer (depuis le dossier jeu_life) :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/animer_modeles.gd -- [cheval] [chat] [serpent] [papillon]
## Avec --apercu <dossier> : écrit aussi des poses de contrôle (nuages de points) dans ce dossier.

const SOURCE := "C:/Users/g.rocca-duringer/claude_environnement/jeu_life/documents/visuels/"
const CHEVAL_SOURCE := "Meshy_AI_horse_20261105_image-to-3d-texture.glb"
const COBRA_SOURCE := "Meshy_AI_Crimson_Fang_Cobra_20261210_animate.glb"
const PAPILLON_SOURCE := "Meshy_AI_Amberwing_20261206_texture.glb"

var _apercu := ""


func _initialize() -> void:
	_traiter.call_deferred()


func _traiter() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--apercu")
	if i != -1 and i + 1 < args.size():
		_apercu = args[i + 1]
	var tout := not (args.has("cheval") or args.has("chat") or args.has("serpent") or args.has("papillon"))
	if tout or args.has("papillon"):
		_papillon()
	if tout or args.has("cheval"):
		_cheval()
	if tout or args.has("chat"):
		_chat()
	if tout or args.has("serpent"):
		_serpent()
	quit(0)


# ---------------------------------------------------------------- cheval

func _cheval() -> void:
	var debut := Time.get_ticks_msec()
	var cible := _lire_statique(SOURCE + CHEVAL_SOURCE)
	if cible.is_empty():
		print("cheval : ÉCHEC de lecture")
		return
	# La simplification normale garde presque tout pour la crinière et la queue (des milliers de mèches)
	# et vide le corps : on regroupe plutôt les sommets sur une grille régulière, couleurs sur les sommets.
	cible = _en_grappe(cible["arrays"], cible["materiau"], 22000)
	var res := _transferer(cible, "res://modeles/animaux/cheval_blanc.glb", "res://modeles/animaux/cheval.scn", {})
	print("cheval : %s (%d s)" % [res, (Time.get_ticks_msec() - debut) / 1000])
	if _apercu != "":
		var scene: Node = (load("res://modeles/animaux/cheval.scn") as PackedScene).instantiate()
		_ecrire_poses(scene, "cheval", [["Idle", 0.0], ["Walk", 0.3], ["Gallop", 0.25], ["Gallop_Jump", 0.4]])
		scene.free()


# ---------------------------------------------------------------- chat

func _chat() -> void:
	var debut := Time.get_ticks_msec()
	var modele: Node = (load("res://modeles/personnages/chat.glb") as PackedScene).instantiate()
	var mi: MeshInstance3D = modele.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := mi.mesh.surface_get_arrays(0)
	var materiau: Material = mi.mesh.surface_get_material(0)
	modele.free()

	# L'aile droite est une pièce séparée ; la gauche est soudée au corps : on la retire du corps
	# (les triangles qui touchent le reflet de l'aile droite) et on la remplace par le reflet de la droite.
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var piece := _pieces(pos, idx)
	var tailles := {}
	for t in piece.size():
		tailles[piece[t]] = tailles.get(piece[t], 0) + 1
	var aile_id := -1
	var corps_id := -1
	for k in tailles:
		if corps_id == -1 or tailles[k] > tailles[corps_id]:
			corps_id = k
	for k in tailles:
		if k == corps_id:
			continue
		if aile_id == -1 or tailles[k] > tailles[aile_id]:
			aile_id = k
	var tri_aile := PackedInt32Array()
	for t in piece.size():
		if piece[t] == aile_id:
			tri_aile.append_array(PackedInt32Array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]]))
	var grille_aile := Grille.new(0.02)
	for k in tri_aile:
		grille_aile.ajouter(Vector3(-pos[k].x, pos[k].y, pos[k].z), k)
	# L'aile gauche : on part de son bout (loin du corps) et on s'étend de proche en proche tant qu'on reste
	# du côté gauche et près du reflet de l'aile droite (le modèle n'est pas parfaitement symétrique).
	var soude := _souder(pos)
	var dans_aile := {}
	var possible := PackedByteArray()
	possible.resize(pos.size())
	for i in pos.size():
		if pos[i].x < -0.035 and grille_aile.plus_proche(pos[i], 0.07) != -1:
			possible[i] = 1
			if pos[i].x < -0.3:
				dans_aile[soude[i]] = true
	var change := true
	while change:
		change = false
		for t in piece.size():
			if piece[t] == aile_id:
				continue
			var a := idx[t * 3]
			var b := idx[t * 3 + 1]
			var c := idx[t * 3 + 2]
			if possible[a] == 0 or possible[b] == 0 or possible[c] == 0:
				continue
			var touche := dans_aile.has(soude[a]) or dans_aile.has(soude[b]) or dans_aile.has(soude[c])
			if touche and not (dans_aile.has(soude[a]) and dans_aile.has(soude[b]) and dans_aile.has(soude[c])):
				dans_aile[soude[a]] = true
				dans_aile[soude[b]] = true
				dans_aile[soude[c]] = true
				change = true
	var tri_corps := PackedInt32Array()
	var retires := 0
	for t in piece.size():
		if piece[t] == aile_id:
			continue
		var a := idx[t * 3]
		var b := idx[t * 3 + 1]
		var c := idx[t * 3 + 2]
		if dans_aile.has(soude[a]) and dans_aile.has(soude[b]) and dans_aile.has(soude[c]):
			retires += 1
			continue
		tri_corps.append_array(PackedInt32Array([a, b, c]))
	print("chat : aile droite %d triangles, %d triangles d'aile gauche retirés du corps" % [tri_aile.size() / 3, retires])

	# Charnière de l'aile : le bord le plus proche du dos.
	var aile := _compacter(arrays, tri_aile)
	var pa: PackedVector3Array = aile[Mesh.ARRAY_VERTEX]
	var xmin := INF
	for p in pa:
		xmin = minf(xmin, p.x)
	var charniere := Vector3.ZERO
	var n := 0
	for p in pa:
		if p.x < xmin + 0.03:
			charniere += p
			n += 1
	charniere /= maxf(n, 1)

	var cible := {"arrays": _compacter(arrays, tri_corps), "materiau": materiau}
	var res := _transferer(cible, "res://modeles/animaux/chat_tigre.glb", "res://modeles/personnages/chat_anime.scn",
			{"ailes": {"arrays": aile, "charniere": charniere, "os": "Body"}})
	print("chat : %s (%d s)" % [res, (Time.get_ticks_msec() - debut) / 1000])
	if _apercu != "":
		var scene: Node = (load("res://modeles/personnages/chat_anime.scn") as PackedScene).instantiate()
		_ecrire_poses(scene, "chat", [["Idle", 0.0], ["Walk", 0.3], ["Run", 0.2], ["Jump_Loop", 0.2]])
		scene.free()


# ---------------------------------------------------------------- serpent

func _serpent() -> void:
	var debut := Time.get_ticks_msec()
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(SOURCE + COBRA_SOURCE, etat) != OK:
		print("serpent : ÉCHEC de lecture")
		return
	var scene: Node3D = doc.generate_scene(etat)
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var arrays := mi.mesh.surface_get_arrays(0)
	var materiau: Material = mi.mesh.surface_get_material(0)
	var avant: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	arrays = _alleger(arrays, 16000)
	_reduire_textures(materiau, 1024)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _avec_tangentes(arrays))
	mesh.surface_set_material(0, materiau)
	mi.mesh = mesh
	mi.name = "Corps"
	# Le cobra regarde vers +X : on le tourne vers +Z comme les autres animaux.
	var racine := Node3D.new()
	racine.name = "serpent"
	scene.rotation.y = -PI * 0.5
	racine.add_child(scene)
	scene.owner = racine
	_proprietaire(scene, racine)
	var paquet := PackedScene.new()
	paquet.pack(racine)
	var err := ResourceSaver.save(paquet, "res://modeles/personnages/serpent.scn", ResourceSaver.FLAG_COMPRESS)
	racine.free()
	print("serpent : %d -> %d triangles, %d Ko%s (%d s)" % [avant, (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3,
			FileAccess.get_file_as_bytes("res://modeles/personnages/serpent.scn").size() / 1024,
			"" if err == OK else " ERREUR %d" % err, (Time.get_ticks_msec() - debut) / 1000])
	if _apercu != "":
		var s: Node = (load("res://modeles/personnages/serpent.scn") as PackedScene).instantiate()
		_ecrire_poses(s, "serpent", [["", 0.0]])
		s.free()


# ---------------------------------------------------------------- papillon doré de l'intro

## Le papillon Amberwing (à plat, tête vers +Y, dos vers +Z) devient trois pièces : le corps et deux ailes
## qui pivotent sur leur charnière. Orienté comme dans l'intro : avant vers -Z, dos vers +Y, ailes selon X.
## Taille réelle : 45 cm d'envergure.
func _papillon() -> void:
	var debut := Time.get_ticks_msec()
	var src := _lire_statique(SOURCE + PAPILLON_SOURCE)
	if src.is_empty():
		print("papillon : ÉCHEC de lecture")
		return
	var arrays: Array = src["arrays"]
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bo := _boite(pos)
	var s := 0.45 / bo.size.x
	var corps_x := 0.07 * bo.size.x / 1.9   # demi-largeur du corps
	var t_corps := PackedInt32Array()
	var t_droite := PackedInt32Array()
	var t_gauche := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var cx := (pos[idx[t]].x + pos[idx[t + 1]].x + pos[idx[t + 2]].x) / 3.0
		var tri := PackedInt32Array([idx[t], idx[t + 1], idx[t + 2]])
		if absf(cx) < corps_x:
			t_corps.append_array(tri)
		elif cx > 0.0:
			t_droite.append_array(tri)
		else:
			t_gauche.append_array(tri)
	var tris := [t_corps, t_droite, t_gauche]   # (tableaux Packed : on les remplit avant de les ranger ici)
	var mat: Material = src["materiau"]
	_reduire_textures(mat, 1024)
	if mat is BaseMaterial3D:
		var m := mat as BaseMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		# Un peu de lumière propre : il luit doucement dans le crépuscule.
		m.emission_enabled = true
		m.emission = Color.WHITE
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.35
	var axes := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))
	var racine := Node3D.new()
	racine.name = "papillon_dore"
	var noms := ["Corps", "AileD", "AileG"]
	var cibles := [2500, 3500, 3500]
	var bilan := ""
	for k in 3:
		var a := _alleger(_compacter(arrays, tris[k]), cibles[k])
		var charniere := Vector3.ZERO if k == 0 else Vector3(corps_x * (1.0 if k == 1 else -1.0), 0, 0)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in p.size():
			p[i] = axes * ((p[i] - charniere) * s)
		a[Mesh.ARRAY_VERTEX] = p
		if a[Mesh.ARRAY_NORMAL] != null:
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in n.size():
				n[i] = axes * n[i]
			a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = null
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _avec_tangentes(a))
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.name = "Maillage" if k > 0 else "Corps"
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k == 0:
			racine.add_child(mi)
		else:
			var pivot := Node3D.new()
			pivot.name = noms[k]
			pivot.position = axes * (charniere * s)
			racine.add_child(pivot)
			pivot.add_child(mi)
		bilan += "%s %d  " % [noms[k], (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3]
	_proprietaire(racine, racine)
	var paquet := PackedScene.new()
	paquet.pack(racine)
	var sortie := "res://modeles/personnages/papillon_dore.scn"
	var err := ResourceSaver.save(paquet, sortie, ResourceSaver.FLAG_COMPRESS)
	print("papillon : %d triangles -> %s, %d Ko%s (%d s)" % [idx.size() / 3, bilan, FileAccess.get_file_as_bytes(sortie).size() / 1024,
			"" if err == OK else " ERREUR %d" % err, (Time.get_ticks_msec() - debut) / 1000])
	if _apercu != "":
		var points := PackedFloat32Array()
		for mi: MeshInstance3D in racine.find_children("*", "MeshInstance3D", true, false):
			var a := mi.mesh.surface_get_arrays(0)
			var c := _couleurs(a, mat)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			# Ailes levées de 0,5 rad pour vérifier les charnières.
			var piv := mi.get_parent() as Node3D
			var m := Transform3D()
			if piv != racine:
				var sens := 1.0 if piv.name == "AileD" else -1.0
				m = piv.transform * Transform3D(Basis(Vector3.BACK, 0.5 * sens), Vector3.ZERO)
			for i in v.size():
				var q := m * v[i]
				points.append_array(PackedFloat32Array([q.x, q.y, q.z, c[i].r, c[i].g, c[i].b]))
		var f := FileAccess.open(_apercu.path_join("papillon_repos.bin"), FileAccess.WRITE)
		f.store_32(points.size() / 6)
		f.store_buffer(points.to_byte_array())
		f.close()
	racine.free()


# ---------------------------------------------------------------- transfert du squelette

## Recale `cible` ({arrays, materiau}, debout, tête vers +Z) sur le donneur et lui donne son squelette.
func _transferer(cible: Dictionary, donneur: String, sortie: String, options: Dictionary) -> String:
	var racine: Node3D = (load(donneur) as PackedScene).instantiate()
	var sq: Skeleton3D = racine.find_children("*", "Skeleton3D", true, false)[0]
	var sq_vers_racine := _vers_racine(sq, racine)
	var racine_vers_sq := sq_vers_racine.affine_inverse()

	# Sommets du donneur au repos (repère de la racine) avec leurs os (indices du squelette).
	var d_pos := PackedVector3Array()
	var d_os := PackedInt32Array()
	var d_poids := PackedFloat32Array()
	for dmi: MeshInstance3D in racine.find_children("*", "MeshInstance3D", true, false):
		if dmi.skin == null:
			continue
		var skin := dmi.skin
		var os_de_bind := PackedInt32Array()
		var mat_bind: Array[Transform3D] = []
		for b in skin.get_bind_count():
			var os := skin.get_bind_bone(b)
			if os < 0:
				os = sq.find_bone(skin.get_bind_name(b))
			os_de_bind.append(os)
			mat_bind.append(sq.get_bone_global_rest(maxi(os, 0)) * skin.get_bind_pose(b))
		for s in dmi.mesh.get_surface_count():
			var a := dmi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var par := bo.size() / v.size()
			for i in v.size():
				var p := Vector3.ZERO
				var meilleurs := {}
				for k in par:
					var w := we[i * par + k]
					if w <= 0.0:
						continue
					var bind := bo[i * par + k]
					p += (mat_bind[bind] * v[i]) * w
					var os := os_de_bind[bind]
					meilleurs[os] = meilleurs.get(os, 0.0) + w
				d_pos.append(sq_vers_racine * p)
				_garder_4(meilleurs, d_os, d_poids)

	# Recalage : même hauteur, même longueur ; la largeur suit la moyenne des deux (garde l'allure).
	var t_arrays: Array = cible["arrays"]
	var t_pos: PackedVector3Array = t_arrays[Mesh.ARRAY_VERTEX]
	var bd := _boite(d_pos)
	var bt := _boite(t_pos)
	var e := Vector3(0, bd.size.y / bt.size.y, bd.size.z / bt.size.z)
	e.x = (e.y + e.z) * 0.5
	var recale := func(p: Vector3) -> Vector3:
		return Vector3(p.x * e.x, bd.position.y + (p.y - bt.position.y) * e.y,
				bd.get_center().z + (p.z - bt.get_center().z) * e.z)

	var grille := Grille.new(bd.size.y / 40.0)
	for i in d_pos.size():
		grille.ajouter(d_pos[i], i)

	var n_pos := PackedVector3Array()
	var n_nor := PackedVector3Array()
	var n_os := PackedInt32Array()
	var n_poids := PackedFloat32Array()
	var t_nor: PackedVector3Array = t_arrays[Mesh.ARRAY_NORMAL] if t_arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	n_pos.resize(t_pos.size())
	n_nor.resize(t_pos.size())
	for i in t_pos.size():
		var q: Vector3 = recale.call(t_pos[i])
		n_pos[i] = racine_vers_sq * q
		if i < t_nor.size():
			var nr := Vector3(t_nor[i].x / e.x, t_nor[i].y / e.y, t_nor[i].z / e.z)
			n_nor[i] = (racine_vers_sq.basis * nr).normalized()
		var voisins := grille.k_proches(q, 6)
		var somme := {}
		for v: Vector2 in voisins:
			var j := int(v.x)
			var w := 1.0 / maxf(v.y, 1e-5)
			for k in 4:
				var pw := d_poids[j * 4 + k]
				if pw > 0.0:
					var os := d_os[j * 4 + k]
					somme[os] = somme.get(os, 0.0) + pw * w
		_garder_4(somme, n_os, n_poids)

	var a_out: Array = t_arrays.duplicate()
	a_out[Mesh.ARRAY_VERTEX] = n_pos
	a_out[Mesh.ARRAY_NORMAL] = n_nor if not t_nor.is_empty() else null
	a_out[Mesh.ARRAY_TANGENT] = null
	a_out[Mesh.ARRAY_BONES] = n_os
	a_out[Mesh.ARRAY_WEIGHTS] = n_poids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _avec_tangentes(a_out))
	mesh.surface_set_material(0, cible["materiau"])

	# Le nouveau corps remplace les maillages du donneur.
	for dmi: MeshInstance3D in racine.find_children("*", "MeshInstance3D", true, false):
		dmi.get_parent().remove_child(dmi)
		dmi.free()
	var skin := Skin.new()
	for b in sq.get_bone_count():
		skin.add_named_bind(sq.get_bone_name(b), sq.get_bone_global_rest(b).affine_inverse())
	var corps := MeshInstance3D.new()
	corps.name = "Corps"
	corps.mesh = mesh
	corps.skin = skin
	sq.add_child(corps)
	corps.skeleton = NodePath("..")

	# Ailes : une pièce par côté, accrochée à un os, pivot sur la charnière (elles battent par programme).
	if options.has("ailes"):
		var o: Dictionary = options["ailes"]
		var aile_mesh := _maillage_aile(o["arrays"], o["charniere"], cible["materiau"])
		ResourceSaver.save(aile_mesh, "res://modeles/personnages/aile_chat.res", ResourceSaver.FLAG_COMPRESS)
		var attache := BoneAttachment3D.new()
		attache.name = "AttacheAiles"
		attache.bone_name = o["os"]
		sq.add_child(attache)
		var os_i := sq.find_bone(o["os"])
		var repere_os := sq_vers_racine * sq.get_bone_global_rest(os_i)
		for cote in [1.0, -1.0]:
			var ch: Vector3 = recale.call(Vector3(o["charniere"].x * cote, o["charniere"].y, o["charniere"].z))
			var pivot := Node3D.new()
			pivot.name = "AileD" if cote > 0.0 else "AileG"
			# Pivot exprimé dans le repère de l'os, mais avec les axes de la racine (X = côté, Z = avant).
			var dans_os := repere_os.affine_inverse() * Transform3D(Basis.from_scale(Vector3(e.x * cote, e.y, e.z)), ch)
			pivot.transform = dans_os
			attache.add_child(pivot)
			var aile_mi := MeshInstance3D.new()
			aile_mi.name = "Maillage"
			aile_mi.mesh = aile_mesh
			aile_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(aile_mi)

	_proprietaire(racine, racine)
	var paquet := PackedScene.new()
	paquet.pack(racine)
	var err := ResourceSaver.save(paquet, sortie, ResourceSaver.FLAG_COMPRESS)
	var hauteur := bd.size.y
	racine.free()
	return "%s : %d triangles, hauteur brute %.3f, %d Ko%s" % [sortie.get_file(),
			(t_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, hauteur,
			FileAccess.get_file_as_bytes(sortie).size() / 1024, "" if err == OK else " ERREUR %d" % err]


## Maillage d'une aile, l'origine sur la charnière (axes : X vers l'extérieur, Y en haut, Z vers l'avant).
func _maillage_aile(arrays: Array, charniere: Vector3, materiau: Material) -> ArrayMesh:
	var a := arrays.duplicate()
	var p: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for i in p.size():
		p[i] -= charniere
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mat: Material = materiau.duplicate()
	if mat is BaseMaterial3D:
		(mat as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mat)
	return m


func _garder_4(poids: Dictionary, os_out: PackedInt32Array, poids_out: PackedFloat32Array) -> void:
	var cles := poids.keys()
	cles.sort_custom(func(a, b) -> bool: return poids[a] > poids[b])
	var total := 0.0
	for k in mini(4, cles.size()):
		total += poids[cles[k]]
	for k in 4:
		if k < cles.size() and total > 0.0:
			os_out.append(cles[k])
			poids_out.append(poids[cles[k]] / total)
		else:
			os_out.append(0)
			poids_out.append(0.0)


# ---------------------------------------------------------------- contrôle

## Écrit quelques poses (squelette animé calculé à la main, sans rendu) en nuages de points colorés.
func _ecrire_poses(scene: Node, nom: String, poses: Array) -> void:
	var sq: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var lecteurs := scene.find_children("*", "AnimationPlayer", true, false)
	var lecteur: AnimationPlayer = lecteurs[0] if not lecteurs.is_empty() else null
	for pose: Array in poses:
		var locales: Array[Transform3D] = []
		for b in sq.get_bone_count():
			locales.append(sq.get_bone_rest(b))
		if lecteur and pose[0] != "":
			var anim: Animation = null
			for a in lecteur.get_animation_list():
				if String(a).get_slice("|", String(a).get_slice_count("|") - 1) == pose[0]:
					anim = lecteur.get_animation(a)
			if anim:
				var t: float = pose[1] * anim.length
				for tr in anim.get_track_count():
					var b := sq.find_bone(String(anim.track_get_path(tr).get_concatenated_subnames()))
					if b < 0:
						continue
					match anim.track_get_type(tr):
						Animation.TYPE_POSITION_3D:
							locales[b].origin = anim.position_track_interpolate(tr, t)
						Animation.TYPE_ROTATION_3D:
							locales[b].basis = Basis(anim.rotation_track_interpolate(tr, t)).scaled(locales[b].basis.get_scale())
						Animation.TYPE_SCALE_3D:
							locales[b].basis = locales[b].basis.orthonormalized().scaled(anim.scale_track_interpolate(tr, t))
		var globales: Array[Transform3D] = []
		for b in sq.get_bone_count():
			var parent := sq.get_bone_parent(b)
			globales.append(locales[b] if parent < 0 else globales[parent] * locales[b])
		var vers_racine := _vers_racine(sq, scene)
		var f := FileAccess.open(_apercu.path_join("%s_%s.bin" % [nom, pose[0] if pose[0] != "" else "repos"]), FileAccess.WRITE)
		var points := PackedFloat32Array()
		for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var a := mi.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var couleur := _couleurs(a, mi.mesh.surface_get_material(0))
			if mi.skin:
				var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var mats: Array[Transform3D] = []
				for k in mi.skin.get_bind_count():
					var os := mi.skin.get_bind_bone(k)
					if os < 0:
						os = sq.find_bone(mi.skin.get_bind_name(k))
					mats.append(globales[os] * mi.skin.get_bind_pose(k))
				for i in v.size():
					var p := Vector3.ZERO
					for k in 4:
						p += (mats[bo[i * 4 + k]] * v[i]) * we[i * 4 + k]
					v[i] = vers_racine * p
			else:
				# Pièce rigide (aile) : suit son os d'attache.
				var att := mi.get_parent().get_parent() as BoneAttachment3D
				var m := _vers_racine(mi, scene)
				if att:
					var os := sq.find_bone(att.bone_name)
					m = vers_racine * globales[os] * _vers_racine(mi, att)
				for i in v.size():
					v[i] = m * v[i]
			# Points tirés sur les triangles (selon leur aire) : on voit les surfaces, pas seulement les sommets.
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var aires := PackedFloat32Array()
			var total := 0.0
			for t in range(0, ix.size(), 3):
				var ar := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length() * 0.5
				aires.append(ar)
				total += ar
			var hasard := RandomNumberGenerator.new()
			for t in aires.size():
				var nb := int(aires[t] / total * 40000.0 + hasard.randf())
				for s in nb:
					var r1 := hasard.randf()
					var r2 := hasard.randf()
					if r1 + r2 > 1.0:
						r1 = 1.0 - r1
						r2 = 1.0 - r2
					var i0 := ix[t * 3]
					var i1 := ix[t * 3 + 1]
					var i2 := ix[t * 3 + 2]
					var p := v[i0] + (v[i1] - v[i0]) * r1 + (v[i2] - v[i0]) * r2
					var c := couleur[i0] * (1.0 - r1 - r2) + couleur[i1] * r1 + couleur[i2] * r2
					points.append_array(PackedFloat32Array([p.x, p.y, p.z, c.r, c.g, c.b]))
		f.store_32(points.size() / 6)
		f.store_buffer(points.to_byte_array())
		f.close()


func _couleurs(a: Array, mat: Material) -> PackedColorArray:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(Color(0.7, 0.7, 0.7))
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	if a[Mesh.ARRAY_COLOR] != null:
		return a[Mesh.ARRAY_COLOR]
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture and not uv.is_empty():
		var img := (mat as BaseMaterial3D).albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		for i in v.size():
			c[i] = img.get_pixel(int(fposmod(uv[i].x, 1.0) * (img.get_width() - 1)), int(fposmod(uv[i].y, 1.0) * (img.get_height() - 1)))
	elif mat is BaseMaterial3D:
		c.fill((mat as BaseMaterial3D).albedo_color)
	return c


# ---------------------------------------------------------------- outils

func _lire_statique(chemin: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(chemin, etat) != OK or etat.get_meshes().is_empty():
		return {}
	var im: ImporterMesh = etat.get_meshes()[0].mesh
	return {"arrays": im.get_surface_arrays(0), "materiau": im.get_surface_material(0)}


## Simplification « en grappe » : les sommets proches sont fusionnés sur une grille régulière, la couleur
## de la texture passe sur les sommets. Le détail est réparti sur toute la surface. Renvoie {arrays, materiau}.
func _en_grappe(arrays: Array, materiau: Material, cible: int) -> Dictionary:
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var couleurs := _couleurs(arrays, materiau)
	var bo := _boite(pos)
	var longueur := bo.size[bo.size.max_axis_index()]
	var resolution := 110.0
	var resultat := []
	for essai in 5:
		var cellule := longueur / resolution
		var cles := {}
		var groupe := PackedInt32Array()
		groupe.resize(pos.size())
		var somme := PackedVector3Array()
		var somme_c := PackedColorArray()
		var nb := PackedInt32Array()
		for i in pos.size():
			var q := Vector3i(((pos[i] - bo.position) / cellule).floor())
			var c: int = cles.get(q, -1)
			if c == -1:
				c = somme.size()
				cles[q] = c
				somme.append(Vector3.ZERO)
				somme_c.append(Color(0, 0, 0, 0))
				nb.append(0)
			groupe[i] = c
			somme[c] += pos[i]
			somme_c[c] += couleurs[i]
			nb[c] += 1
		var vus := {}
		var tri := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var a := groupe[idx[t]]
			var b := groupe[idx[t + 1]]
			var c := groupe[idx[t + 2]]
			if a == b or b == c or a == c:
				continue
			var s0 := mini(a, mini(b, c))
			var s2 := maxi(a, maxi(b, c))
			var cle := Vector3i(s0, a + b + c - s0 - s2, s2)
			if vus.has(cle):
				continue
			vus[cle] = true
			tri.append_array(PackedInt32Array([a, b, c]))
		resultat = [somme, somme_c, nb, tri]
		var nb_tri := tri.size() / 3
		print("   grappe : résolution %d -> %d triangles" % [int(resolution), nb_tri])
		if absf(nb_tri - cible) < cible * 0.12 or essai == 4:
			break
		resolution *= sqrt(float(cible) / nb_tri)
	var somme: PackedVector3Array = resultat[0]
	var somme_c: PackedColorArray = resultat[1]
	var nb: PackedInt32Array = resultat[2]
	var p_out := PackedVector3Array()
	var c_out := PackedColorArray()
	for i in somme.size():
		p_out.append(somme[i] / nb[i])
		var c := somme_c[i] / nb[i]
		c.a = 1.0
		c_out.append(c)
	var a_out := []
	a_out.resize(Mesh.ARRAY_MAX)
	a_out[Mesh.ARRAY_VERTEX] = p_out
	a_out[Mesh.ARRAY_COLOR] = c_out
	a_out[Mesh.ARRAY_INDEX] = resultat[3]
	a_out = _compacter(a_out, resultat[3])
	var pc: PackedVector3Array = a_out[Mesh.ARRAY_VERTEX]
	var ic: PackedInt32Array = a_out[Mesh.ARRAY_INDEX]
	var normales := PackedVector3Array()
	normales.resize(pc.size())
	for t in range(0, ic.size(), 3):
		var n := (pc[ic[t + 1]] - pc[ic[t]]).cross(pc[ic[t + 2]] - pc[ic[t]])
		for j in 3:
			normales[ic[t + j]] += n
	for i in normales.size():
		normales[i] = normales[i].normalized() if normales[i].length_squared() > 0.0 else Vector3.UP
	a_out[Mesh.ARRAY_NORMAL] = normales
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.75
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return {"arrays": a_out, "materiau": mat}


## Simplification (meshoptimizer intégré à Godot), en gardant os et poids s'il y en a.
func _alleger(arrays: Array, cible_triangles: int) -> Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var nouveau := _compacter(arrays, indices)
	for passe in 8:
		var nb: int = (nouveau[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if nb <= cible_triangles:
			break
		var simple := []
		simple.resize(Mesh.ARRAY_MAX)
		simple[Mesh.ARRAY_VERTEX] = nouveau[Mesh.ARRAY_VERTEX]
		simple[Mesh.ARRAY_NORMAL] = nouveau[Mesh.ARRAY_NORMAL]
		simple[Mesh.ARRAY_TEX_UV] = nouveau[Mesh.ARRAY_TEX_UV]
		simple[Mesh.ARRAY_INDEX] = nouveau[Mesh.ARRAY_INDEX]
		var tmp := ImporterMesh.new()
		tmp.add_surface(Mesh.PRIMITIVE_TRIANGLES, simple)
		tmp.generate_lods(25.0 + passe * 20.0, 60.0, [])
		if tmp.get_surface_lod_count(0) == 0:
			break
		var meilleur := PackedInt32Array()
		for lod in tmp.get_surface_lod_count(0):
			meilleur = tmp.get_surface_lod_indices(0, lod)
			if meilleur.size() / 3 <= cible_triangles:
				break
		if meilleur.size() / 3 >= nb * 0.97:
			break
		nouveau = _compacter(nouveau, meilleur)
	return nouveau


## Ne garde que les sommets utilisés par les triangles retenus (toutes les données par sommet suivent).
func _compacter(arrays: Array, indices: PackedInt32Array) -> Array:
	var correspondance := {}
	var nouveaux := PackedInt32Array()
	nouveaux.resize(indices.size())
	var garde := PackedInt32Array()
	for i in indices.size():
		var v := indices[i]
		var c: int = correspondance.get(v, -1)
		if c == -1:
			c = garde.size()
			correspondance[v] = c
			garde.append(v)
		nouveaux[i] = c
	var nb_sommets: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var sortie := []
	sortie.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arrays[k] == null:
			continue
		var src = arrays[k]
		var par: int = src.size() / nb_sommets
		var dst = src.duplicate()
		dst.resize(garde.size() * par)
		for i in garde.size():
			for j in par:
				dst[i * par + j] = src[garde[i] * par + j]
		sortie[k] = dst
	sortie[Mesh.ARRAY_INDEX] = nouveaux
	return sortie


func _avec_tangentes(arrays: Array) -> Array:
	if arrays[Mesh.ARRAY_TEX_UV] == null or arrays[Mesh.ARRAY_NORMAL] == null:
		return arrays
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_tangents()
	var a := st.commit_to_arrays()
	return a if a[Mesh.ARRAY_TANGENT] != null else arrays


## Numéro de sommet « soudé » : les sommets à la même position (coutures de texture) ont le même.
func _souder(pos: PackedVector3Array) -> PackedInt32Array:
	var soude := PackedInt32Array()
	soude.resize(pos.size())
	var cles := {}
	for i in pos.size():
		var k := Vector3i((pos[i] / 1e-4).round())
		var c: int = cles.get(k, -1)
		if c == -1:
			c = cles.size()
			cles[k] = c
		soude[i] = c
	return soude


## Pièces connexes (triangles qui se touchent, sommets soudés par position) : numéro de pièce par triangle.
func _pieces(pos: PackedVector3Array, idx: PackedInt32Array) -> PackedInt32Array:
	var soude := _souder(pos)
	var nb := 0
	for s in soude:
		nb = maxi(nb, s + 1)
	var parent := []   # tableau partagé avec la fonction anonyme (un Packed*Array y serait copié)
	parent.resize(nb)
	for i in parent.size():
		parent[i] = i
	var trouver := func(x: int) -> int:
		while parent[x] != x:
			parent[x] = parent[parent[x]]
			x = parent[x]
		return x
	for t in idx.size() / 3:
		var a: int = trouver.call(soude[idx[t * 3]])
		for j in [1, 2]:
			var b: int = trouver.call(soude[idx[t * 3 + j]])
			if b != a:
				parent[b] = a
	var piece := PackedInt32Array()
	piece.resize(idx.size() / 3)
	for t in piece.size():
		piece[t] = trouver.call(soude[idx[t * 3]])
	return piece


func _boite(p: PackedVector3Array) -> AABB:
	var b := AABB(p[0], Vector3.ZERO)
	for v in p:
		b = b.expand(v)
	return b


func _vers_racine(n: Node, racine: Node) -> Transform3D:
	var t := Transform3D()
	var x := n
	while x != racine and x != null:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t


func _proprietaire(n: Node, racine: Node) -> void:
	for c in n.get_children():
		c.owner = racine
		_proprietaire(c, racine)


func _reduire_textures(m: Material, taille: int) -> void:
	if not m is BaseMaterial3D:
		return
	for propriete in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "orm_texture", "emission_texture", "ao_texture"]:
		var tex = m.get(propriete)
		if tex is Texture2D:
			var img: Image = tex.get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			if maxi(img.get_width(), img.get_height()) > taille:
				var f := float(taille) / maxi(img.get_width(), img.get_height())
				img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
			m.set(propriete, ImageTexture.create_from_image(img))


## Grille de recherche des voisins les plus proches.
class Grille:
	var cellule: float
	var cases := {}
	var points := {}

	func _init(c: float) -> void:
		cellule = c

	func ajouter(p: Vector3, id: int) -> void:
		var k := Vector3i((p / cellule).floor())
		if not cases.has(k):
			cases[k] = []
		cases[k].append([p, id])

	func plus_proche(p: Vector3, rayon: float) -> int:
		var r := int(ceil(rayon / cellule))
		var k := Vector3i((p / cellule).floor())
		var meilleur := -1
		var d_min := rayon * rayon
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				for z in range(-r, r + 1):
					for e: Array in cases.get(k + Vector3i(x, y, z), []):
						var d := (e[0] as Vector3).distance_squared_to(p)
						if d < d_min:
							d_min = d
							meilleur = e[1]
		return meilleur

	## Les `n` plus proches : [Vector2(id, distance)], en élargissant la recherche jusqu'à en trouver.
	func k_proches(p: Vector3, n: int) -> Array:
		var k := Vector3i((p / cellule).floor())
		var trouves := []
		for r in range(1, 30):
			trouves.clear()
			for x in range(-r, r + 1):
				for y in range(-r, r + 1):
					for z in range(-r, r + 1):
						for e: Array in cases.get(k + Vector3i(x, y, z), []):
							trouves.append(Vector2(e[1], (e[0] as Vector3).distance_to(p)))
			if trouves.size() >= n:
				break
		trouves.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
		return trouves.slice(0, n)
