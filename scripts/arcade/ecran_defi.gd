class_name EcranDefi
extends EcranArcade
## Base des écrans de défi au score : la partie se joue ici, sur cet écran ; la table ne reçoit que le score. Gère le
## compte à rebours, la pause (seul), le score en direct des autres et le record.
##
## Un jeu surcharge `_nouvelle` (graine), `_jouer_temps` (le temps qui passe), `_score`, `_preuve` et `_dessiner_jeu`.

const DEPART := 1.6

var _actif := false                 # ma partie tourne sur cet écran
var _pause := false
var _compte := 0.0
var _envoi := 0.0
var _dernier_envoi := 0


func _nouvelle(_graine: int) -> void:
	pass


func _jouer_temps(_delta: float) -> void:
	pass


func _score() -> int:
	return 0


func _preuve() -> Dictionary:
	return {}


func _vue_changee(_avant: Dictionary, meme: bool) -> void:
	if jeu.is_empty():
		_actif = false
		return
	if not meme:
		_actif = place >= 0 and jeu["etats"][place] == ReglesDefi.JOUE
		_pause = false
		_compte = DEPART
		_dernier_envoi = 0
		if _actif:
			_nouvelle(jeu["graine"])
	_annoncer()


func _annoncer() -> void:
	if jeu.is_empty():
		return
	if jeu["fini"]:
		dire_si_change("")
	elif not _actif:
		dire_si_change("En attente des autres joueurs…" if place >= 0 else "Partie en cours…")


func _avancer_jeu(delta: float) -> bool:
	if not _actif:
		return false
	if _compte > 0.0:
		_compte -= delta
		return true
	if not _pause:
		_jouer_temps(delta)
		_envoi -= delta
		if _actif and nombre_joueurs() > 1 and _envoi <= 0.0 and _score() != _dernier_envoi:
			_envoi = 0.8
			_dernier_envoi = _score()
			agir({"type": "direct", "score": _dernier_envoi})
	return true


## Ma partie est terminée : le score part à la table.
func _terminer() -> void:
	if not _actif:
		return
	_actif = false
	_record_battu = RecordsArcade.proposer(jeu_id, _score())
	son("perdu")
	var a := {"type": "fini", "score": _score()}
	a.merge(_preuve())
	agir(a)
	_annoncer()


func basculer_pause() -> void:
	if _actif and nombre_joueurs() == 1 and _compte <= 0.0:
		_pause = not _pause
		dire_si_change("Pause" if _pause else "")


func _notification(quoi: int) -> void:
	super(quoi)
	if quoi == NOTIFICATION_APPLICATION_FOCUS_OUT and _actif and not _pause:
		basculer_pause()


## Quitter en pleine partie : le score déjà fait compte.
func _laisser_table(quitter: bool) -> void:
	if _actif and _score() > 0:
		_terminer()
	super(quitter)


func note_place(i: int) -> String:
	var s: int = _score() if i == place and _actif else jeu["scores"][i]
	return "%s points%s" % [ThemeLife.nombre(s), "" if nombre_joueurs() == 1 or jeu["etats"][i] == ReglesDefi.JOUE else " · fini"]


func phrase_fin() -> String:
	return "%s points" % ThemeLife.nombre(jeu["scores"][place if place >= 0 else (jeu["gagnants"][0] if not jeu["gagnants"].is_empty() else 0)])


## Le panneau du score, à droite.
func _dessiner_score(ci: Variant, lignes: Array) -> void:
	pastille(ci, Rect2(1010, 84, 246, 110 + lignes.size() * 30))
	DessinCasino.texte(ci, "Score", Vector2(1133, 108), 18, DOUX)
	DessinCasino.texte(ci, ThemeLife.nombre(_score()), Vector2(1133, 146), 40, ThemeLife.OR_CLAIR, DessinCasino.ENCRE, true)
	for i in lignes.size():
		DessinCasino.texte(ci, lignes[i], Vector2(1133, 188 + i * 30), 19, ThemeLife.BLANC)


func _dessiner_compte(ci: Variant, centre: Vector2) -> void:
	if _actif and _compte > 0.0:
		var n := ceili(_compte / DEPART * 3.0)
		var u := fmod(_compte / DEPART * 3.0, 1.0)
		DessinCasino.texte(ci, str(n), centre, 70 + int(u * 40), Color(ThemeLife.OR_CLAIR, 0.4 + 0.6 * u), DessinCasino.ENCRE, true, 14)
	elif _pause:
		DessinCasino.texte(ci, "Pause", centre, 70, ThemeLife.OR_CLAIR, DessinCasino.ENCRE, true, 14)
