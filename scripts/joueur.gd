class_name Joueur
extends CharacterBody3D
## Le personnage contrôlé par le joueur, avec ses deux caméras :
## - troisième personne : caméra derrière le personnage, sur un « bras » qui se raccourcit contre les obstacles ;
## - première personne : caméra à hauteur des yeux, le corps est masqué.
##
## Le corps est le modèle 3D du personnage (Yuston, squelette Mixamo), animé selon la vitesse :
## attente, marche, course et saut.

signal vue_changee(premiere_personne: bool)

const MODELE := "res://modeles/yuston.glb"
const VITESSE_MARCHE := 2.2
const VITESSE_COURSE := 7.5
const ACCELERATION := 18.0
const FORCE_SAUT := 5.0
const DISTANCE_CAMERA := 4.5
const HAUTEUR_YEUX := 1.7

# Vitesse « naturelle » des cycles : on règle la cadence de l'animation sur la vitesse réelle.
# La course était trop nerveuse : la foulée du clip couvre plus de terrain que mesuré au départ,
# d'où une référence plus haute (à pleine course, le clip joue à ~1,1×).
const VITESSE_CLIP_MARCHE := 1.7
const VITESSE_CLIP_COURSE := 6.8
# Repères dans le clip de saut (secondes) : fin de l'accroupissement, pose en l'air.
const SAUT_DECOLLAGE := 0.40
const SAUT_POSE_AIR := 1.02
const ATTENTES := ["Short_Breathe_and_Look_Around", "Long_Breathe_and_Look_Around"]
const DECALAGE_EPAULE := 0.4   # caméra légèrement sur le côté, comme sur l'image de référence
const CALQUE_CORPS := 2   # calque de rendu du corps, masqué en première personne

# Recentrage automatique de la caméra (3e personne) : quand on avance un moment dans une direction
# différente de celle de la caméra, elle revient doucement se placer derrière le personnage.
const DELAI_RECENTRAGE := 1.2         # secondes de marche avant que la caméra commence à suivre
const PAUSE_APRES_REGARD := 2.0       # la caméra ne bouge pas seule juste après qu'on l'a tournée
const VITESSE_RECENTRAGE := 1.6       # plus c'est grand, plus elle rattrape vite
const ANGLE_MAX_RECENTRAGE := deg_to_rad(140.0)   # pas de demi-tour automatique quand on revient vers la caméra
const TANGAGE_REPOS := -0.3

## Direction donnée par le joystick tactile (x = droite, y = vers l'arrière), longueur de 0 à 1.
var direction_joystick := Vector2.ZERO
var premiere_personne := false
## Faux pendant la carte et le mode photo : le personnage ne répond plus aux commandes.
var controle_actif := true
## Nom de la pose en cours (mode photo), "" sinon.
var pose := ""

var _squelette: Skeleton3D
var _pose_depart := {}      # os -> rotation au début de la transition
var _pose_cible := {}       # os -> rotation visée
var _pose_t := 1.0
var _hanches_depart := Vector3.ZERO
var _hanches_cible := Vector3.ZERO

var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _modele: Node3D
var _pivot_lacet: Node3D      # rotation gauche/droite de la caméra
var _pivot_tangage: Node3D    # rotation haut/bas de la caméra
var _bras: SpringArm3D
var camera: Camera3D
var _anim: AnimationPlayer
var _temps_en_l_air := 0.0
var _saute := false

# Recentrage de la caméra. Les commandes restent « figées » dans le repère où on a commencé à marcher :
# sinon, en tournant, la caméra changerait elle-même la direction de marche et on tournerait en rond.
var _lacet_commandes := 0.0     # orientation de référence des commandes (rad)
var _sans_entree := 1.0         # depuis combien de temps aucune direction n'est demandée
var _temps_marche := 0.0        # depuis combien de temps on marche
var _depuis_regard := 10.0      # depuis combien de temps le joueur n'a pas tourné la caméra lui-même


func _ready() -> void:
	add_to_group("joueur")   # les figurants (habitants, animaux) le retrouvent ainsi
	_construire_corps()
	_construire_camera()


func _physics_process(delta: float) -> void:
	# Direction voulue : clavier ou joystick, selon le plus fort des deux.
	var entree := Input.get_vector("gauche", "droite", "avancer", "reculer")
	if direction_joystick.length() > entree.length():
		entree = direction_joystick
	if not controle_actif:
		entree = Vector2.ZERO

	# Déplacement relatif à la caméra : « avancer » = vers où l'on regarde au moment où l'on part.
	# Tant qu'on garde le doigt (ou la touche), le repère des commandes reste le même, même si la caméra
	# se recentre ; il se recale sur la caméra dès qu'on relâche, ou qu'on tourne la caméra soi-même.
	_depuis_regard += delta
	if entree.length() < 0.1:
		_sans_entree += delta
	else:
		_sans_entree = 0.0
	if _sans_entree > 0.15 or premiere_personne:
		_lacet_commandes = _pivot_lacet.rotation.y
	var direction := Basis(Vector3.UP, _lacet_commandes) * Vector3(entree.x, 0.0, entree.y)
	direction.y = 0.0
	direction = direction.normalized() * minf(entree.length(), 1.0)

	var vitesse_max := VITESSE_COURSE if Input.is_action_pressed("courir") else VITESSE_MARCHE
	if direction_joystick.length() > 0.85:
		vitesse_max = VITESSE_COURSE   # joystick poussé à fond = course
	var cible := direction * vitesse_max
	velocity.x = move_toward(velocity.x, cible.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, cible.z, ACCELERATION * delta)

	if is_on_floor():
		if controle_actif and Input.is_action_just_pressed("sauter"):
			velocity.y = FORCE_SAUT
			_saute = true
			_anim.play("Regular_Jump", 0.1)
			_anim.seek(SAUT_DECOLLAGE, true)
			_anim.speed_scale = 1.0
	else:
		velocity.y -= _gravite * delta

	move_and_slide()
	if pose == "":
		_animer(delta)
	else:
		_animer_pose(delta)

	# Le corps se tourne vers la direction de marche (ou suit le regard en première personne).
	if premiere_personne:
		_modele.rotation.y = _pivot_lacet.rotation.y
	elif direction.length() > 0.1:
		var angle := atan2(-direction.x, -direction.z)
		_modele.rotation.y = lerp_angle(_modele.rotation.y, angle, 10.0 * delta)

	_recentrer_camera(delta, direction)

	# En pleine course, la caméra s'ouvre un peu : sensation de vitesse.
	var vitesse := Vector2(velocity.x, velocity.z).length()
	var fov_cible := 70.0 + clampf((vitesse - VITESSE_MARCHE) / (VITESSE_COURSE - VITESSE_MARCHE), 0.0, 1.0) * 8.0
	camera.fov = lerpf(camera.fov, fov_cible, 4.0 * delta)

	if controle_actif and Input.is_action_just_pressed("changer_vue"):
		basculer_vue()


## Direction vers laquelle regarde le personnage (horizontale).
func regard() -> Vector3:
	return Vector3(-sin(_modele.rotation.y), 0.0, -cos(_modele.rotation.y))


func orientation_corps() -> float:
	return _modele.rotation.y


## Animation en cours, pour l'envoyer aux autres joueurs : [nom, position dans le clip, cadence].
func etat_animation() -> Array:
	if _anim.current_animation == "":
		return [&"", 0.0, 1.0]
	return [StringName(_anim.current_animation), _anim.current_animation_position, _anim.speed_scale]


func tourner_corps(angle: float) -> void:
	_modele.rotation.y = angle


## Transformation (repère du monde) d'un os du squelette, par ex. « mixamorig_Head ».
func os_global(nom: String) -> Transform3D:
	var i := _squelette.find_bone(nom)
	if i < 0:
		return global_transform
	return _squelette.global_transform * _squelette.get_bone_global_pose(i)


func repere_squelette() -> Transform3D:
	return _squelette.global_transform


## Tourne la caméra (glisser du doigt ou de la souris, en pixels).
func tourner_camera(deplacement: Vector2, sensibilite := 0.005) -> void:
	_pivot_lacet.rotate_y(-deplacement.x * sensibilite)
	var limite_haut := 1.3 if premiere_personne else 0.9
	_pivot_tangage.rotation.x = clampf(_pivot_tangage.rotation.x - deplacement.y * sensibilite, -1.3, limite_haut)
	# Le joueur reprend la main : les commandes suivent sa caméra, et le recentrage attend un peu.
	_lacet_commandes = _pivot_lacet.rotation.y
	_depuis_regard = 0.0
	_temps_marche = 0.0


## Après un moment de marche dans une autre direction que la caméra, celle-ci revient doucement
## derrière le personnage (et retrouve sa hauteur de repos). Seulement en 3e personne.
func _recentrer_camera(delta: float, direction: Vector3) -> void:
	var vitesse := Vector2(velocity.x, velocity.z).length()
	if premiere_personne or not controle_actif or direction.length() < 0.3 or vitesse < 1.0:
		_temps_marche = 0.0
		return
	_temps_marche += delta
	if _temps_marche < DELAI_RECENTRAGE or _depuis_regard < PAUSE_APRES_REGARD:
		return
	var cible := atan2(-direction.x, -direction.z)
	var ecart := absf(angle_difference(_pivot_lacet.rotation.y, cible))
	if ecart > ANGLE_MAX_RECENTRAGE:
		return
	# Démarrage progressif (sur une seconde), puis rattrapage proportionnel à l'écart.
	var montee := clampf((_temps_marche - DELAI_RECENTRAGE) / 1.0, 0.0, 1.0)
	var k := 1.0 - exp(-VITESSE_RECENTRAGE * montee * delta)
	_pivot_lacet.rotation.y = lerp_angle(_pivot_lacet.rotation.y, cible, k)
	_pivot_tangage.rotation.x = lerpf(_pivot_tangage.rotation.x, TANGAGE_REPOS, k * 0.5)


func basculer_vue() -> void:
	premiere_personne = not premiere_personne
	var animation := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_property(_bras, "spring_length", 0.0 if premiere_personne else DISTANCE_CAMERA, 0.35)
	animation.parallel().tween_property(_bras, "position:x", 0.0 if premiere_personne else DECALAGE_EPAULE, 0.35)
	if premiere_personne:
		_pivot_tangage.rotation.x = 0.0
		camera.cull_mask &= ~(1 << (CALQUE_CORPS - 1))   # masque son propre corps
	else:
		_pivot_tangage.rotation.x = -0.3
		camera.cull_mask |= 1 << (CALQUE_CORPS - 1)
	vue_changee.emit(premiere_personne)


func _construire_corps() -> void:
	var forme := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	forme.shape = capsule
	forme.position.y = 0.9
	add_child(forme)

	_modele = Node3D.new()
	_modele.name = "Modele"
	add_child(_modele)

	var personnage: Node3D = load(MODELE).instantiate()
	personnage.rotation.y = PI   # les modèles Mixamo regardent vers +Z, le joueur avance vers -Z
	_modele.add_child(personnage)
	for maillage in personnage.find_children("*", "MeshInstance3D", true, false):
		(maillage as MeshInstance3D).layers = 1 << (CALQUE_CORPS - 1)   # masqué en première personne

	_anim = personnage.find_children("*", "AnimationPlayer", true, false)[0]
	_squelette = personnage.find_children("*", "Skeleton3D", true, false)[0]
	for nom in ["Walking", "Running"]:
		_anim.get_animation(nom).loop_mode = Animation.LOOP_LINEAR
	for nom in ATTENTES:
		_anim.get_animation(nom).loop_mode = Animation.LOOP_NONE
	_anim.animation_finished.connect(_sur_animation_finie)
	_aplatir_saut(_anim.get_animation("Regular_Jump"))
	_anim.play(ATTENTES[0])


## Le clip de saut fait lui-même monter les hanches ; c'est la physique qui doit soulever le personnage.
## On garde l'accroupissement (hanches plus basses) mais on supprime la montée.
func _aplatir_saut(saut: Animation) -> void:
	for piste in saut.get_track_count():
		if saut.track_get_type(piste) != Animation.TYPE_POSITION_3D:
			continue
		if not String(saut.track_get_path(piste)).ends_with("Hips"):
			continue
		var depart: Vector3 = saut.track_get_key_value(piste, 0)
		# Axe vertical = celui qui monte le plus pendant le clip.
		var ecart := Vector3.ZERO
		for k in saut.track_get_key_count(piste):
			var v: Vector3 = saut.track_get_key_value(piste, k) - depart
			ecart = Vector3(maxf(ecart.x, absf(v.x)), maxf(ecart.y, absf(v.y)), maxf(ecart.z, absf(v.z)))
		var axe := ecart.max_axis_index()
		for k in saut.track_get_key_count(piste):
			var v: Vector3 = saut.track_get_key_value(piste, k)
			v[axe] = minf(v[axe], depart[axe]) if depart[axe] >= 0.0 else maxf(v[axe], depart[axe])
			saut.track_set_key_value(piste, k, v)


func _animer(delta: float) -> void:
	var vitesse := Vector2(velocity.x, velocity.z).length()

	if not is_on_floor():
		_temps_en_l_air += delta
		# Saut, ou chute de plus d'un quart de seconde : pose en l'air, figée au sommet.
		if _saute or _temps_en_l_air > 0.25:
			if _anim.current_animation != "Regular_Jump":
				_anim.play("Regular_Jump", 0.2)
				_anim.seek(SAUT_POSE_AIR - 0.15, true)
				_anim.speed_scale = 1.0
			if _anim.current_animation_position >= SAUT_POSE_AIR:
				_anim.seek(SAUT_POSE_AIR, true)
				_anim.speed_scale = 0.0
		return

	_temps_en_l_air = 0.0
	_saute = false
	if vitesse < 0.2:
		if not _anim.current_animation in ATTENTES:
			_anim.play(ATTENTES[0], 0.3)
		_anim.speed_scale = 1.0
	else:
		# Marche ou course selon la vitesse, avec une cadence calée sur la vitesse réelle.
		var seuil := (VITESSE_MARCHE + VITESSE_COURSE) * 0.5
		var clip := "Running" if vitesse > seuil else "Walking"
		var reference := VITESSE_CLIP_COURSE if clip == "Running" else VITESSE_CLIP_MARCHE
		if _anim.current_animation != clip:
			_anim.play(clip, 0.25)
		_anim.speed_scale = clampf(vitesse / reference, 0.7, 1.25)


# ---------------------------------------------------------------- poses (mode photo)

## Chaque pose donne, pour quelques os, la direction voulue de l'os vers son enfant, dans le repère
## du squelette (x = gauche du personnage, y = haut, z = devant). Ainsi les poses ne dépendent pas
## de l'orientation interne des os : elles marchent avec n'importe quel personnage au squelette Mixamo.
## "hanches" = de combien les hanches descendent (assis) ; "chat" = où se met le chat.
const POSES := {
	"Coucou": {"os": {"RightArm": Vector3(-0.5, 0.82, 0.25), "RightForeArm": Vector3(-0.1, 1, 0.2),
			"RightHand": Vector3(-0.05, 1, 0.25), "LeftArm": Vector3(0.22, -1, 0.05),
			"LeftForeArm": Vector3(0.12, -1, 0.25), "Neck": Vector3(0.1, 1, 0.12)}},
	"Victoire": {"os": {"Spine1": Vector3(0, 1, -0.1), "LeftArm": Vector3(0.55, 0.83, 0.1),
			"LeftForeArm": Vector3(0.35, 1, 0.05), "RightArm": Vector3(-0.55, 0.83, 0.1),
			"RightForeArm": Vector3(-0.35, 1, 0.05), "Neck": Vector3(0, 1, -0.15)}},
	"Cœur": {"os": {"LeftArm": Vector3(0.7, 0.62, 0.2), "LeftForeArm": Vector3(-0.55, 0.82, 0.2),
			"RightArm": Vector3(-0.7, 0.62, 0.2), "RightForeArm": Vector3(0.55, 0.82, 0.2),
			"Neck": Vector3(0.15, 1, 0.05)}},
	"Pensif": {"os": {"RightArm": Vector3(-0.15, -0.85, 0.5), "RightForeArm": Vector3(0.35, 0.9, 0.35),
			"LeftArm": Vector3(0.15, -0.9, 0.4), "LeftForeArm": Vector3(-0.85, 0.05, 0.5),
			"Neck": Vector3(-0.12, 1, 0.2)}},
	"Fier": {"os": {"Spine1": Vector3(0, 1, -0.06), "LeftArm": Vector3(0.8, -0.55, -0.15),
			"LeftForeArm": Vector3(-0.6, -0.5, 0.35), "RightArm": Vector3(-0.8, -0.55, -0.15),
			"RightForeArm": Vector3(0.6, -0.5, 0.35), "Neck": Vector3(0, 1, -0.12)}},
	"Révérence": {"os": {"Spine": Vector3(0, 1, 0.4), "Spine1": Vector3(0, 1, 0.55), "Spine2": Vector3(0, 1, 0.45),
			"Neck": Vector3(0, 1, 0.7), "RightArm": Vector3(0.05, -0.6, 0.8), "RightForeArm": Vector3(0.95, 0.1, 0.3),
			"LeftArm": Vector3(0.45, -0.6, -0.65), "LeftForeArm": Vector3(0.35, -0.45, -0.8)}},
	"Assis": {"hanches": 0.74, "os": {"Spine": Vector3(0, 1, 0.08),
			"LeftUpLeg": Vector3(0.42, -0.05, 0.9), "LeftLeg": Vector3(-0.9, -0.05, 0.4),
			"RightUpLeg": Vector3(-0.42, -0.05, 0.9), "RightLeg": Vector3(0.9, -0.05, 0.4),
			"LeftArm": Vector3(0.2, -0.95, 0.3), "LeftForeArm": Vector3(0.15, -0.55, 0.85),
			"RightArm": Vector3(-0.2, -0.95, 0.3), "RightForeArm": Vector3(-0.15, -0.55, 0.85)}},
	# Avec le chat.
	"Câlin": {"chat": "bras", "os": {"LeftArm": Vector3(0.3, -0.75, 0.6), "LeftForeArm": Vector3(-0.8, 0.3, 0.5),
			"RightArm": Vector3(-0.3, -0.75, 0.6), "RightForeArm": Vector3(0.8, 0.3, 0.5),
			"Neck": Vector3(0, 1, 0.25)}},
	"Sur l'épaule": {"chat": "epaule", "os": {"LeftArm": Vector3(0.45, -0.55, 0.7),
			"LeftForeArm": Vector3(-0.2, 0.95, 0.15), "RightArm": Vector3(-0.22, -1, 0.05),
			"RightForeArm": Vector3(-0.12, -1, 0.25), "Neck": Vector3(0.2, 1, 0.05)}},
	"Sur la tête": {"chat": "tete", "os": {"LeftArm": Vector3(0.55, 0.75, 0.25),
			"LeftForeArm": Vector3(-0.45, 0.8, 0.0), "RightArm": Vector3(-0.55, 0.75, 0.25),
			"RightForeArm": Vector3(0.45, 0.8, 0.0)}},
	"Sur les genoux": {"chat": "genoux", "hanches": 0.74, "os": {"Spine": Vector3(0, 1, 0.12),
			"LeftUpLeg": Vector3(0.42, -0.05, 0.9), "LeftLeg": Vector3(-0.9, -0.05, 0.4),
			"RightUpLeg": Vector3(-0.42, -0.05, 0.9), "RightLeg": Vector3(0.9, -0.05, 0.4),
			"LeftArm": Vector3(0.25, -0.85, 0.45), "LeftForeArm": Vector3(-0.55, -0.25, 0.8),
			"RightArm": Vector3(-0.25, -0.85, 0.45), "RightForeArm": Vector3(0.55, -0.25, 0.8),
			"Neck": Vector3(0, 1, 0.3)}},
	"Envol": {"chat": "vole", "os": {"LeftArm": Vector3(0.85, 0.3, 0.35), "LeftForeArm": Vector3(0.8, 0.5, 0.3),
			"RightArm": Vector3(-0.85, 0.3, 0.35), "RightForeArm": Vector3(-0.8, 0.5, 0.3),
			"Neck": Vector3(0, 1, -0.35)}},
}
const POSES_SEUL := ["Coucou", "Victoire", "Cœur", "Pensif", "Fier", "Révérence", "Assis"]
const POSES_CHAT := ["Câlin", "Sur l'épaule", "Sur la tête", "Sur les genoux", "Envol"]

## Os -> os enfant qui donne sa direction.
const ENFANT := {"Spine": "Spine1", "Spine1": "Spine2", "Spine2": "Neck", "Neck": "Head",
		"LeftArm": "LeftForeArm", "LeftForeArm": "LeftHand", "LeftHand": "LeftHandMiddle1",
		"RightArm": "RightForeArm", "RightForeArm": "RightHand", "RightHand": "RightHandMiddle1",
		"LeftUpLeg": "LeftLeg", "LeftLeg": "LeftFoot", "RightUpLeg": "RightLeg", "RightLeg": "RightFoot"}
const ORDRE := ["Spine", "Spine1", "Spine2", "Neck", "LeftArm", "LeftForeArm", "LeftHand",
		"RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]
const DUREE_POSE := 0.45


## Prend une pose (nom de POSES), ou revient à l'attente avec "". Le passage est progressif.
func prendre_pose(nom: String) -> void:
	if nom == pose:
		return
	var os_concernes: Array[int] = []
	for court: String in ORDRE:
		os_concernes.append(_squelette.find_bone("mixamorig_" + court))
	var hanches := _squelette.find_bone("mixamorig_Hips")
	# 1) Pose actuelle (point de départ de la transition).
	var depart := {}
	for i in os_concernes:
		depart[i] = _squelette.get_bone_pose_rotation(i)
	var hanches_depart := _squelette.get_bone_pose_position(hanches)
	# 2) Pose de base : début de l'attente, figée.
	_anim.active = true
	_anim.play(ATTENTES[0])
	_anim.speed_scale = 1.0
	_anim.seek(0.4, true)
	_anim.active = false
	var base_hanches := _squelette.get_bone_pose_position(hanches)
	# 3) Pose visée, os par os, des parents vers les enfants.
	var cible := {}
	var donnees: Dictionary = POSES.get(nom, {})
	var directions: Dictionary = donnees.get("os", {})
	for court: String in ORDRE:
		if directions.has(court):
			_orienter_os(court, directions[court])
	for i in os_concernes:
		cible[i] = _squelette.get_bone_pose_rotation(i)
	_hanches_cible = base_hanches - Vector3(0, donnees.get("hanches", 0.0), 0)
	# 4) On repart de la pose actuelle et on glisse vers la cible.
	for i in os_concernes:
		_squelette.set_bone_pose_rotation(i, depart[i])
	_hanches_depart = hanches_depart
	_pose_depart = depart
	_pose_cible = cible
	_pose_t = 0.0
	pose = nom if nom != "" else "__retour"


func quitter_pose() -> void:
	if pose != "":
		prendre_pose("")


func _orienter_os(court: String, direction: Vector3) -> void:
	var i := _squelette.find_bone("mixamorig_" + court)
	var j := _squelette.find_bone("mixamorig_" + String(ENFANT[court]))
	if i < 0 or j < 0:
		return
	var gi := _pose_globale(i)
	var gj := _pose_globale(j)
	var actuelle := (gj.origin - gi.origin).normalized()
	var rot := Quaternion(actuelle, direction.normalized())
	var nouvelle := Basis(rot) * gi.basis.orthonormalized()
	var parent := _squelette.get_bone_parent(i)
	var base_parent := _pose_globale(parent).basis.orthonormalized() if parent >= 0 else Basis()
	_squelette.set_bone_pose_rotation(i, (base_parent.inverse() * nouvelle).get_rotation_quaternion())


## Pose d'un os dans le repère du squelette, recalculée à partir des poses locales (toujours à jour,
## même juste après un changement, contrairement au cache du squelette).
func _pose_globale(i: int) -> Transform3D:
	var t := _squelette.get_bone_pose(i)
	var p := _squelette.get_bone_parent(i)
	while p >= 0:
		t = _squelette.get_bone_pose(p) * t
		p = _squelette.get_bone_parent(p)
	return t


func _animer_pose(delta: float) -> void:
	_pose_t = minf(1.0, _pose_t + delta / DUREE_POSE)
	var k := ease(_pose_t, -2.0)   # départ et arrivée en douceur
	for i: int in _pose_cible:
		_squelette.set_bone_pose_rotation(i, (_pose_depart[i] as Quaternion).slerp(_pose_cible[i], k))
	var hanches := _squelette.find_bone("mixamorig_Hips")
	_squelette.set_bone_pose_position(hanches, _hanches_depart.lerp(_hanches_cible, k))
	if pose == "__retour" and _pose_t >= 1.0:
		pose = ""
		_anim.active = true
		_anim.play(ATTENTES[0], 0.2)


## Les deux attentes s'enchaînent l'une après l'autre.
func _sur_animation_finie(nom: StringName) -> void:
	var i := ATTENTES.find(String(nom))
	if i >= 0:
		var suivante: String = ATTENTES[(i + 1) % ATTENTES.size()]
		_anim.play(suivante, 0.4)


func _construire_camera() -> void:
	_pivot_lacet = Node3D.new()
	_pivot_lacet.position.y = HAUTEUR_YEUX
	add_child(_pivot_lacet)

	_pivot_tangage = Node3D.new()
	_pivot_tangage.rotation.x = -0.3
	_pivot_lacet.add_child(_pivot_tangage)

	_bras = SpringArm3D.new()
	_bras.spring_length = DISTANCE_CAMERA
	_bras.margin = 0.2
	_bras.shape = SphereShape3D.new()
	(_bras.shape as SphereShape3D).radius = 0.25
	_bras.add_excluded_object(get_rid())
	_bras.position.x = DECALAGE_EPAULE
	_pivot_tangage.add_child(_bras)

	camera = Camera3D.new()
	camera.fov = 70.0
	camera.far = 3000.0
	_bras.add_child(camera)
	camera.make_current()
