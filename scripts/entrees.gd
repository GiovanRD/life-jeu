class_name Entrees
## Déclare les touches du clavier (pour tester sur PC).
## Sur iPhone, ce sont les commandes tactiles (controles_tactiles.gd) qui pilotent le joueur.
##
## On utilise les touches « physiques » : sur un clavier AZERTY, ZQSD fonctionne
## automatiquement (même position que WASD en QWERTY).

const TOUCHES := {
	"avancer": [KEY_W, KEY_UP],
	"reculer": [KEY_S, KEY_DOWN],
	"gauche": [KEY_A, KEY_LEFT],
	"droite": [KEY_D, KEY_RIGHT],
	"sauter": [KEY_SPACE],
	"courir": [KEY_SHIFT],
	"changer_vue": [KEY_V],
	"interagir": [KEY_E],     # monter à cheval, en descendre
}


static func configurer() -> void:
	for action: String in TOUCHES:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for touche: Key in TOUCHES[action]:
			var evenement := InputEventKey.new()
			evenement.physical_keycode = touche
			InputMap.action_add_event(action, evenement)
