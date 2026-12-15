class_name CroupierCasino
extends Node3D
## Croupier ou croupière : chemise blanche, gilet noir à liseré d'or, nœud papillon et broche papillon.
##
## On part de deux habitants du village (mêmes squelettes et animations), dont toutes les pièces sont fondues
## en un seul maillage repeint : un seul appel de dessin par croupier. Les mains sont posées sur la table.
## Animations : « repos » (en boucle), « donne » (le bras droit distribue ou lance), « salut ».
## Regarde vers +Z. Peut être créé dans un autre fil.

const MODELES := ["res://modeles/habitants/voyageur_sac.glb", "res://modeles/habitants/herboriste.glb"]
## Échelle qui donne environ 1,80 m et 1,70 m (le chapeau de l'herboriste est retiré).
const ECHELLES := [0.97, 0.95]
const PEAUX := [Color("d9a983"), Color("e6bb98")]
const CHEVEUX := [Color("3d2417"), Color("6b3d22")]
const NOIR := Color("17121c")
const CHEMISE := Color("f3efea")
const DORE := Color("e2a63e")
const VISIBLE := 45.0

static var _maillages := {}
static var _animations := {}
static var _verrou := Mutex.new()

var femme := false
var _lecteur: AnimationPlayer


static func creer(croupiere: bool) -> CroupierCasino:
	var c := CroupierCasino.new()
	c.femme = croupiere
	c.name = "Croupiere" if croupiere else "Croupier"
	c._construire()
	return c


func _construire() -> void:
	var genre := int(femme)
	var corps: Node3D = (load(MODELES[genre]) as PackedScene).instantiate()
	corps.scale = Vector3.ONE * ECHELLES[genre]
	add_child(corps)
	var squelette := corps.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_lecteur = corps.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var pieces := corps.find_children("*", "MeshInstance3D", true, false)
	var peau: Skin = (pieces[0] as MeshInstance3D).skin

	_verrou.lock()
	if not _maillages.has(genre):
		_maillages[genre] = _fondre(corps, squelette, pieces, genre)
		_animations[genre] = _preparer_animations(corps, squelette)
	_verrou.unlock()

	for p: MeshInstance3D in pieces:
		p.free()
	var mi := MeshInstance3D.new()
	mi.name = "Costume"
	mi.mesh = _maillages[genre]
	mi.skin = peau
	mi.visibility_range_end = VISIBLE
	squelette.add_child(mi)
	mi.skeleton = NodePath("..")
	_lecteur.add_animation_library("casino", _animations[genre])
	_lecteur.animation_finished.connect(func(_nom: StringName) -> void: _lecteur.play("casino/repos", 0.35))


func _ready() -> void:
	_lecteur.play("casino/repos")
	_lecteur.seek(randf() * 2.0)


## Geste : « donne » ou « salut ».
func geste(nom: String) -> void:
	if _lecteur and _lecteur.has_animation("casino/" + nom) and is_inside_tree():
		_lecteur.stop(true)
		_lecteur.play("casino/" + nom, 0.12)


## Loin du joueur, il ne calcule plus rien.
func animer(oui: bool) -> void:
	if _lecteur and _lecteur.active != oui:
		_lecteur.active = oui


# ---------------------------------------------------------------- maillage unique repeint

static func _chaine(racine: Node3D, n: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p is Node3D:
		t = (p as Node3D).transform * t
		if p == racine:
			break
		p = p.get_parent()
	return t


static func _os_du_lien(squelette: Skeleton3D, peau: Skin, i: int) -> int:
	var b := peau.get_bind_bone(i)
	return b if b >= 0 else squelette.find_bone(peau.get_bind_name(i))


static func _fondre(corps: Node3D, squelette: Skeleton3D, pieces: Array, genre: int) -> ArrayMesh:
	var vers_corps := _chaine(corps, squelette)
	var peau: Skin = (pieces[0] as MeshInstance3D).skin
	# Repos de chaque lien : sommet brut -> position debout, en mètres.
	var poses: Array[Transform3D] = []
	var noms: Array[String] = []
	var lien_de := {}
	for i in peau.get_bind_count():
		var b := _os_du_lien(squelette, peau, i)
		poses.append(vers_corps * squelette.get_bone_global_rest(b) * peau.get_bind_pose(i))
		noms.append(squelette.get_bone_name(b))
		lien_de[squelette.get_bone_name(b)] = i
	var os := func(nom: String) -> Vector3:
		return vers_corps * squelette.get_bone_global_rest(squelette.find_bone(nom)).origin
	var taille: float = (os.call("Abdomen") as Vector3).y
	var cou: float = (os.call("Neck") as Vector3).y
	var axe_z: float = (os.call("Neck") as Vector3).z

	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var couleurs := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var os_s := PackedInt32Array()
	var poids_s := PackedFloat32Array()
	var indices := PackedInt32Array()
	var devant_haut := 0.0      # avancée du torse à hauteur de la broche
	var devant_cou := 0.0
	for p: MeshInstance3D in pieces:
		if p.name.begins_with("Backpack") or p.name.begins_with("Sword"):
			continue
		for s in p.mesh.get_surface_count():
			var matiere := p.mesh.surface_get_material(s).resource_name
			if p.name.ends_with("Head") and genre == 1 and (matiere == "Purple" or matiere == "Gold"):
				continue       # le chapeau
			var a := p.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var o: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var par := o.size() / v.size()
			var base := sommets.size()
			for i in v.size():
				var fort := 0
				for k in par:
					if w[i * par + k] > w[i * par + fort]:
						fort = k
				var lien := o[i * par + fort]
				var q := poses[lien] * v[i]
				var nq := (poses[lien].basis * n[i]).normalized()
				sommets.append(v[i])
				normales.append(n[i])
				for k in 4:
					os_s.append(o[i * par + k] if k < par else 0)
					poids_s.append(w[i * par + k] if k < par else 0.0)
				var c := _couleur(noms[lien], matiere, p.name, genre)
				couleurs.append(c)
				uv.append(Vector2(1.0 if nq.z > 0.05 else 0.0, 0))
				uv2.append(Vector2(q.x, (q.y - taille) / (cou - taille) * 0.56))
				if c.a < 0.5:
					if absf(q.x - 0.085) < 0.05 and absf(q.y - lerpf(taille, cou, 0.66)) < 0.06:
						devant_haut = maxf(devant_haut, q.z)
					if absf(q.x) < 0.06 and q.y > lerpf(taille, cou, 0.85):
						devant_cou = maxf(devant_cou, q.z)
			for i: int in a[Mesh.ARRAY_INDEX]:
				indices.append(base + i)

	# Nœud papillon et broche, cousus au torse.
	var at := AtelierCasino.new()
	var noeud := Vector3(0, cou - 0.035, maxf(devant_cou, axe_z + 0.06) + 0.022)
	for c: float in [-1.0, 1.0]:
		var aile := PackedVector2Array([Vector2(0.004 * c, 0.010), Vector2(0.062 * c, 0.034), Vector2(0.068 * c, 0.0), Vector2(0.062 * c, -0.034), Vector2(0.004 * c, -0.010)])
		at.decoupe("costume", aile, 0.022, Transform3D(Basis(Vector3.UP, 0.25 * c), noeud), DORE, DORE.darkened(0.25))
	at.boule("costume", 0.014, noeud + Vector3(0, 0, 0.006), DORE.lightened(0.2), 8)
	var ou_broche := Vector3(0.088, lerpf(taille, cou, 0.66), maxf(devant_haut, axe_z + 0.05) + 0.008)
	at.dessin("costume", DessinCasino.trace("papillon_or"), Transform3D(Basis(Vector3.UP, 0.25).scaled(Vector3.ONE * 0.075), ou_broche), Color.WHITE)
	var pieces_or: Array = at._surfaces["costume"]
	var torse: int = lien_de.get("Chest", lien_de.get("Torso", 0))
	var retour := poses[torse].affine_inverse()
	var depart := sommets.size()
	for i in (pieces_or[0] as PackedVector3Array).size():
		sommets.append(retour * (pieces_or[0][i] as Vector3))
		normales.append((retour.basis * (pieces_or[1][i] as Vector3)).normalized())
		couleurs.append(Color(pieces_or[2][i], 1.0))
		uv.append(Vector2.ZERO)
		uv2.append(Vector2.ZERO)
		os_s.append_array([torse, 0, 0, 0])
		poids_s.append_array([1.0, 0.0, 0.0, 0.0])
	for i: int in pieces_or[4]:
		indices.append(depart + i)

	var t := []
	t.resize(Mesh.ARRAY_MAX)
	t[Mesh.ARRAY_VERTEX] = sommets
	t[Mesh.ARRAY_NORMAL] = normales
	t[Mesh.ARRAY_COLOR] = couleurs
	t[Mesh.ARRAY_TEX_UV] = uv
	t[Mesh.ARRAY_TEX_UV2] = uv2
	t[Mesh.ARRAY_BONES] = os_s
	t[Mesh.ARRAY_WEIGHTS] = poids_s
	t[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, t)
	m.surface_set_material(0, AtelierCasino.materiau("costume"))
	return m


## Couleur d'un sommet selon l'os qui le porte. Transparence 0 = torse : costume.gdshader y dessine le gilet.
static func _couleur(os: String, matiere: String, piece: String, genre: int) -> Color:
	if piece.ends_with("Head"):
		if matiere.begins_with("Hair"):
			return CHEVEUX[genre]
		if matiere == "Skin":
			return PEAUX[genre]
		return Color("2a1a14")      # yeux, sourcils
	if os.begins_with("Wrist") or os.begins_with("Index") or os.begins_with("Middle") or os.begins_with("Ring") \
			or os.begins_with("Pinky") or os.begins_with("Thumb"):
		return PEAUX[genre] if matiere == "Skin" else CHEMISE
	if os.begins_with("UpperArm") or os.begins_with("LowerArm"):
		return CHEMISE
	if os.begins_with("Neck") or os == "Head":
		return PEAUX[genre]
	if piece.ends_with("Body"):
		return Color(NOIR, 0.0)
	if matiere == "Gold":
		return DORE
	return NOIR


# ---------------------------------------------------------------- animations

static func _preparer_animations(corps: Node3D, squelette: Skeleton3D) -> AnimationLibrary:
	var lecteur := corps.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var source: Animation
	var salut: Animation
	for nom in lecteur.get_animation_list():
		if String(nom).ends_with("|Idle_Neutral"):
			source = lecteur.get_animation(nom)
		elif String(nom).ends_with("|Wave"):
			salut = lecteur.get_animation(nom)
	var biblio := AnimationLibrary.new()
	if source == null:
		return biblio
	var vers_corps := _chaine(corps, squelette).basis.orthonormalized()
	var repos := source.duplicate(true) as Animation
	repos.loop_mode = Animation.LOOP_LINEAR
	var donne := Animation.new()
	donne.length = 0.95

	# Pose du squelette au début du repos, os par os (les parents viennent avant leurs enfants).
	var pistes := {}
	for i in source.get_track_count():
		if source.track_get_type(i) == Animation.TYPE_ROTATION_3D:
			pistes[source.track_get_path(i).get_concatenated_subnames()] = i
	var locales: Array[Quaternion] = []
	var globales: Array[Quaternion] = []
	for b in squelette.get_bone_count():
		var nom := squelette.get_bone_name(b)
		locales.append(source.rotation_track_interpolate(pistes[nom], 0.0) if pistes.has(nom) else squelette.get_bone_rest(b).basis.get_rotation_quaternion())
		var parent := squelette.get_bone_parent(b)
		globales.append(globales[parent] * locales[b] if parent >= 0 else locales[b])

	# Directions du bras puis de l'avant-bras, pour un personnage qui regarde vers +Z.
	for cote: String in ["L", "R"]:
		var s := 1.0 if cote == "L" else -1.0
		var pose := [Vector3(0.30 * s, -0.83, 0.42), Vector3(-0.22 * s, -0.22, 0.95)]
		var tendue := [Vector3(0.16 * s, -0.50, 0.85), Vector3(-0.05 * s, -0.10, 1.0)]
		var retenue := [Vector3(0.42 * s, -0.70, 0.35), Vector3(-0.75 * s, 0.02, 0.65)]
		var gestes := {0.0: pose, 0.18: retenue, 0.45: tendue, 0.95: pose}
		for temps: float in gestes:
			if cote == "L":
				break
			var q := _orienter(squelette, vers_corps, locales, globales, cote, gestes[temps])
			for k in 2:
				var nom: String = ["UpperArm.", "LowerArm."][k] + cote
				var chemin: NodePath = source.track_get_path(pistes[nom])
				var piste := donne.find_track(chemin, Animation.TYPE_ROTATION_3D)
				if piste < 0:
					piste = donne.add_track(Animation.TYPE_ROTATION_3D)
					donne.track_set_path(piste, chemin)
				donne.rotation_track_insert_key(piste, temps, q[k])
		var q0 := _orienter(squelette, vers_corps, locales, globales, cote, pose)
		for k in 2:
			var nom: String = ["UpperArm.", "LowerArm."][k] + cote
			var piste: int = pistes[nom]
			var depart := source.rotation_track_interpolate(piste, 0.0)
			for c in repos.track_get_key_count(piste):      # garde la respiration du mouvement d'origine
				var cle: Quaternion = repos.track_get_key_value(piste, c)
				repos.track_set_key_value(piste, c, (q0[k] * (depart.inverse() * cle)).normalized())
	biblio.add_animation("repos", repos)
	biblio.add_animation("donne", donne)
	if salut:
		biblio.add_animation("salut", salut)
	return biblio


## Rotations locales du bras et de l'avant-bras pour qu'ils pointent vers les deux directions données.
static func _orienter(squelette: Skeleton3D, vers_corps: Basis, locales: Array[Quaternion], globales: Array[Quaternion], cote: String, directions: Array) -> Array[Quaternion]:
	var resultat: Array[Quaternion] = []
	var haut := squelette.find_bone("UpperArm." + cote)
	var bas := squelette.find_bone("LowerArm." + cote)
	var main := squelette.find_bone("Wrist." + cote)
	var parent := globales[squelette.get_bone_parent(haut)]
	for paire: Array in [[haut, bas, directions[0]], [bas, main, directions[1]]]:
		var globale := parent * locales[paire[0]]
		var actuelle := (globale * squelette.get_bone_rest(paire[1]).origin).normalized()
		var voulue := (vers_corps.inverse() * (paire[2] as Vector3)).normalized()
		globale = Quaternion(actuelle, voulue) * globale
		resultat.append((parent.inverse() * globale).normalized())
		parent = globale
	return resultat
