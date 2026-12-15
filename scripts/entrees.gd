class_name Entrees
## Déclare les commandes du clavier, de la souris et de la manette (pour jouer sur PC).
## Sur iPhone, ce sont les commandes tactiles (controles_tactiles.gd) qui pilotent le joueur :
## elles « appuient » sur les mêmes actions (Input.action_press).
##
## On utilise les touches « physiques » : sur un clavier AZERTY, ZQSD fonctionne
## automatiquement (même position que WASD en QWERTY).
##
## Actions de la démo : `attraper` (E, manette X/Carré ; le clic gauche court est géré par
## ControlesTactiles pour qu'un glisser tourne la caméra sans attraper), `elan` (Ctrl, clic droit,
## manette B/Rond ou gâchette haute droite), `interagir` (E, manette Y/Triangle), `carte` (M, manette
## Select), `pause` (Échap, manette Start).

const TOUCHES := {
	"avancer": [KEY_W, KEY_UP],
	"reculer": [KEY_S, KEY_DOWN],
	"gauche": [KEY_A, KEY_LEFT],
	"droite": [KEY_D, KEY_RIGHT],
	"sauter": [KEY_SPACE],
	"courir": [KEY_SHIFT],
	"changer_vue": [KEY_V],
	"interagir": [KEY_E],     # se servir de ce qui est à portée (voir Interaction), monter à cheval
	"attraper": [KEY_E],      # même touche : l'interaction passe d'abord (voir Hud)
	"elan": [KEY_CTRL],
	"carte": [KEY_M],
	"pause": [KEY_ESCAPE],
}

const SOURIS := {
	"elan": [MOUSE_BUTTON_RIGHT],
}

const BOUTONS_MANETTE := {
	"sauter": [JOY_BUTTON_A],
	"attraper": [JOY_BUTTON_X],
	"interagir": [JOY_BUTTON_Y],
	"carte": [JOY_BUTTON_BACK],
	"elan": [JOY_BUTTON_B, JOY_BUTTON_RIGHT_SHOULDER],
	"courir": [JOY_BUTTON_LEFT_STICK],
	"pause": [JOY_BUTTON_START],
}

## Stick gauche de la manette : action -> [axe, sens].
const AXES_MANETTE := {
	"avancer": [JOY_AXIS_LEFT_Y, -1.0],
	"reculer": [JOY_AXIS_LEFT_Y, 1.0],
	"gauche": [JOY_AXIS_LEFT_X, -1.0],
	"droite": [JOY_AXIS_LEFT_X, 1.0],
}

const ZONE_MORTE_STICK := 0.25


static func configurer() -> void:
	for action: String in TOUCHES:
		_action(action)
		for touche: Key in TOUCHES[action]:
			var evenement := InputEventKey.new()
			evenement.physical_keycode = touche
			InputMap.action_add_event(action, evenement)
	# Sur téléphone, pas de souris : ce sont les boutons tactiles qui appuient sur les actions.
	var souris := not OS.has_feature("mobile")
	for action: String in SOURIS:
		_action(action)
		if not souris:
			continue
		for bouton: MouseButton in SOURIS[action]:
			var clic := InputEventMouseButton.new()
			clic.button_index = bouton
			InputMap.action_add_event(action, clic)
	for action: String in BOUTONS_MANETTE:
		_action(action)
		for bouton: JoyButton in BOUTONS_MANETTE[action]:
			var appui := InputEventJoypadButton.new()
			appui.button_index = bouton
			InputMap.action_add_event(action, appui)
	for action: String in AXES_MANETTE:
		_action(action)
		var mouvement := InputEventJoypadMotion.new()
		mouvement.axis = AXES_MANETTE[action][0]
		mouvement.axis_value = AXES_MANETTE[action][1]
		InputMap.action_add_event(action, mouvement)
		InputMap.action_set_deadzone(action, ZONE_MORTE_STICK)


static func _action(nom: String) -> void:
	if not InputMap.has_action(nom):
		InputMap.add_action(nom)
