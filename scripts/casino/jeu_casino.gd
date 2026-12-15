class_name JeuCasino
extends Node3D
## Un meuble de jeu du casino : table de roulette, de blackjack, machine à sous, flipper ou roue de la fortune.
##
## `JeuCasino.creer("roulette")` rend un nœud prêt à poser : origine au sol, au centre du meuble, le joueur se
## place du côté +Z. Il contient ses collisions, son croupier et son interaction (voir Interaction), aucune
## lumière. `creer` peut être appelé dans un autre fil, hors de l'arbre.
##
## Maillages et matériaux sont partagés (MeublesCasino) ; rien ne bouge quand le joueur est loin.

const TYPES := ["roulette", "blackjack", "machine", "flipper", "roue"]
## Encombrement au sol et hauteur (m), sans le croupier (1,2 m de plus du côté -Z).
const TAILLES := {
	"roulette": Vector3(4.6, 0.98, 2.6),
	"blackjack": Vector3(3.4, 0.98, 2.4),
	"machine": Vector3(1.2, 2.3, 1.1),
	"flipper": Vector3(0.9, 1.9, 1.6),
	"roue": Vector3(2.2, 2.8, 0.8),
}
const TEXTES := {
	"roulette": "Jouer à la roulette",
	"blackjack": "Jouer au blackjack",
	"machine": "Jouer à la machine à sous",
	"flipper": "Jouer au flipper",
	"roue": "Tourner la roue de la fortune",
}
## Œil et point visé de la caméra pendant le jeu, dans le repère du meuble.
const VUES := {
	"roulette": [Vector3(0.0, 2.35, 1.9), Vector3(0.0, 0.98, -0.9)],
	"blackjack": [Vector3(0.0, 2.05, 1.35), Vector3(0.0, 0.92, -0.9)],
	"machine": [Vector3(0.0, 1.62, 2.1), Vector3(0.0, 1.35, 0.0)],
	"flipper": [Vector3(0.0, 2.15, 1.75), Vector3(0.0, 1.15, -0.1)],
	"roue": [Vector3(0.0, 1.65, 3.6), Vector3(0.0, 1.50, 0.0)],
}
const VIE := 22.0       # au-delà de cette distance, plus rien ne s'anime

var type := ""
var portee_interaction := 2.6
var croupier: CroupierCasino

var _mobile: MeshInstance3D       # roue, plateau de roulette ou levier
var _veille := 0.0
var _proche := false
var _mouvement: Tween
var _libre := true                # le plateau tourne doucement tout seul quand personne ne joue


## "roulette", "blackjack", "machine" (à sous), "flipper" ou "roue" (de la fortune) ; null si inconnu.
static func creer(type_voulu: String) -> JeuCasino:
	if not type_voulu in TYPES:
		return null
	var jeu := JeuCasino.new()
	jeu.type = type_voulu
	jeu.name = "Jeu_" + type_voulu
	jeu._construire()
	return jeu


func _construire() -> void:
	var taille: Vector3 = TAILLES[type]
	add_to_group(Interaction.GROUPE)
	_piece(type, Vector3.ZERO)
	match type:
		"roulette":
			_mobile = _piece("roulette_roue", MeublesCasino.ROULETTE_ROUE)
			_placer_croupier(true, Vector3(0.1, 0, -1.62))
		"blackjack":
			_placer_croupier(false, Vector3(0.0, 0, -1.50))
		"machine":
			_mobile = _piece("machine_levier", MeublesCasino.MACHINE_LEVIER)
		"roue":
			_mobile = _piece("roue_disque", MeublesCasino.ROUE_CENTRE)
	var corps := StaticBody3D.new()
	corps.name = "Collisions"
	add_child(corps)
	if type in ["roulette", "blackjack"]:
		# Ovale : deux boîtes croisées, pour qu'on ne bute pas sur des coins vides.
		_boite(corps, Vector3(taille.x, taille.y, taille.z * 0.62), Vector3(0, taille.y * 0.5, 0))
		_boite(corps, Vector3(taille.x * 0.78, taille.y, taille.z), Vector3(0, taille.y * 0.5, 0))
		_boite(corps, Vector3(0.6, 1.8, 0.5), croupier.position + Vector3(0, 0.9, 0))
	else:
		_boite(corps, Vector3(minf(taille.x, 2.05), taille.y, taille.z), Vector3(0, taille.y * 0.5, 0))
	# La distance se mesure depuis le centre du meuble : on joue à un bon mètre de son bord.
	portee_interaction = maxf(2.3, maxf(taille.x, taille.z) * 0.5 + (0.9 if type in ["roulette", "blackjack"] else 1.3))


func _piece(nom: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nom
	mi.mesh = MeublesCasino.maillage(nom)
	mi.position = pos
	if nom != type:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _placer_croupier(femme: bool, pos: Vector3) -> void:
	croupier = CroupierCasino.creer(femme)
	croupier.position = pos
	add_child(croupier)


func _boite(corps: StaticBody3D, taille: Vector3, pos: Vector3) -> void:
	var c := CollisionShape3D.new()
	var f := BoxShape3D.new()
	f.size = taille
	c.shape = f
	c.position = pos
	corps.add_child(c)


func _process(delta: float) -> void:
	_veille -= delta
	if _veille <= 0.0:
		_veille = 0.5 + randf() * 0.1
		var j := get_tree().get_first_node_in_group("joueur_local") as Node3D
		_proche = j != null and j.global_position.distance_to(global_position) < VIE
		if croupier:
			croupier.animer(_proche)
	if _proche and _libre and type == "roulette":
		_mobile.rotate_y(delta * 0.35)


# ---------------------------------------------------------------- interaction

func texte_interaction() -> String:
	return TEXTES.get(type, "")


func interagir(_joueur: Node3D) -> void:
	if Interaction.instance == null or Interaction.ouvert():
		return
	var ecran: EcranCasino = (load("res://scripts/casino/ecran_%s.gd" % type) as GDScript).new()
	ecran.geste.connect(_sur_geste)
	var camera := _camera()
	ecran.tree_exited.connect(_fini.bind(camera))
	Interaction.ouvrir(ecran, camera)
	if croupier:
		croupier.animer(true)
		croupier.geste("salut")


## La caméra part de la vue du joueur et glisse jusqu'au meuble.
func _camera() -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 52.0
	add_child(camera)
	var vue: Array = VUES[type]
	var arrivee := Transform3D(Basis(), vue[0]).looking_at(vue[1])
	var actuelle := get_viewport().get_camera_3d()
	if actuelle:
		camera.fov = actuelle.fov
		camera.global_transform = actuelle.global_transform
		var t := camera.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(camera, "transform", arrivee, 0.7)
		t.tween_property(camera, "fov", 52.0, 0.7)
	else:
		camera.transform = arrivee
	return camera


func _fini(camera: Camera3D) -> void:
	if is_instance_valid(camera):
		camera.queue_free()
	_libre = true


## L'écran signale ce qui se passe, le meuble l'accompagne : « donne », « levier », « tourne:angle:durée ».
func _sur_geste(nom: String) -> void:
	if not is_inside_tree():
		return
	if croupier and (nom == "donne" or nom.begins_with("tourne")):
		croupier.geste("donne")
	if _mobile == null:
		return
	if _mouvement:
		_mouvement.kill()
	if nom == "levier":
		_mouvement = create_tween()
		_mouvement.tween_property(_mobile, "rotation:x", 0.95, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_mouvement.tween_property(_mobile, "rotation:x", 0.0, 0.75).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	elif nom.begins_with("tourne"):
		_libre = false
		var angle := nom.get_slice(":", 1).to_float()
		var duree := nom.get_slice(":", 2).to_float()
		_mouvement = create_tween()
		var axe := "rotation:y" if type == "roulette" else "rotation:z"
		# Sans les tours déjà faits, sinon le deuxième lancer ne bougerait presque pas.
		_mobile.set_indexed(axe, fposmod(float(_mobile.get_indexed(axe)), TAU))
		_mouvement.tween_property(_mobile, axe, -angle, duree).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
