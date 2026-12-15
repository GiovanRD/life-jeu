extends SceneTree
## Test sans fenêtre des nouveautés : le chat suit le joueur, les poses bougent bien les os,
## la carte et le mode photo s'ouvrent et se ferment.
## godot --headless --path projet --script res://outils/tester_interface.gd -- --sans-intro
## (Sans « --sans-intro », l'intro bloque le joueur et les poses ne se terminent jamais.)

var _monde: Node
var _etape := 0
var _attente := 0


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("Essai trop long : arrêt à l'étape ", _etape)
		quit(1))
	_monde = load("res://scenes/monde_test.tscn").instantiate()
	root.add_child(_monde)


func _process(_delta: float) -> bool:
	if _attente > 0:
		_attente -= 1
		return false
	var joueur: Joueur = _monde.get_node_or_null("Joueur")
	var chat: Chat = _monde.get_node_or_null("Chat")
	var ui: Interface = _monde.get_node_or_null("Interface")
	if joueur == null or chat == null or ui == null:
		_attente = 10
		return false
	match _etape:
		0:
			print("Départ : joueur ", joueur.global_position.snappedf(0.1), " chat ", chat.global_position.snappedf(0.1))
			Input.action_press("avancer")
			Input.action_press("courir")
			_attente = 240
		1:
			print("En pleine course : vitesse %.1f m/s, animation %s à ×%.2f | chat à %.1f m" % [Vector2(joueur.velocity.x, joueur.velocity.z).length(),
					joueur._anim.current_animation, joueur._anim.speed_scale, chat.global_position.distance_to(joueur.global_position)])
			Input.action_release("avancer")
			Input.action_release("courir")
			_attente = 400
		2:
			print("À l'arrêt : chat à %.2f m du joueur (assis %.1f), hauteur chat - joueur = %.2f" % [chat.global_position.distance_to(joueur.global_position), chat._assis, chat.global_position.y - joueur.global_position.y])
			ui.ouvrir_carte()
			_attente = 5
		3:
			ui.carte._choisir(false)
			_attente = 5
		4:
			print("Carte ouverte : ", ui.carte.visible, " | commandes bloquées : ", not joueur.controle_actif)
			ui.fermer_carte()
			ui.ouvrir_photo()
			_attente = 5
		5:
			print("Mode photo : caméra photo active = ", joueur.camera.current == false, " | chat : ", chat.attache)
			_tester_pose(joueur, chat, ui, "Victoire")
		6:
			_tester_pose(joueur, chat, ui, "Assis")
		7:
			_tester_pose(joueur, chat, ui, "Câlin")
		8:
			_tester_pose(joueur, chat, ui, "Sur la tête")
		9:
			_tester_pose(joueur, chat, ui, "Envol")
		10:
			ui.fermer_photo()
			_attente = 60
		11:
			print("Sortie du mode photo : pose = '%s', caméra du joueur active = %s, chat = '%s', commandes = %s"
					% [joueur.pose, joueur.camera.current, chat.attache, joueur.controle_actif])
			quit()
			return true
	_etape += 1
	return false


var _pose_demandee := ""
func _tester_pose(joueur: Joueur, chat: Chat, ui: Interface, nom: String) -> void:
	if _pose_demandee != nom:
		_pose_demandee = nom
		ui._choisir_pose(nom)
		_attente = 45
		_etape -= 1
		return
	if joueur._pose_t < 1.0:   # transition pas encore finie
		_attente = 10
		_etape -= 1
		return
	var tete := joueur.os_global("mixamorig_Head").origin
	var main_d := joueur.os_global("mixamorig_RightHand").origin
	var main_g := joueur.os_global("mixamorig_LeftHand").origin
	var hanches := joueur.os_global("mixamorig_Hips").origin
	var sol := joueur.global_position.y
	var epaule := joueur.os_global("mixamorig_LeftArm").origin
	var coude := joueur.os_global("mixamorig_LeftForeArm").origin
	print("   bras gauche : direction bras ", (coude - epaule).normalized().snappedf(0.01), " avant-bras ", (main_g - coude).normalized().snappedf(0.01),
			" | épaule à %.2f m" % (epaule.y - sol), " | échelle squelette ", joueur.repere_squelette().basis.get_scale().snappedf(0.01))
	print("Pose %-12s hanches %.2f m · tête %.2f m · mains %.2f / %.2f m (au-dessus du sol) · chat '%s' à %.2f m de la tête"
			% [nom, hanches.y - sol, tete.y - sol, main_g.y - sol, main_d.y - sol, chat.attache, chat.global_position.distance_to(tete)])
