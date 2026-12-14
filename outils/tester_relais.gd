extends SceneTree
## Test du relais : un hôte et deux invités (chacun son SceneMultiplayer) via relais.py sur 127.0.0.1:7778.
## Lancer d'abord le relais : py -I ..\serveur_relais\relais.py
## puis : powershell -NoProfile -File outils\tester.ps1 -Script res://outils/tester_relais.gd

class Noeud extends Node:
	var recu: Array = []
	@rpc("any_peer", "call_remote", "reliable")
	func message(t: String) -> void:
		recu.append([multiplayer.get_remote_sender_id(), t])


var echecs := 0


func _initialize() -> void:
	_t.call_deferred()


func verifier(nom: String, ok: bool) -> void:
	print(("OK    " if ok else "ÉCHEC ") + nom)
	if not ok:
		echecs += 1


func branche(nom: String) -> Noeud:
	var n := Noeud.new()
	n.name = "Commun"
	var racine := Node.new()
	racine.name = nom
	root.add_child(racine)
	set_multiplayer(SceneMultiplayer.new(), racine.get_path())
	racine.add_child(n)
	return n


func attendre(condition: Callable, secondes := 5.0) -> bool:
	var fin := Time.get_ticks_msec() + int(secondes * 1000)
	while Time.get_ticks_msec() < fin:
		if condition.call():
			return true
		await process_frame
	return false


func _t() -> void:
	var h := branche("H")
	var a := branche("A")
	var b := branche("B")
	var ph := PairRelais.new()
	ph.heberger("127.0.0.1", 7778)
	h.multiplayer.multiplayer_peer = ph
	verifier("hôte : code reçu", await attendre(func() -> bool: return ph.code.length() == 5))
	print("   code = ", ph.code)

	var arrivees := []
	h.multiplayer.peer_connected.connect(func(id: int) -> void: arrivees.append(id))
	var connecte_a := [false]
	a.multiplayer.connected_to_server.connect(func() -> void: connecte_a[0] = true)
	var pa := PairRelais.new()
	pa.rejoindre("127.0.0.1", 7778, ph.code.to_lower())
	a.multiplayer.multiplayer_peer = pa
	var pb := PairRelais.new()
	pb.rejoindre("127.0.0.1", 7778, ph.code)
	b.multiplayer.multiplayer_peer = pb
	verifier("invité A : connected_to_server", await attendre(func() -> bool: return connecte_a[0]))
	verifier("hôte : 2 arrivées", await attendre(func() -> bool: return arrivees.size() == 2))
	verifier("invités : se voient entre eux (relais de Godot)", await attendre(func() -> bool:
		return a.multiplayer.get_peers().has(pb.get_unique_id()) and b.multiplayer.get_peers().has(pa.get_unique_id())))
	verifier("Reseau.pair_connecte", Reseau.pair_connecte(pa) and Reseau.pair_connecte(ph))

	h.message.rpc("à tous")
	a.message.rpc_id(1, "de A à l'hôte")
	a.message.rpc_id(pb.get_unique_id(), "de A à B")
	verifier("A reçoit le message de l'hôte", await attendre(func() -> bool: return a.recu.has([1, "à tous"])))
	verifier("B reçoit le message de l'hôte", await attendre(func() -> bool: return b.recu.has([1, "à tous"])))
	verifier("l'hôte reçoit A", await attendre(func() -> bool: return h.recu.has([pa.get_unique_id(), "de A à l'hôte"])))
	verifier("B reçoit A (via l'hôte)", await attendre(func() -> bool: return b.recu.has([pa.get_unique_id(), "de A à B"])))

	# Gros message (40 Ko) et rafale.
	var gros := "x".repeat(40000)
	h.message.rpc_id(pb.get_unique_id(), gros)
	for i in 200:
		h.message.rpc("rafale %d" % i)
	verifier("B reçoit 40 Ko + rafale de 200", await attendre(func() -> bool:
		return b.recu.size() >= 202 and b.recu.has([1, gros]) and b.recu[-1][1] == "rafale 199"))

	# Mauvais code.
	var c := branche("C")
	var echec := [false]
	c.multiplayer.connection_failed.connect(func() -> void: echec[0] = true)
	var pc := PairRelais.new()
	pc.rejoindre("127.0.0.1", 7778, "ZZZZZ")
	c.multiplayer.multiplayer_peer = pc
	verifier("mauvais code : échec avec message", await attendre(func() -> bool: return echec[0]) and pc.message_erreur.begins_with("Aucune partie"))
	print("   message : ", pc.message_erreur)

	# Départ d'un invité.
	var departs := []
	h.multiplayer.peer_disconnected.connect(func(id: int) -> void: departs.append(id))
	pb.close()
	verifier("hôte : départ de B", await attendre(func() -> bool: return departs.has(pb.get_unique_id())))

	# Départ de l'hôte.
	var hote_parti := [false]
	a.multiplayer.server_disconnected.connect(func() -> void: hote_parti[0] = true)
	ph.close()
	verifier("A : server_disconnected quand l'hôte part", await attendre(func() -> bool: return hote_parti[0]))
	verifier("A : message « l'hôte a fermé »", pa.message_erreur == "L'hôte a fermé la partie")

	# Serveur injoignable.
	var pd := PairRelais.new()
	pd.heberger("127.0.0.1", 7799)
	var d := branche("D")
	d.multiplayer.multiplayer_peer = pd
	verifier("serveur injoignable : déconnecté", await attendre(func() -> bool:
		return pd.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED, 12.0))
	print("   message : ", pd.message_erreur)

	print("ÉCHECS : ", echecs)
	quit(echecs)
