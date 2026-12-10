extends "res://outils/animer_modeles.gd"
## Prépare tout ce qu'il faut pour le combat et les dirigeables, sans logiciel externe :
##   armes      : l'épée (Frostspire) et le bouclier (Crystal Aegis), allégés, prise de l'épée à l'origine ;
##   heros      : animations de combat du héros (squelette Mixamo), transférées du voyageur (Quaternius :
##                garde, coup d'épée, roulade, coups, touché, mort, pas de côté) et créées par programme
##                (revers, estoc, fendoir, parade, tourbillon, bond, lame de givre) ; position des armes ;
##   monstre    : le Dreadmaw reçoit un squelette (placé d'après sa silhouette) et ses animations
##                (repos, marche, course, griffes, double griffe, fracas, bond, rugissement, touché, étourdi, mort) ;
##   dirigeable : le dirigeable allégé, tourné vers -Z, le pont à y = 0.
##
## Lancer (depuis le dossier jeu_life) :
##   outils\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path projet --script res://outils/preparer_combat.gd -- [armes] [heros] [monstre] [dirigeable] [--apercu <dossier>]

const EPEE_SOURCE := "Meshy_AI_Frostspire_Aegis_20260917_texture.glb"
const BOUCLIER_SOURCE := "Meshy_AI_Crystal_Aegis_of_the_Frostbound_Knight_20261025_texture.glb"
const MONSTRE_SOURCE := "Meshy_AI_Dreadmaw_20261210_texture_remesh_tri.glb"
const DIRIGEABLE_SOURCE := "Meshy_AI_Aetherbound_Zephyr_20261204_texture.glb"
const VOYAGEUR := "res://modeles/habitants/voyageur_capuche.glb"
const HEROS := "res://modeles/yuston.glb"
const LIB_HEROS := "res://animations/combat_heros.res"

## Os du voyageur -> os du héros (Mixamo).
const CORRESPONDANCE := {
	"Hips": "Hips", "Abdomen": "Spine", "Torso": "Spine1", "Chest": "Spine2", "Neck": "Neck", "Head": "Head",
	"Shoulder.L": "LeftShoulder", "UpperArm.L": "LeftArm", "LowerArm.L": "LeftForeArm", "Wrist.L": "LeftHand",
	"Shoulder.R": "RightShoulder", "UpperArm.R": "RightArm", "LowerArm.R": "RightForeArm", "Wrist.R": "RightHand",
	"UpperLeg.L": "LeftUpLeg", "LowerLeg.L": "LeftLeg", "Foot.L": "LeftFoot",
	"UpperLeg.R": "RightUpLeg", "LowerLeg.R": "RightLeg", "Foot.R": "RightFoot",
}
## Os -> os enfant (direction de l'os), des deux côtés, pour caler les poses de repos (bras en A / en T).
const ENFANT_SRC := {"Hips": "Abdomen", "Abdomen": "Torso", "Torso": "Chest", "Chest": "Neck", "Neck": "Head",
	"Shoulder.L": "UpperArm.L", "UpperArm.L": "LowerArm.L", "LowerArm.L": "Wrist.L", "Wrist.L": "Middle1.L",
	"Shoulder.R": "UpperArm.R", "UpperArm.R": "LowerArm.R", "LowerArm.R": "Wrist.R", "Wrist.R": "Middle1.R",
	"UpperLeg.L": "LowerLeg.L", "LowerLeg.L": "Foot.L", "UpperLeg.R": "LowerLeg.R", "LowerLeg.R": "Foot.R"}
const ENFANT_TGT := {"Hips": "Spine", "Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head",
	"LeftShoulder": "LeftArm", "LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle1",
	"RightShoulder": "RightArm", "RightArm": "RightForeArm", "RightForeArm": "RightHand", "RightHand": "RightHandMiddle1",
	"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
## Clips transférés : nom dans le jeu -> [clip du voyageur, boucle, garder l'avancée du corps].
const CLIPS := {
	"Garde": ["Idle_Sword", true, false], "Taille": ["Sword_Slash", false, false], "Roulade": ["Roll", false, false],
	"Coup_bouclier": ["Punch_Left", false, false], "Coup_pied": ["Kick_Right", false, false],
	"Touche": ["HitRecieve", false, false], "Touche2": ["HitRecieve_2", false, false], "Mort": ["Death", false, false],
	"Pas_gauche": ["Run_Left", true, false], "Pas_droite": ["Run_Right", true, false], "Recul": ["Run_Back", true, false],
	"Course_garde": ["Run", true, false],
}


func _traiter() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--apercu")
	if i != -1 and i + 1 < args.size():
		_apercu = args[i + 1]
	var tout := not (args.has("armes") or args.has("heros") or args.has("monstre") or args.has("dirigeable"))
	if tout or args.has("armes"):
		_armes()
	if tout or args.has("heros"):
		_heros()
	if tout or args.has("monstre"):
		_monstre()
	if tout or args.has("dirigeable"):
		_dirigeable()
	quit(0)


# ---------------------------------------------------------------- armes

func _armes() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://modeles/armes"))
	# Épée : lame vers +Y, la poignée (y ≈ -0.79 dans le modèle) à l'origine ; 1,05 m.
	var e := _lire_statique(SOURCE + EPEE_SOURCE)
	var ae := _alleger(e["arrays"], 3000)
	_reduire_textures(e["materiau"], 512)
	_poser(ae, Vector3(0, -0.79, 0), 1.05 / 1.9, Basis())
	_sauver_maillage(ae, e["materiau"], "res://modeles/armes/epee.res", true)
	# Bouclier : face vers +Z ; le dos (sangles) près de l'origine ; 0,8 m de haut.
	var b := _lire_statique(SOURCE + BOUCLIER_SOURCE)
	var ab := _alleger(b["arrays"], 4000)
	_reduire_textures(b["materiau"], 512)
	_poser(ab, Vector3(0, 0, -0.12), 0.8 / 1.9, Basis())
	_sauver_maillage(ab, b["materiau"], "res://modeles/armes/bouclier.res", true)


func _poser(a: Array, origine: Vector3, echelle: float, rotation: Basis) -> void:
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in p.size():
		p[i] = rotation * ((p[i] - origine) * echelle)
	a[Mesh.ARRAY_VERTEX] = p
	if a[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in n.size():
			n[i] = rotation * n[i]
		a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TANGENT] = null


func _sauver_maillage(a: Array, mat: Material, sortie: String, recto_verso: bool) -> void:
	if recto_verso and mat is BaseMaterial3D:
		(mat as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _avec_tangentes(a))
	m.surface_set_material(0, mat)
	var err := ResourceSaver.save(m, sortie, ResourceSaver.FLAG_COMPRESS)
	print("%s : %d triangles, %d Ko%s" % [sortie.get_file(), (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3,
			FileAccess.get_file_as_bytes(sortie).size() / 1024, "" if err == OK else " ERREUR %d" % err])


# ---------------------------------------------------------------- héros

func _heros() -> void:
	var src: Node3D = (load(VOYAGEUR) as PackedScene).instantiate()
	var tgt: Node3D = (load(HEROS) as PackedScene).instantiate()
	var sq_s: Skeleton3D = src.find_children("*", "Skeleton3D", true, false)[0]
	var sq_t: Skeleton3D = tgt.find_children("*", "Skeleton3D", true, false)[0]
	var ap_s: AnimationPlayer = src.find_children("*", "AnimationPlayer", true, false)[0]
	var ap_t: AnimationPlayer = tgt.find_children("*", "AnimationPlayer", true, false)[0]
	var racine_s := _vers_racine(sq_s, src)
	var racine_t := _vers_racine(sq_t, tgt)
	var chemin_t := String(ap_t.get_node(ap_t.root_node).get_path_to(sq_t))

	# Repos, dans le repère de la racine (Y en haut, le personnage regarde vers +Z).
	var repos_s := _globales(sq_s, _locales_repos(sq_s))
	var repos_t := _globales(sq_t, _locales_repos(sq_t))
	# Correction des poses de repos : chaque os du héros est d'abord aligné sur la direction de l'os du voyageur.
	var corr := {}   # os cible -> Basis (rotation globale de repos « alignée »)
	for s: String in CORRESPONDANCE:
		var t: String = "mixamorig_" + CORRESPONDANCE[s]
		var bs := sq_s.find_bone(s)
		var bt := sq_t.find_bone(t)
		var rt := (racine_t * repos_t[bt]).basis.orthonormalized()
		var q := Quaternion.IDENTITY
		if ENFANT_SRC.has(s) and ENFANT_TGT.has(CORRESPONDANCE[s]):
			var ds := (racine_s * repos_s[sq_s.find_bone(ENFANT_SRC[s])]).origin - (racine_s * repos_s[bs]).origin
			var dt := (racine_t * repos_t[sq_t.find_bone("mixamorig_" + ENFANT_TGT[CORRESPONDANCE[s]])]).origin - (racine_t * repos_t[bt]).origin
			q = Quaternion(dt.normalized(), ds.normalized())
		corr[bt] = Basis(q) * rt
	var hanches_s := (racine_s * repos_s[sq_s.find_bone("Hips")]).origin
	var hanches_t := (racine_t * repos_t[sq_t.find_bone("mixamorig_Hips")]).origin
	var ratio := hanches_t.y / hanches_s.y

	var lib := AnimationLibrary.new()
	for nom: String in CLIPS:
		var clip := _anim_par_nom(ap_s, CLIPS[nom][0])
		if clip == null:
			print("héros : clip introuvable ", CLIPS[nom][0])
			continue
		var anim := Animation.new()
		anim.length = clip.length
		anim.loop_mode = Animation.LOOP_LINEAR if CLIPS[nom][1] else Animation.LOOP_NONE
		var pistes := {}
		for s: String in CORRESPONDANCE:
			var bt := sq_t.find_bone("mixamorig_" + CORRESPONDANCE[s])
			var p := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(p, chemin_t + ":" + sq_t.get_bone_name(bt))
			anim.track_set_interpolation_type(p, Animation.INTERPOLATION_LINEAR)
			pistes[bt] = p
		var piste_h := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(piste_h, chemin_t + ":mixamorig_Hips")
		var nb := maxi(2, int(ceil(clip.length * 30.0)) + 1)
		for k in nb:
			var temps := minf(clip.length, k / 30.0)
			var g_s := _globales(sq_s, _locales_animees(sq_s, clip, temps))
			var g_t := {}   # os cible -> Basis globale (repère racine)
			for bt in sq_t.get_bone_count():
				var parent := sq_t.get_bone_parent(bt)
				var base_parent: Basis = g_t[parent] if parent >= 0 else racine_t.basis.orthonormalized()
				var b := base_parent * sq_t.get_bone_rest(bt).basis.orthonormalized()
				if corr.has(bt):
					var s_nom: String = CORRESPONDANCE.find_key(sq_t.get_bone_name(bt).trim_prefix("mixamorig_"))
					var bs := sq_s.find_bone(s_nom)
					var delta := (racine_s * g_s[bs]).basis.orthonormalized() * (racine_s * repos_s[bs]).basis.orthonormalized().inverse()
					b = delta * corr[bt]
				g_t[bt] = b
				if pistes.has(bt):
					var locale := (base_parent.inverse() * b).get_rotation_quaternion()
					anim.rotation_track_insert_key(pistes[bt], temps, locale)
			# Hanches : la hauteur suit (à l'échelle du héros) ; l'avancée est retirée (c'est la physique qui déplace).
			var h := (racine_s * g_s[sq_s.find_bone("Hips")]).origin
			var dh := (h - hanches_s) * ratio
			if not CLIPS[nom][2]:
				dh.x = clampf(dh.x, -0.15, 0.15)
				dh.z = clampf(dh.z, -0.15, 0.15)
			anim.position_track_insert_key(piste_h, temps, racine_t.affine_inverse() * (hanches_t + dh))
		lib.add_animation(nom, anim)

	# Place des armes, calculée dans la garde : l'épée tenue comme celle du voyageur, le bouclier sur l'avant-bras.
	var garde := lib.get_animation("Garde")
	var loc_t := _locales_depuis_anim(sq_t, garde, 0.0)
	var g_t := _globales(sq_t, loc_t)
	var main := sq_t.find_bone("mixamorig_RightHand")
	var paume := sq_t.find_bone("mixamorig_RightHandMiddle1")
	var epee_src := src.find_child("Sword", true, false) as MeshInstance3D
	var bone_epee := sq_s.find_bone("Middle1.R")
	var clip_garde := _anim_par_nom(ap_s, "Idle_Sword")
	var g_s0 := _globales(sq_s, _locales_animees(sq_s, clip_garde, 0.0))
	var epee_globale: Transform3D = racine_s * g_s0[bone_epee] * epee_src.transform
	# La lame du voyageur va vers -Y de son maillage ; la nôtre vers +Y.
	var axes := epee_globale.basis.orthonormalized() * Basis(Vector3.RIGHT, PI)
	var prise := (racine_t * g_t[paume]).origin.lerp((racine_t * g_t[main]).origin, 0.35)
	var voulu := Transform3D(axes, prise)
	var attache_epee: Transform3D = (racine_t * g_t[main]).affine_inverse() * voulu
	var avant_bras := sq_t.find_bone("mixamorig_LeftForeArm")
	var main_g := sq_t.find_bone("mixamorig_LeftHand")
	var coude := (racine_t * g_t[avant_bras]).origin
	var poignet := (racine_t * g_t[main_g]).origin
	var poitrine := (racine_t * g_t[sq_t.find_bone("mixamorig_Spine2")]).origin
	var milieu := coude.lerp(poignet, 0.55)
	var haut := (poignet - coude).normalized()
	var dehors := (milieu - poitrine)
	dehors = (dehors - haut * dehors.dot(haut)).normalized()
	var x := haut.cross(dehors).normalized()
	var voulu_b := Transform3D(Basis(x, haut, dehors), milieu + dehors * 0.07)
	var attache_bouclier: Transform3D = (racine_t * g_t[avant_bras]).affine_inverse() * voulu_b
	lib.set_meta("epee", attache_epee)
	lib.set_meta("bouclier", attache_bouclier)
	_att_bouclier = attache_bouclier
	_att_epee = attache_epee
	# Animations créées par programme, sur la base de la garde.
	_anims_maison(lib, sq_t, chemin_t)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://animations"))
	var err := ResourceSaver.save(lib, LIB_HEROS, ResourceSaver.FLAG_COMPRESS)
	print("héros : %d animations, %d Ko%s" % [lib.get_animation_list().size(), FileAccess.get_file_as_bytes(LIB_HEROS).size() / 1024,
			"" if err == OK else " ERREUR %d" % err])

	if _apercu != "":
		var poses := [["Garde", 0.0], ["Taille", 0.45], ["Roulade", 0.4], ["Revers", 0.3], ["Estoc", 0.32],
				["Fendoir", 0.55], ["Parade", 0.5], ["Bond", 0.6], ["Mort", 0.95], ["Pas_gauche", 0.3]]
		for pose: Array in poses:
			_ecrire_heros(tgt, sq_t, lib, pose[0], pose[1], attache_epee, attache_bouclier)
	src.free()
	tgt.free()


## Animations créées par programme. Chaque clé donne, pour quelques os, la direction voulue de l'os vers son
## enfant (repère du squelette : x = gauche du personnage, y = haut, z = devant), comme les poses photo,
## plus un abaissement des hanches. Le reste du corps garde la garde.
func _anims_maison(lib: AnimationLibrary, sq: Skeleton3D, chemin: String) -> void:
	var base := _locales_depuis_anim(sq, lib.get_animation("Garde"), 0.0)
	var hanches := sq.find_bone("mixamorig_Hips")
	var hanches_base: Vector3 = lib.get_animation("Garde").position_track_interpolate(
			lib.get_animation("Garde").find_track(NodePath(chemin + ":mixamorig_Hips"), Animation.TYPE_POSITION_3D), 0.0)
	const R := "RightArm"
	const RF := "RightForeArm"
	const L := "LeftArm"
	const LF := "LeftForeArm"
	var parade := {L: Vector3(0.3, -0.6, 0.74), LF: Vector3(-0.9, 0.12, 0.4), R: Vector3(-0.35, -0.8, 0.2),
			RF: Vector3(-0.2, -0.35, 0.9), "Spine1": Vector3(0, 1, 0.08), "face_bouclier": Vector3(0, 0.15, 1)}
	var anims := {
		# Revers : la lame part de la gauche et balaie vers la droite.
		"Revers": [0.75, [[0.0, {}, 0.0], [0.14, {R: Vector3(0.75, 0.15, 0.65), RF: Vector3(0.85, 0.25, 0.45), "Spine1": Vector3(0.12, 1, 0.05)}, 0.05],
				[0.3, {R: Vector3(-0.9, 0.12, 0.42), RF: Vector3(-0.92, 0.05, 0.35), "pointe_epee": Vector3(-1, 0.1, 0.35), "Spine1": Vector3(-0.15, 1, 0.12)}, 0.08],
				[0.48, {R: Vector3(-0.85, -0.15, -0.25), RF: Vector3(-0.8, -0.2, 0.2)}, 0.06], [0.75, {}, 0.0]]],
		# Estoc : on ramène le coude, puis tout le bras part droit devant, buste et jambe avant engagés.
		"Estoc": [0.8, [[0.0, {}, 0.0], [0.16, {R: Vector3(-0.35, -0.25, -0.85), RF: Vector3(0.0, 0.05, 1), "Spine1": Vector3(0, 1, -0.08)}, 0.04],
				[0.32, {R: Vector3(-0.05, 0.08, 1), RF: Vector3(0, 0.06, 1), "pointe_epee": Vector3(0, 0.02, 1), "Spine": Vector3(0, 1, 0.22), "Spine1": Vector3(0, 1, 0.2),
					"LeftUpLeg": Vector3(0.12, -0.85, 0.5), "LeftLeg": Vector3(0.05, -1, -0.1)}, 0.14],
				[0.55, {R: Vector3(-0.05, 0.0, 1), RF: Vector3(0, 0.0, 1), "pointe_epee": Vector3(0, 0, 1), "Spine": Vector3(0, 1, 0.15)}, 0.1], [0.8, {}, 0.0]]],
		# Fendoir (attaque lourde) : l'épée monte au-dessus de la tête, puis s'abat de tout le corps.
		"Fendoir": [1.15, [[0.0, {}, 0.0], [0.42, {R: Vector3(-0.15, 1, -0.25), RF: Vector3(0.05, 0.85, -0.5), L: Vector3(0.4, -0.6, 0.6),
					"Spine1": Vector3(0, 1, -0.2), "Spine": Vector3(0, 1, -0.1)}, -0.02],
				[0.56, {R: Vector3(-0.08, -0.35, 0.93), RF: Vector3(0, -0.75, 0.66), "pointe_epee": Vector3(0, -0.35, 1), "Spine": Vector3(0, 1, 0.4), "Spine1": Vector3(0, 1, 0.45),
					"LeftUpLeg": Vector3(0.15, -0.75, 0.6), "LeftLeg": Vector3(0.05, -1, -0.05), "RightUpLeg": Vector3(-0.15, -0.95, -0.3)}, 0.22],
				[0.8, {R: Vector3(-0.08, -0.4, 0.9), RF: Vector3(0, -0.8, 0.6), "Spine": Vector3(0, 1, 0.3)}, 0.18], [1.15, {}, 0.0]]],
		# Parade : le bouclier se lève devant, l'épée en retrait.
		"Parade": [0.6, [[0.0, {}, 0.0], [0.12, parade, 0.06], [0.6, parade, 0.06]]],
		# Tourbillon : bras tendus, le corps tourne (la rotation elle-même est faite par le jeu).
		"Tourbillon": [0.9, [[0.0, {}, 0.0], [0.12, {R: Vector3(-1, 0.05, 0.15), RF: Vector3(-1, 0.0, 0.25), L: Vector3(1, -0.1, 0.1), LF: Vector3(1, 0, 0.2),
					"Spine1": Vector3(0, 1, 0.12)}, 0.1], [0.75, {R: Vector3(-1, 0.05, 0.15), RF: Vector3(-1, 0.0, 0.25), L: Vector3(1, -0.1, 0.1),
					LF: Vector3(1, 0, 0.2), "Spine1": Vector3(0, 1, 0.12)}, 0.1], [0.9, {}, 0.0]]],
		# Bond fracassant : accroupi, élan, épée levée en l'air, puis frappe au sol.
		"Bond": [1.3, [[0.0, {}, 0.0], [0.22, {R: Vector3(-0.3, -0.6, -0.7), L: Vector3(0.3, -0.6, -0.7), "Spine": Vector3(0, 1, 0.35),
					"LeftUpLeg": Vector3(0.1, -0.5, 0.85), "LeftLeg": Vector3(0.0, -0.9, -0.4), "RightUpLeg": Vector3(-0.1, -0.5, 0.85),
					"RightLeg": Vector3(0.0, -0.9, -0.4)}, 0.35],
				[0.5, {R: Vector3(-0.1, 1, -0.2), RF: Vector3(0, 0.9, -0.4), L: Vector3(0.5, 0.5, 0.4), "Spine": Vector3(0, 1, -0.15),
					"LeftUpLeg": Vector3(0.1, -0.6, 0.75), "LeftLeg": Vector3(0, -0.4, -0.9), "RightUpLeg": Vector3(-0.1, -0.8, 0.3)}, 0.0],
				[0.72, {R: Vector3(-0.05, -0.5, 0.86), RF: Vector3(0, -0.9, 0.4), L: Vector3(0.6, -0.5, 0.5), "Spine": Vector3(0, 1, 0.55),
					"Spine1": Vector3(0, 1, 0.4), "LeftUpLeg": Vector3(0.2, -0.4, 0.9), "LeftLeg": Vector3(0, -1, -0.2),
					"RightUpLeg": Vector3(-0.2, -0.7, -0.6), "RightLeg": Vector3(0, -0.6, -0.8)}, 0.45],
				[1.0, {R: Vector3(-0.05, -0.5, 0.86), RF: Vector3(0, -0.9, 0.4), "Spine": Vector3(0, 1, 0.4)}, 0.35], [1.3, {}, 0.0]]],
		# Lame de givre : l'épée se charge (levée sur le côté), puis un estoc projette l'onde.
		"Lame_givre": [1.0, [[0.0, {}, 0.0], [0.4, {R: Vector3(-0.85, 0.35, -0.4), RF: Vector3(-0.3, 0.9, 0.3), L: Vector3(0.3, 0.2, 0.93),
					LF: Vector3(0, 0.3, 0.95), "Spine1": Vector3(-0.1, 1, -0.1)}, 0.08],
				[0.55, {R: Vector3(-0.05, 0.1, 1), RF: Vector3(0, 0.08, 1), "pointe_epee": Vector3(0, 0.02, 1), L: Vector3(0.6, -0.6, -0.3), "Spine": Vector3(0, 1, 0.25),
					"LeftUpLeg": Vector3(0.12, -0.85, 0.5)}, 0.15],
				[0.75, {R: Vector3(-0.05, 0.05, 1), RF: Vector3(0, 0.05, 1), "Spine": Vector3(0, 1, 0.2)}, 0.12], [1.0, {}, 0.0]]],
	}
	var bones_suivis: Array[int] = []
	for s: String in CORRESPONDANCE:
		bones_suivis.append(sq.find_bone("mixamorig_" + CORRESPONDANCE[s]))
	for nom: String in anims:
		var duree: float = anims[nom][0]
		var anim := Animation.new()
		anim.length = duree
		var pistes := {}
		for b in bones_suivis:
			var p := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(p, chemin + ":" + sq.get_bone_name(b))
			anim.track_set_interpolation_type(p, Animation.INTERPOLATION_CUBIC)
			pistes[b] = p
		var ph := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(ph, chemin + ":mixamorig_Hips")
		anim.track_set_interpolation_type(ph, Animation.INTERPOLATION_CUBIC)
		for cle: Array in anims[nom][1]:
			for b in sq.get_bone_count():
				sq.set_bone_pose_rotation(b, base[b].basis.get_rotation_quaternion())
				sq.set_bone_pose_position(b, base[b].origin)
			var dirs: Dictionary = cle[1]
			for court: String in Joueur.ORDRE:
				if dirs.has(court):
					Joueur.orienter_os(sq, court, dirs[court])
			if dirs.has("pointe_epee"):
				_orienter_epee(sq, dirs["pointe_epee"])
			if dirs.has("face_bouclier"):
				_tourner_bouclier(sq, dirs["face_bouclier"])
			for b in bones_suivis:
				anim.rotation_track_insert_key(pistes[b], cle[0], sq.get_bone_pose_rotation(b))
			anim.position_track_insert_key(ph, cle[0], hanches_base - Vector3(0, cle[2], 0))
		lib.add_animation(nom, anim)
	for b in sq.get_bone_count():
		sq.set_bone_pose_rotation(b, sq.get_bone_rest(b).basis.get_rotation_quaternion())
		sq.set_bone_pose_position(b, sq.get_bone_rest(b).origin)


var _att_bouclier := Transform3D()
var _att_epee := Transform3D()


## Tourne la main droite pour que la lame pointe dans la direction voulue.
func _orienter_epee(sq: Skeleton3D, dir: Vector3) -> void:
	var i := sq.find_bone("mixamorig_RightHand")
	var gi := Joueur.pose_globale(sq, i)
	var actuelle := (gi.basis.orthonormalized() * _att_epee.basis.orthonormalized().y).normalized()
	var nouvelle := Basis(Quaternion(actuelle, dir.normalized())) * gi.basis.orthonormalized()
	var bp := Joueur.pose_globale(sq, sq.get_bone_parent(i)).basis.orthonormalized()
	sq.set_bone_pose_rotation(i, (bp.inverse() * nouvelle).get_rotation_quaternion())


## Fait tourner l'avant-bras gauche sur lui-même pour que la face du bouclier regarde dans la direction voulue.
func _tourner_bouclier(sq: Skeleton3D, face: Vector3) -> void:
	var i := sq.find_bone("mixamorig_LeftForeArm")
	var gi := Joueur.pose_globale(sq, i)
	var gj := Joueur.pose_globale(sq, sq.find_bone("mixamorig_LeftHand"))
	var axe := (gj.origin - gi.origin).normalized()
	var actuelle := (gi.basis.orthonormalized() * _att_bouclier.basis.orthonormalized().z)
	actuelle = (actuelle - axe * actuelle.dot(axe)).normalized()
	var voulue := (face - axe * face.dot(axe)).normalized()
	var angle := actuelle.signed_angle_to(voulue, axe)
	var nouvelle := Basis(axe, angle) * gi.basis.orthonormalized()
	var parent := sq.get_bone_parent(i)
	var bp := Joueur.pose_globale(sq, parent).basis.orthonormalized()
	sq.set_bone_pose_rotation(i, (bp.inverse() * nouvelle).get_rotation_quaternion())


func _anim_par_nom(ap: AnimationPlayer, court: String) -> Animation:
	for a in ap.get_animation_list():
		if String(a).get_slice("|", String(a).get_slice_count("|") - 1) == court:
			return ap.get_animation(a)
	return null


func _locales_repos(sq: Skeleton3D) -> Array[Transform3D]:
	var l: Array[Transform3D] = []
	for b in sq.get_bone_count():
		l.append(sq.get_bone_rest(b))
	return l


func _locales_animees(sq: Skeleton3D, anim: Animation, t: float) -> Array[Transform3D]:
	var l := _locales_repos(sq)
	for tr in anim.get_track_count():
		var b := sq.find_bone(String(anim.track_get_path(tr).get_concatenated_subnames()))
		if b < 0:
			continue
		match anim.track_get_type(tr):
			Animation.TYPE_POSITION_3D:
				l[b].origin = anim.position_track_interpolate(tr, t)
			Animation.TYPE_ROTATION_3D:
				l[b].basis = Basis(anim.rotation_track_interpolate(tr, t)).scaled(l[b].basis.get_scale())
			Animation.TYPE_SCALE_3D:
				l[b].basis = l[b].basis.orthonormalized().scaled(anim.scale_track_interpolate(tr, t))
	return l


func _locales_depuis_anim(sq: Skeleton3D, anim: Animation, t: float) -> Array[Transform3D]:
	return _locales_animees(sq, anim, t)


func _globales(sq: Skeleton3D, locales: Array[Transform3D]) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	for b in sq.get_bone_count():
		var p := sq.get_bone_parent(b)
		g.append(locales[b] if p < 0 else g[p] * locales[b])
	return g


## Pose de contrôle du héros avec ses armes (nuage de points).
func _ecrire_heros(tgt: Node3D, sq: Skeleton3D, lib: AnimationLibrary, nom: String, frac: float, a_epee: Transform3D, a_bouclier: Transform3D) -> void:
	var anim := lib.get_animation(nom)
	var g := _globales(sq, _locales_animees(sq, anim, frac * anim.length))
	var racine := _vers_racine(sq, tgt)
	var points := PackedFloat32Array()
	for mi: MeshInstance3D in tgt.find_children("*", "MeshInstance3D", true, false):
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var par := bo.size() / v.size()
		var mats: Array[Transform3D] = []
		for k in mi.skin.get_bind_count():
			var os := mi.skin.get_bind_bone(k)
			if os < 0:
				os = sq.find_bone(mi.skin.get_bind_name(k))
			mats.append(racine * g[os] * mi.skin.get_bind_pose(k))
		for i in range(0, v.size(), 3):
			var p := Vector3.ZERO
			for k in par:
				p += (mats[bo[i * par + k]] * v[i]) * we[i * par + k]
			points.append_array(PackedFloat32Array([p.x, p.y, p.z, 0.75, 0.6, 0.5]))
	for arme: Array in [["res://modeles/armes/epee.res", "mixamorig_RightHand", a_epee, Color(0.5, 0.7, 1.0)],
			["res://modeles/armes/bouclier.res", "mixamorig_LeftForeArm", a_bouclier, Color(0.3, 0.4, 0.9)]]:
		var m: Mesh = load(arme[0])
		var t: Transform3D = racine * g[sq.find_bone(arme[1])] * arme[2]
		var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for p in v:
			var q := t * p
			points.append_array(PackedFloat32Array([q.x, q.y, q.z, arme[3].r, arme[3].g, arme[3].b]))
	var f := FileAccess.open(_apercu.path_join("heros_%s.bin" % nom), FileAccess.WRITE)
	f.store_32(points.size() / 6)
	f.store_buffer(points.to_byte_array())
	f.close()


# ---------------------------------------------------------------- monstre

## Articulations du Dreadmaw (repère du modèle Meshy : y en haut, museau vers +Z ; côté droit = -x),
## mesurées sur sa silhouette. [nom, parent, articulation, bout (pour le dernier os d'une chaîne)].
const OS_MONSTRE := [
	["Bassin", "", Vector3(0, -0.15, -0.52), Vector3.INF],
	["Dos", "Bassin", Vector3(0, 0.12, -0.32), Vector3.INF],
	["Poitrine", "Dos", Vector3(0, 0.36, 0.0), Vector3.INF],
	["Cou", "Poitrine", Vector3(0, 0.48, 0.38), Vector3.INF],
	["Tete", "Cou", Vector3(0, 0.55, 0.6), Vector3(0, 0.45, 0.9)],
	["Epaule.G", "Poitrine", Vector3(0.3, 0.3, 0.18), Vector3.INF],
	["Bras.G", "Epaule.G", Vector3(0.5, 0.2, 0.15), Vector3.INF],
	["AvantBras.G", "Bras.G", Vector3(0.66, -0.08, 0.1), Vector3.INF],
	["Main.G", "AvantBras.G", Vector3(0.6, -0.45, 0.55), Vector3(0.58, -0.68, 0.8)],
	["Epaule.D", "Poitrine", Vector3(-0.3, 0.3, 0.18), Vector3.INF],
	["Bras.D", "Epaule.D", Vector3(-0.5, 0.2, 0.15), Vector3.INF],
	["AvantBras.D", "Bras.D", Vector3(-0.66, -0.08, 0.1), Vector3.INF],
	["Main.D", "AvantBras.D", Vector3(-0.6, -0.45, 0.55), Vector3(-0.58, -0.68, 0.8)],
	["Cuisse.G", "Bassin", Vector3(0.28, -0.22, -0.5), Vector3.INF],
	["Tibia.G", "Cuisse.G", Vector3(0.48, -0.55, -0.25), Vector3.INF],
	["Pied.G", "Tibia.G", Vector3(0.53, -0.86, -0.44), Vector3(0.56, -0.96, -0.12)],
	["Cuisse.D", "Bassin", Vector3(-0.28, -0.22, -0.5), Vector3.INF],
	["Tibia.D", "Cuisse.D", Vector3(-0.48, -0.55, -0.25), Vector3.INF],
	["Pied.D", "Tibia.D", Vector3(-0.53, -0.86, -0.44), Vector3(-0.56, -0.96, -0.12)],
]


func _monstre() -> void:
	var src := _lire_statique(SOURCE + MONSTRE_SOURCE)
	var arrays := _alleger(src["arrays"], 9000)
	_reduire_textures(src["materiau"], 1024)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]

	var sq := Skeleton3D.new()
	sq.name = "Squelette"
	var articulation := {}
	var bout := {}
	for o: Array in OS_MONSTRE:
		var b := sq.get_bone_count()
		sq.add_bone(o[0])
		articulation[o[0]] = o[2]
		if o[1] != "":
			sq.set_bone_parent(b, sq.find_bone(o[1]))
			sq.set_bone_rest(b, Transform3D(Basis(), o[2] - articulation[o[1]]))
		else:
			sq.set_bone_rest(b, Transform3D(Basis(), o[2]))
	# Bout de chaque os : l'articulation de son (premier) enfant, ou le bout donné.
	for o: Array in OS_MONSTRE:
		bout[o[0]] = o[3]
	for o: Array in OS_MONSTRE:
		if o[1] != "" and bout[o[1]] == Vector3.INF:
			bout[o[1]] = o[2]

	# Poids : distance de chaque sommet aux segments des os (les membres d'un côté ne prennent pas l'autre côté).
	var os_out := PackedInt32Array()
	var poids_out := PackedFloat32Array()
	for v in pos:
		var w := {}
		for b in sq.get_bone_count():
			var nom := sq.get_bone_name(b)
			if (nom.ends_with(".G") and v.x < -0.06) or (nom.ends_with(".D") and v.x > 0.06):
				continue
			var a: Vector3 = articulation[nom]
			var e: Vector3 = bout[nom]
			var d := v.distance_to(Geometry3D.get_closest_point_to_segment(v, a, e))
			w[b] = 1.0 / pow(d + 0.02, 4.0)
		_garder_4(w, os_out, poids_out)
	arrays[Mesh.ARRAY_BONES] = os_out
	arrays[Mesh.ARRAY_WEIGHTS] = poids_out
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _avec_tangentes(arrays))
	mesh.surface_set_material(0, src["materiau"])
	var skin := Skin.new()
	for b in sq.get_bone_count():
		skin.add_named_bind(sq.get_bone_name(b), sq.get_bone_global_rest(b).affine_inverse())

	var racine := Node3D.new()
	racine.name = "dreadmaw"
	# Le modèle mesure 1,9 de haut, pieds à -0,95 : on pose les pieds à y = 0.
	var corps_racine := Node3D.new()
	corps_racine.name = "Corps"
	corps_racine.position.y = 0.95
	racine.add_child(corps_racine)
	corps_racine.add_child(sq)
	var mi := MeshInstance3D.new()
	mi.name = "Maillage"
	mi.mesh = mesh
	mi.skin = skin
	sq.add_child(mi)
	mi.skeleton = NodePath("..")
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	racine.add_child(ap)
	var lib := _anims_monstre(sq, "Corps/Squelette")
	ap.add_animation_library("", lib)
	_proprietaire(racine, racine)
	var paquet := PackedScene.new()
	paquet.pack(racine)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://modeles/monstres"))
	var sortie := "res://modeles/monstres/dreadmaw.scn"
	var err := ResourceSaver.save(paquet, sortie, ResourceSaver.FLAG_COMPRESS)
	print("monstre : %d triangles, %d animations, %d Ko%s" % [(arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3,
			lib.get_animation_list().size(), FileAccess.get_file_as_bytes(sortie).size() / 1024, "" if err == OK else " ERREUR %d" % err])
	if _apercu != "":
		var s: Node = (load(sortie) as PackedScene).instantiate()
		_ecrire_poses(s, "monstre", [["Repos", 0.0], ["Marche", 0.25], ["Course", 0.5], ["Griffe", 0.42], ["Fracas", 0.45],
				["Double_griffe", 0.3],["Bond", 0.45], ["Rugissement", 0.5], ["Mort", 1.0]])
		_ecrire_os(s, "monstre_os")
		s.free()
	racine.free()


## Couleur de l'os principal de chaque sommet (pour vérifier les poids).
func _ecrire_os(scene: Node, nom: String) -> void:
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	var a := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var points := PackedFloat32Array()
	var couleurs := [Color.WHITE, Color.GRAY, Color.YELLOW, Color.ORANGE, Color.RED, Color.CYAN, Color.DODGER_BLUE, Color.BLUE,
			Color.NAVY_BLUE, Color.PINK, Color.HOT_PINK, Color.MAGENTA, Color.PURPLE, Color.GREEN_YELLOW, Color.GREEN,
			Color.DARK_GREEN, Color.TAN, Color.SADDLE_BROWN, Color.MAROON]
	for i in v.size():
		var c: Color = couleurs[bo[i * 4] % couleurs.size()]
		points.append_array(PackedFloat32Array([v[i].x, v[i].y, v[i].z, c.r, c.g, c.b]))
	var f := FileAccess.open(_apercu.path_join("%s_repos.bin" % nom), FileAccess.WRITE)
	f.store_32(points.size() / 6)
	f.store_buffer(points.to_byte_array())
	f.close()


## Animations du monstre. Les os ont une rotation de repos nulle : une clé = angles (x, y, z) en radians
## dans le repère du modèle (x = vers sa gauche, y = haut, z = devant). x > 0 penche vers l'arrière ce qui
## pend vers le bas... (rotation autour de l'axe des x : un membre vers le bas part vers l'arrière).
## Les clés « .D » sont reprises en miroir pour « .G » quand l'animation est symétrique (« sym »).
func _anims_monstre(sq: Skeleton3D, chemin: String) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	# Pose de garde du monstre : un peu plus ramassé, bras écartés, griffes en avant.
	var garde := {"Dos": _a(0.12), "Poitrine": _a(0.08), "Cou": _a(-0.1), "Tete": _a(-0.05),
			"Bras.D": _a(-0.25, 0, -0.15), "AvantBras.D": _a(-0.35), "Bras.G": _a(-0.25, 0, 0.15), "AvantBras.G": _a(-0.35),
			"Cuisse.D": _a(-0.15), "Tibia.D": _a(0.3), "Pied.D": _a(-0.15),
			"Cuisse.G": _a(-0.15), "Tibia.G": _a(0.3), "Pied.G": _a(-0.15)}
	var defs := {
		"Repos": {"duree": 2.4, "boucle": true, "cles": [
			[0.0, garde, 0.0], [1.2, _plus(garde, {"Dos": _a(0.18), "Poitrine": _a(0.12), "Tete": _a(-0.12, 0.15),
				"Bras.D": _a(-0.3, 0, -0.2), "Bras.G": _a(-0.3, 0, 0.2)}), -0.02], [2.4, garde, 0.0]]},
		"Marche": {"duree": 1.1, "boucle": true, "cles": [
			[0.0, _plus(garde, {"Cuisse.D": _a(-0.55), "Tibia.D": _a(0.2), "Cuisse.G": _a(0.3), "Tibia.G": _a(0.55),
				"Bras.D": _a(0.2, 0, -0.15), "Bras.G": _a(-0.55, 0, 0.15), "Dos": _a(0.15, 0.1)}), 0.0],
			[0.275, _plus(garde, {"Cuisse.D": _a(-0.1), "Tibia.D": _a(0.25), "Cuisse.G": _a(-0.2), "Tibia.G": _a(0.9)}), 0.06],
			[0.55, _plus(garde, {"Cuisse.D": _a(0.3), "Tibia.D": _a(0.55), "Cuisse.G": _a(-0.55), "Tibia.G": _a(0.2),
				"Bras.D": _a(-0.55, 0, -0.15), "Bras.G": _a(0.2, 0, 0.15), "Dos": _a(0.15, -0.1)}), 0.0],
			[0.825, _plus(garde, {"Cuisse.D": _a(-0.2), "Tibia.D": _a(0.9), "Cuisse.G": _a(-0.1), "Tibia.G": _a(0.25)}), 0.06],
			[1.1, _plus(garde, {"Cuisse.D": _a(-0.55), "Tibia.D": _a(0.2), "Cuisse.G": _a(0.3), "Tibia.G": _a(0.55),
				"Bras.D": _a(0.2, 0, -0.15), "Bras.G": _a(-0.55, 0, 0.15), "Dos": _a(0.15, 0.1)}), 0.0]]},
		"Course": {"duree": 0.62, "boucle": true, "cles": [
			[0.0, _plus(garde, {"Dos": _a(0.45), "Poitrine": _a(0.2), "Cou": _a(-0.45), "Cuisse.D": _a(-0.9), "Tibia.D": _a(0.3),
				"Cuisse.G": _a(0.5), "Tibia.G": _a(0.9), "Bras.D": _a(0.5), "Bras.G": _a(-1.0)}), -0.05],
			[0.155, _plus(garde, {"Dos": _a(0.5), "Cou": _a(-0.45), "Cuisse.D": _a(-0.3), "Tibia.D": _a(0.6),
				"Cuisse.G": _a(-0.2), "Tibia.G": _a(1.3)}), 0.1],
			[0.31, _plus(garde, {"Dos": _a(0.45), "Poitrine": _a(0.2), "Cou": _a(-0.45), "Cuisse.D": _a(0.5), "Tibia.D": _a(0.9),
				"Cuisse.G": _a(-0.9), "Tibia.G": _a(0.3), "Bras.D": _a(-1.0), "Bras.G": _a(0.5)}), -0.05],
			[0.465, _plus(garde, {"Dos": _a(0.5), "Cou": _a(-0.45), "Cuisse.D": _a(-0.2), "Tibia.D": _a(1.3),
				"Cuisse.G": _a(-0.3), "Tibia.G": _a(0.6)}), 0.1],
			[0.62, _plus(garde, {"Dos": _a(0.45), "Poitrine": _a(0.2), "Cou": _a(-0.45), "Cuisse.D": _a(-0.9), "Tibia.D": _a(0.3),
				"Cuisse.G": _a(0.5), "Tibia.G": _a(0.9), "Bras.D": _a(0.5), "Bras.G": _a(-1.0)}), -0.05]]},
		# Griffe (bras droit) : armé en arrière et en haut (0,45 s : signal pour parer), frappe en travers.
		"Griffe": {"duree": 1.15, "cles": [
			[0.0, garde, 0.0],
			[0.42, _plus(garde, {"Dos": _a(0.0, 0.35), "Poitrine": _a(-0.1, 0.25), "Bras.D": _a(0.6, 0.3, -1.2), "AvantBras.D": _a(-0.9, 0, -0.3),
				"Tete": _a(-0.2, -0.2)}), -0.03],
			[0.56, _plus(garde, {"Dos": _a(0.3, -0.45), "Poitrine": _a(0.2, -0.4), "Bras.D": _a(-1.2, -0.6, -0.2), "AvantBras.D": _a(-0.2),
				"Cuisse.D": _a(-0.5), "Tibia.D": _a(0.5)}), 0.06],
			[0.75, _plus(garde, {"Dos": _a(0.3, -0.35), "Bras.D": _a(-0.9, -0.8, 0.3), "AvantBras.D": _a(-0.3)}), 0.04],
			[1.15, garde, 0.0]]},
		# Double griffe : gauche puis droite.
		"Double_griffe": {"duree": 1.6, "cles": [
			[0.0, garde, 0.0],
			[0.38, _plus(garde, {"Dos": _a(0.0, -0.3), "Bras.G": _a(0.6, -0.3, 1.2), "AvantBras.G": _a(-0.9, 0, 0.3)}), -0.02],
			[0.5, _plus(garde, {"Dos": _a(0.3, 0.4), "Bras.G": _a(-1.2, 0.6, 0.2), "AvantBras.G": _a(-0.2),
				"Bras.D": _a(0.5, 0.3, -1.1), "AvantBras.D": _a(-0.9, 0, -0.3)}), 0.05],
			[0.85, _plus(garde, {"Dos": _a(0.0, 0.3), "Bras.D": _a(0.7, 0.3, -1.25), "AvantBras.D": _a(-0.9, 0, -0.3),
				"Bras.G": _a(-0.6, 0.5, 0.3)}), -0.02],
			[0.98, _plus(garde, {"Dos": _a(0.3, -0.45), "Bras.D": _a(-1.2, -0.6, -0.2), "AvantBras.D": _a(-0.2)}), 0.06],
			[1.6, garde, 0.0]]},
		# Fracas : les deux bras au-dessus de la tête (long signal), puis abattus au sol devant lui.
		"Fracas": {"duree": 1.9, "cles": [
			[0.0, garde, 0.0],
			[0.85, _plus(garde, {"Dos": _a(-0.35), "Poitrine": _a(-0.3), "Cou": _a(0.2), "Tete": _a(0.3),
				"Bras.D": _a(-2.7, 0, -0.2), "AvantBras.D": _a(-0.6), "Bras.G": _a(-2.7, 0, 0.2), "AvantBras.G": _a(-0.6),
				"Cuisse.D": _a(-0.05), "Cuisse.G": _a(-0.05)}), -0.08],
			[1.0, _plus(garde, {"Dos": _a(0.75), "Poitrine": _a(0.35), "Cou": _a(-0.4), "Bras.D": _a(-1.0, 0, 0.05),
				"AvantBras.D": _a(-0.3), "Bras.G": _a(-1.0, 0, -0.05), "AvantBras.G": _a(-0.3),
				"Cuisse.D": _a(-0.6), "Tibia.D": _a(0.9), "Cuisse.G": _a(-0.6), "Tibia.G": _a(0.9)}), 0.25],
			[1.4, _plus(garde, {"Dos": _a(0.65), "Poitrine": _a(0.3), "Bras.D": _a(-0.95), "Bras.G": _a(-0.95),
				"Cuisse.D": _a(-0.5), "Tibia.D": _a(0.8), "Cuisse.G": _a(-0.5), "Tibia.G": _a(0.8)}), 0.2],
			[1.9, garde, 0.0]]},
		# Bond : il se ramasse, puis se détend vers l'avant gueule ouverte (le jeu le fait sauter).
		"Bond": {"duree": 1.35, "cles": [
			[0.0, garde, 0.0],
			[0.45, _plus(garde, {"Dos": _a(0.6), "Poitrine": _a(0.3), "Cou": _a(-0.5), "Bras.D": _a(0.6, 0, -0.3), "Bras.G": _a(0.6, 0, 0.3),
				"Cuisse.D": _a(-1.0), "Tibia.D": _a(1.4), "Pied.D": _a(-0.4), "Cuisse.G": _a(-1.0), "Tibia.G": _a(1.4), "Pied.G": _a(-0.4)}), 0.3],
			[0.7, _plus(garde, {"Dos": _a(0.2), "Cou": _a(-0.2), "Tete": _a(0.35), "Bras.D": _a(-1.6, 0, -0.4), "AvantBras.D": _a(-0.3),
				"Bras.G": _a(-1.6, 0, 0.4), "AvantBras.G": _a(-0.3), "Cuisse.D": _a(0.5), "Tibia.D": _a(0.2),
				"Cuisse.G": _a(0.5), "Tibia.G": _a(0.2)}), -0.05],
			[0.95, _plus(garde, {"Dos": _a(0.5), "Bras.D": _a(-0.9), "Bras.G": _a(-0.9), "Cuisse.D": _a(-0.6), "Tibia.D": _a(0.9),
				"Cuisse.G": _a(-0.6), "Tibia.G": _a(0.9)}), 0.15],
			[1.35, garde, 0.0]]},
		# Rugissement : tête levée, bras ouverts.
		"Rugissement": {"duree": 1.6, "cles": [
			[0.0, garde, 0.0],
			[0.35, _plus(garde, {"Dos": _a(0.3), "Cou": _a(0.2), "Tete": _a(0.1)}), 0.05],
			[0.6, _plus(garde, {"Dos": _a(-0.35), "Poitrine": _a(-0.3), "Cou": _a(0.45), "Tete": _a(0.5),
				"Bras.D": _a(-0.6, 0, -0.9), "AvantBras.D": _a(-0.5), "Bras.G": _a(-0.6, 0, 0.9), "AvantBras.G": _a(-0.5)}), -0.05],
			[1.2, _plus(garde, {"Dos": _a(-0.3), "Poitrine": _a(-0.25), "Cou": _a(0.4), "Tete": _a(0.45, 0.15),
				"Bras.D": _a(-0.55, 0, -0.95), "Bras.G": _a(-0.55, 0, 0.95)}), -0.05],
			[1.6, garde, 0.0]]},
		"Touche": {"duree": 0.4, "cles": [
			[0.0, garde, 0.0], [0.1, _plus(garde, {"Dos": _a(-0.3, 0.15), "Poitrine": _a(-0.2), "Cou": _a(0.25), "Tete": _a(0.2)}), -0.02],
			[0.4, garde, 0.0]]},
		"Etourdi": {"duree": 1.4, "cles": [
			[0.0, garde, 0.0], [0.2, _plus(garde, {"Dos": _a(-0.35, 0.2), "Cou": _a(0.3), "Bras.D": _a(0.1, 0, -0.4), "Bras.G": _a(0.1, 0, 0.4)}), 0.02],
			[0.55, _plus(garde, {"Dos": _a(0.4, -0.25), "Cou": _a(-0.3, 0.3), "Bras.D": _a(0.3), "Bras.G": _a(0.3)}), 0.12],
			[0.9, _plus(garde, {"Dos": _a(0.3, 0.25), "Cou": _a(-0.2, -0.3)}), 0.1], [1.4, garde, 0.0]]},
		"Mort": {"duree": 1.7, "cles": [
			[0.0, garde, 0.0],
			[0.3, _plus(garde, {"Dos": _a(-0.4), "Cou": _a(0.5), "Tete": _a(0.4), "Bras.D": _a(-0.5, 0, -0.8), "Bras.G": _a(-0.5, 0, 0.8)}), -0.03],
			[0.9, _plus(garde, {"Dos": _a(0.7, 0.2), "Poitrine": _a(0.3), "Cou": _a(-0.3), "Bras.D": _a(-0.4), "Bras.G": _a(-0.6),
				"Cuisse.D": _a(-1.2), "Tibia.D": _a(2.0), "Cuisse.G": _a(-1.1), "Tibia.G": _a(1.9)}), 0.4],
			[1.7, _plus(garde, {"Dos": _a(1.1, 0.2), "Poitrine": _a(0.4), "Cou": _a(-0.2, 0.4), "Tete": _a(0.3),
				"Bras.D": _a(-1.3, 0, -0.4), "Bras.G": _a(-1.4, 0, 0.5), "Cuisse.D": _a(-1.4), "Tibia.D": _a(2.2),
				"Cuisse.G": _a(-1.3), "Tibia.G": _a(2.1)}), 0.45]]},
	}
	var bassin_repos := sq.get_bone_rest(sq.find_bone("Bassin")).origin
	for nom: String in defs:
		var d: Dictionary = defs[nom]
		var anim := Animation.new()
		anim.length = d["duree"]
		anim.loop_mode = Animation.LOOP_LINEAR if d.get("boucle", false) else Animation.LOOP_NONE
		var pistes := {}
		for b in sq.get_bone_count():
			var p := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(p, chemin + ":" + sq.get_bone_name(b))
			anim.track_set_interpolation_type(p, Animation.INTERPOLATION_CUBIC)
			pistes[b] = p
		var pb := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(pb, chemin + ":Bassin")
		anim.track_set_interpolation_type(pb, Animation.INTERPOLATION_CUBIC)
		for cle: Array in d["cles"]:
			var angles: Dictionary = cle[1]
			for b in sq.get_bone_count():
				var e: Vector3 = angles.get(sq.get_bone_name(b), Vector3.ZERO)
				anim.rotation_track_insert_key(pistes[b], cle[0], Basis.from_euler(e).get_rotation_quaternion())
			anim.position_track_insert_key(pb, cle[0], bassin_repos - Vector3(0, cle[2], 0))
		lib.add_animation(nom, anim)
	return lib


func _a(x: float, y := 0.0, z := 0.0) -> Vector3:
	return Vector3(x, y, z)


## Pose + compléments (les os du complément remplacent ceux de la pose).
func _plus(base: Dictionary, complement: Dictionary) -> Dictionary:
	var r := base.duplicate()
	for k in complement:
		r[k] = complement[k]
	return r


# ---------------------------------------------------------------- dirigeable

## Dirigeable : 36 m de long, l'avant (pointe, -X dans le modèle) vers -Z, le pont principal à y = 0.
func _dirigeable() -> void:
	var debut := Time.get_ticks_msec()
	var src := _lire_statique(SOURCE + DIRIGEABLE_SOURCE)
	var avant: int = (src["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var a := _alleger(src["arrays"], 40000)
	_reduire_textures(src["materiau"], 1024)
	var s := 36.0 / 1.9
	# (x, y, z) -> (-z, y, x) : la pointe (-X) part vers -Z.
	_poser(a, Vector3(0, PONT_DIRIGEABLE, 0), s, Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://modeles/dirigeable"))
	_sauver_maillage(a, src["materiau"], "res://modeles/dirigeable/dirigeable.res", false)
	print("dirigeable : %d triangles au départ (%d s)" % [avant, (Time.get_ticks_msec() - debut) / 1000])
	if _apercu != "":
		var points := PackedFloat32Array()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c := _couleurs(a, src["materiau"])
		for i in v.size():
			points.append_array(PackedFloat32Array([v[i].x, v[i].y, v[i].z, c[i].r, c[i].g, c[i].b]))
		var f := FileAccess.open(_apercu.path_join("dirigeable_repos.bin"), FileAccess.WRITE)
		f.store_32(points.size() / 6)
		f.store_buffer(points.to_byte_array())
		f.close()

const PONT_DIRIGEABLE := -0.30
