class_name Figurant
extends Node3D
## Un habitant ou un animal qui vit sa vie : il se promène (le long d'une rue, ou au hasard autour
## d'un point), s'arrête, broute, picore, regarde autour de lui… et réagit au joueur :
##   - les habitants s'arrêtent, se tournent vers lui et lui font signe ;
##   - les animaux calmes (vaches, moutons, chevaux, chiens, chats, poules) s'écartent un peu ;
##   - les animaux sauvages (biches, cerfs, renards) s'enfuient au galop si l'on court vers eux ;
##   - les pigeons s'envolent en sautillant.
## Un chien peut suivre son maître (un autre figurant).
##
## Pas de physique : le figurant suit le sol (hauteur fixe dans la Cité, relief dans les régions)
## et vérifie d'un rayon que rien ne lui barre la route avant de choisir une destination.
## Loin du joueur (plus de 110 m), il est masqué et ne calcule plus rien.

enum Genre { HABITANT, CALME, SAUVAGE, OISEAU }
enum Etat { PAUSE, MARCHE, FUITE, SALUE, SUIT }

const DISTANCE_SOMMEIL := 90.0

## Hauteur du modèle à l'échelle 1 (mesurée par outils/mesurer_figurants.gd) : sert à la mise à l'échelle.
const HAUTEUR_BRUTE := {
	"alpaga": 5.41, "ane": 3.98, "biche": 4.28, "cerf": 5.46, "chat_tigre": 1.87, "cheval_blanc": 4.86, "cheval": 4.86,
	"chien_husky": 3.21, "chien_shiba": 3.10, "mouton": 4.36, "pigeon": 1.80, "poule": 1.24,
	"poussin": 1.04, "renard": 2.72, "vache": 4.59,
	"fermier": 1.86, "herboriste": 2.05, "mage": 3.08, "noble": 1.90, "villageois": 1.83,
	"voyageur_capuche": 1.88, "voyageur_sac": 1.86,
}

var modele := ""
var hauteur := 1.0
var genre := Genre.HABITANT
var vitesse := 1.2
var vitesse_fuite := 5.5
## Aller-retour entre ces points (une rue, un chemin) ; vide = errance dans le cercle (centre, rayon).
var trajet: Array[Vector3] = []
var centre := Vector3.ZERO
var rayon := 8.0
var pauses := Vector2(2.0, 7.0)
var anims := {
	"marche": ["Walk"],
	"repos": ["Idle"],
	"fuite": ["Gallop", "Run"],
	"salut": ["Wave", "Yes"],
}
var joueur: Node3D
var maitre: Node3D             # pour un chien : le figurant qu'il suit
## Hauteur du sol : relief du monde (régions) ou hauteur fixe (Cité, en coordonnées du parent).
var sol_relief := false
var sol_fixe := 0.0
var teinte := Color.WHITE      # vêtements (ou pelage)
var peau := Color.WHITE        # habitants : teinte de la peau
var caches: Array[String] = []  # parties du modèle à masquer (noms de maillages)
## Point vers lequel il se tourne à l'arrêt (groupe qui discute, marchand vers son étal…).
var point_de_regard := Vector3.INF
## Un cheval qu'on peut monter : il ne s'écarte pas quand on s'approche (voir Joueur.monter).
var montable := false

var _corps: Node3D
var _anim: AnimationPlayer
var _noms := {}                # rôle -> liste des vrais noms d'animation trouvés
var _etat := Etat.PAUSE
var _cible := Vector3.ZERO
var _attente := 0.0
var _indice := 0
var _sens := 1
var _veille := 0.0
var _actif := true
var _hasard := RandomNumberGenerator.new()
var _derniere_pos_joueur := Vector3.ZERO
var _vitesse_joueur := 0.0


## Prépare le figurant (peut se faire hors de l'arbre, pendant la construction d'une région).
func preparer() -> bool:
	if _corps:
		return true
	var scene: PackedScene = load(modele) if ResourceLoader.exists(modele) else null
	if scene == null:
		return false
	_hasard.seed = hash(name) ^ hash(position)
	_corps = scene.instantiate()
	var brute: float = HAUTEUR_BRUTE.get(modele.get_file().get_basename(), 0.0)
	if brute > 0.0:
		_corps.scale = Vector3.ONE * (hauteur / brute)
	add_child(_corps)
	var lecteurs := _corps.find_children("*", "AnimationPlayer", true, false)
	if not lecteurs.is_empty():
		_anim = lecteurs[0]
		var liste := _anim.get_animation_list()
		for role in anims:
			_noms[role] = []
			for voulu: String in anims[role]:
				for a in liste:
					var court := String(a).get_slice("|", String(a).get_slice_count("|") - 1)
					if court == voulu and not (_noms[role] as Array).has(a):
						_noms[role].append(a)
		for role in ["marche", "repos", "fuite"]:
			for a in _noms.get(role, []):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		# Après un salut (ou une autre animation jouée une fois), on revient au repos.
		_anim.animation_finished.connect(func(_nom: StringName) -> void:
			if _etat == Etat.SALUE or _etat == Etat.PAUSE:
				_jouer("repos", 0.3))
	for mi: MeshInstance3D in _corps.find_children("*", "MeshInstance3D", true, false):
		if mi.name in caches:
			mi.visible = false     # par ex. l'épée du voyageur : les habitants ne sont pas armés
			continue
		if teinte == Color.WHITE and peau == Color.WHITE:
			continue
		# Les vêtements prennent la teinte, la peau sa propre couleur ; yeux, cheveux, métal et or ne changent pas.
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if not m is BaseMaterial3D:
				continue
			var nom := m.resource_name.to_lower()
			var facteur := teinte
			if nom.contains("skin"):
				facteur = peau
			elif nom.contains("eye") or nom.contains("hair") or nom.contains("metal") or nom.contains("gold"):
				continue
			if facteur == Color.WHITE:
				continue
			var t: BaseMaterial3D = m.duplicate()
			t.albedo_color = t.albedo_color * facteur
			mi.set_surface_override_material(s, t)
	return true


func _ready() -> void:
	if not preparer():
		queue_free()
		return
	if joueur == null:
		joueur = get_tree().get_first_node_in_group("joueur") as Node3D
	if montable:
		add_to_group("montures")
	_hasard.seed = hash(name) ^ hash(position)
	if trajet.size() >= 2:
		_indice = _hasard.randi() % trajet.size()
		position = trajet[_indice]
	elif centre == Vector3.ZERO:
		centre = position
	# Taille mesurée sur place si elle n'est pas connue d'avance.
	if not HAUTEUR_BRUTE.has(modele.get_file().get_basename()):
		var b := boite_visible(_corps)
		if b.size.y > 0.01:
			_corps.scale *= hauteur / (b.size.y / _corps.scale.y)
	position.y = _hauteur_sol(position)
	_corps.rotation.y = _hasard.randf() * TAU
	_pause()
	if _anim:
		_anim.seek(_hasard.randf() * 2.0, true)
	_veille = _hasard.randf() * 0.5


func _physics_process(delta: float) -> void:
	# Toutes les demi-secondes : loin du joueur, on se met en sommeil.
	_veille -= delta
	if _veille <= 0.0:
		_veille = 0.5
		var proche := joueur == null or joueur.global_position.distance_to(global_position) < DISTANCE_SOMMEIL
		if proche != _actif:
			_actif = proche
			visible = proche
			if _anim:
				_anim.active = proche
	if not _actif:
		return
	if joueur:
		var pj := joueur.global_position
		_vitesse_joueur = lerpf(_vitesse_joueur, pj.distance_to(_derniere_pos_joueur) / maxf(delta, 0.001), 0.2)
		_derniere_pos_joueur = pj
		_reagir_au_joueur()

	match _etat:
		Etat.PAUSE, Etat.SALUE:
			_attente -= delta
			if _etat == Etat.SALUE and joueur:
				_tourner_vers(joueur.global_position, delta, 4.0)
			elif point_de_regard.is_finite():
				_tourner_vers_local(point_de_regard, delta, 3.0)
			if _attente <= 0.0:
				if maitre:
					_etat = Etat.SUIT
				else:
					_nouvelle_destination()
		Etat.MARCHE:
			_avancer(delta, vitesse)
		Etat.FUITE:
			_avancer(delta, vitesse_fuite)
		Etat.SUIT:
			_suivre(delta)


# ---------------------------------------------------------------- comportements

func _reagir_au_joueur() -> void:
	var d := joueur.global_position.distance_to(global_position)
	match genre:
		Genre.HABITANT:
			# S'arrête et fait signe quand on vient lui parler (on s'approche et on ralentit).
			if _etat != Etat.SALUE and d < 3.0 and _vitesse_joueur < 3.0:
				_etat = Etat.SALUE
				_attente = 4.0
				if not _jouer("salut", 0.3, false):
					_jouer("repos", 0.3)
			elif _etat == Etat.SALUE and d > 5.0:
				_attente = minf(_attente, 0.5)
		Genre.CALME:
			if montable:
				# Un cheval de selle attend tranquillement qu'on monte ; il tourne la tête vers nous.
				if d < 4.0 and _etat == Etat.MARCHE:
					_pause()
				return
			if d < 1.8 and _etat != Etat.FUITE and maitre == null:
				_s_ecarter(4.0, vitesse * 1.6, "marche")
		Genre.SAUVAGE:
			var alerte := 14.0 if _vitesse_joueur > 4.0 else 7.0
			if d < alerte and _etat != Etat.FUITE:
				_s_ecarter(28.0, vitesse_fuite, "fuite")
		Genre.OISEAU:
			if d < 4.0 and _etat != Etat.FUITE:
				_s_ecarter(7.0, vitesse_fuite, "fuite")


## S'éloigne du joueur d'environ `distance` mètres.
func _s_ecarter(distance: float, _v: float, role: String) -> void:
	var loin := global_position - joueur.global_position
	loin.y = 0.0
	if loin.length() < 0.01:
		loin = Vector3.FORWARD
	loin = loin.normalized().rotated(Vector3.UP, _hasard.randf_range(-0.6, 0.6))
	var cible_globale := global_position + loin * distance
	var parent3d := get_parent() as Node3D
	_cible = parent3d.to_local(cible_globale) if parent3d else cible_globale
	_etat = Etat.FUITE if role == "fuite" else Etat.MARCHE
	if not _jouer(role, 0.15):
		_jouer("marche", 0.15)


func _nouvelle_destination() -> void:
	if trajet.size() >= 2:
		_indice += _sens
		if _indice >= trajet.size() or _indice < 0:
			_sens = -_sens
			_indice += 2 * _sens
		_indice = clampi(_indice, 0, trajet.size() - 1)
		_cible = trajet[_indice]
		# Un peu de fantaisie sur le trottoir.
		_cible += Vector3(_hasard.randf_range(-0.8, 0.8), 0, _hasard.randf_range(-0.8, 0.8))
	else:
		var trouve := false
		for essai in 5:
			var a := _hasard.randf() * TAU
			var r := sqrt(_hasard.randf()) * rayon
			var c := centre + Vector3(cos(a) * r, 0, sin(a) * r)
			if _chemin_libre(position, c):
				_cible = c
				trouve = true
				break
		if not trouve:
			_pause()
			return
	_etat = Etat.MARCHE
	_jouer("marche", 0.3)


func _pause() -> void:
	_etat = Etat.PAUSE
	_attente = _hasard.randf_range(pauses.x, pauses.y)
	_jouer("repos", 0.4)


func _avancer(delta: float, v: float) -> void:
	var vers := _cible - position
	vers.y = 0.0
	if vers.length() < 0.3:
		_pause()
		return
	var pas := vers.normalized() * minf(v * delta, vers.length())
	position += pas
	position.y = lerpf(position.y, _hauteur_sol(position), clampf(delta * 10.0, 0.0, 1.0))
	_tourner_vers_local(position + vers, delta, 6.0)


func _suivre(delta: float) -> void:
	if not is_instance_valid(maitre):
		maitre = null
		_pause()
		return
	var parent3d := get_parent() as Node3D
	var derriere := maitre.global_position - maitre.global_basis.z * 0.0
	var corps_maitre := maitre.get("_corps") as Node3D
	if corps_maitre:
		derriere = maitre.global_position - corps_maitre.global_basis.z.normalized() * 1.3 + corps_maitre.global_basis.x.normalized() * 0.8
	var cible := parent3d.to_local(derriere) if parent3d else derriere
	var vers := cible - position
	vers.y = 0.0
	if vers.length() > 1.0:
		var v := vitesse * (2.2 if vers.length() > 4.0 else 1.0)
		position += vers.normalized() * minf(v * delta, vers.length())
		position.y = _hauteur_sol(position)
		_tourner_vers_local(position + vers, delta, 6.0)
		_jouer("fuite" if vers.length() > 4.0 else "marche", 0.25)
	else:
		_jouer("repos", 0.4)


# ---------------------------------------------------------------- outils

func _hauteur_sol(p: Vector3) -> float:
	if sol_relief:
		var g := (get_parent() as Node3D).to_global(p) if get_parent() is Node3D else p
		var y := Relief.hauteur(g.x, g.z)
		return (get_parent() as Node3D).to_local(Vector3(g.x, y, g.z)).y if get_parent() is Node3D else y
	return sol_fixe


## Rayon à hauteur de genou : rien ne barre la route entre a et b (coordonnées du parent) ?
func _chemin_libre(a: Vector3, b: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var parent3d := get_parent() as Node3D
	var ga := parent3d.to_global(a) if parent3d else a
	var gb := parent3d.to_global(b) if parent3d else b
	ga.y += 0.6
	gb.y = ga.y
	var requete := PhysicsRayQueryParameters3D.create(ga, gb)
	var touche := get_world_3d().direct_space_state.intersect_ray(requete)
	return touche.is_empty()


func _tourner_vers(cible_globale: Vector3, delta: float, vitesse_rot: float) -> void:
	var d := cible_globale - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	var angle := atan2(d.x, d.z) - global_rotation.y
	_corps.rotation.y = lerp_angle(_corps.rotation.y, angle, clampf(delta * vitesse_rot, 0.0, 1.0))


func _tourner_vers_local(cible: Vector3, delta: float, vitesse_rot: float) -> void:
	var d := cible - position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	_corps.rotation.y = lerp_angle(_corps.rotation.y, atan2(d.x, d.z), clampf(delta * vitesse_rot, 0.0, 1.0))


## Joue une animation du rôle demandé (au hasard parmi celles trouvées). Faux si le modèle n'en a pas.
func _jouer(role: String, fondu := 0.3, boucle := true) -> bool:
	if _anim == null:
		return false
	var liste: Array = _noms.get(role, [])
	if liste.is_empty():
		return false
	if _anim.current_animation in liste and boucle:
		return true
	var a: StringName = liste[_hasard.randi() % liste.size()]
	_anim.play(a, fondu)
	_anim.speed_scale = _hasard.randf_range(0.9, 1.1)
	return true


## Boîte englobante réelle (maillages au repos, placés par leur squelette), en coordonnées
## du nœud `racine`. Utilisée pour mettre les modèles à la bonne taille.
static func boite_visible(racine: Node3D) -> AABB:
	var boite := AABB()
	var premiere := true
	var inverse := racine.global_transform.affine_inverse()
	for mi: MeshInstance3D in racine.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t := inverse * mi.global_transform
		# Maillage animé : au repos, un sommet est placé par (os au repos) × (pose de liaison).
		var squelette := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if mi.skin and squelette and mi.skin.get_bind_count() > 0:
			var os := mi.skin.get_bind_bone(0)
			if os < 0:
				os = squelette.find_bone(mi.skin.get_bind_name(0))
			if os >= 0:
				t = inverse * squelette.global_transform * squelette.get_bone_global_rest(os) * mi.skin.get_bind_pose(0)
		var b: AABB = t * mi.mesh.get_aabb()
		if premiere:
			boite = b
			premiere = false
		else:
			boite = boite.merge(b)
	return boite
