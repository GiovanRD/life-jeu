class_name JeuArcade
extends Node3D
## Une borne de la salle d'arcade de Méphisto, sur le parvis de la Grande Roue. S'approcher et appuyer sur E ouvre
## l'écran du jeu (voir CatalogueArcade).
##
## `rangee()` rend toutes les bornes du catalogue en arc, dans un seul maillage : origine au sol, au milieu de l'arc,
## les joueurs du côté +Z. Peut être appelé dans un autre fil, hors de l'arbre.

const TAILLE := Vector3(0.94, 2.0, 0.86)
const ECART := 1.75
const OEIL := Vector3(0.0, 1.62, 1.55)
const VISEE := Vector3(0.0, 1.35, 0.0)
const TEINTES: Array[Color] = [Color("6a2fa8"), Color("a8315f"), Color("b8742a"), Color("2c8a58"), Color("2f6fb5")]
## Le profil d'une borne, de côté : (avant, hauteur).
const PROFIL := [Vector2(0.36, 0.0), Vector2(0.36, 0.84), Vector2(0.48, 0.94), Vector2(0.48, 1.0), Vector2(0.2, 1.1), Vector2(0.06, 1.64), Vector2(0.28, 1.72),
		Vector2(0.28, 2.0), Vector2(-0.36, 2.0), Vector2(-0.36, 0.0)]

var id := ""
var portee_interaction := 2.0


static func rangee() -> Node3D:
	var salle := Node3D.new()
	salle.name = "SalleArcade"
	var liste := CatalogueArcade.JEUX.keys().filter(CatalogueArcade.existe)
	var a := AtelierCasino.new()
	var corps := StaticBody3D.new()
	corps.name = "Collisions"
	salle.add_child(corps)
	for i: int in liste.size():
		var u := i - (liste.size() - 1) * 0.5
		var t := Transform3D(Basis(Vector3.UP, -u * 0.16), Vector3(u * ECART, 0, u * u * 0.14))
		_borne(a, t, liste[i], TEINTES[i % TEINTES.size()])
		var j := JeuArcade.new()
		j.id = liste[i]
		j.name = "Borne_" + j.id
		j.transform = t
		j.add_to_group(Interaction.GROUPE)
		salle.add_child(j)
		var c := CollisionShape3D.new()
		var f := BoxShape3D.new()
		f.size = TAILLE
		c.shape = f
		c.transform = t * Transform3D(Basis(), Vector3(0, TAILLE.y * 0.5, 0.05))
		corps.add_child(c)
	var mi := MeshInstance3D.new()
	mi.name = "Bornes"
	mi.mesh = a.maillage()
	mi.visibility_range_end = 70.0
	salle.add_child(mi)
	return salle


static func _borne(a: AtelierCasino, t: Transform3D, jeu: String, teinte: Color) -> void:
	var cote := PackedVector2Array(PROFIL)
	for s: float in [-1.0, 1.0]:
		a.decoupe("laque", cote, 0.05, t * Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(s * 0.43, 0, 0)), teinte, Color("e9bf62"))
	for k in PROFIL.size() - 1:
		var p: Vector2 = PROFIL[k] - Vector2(0.015, 0.0)
		var q: Vector2 = PROFIL[k + 1] - Vector2(0.015, 0.0)
		var n := Vector3(0, -(q.x - p.x), q.y - p.y)
		a.quad("laque", t * Vector3(-0.41, p.y, p.x), t * Vector3(0.41, p.y, p.x), t * Vector3(0.41, q.y, q.x), t * Vector3(-0.41, q.y, q.x), t.basis * n,
				Color("12081f") if k == 4 else (Color("2a1245") if k != 0 else teinte.darkened(0.35)))
	# L'écran allumé et l'emblème du jeu.
	var bas: Vector2 = PROFIL[4]
	var haut: Vector2 = PROFIL[5]
	var monte := Vector3(0, haut.y - bas.y, haut.x - bas.x).normalized()
	var ecran := t * Transform3D(Basis(Vector3.RIGHT, monte, Vector3.RIGHT.cross(monte)), Vector3(0, (bas.y + haut.y) * 0.5, (bas.x + haut.x) * 0.5))
	var vitre := TraceCasino.new()
	vitre.degrade(TraceCasino.pave(Rect2(-0.36, -0.25, 0.72, 0.5), 0.05, 4), teinte.darkened(0.65), teinte.darkened(0.15))
	a.dessin("lueur", vitre, ecran, Color(0.7, 0.7, 0.7, 1.0))
	a.dessin("lueur", _embleme(jeu), ecran.translated_local(Vector3(0, 0, 0.008)), Color(0.8, 0.8, 0.8, 1.0))
	# L'enseigne.
	var titre: String = CatalogueArcade.JEUX[jeu]["titre"]
	var avant: float = PROFIL[6].x
	var enseigne := TraceCasino.new()
	enseigne.degrade(TraceCasino.pave(Rect2(-0.40, -0.115, 0.80, 0.23), 0.04, 4), teinte.darkened(0.25), teinte.lightened(0.15))
	a.dessin("lueur", enseigne, t * Transform3D(Basis(), Vector3(0, 1.86, avant + 0.004)), Color(0.75, 0.75, 0.75, 1.0))
	a.texte("lueur", titre, minf(0.12, 1.12 / titre.length()), t * Transform3D(Basis(), Vector3(0, 1.86, avant + 0.016)), Color("fff0c4"))
	# La manette et les boutons, sur le pupitre en pente.
	var pupitre := t * Transform3D(Basis(Vector3.RIGHT, atan2(0.1, 0.28)), Vector3(0, 1.05, 0.34))
	a.cylindre("or", 0.012, 0.09, pupitre.translated_local(Vector3(-0.2, 0, 0)), AtelierCasino.OR, 8)
	a.boule("laque", 0.032, pupitre * Vector3(-0.2, 0.1, 0), Color("e2395c"), 10)
	for b in 3:
		a.cylindre("lueur", 0.028, 0.016, pupitre.translated_local(Vector3(0.08 + b * 0.09, 0, 0.02 * (b % 2))), [Color("ffcf5e"), Color("5fe3ff"), Color("ff7fa0")][b], 12)


static func _embleme(jeu: String) -> TraceCasino:
	var t := TraceCasino.new()
	var poser := func(nom: String, p: Vector2, taille: float) -> void:
		t.ajouter(DessinArcade.trace(nom), Transform2D(0.0, Vector2(taille, taille), 0.0, p))
	match jeu:
		"puissance4":
			for k in 4:
				poser.call("rubis", Vector2(-0.195 + k * 0.13, 0.135 - k * 0.09), 0.115)
			for k in 3:
				poser.call("topaze", Vector2(-0.065 + k * 0.13, 0.135), 0.115)
		"enchere":
			for k in 5:
				poser.call("saphir" if k == 2 else "rubis", Vector2(-0.24 + k * 0.12, 0.0), 0.105)
		"topcap":
			poser.call("capsule_0", Vector2(-0.16, 0.05), 0.19)
			poser.call("bouteille_1", Vector2(0.02, -0.01), 0.36)
			poser.call("capsule_1", Vector2(0.19, 0.05), 0.19)
		"snake":
			t.ligne(TraceCasino.lisse([Vector2(-0.28, 0.12), Vector2(-0.18, -0.08), Vector2(-0.06, 0.1), Vector2(0.06, -0.02)], 6, false), 0.035, Color("1f8f52"), 0.07, Color("6fe08a"))
			poser.call("tete_serpent", Vector2(0.07, -0.02), 0.14)
			poser.call("fruit", Vector2(0.24, -0.02), 0.14)
		"slitherlink":
			var boucle := PackedVector2Array()
			for q: Vector2 in [Vector2(-1.5, -1.5), Vector2(0.5, -1.5), Vector2(0.5, -0.5), Vector2(1.5, -0.5), Vector2(1.5, 1.5), Vector2(-0.5, 1.5), Vector2(-0.5, 0.5), Vector2(-1.5, 0.5)]:
				boucle.append(q * 0.12)
			t.contour(boucle, 0.022, Color("5fe3ff"))
			for y in 4:
				for x in 4:
					t.disque(Vector2(x - 1.5, y - 1.5) * 0.12, 0.013, Color("fff0ff"), 8)
	return t


# ---------------------------------------------------------------- interaction

func texte_interaction() -> String:
	var t: TableArcade = TableArcade.tables.get(id)
	var titre: String = CatalogueArcade.JEUX[id]["titre"]
	return "%s : rejoindre la table" % titre if t and t.quelqu_un() else "Jouer à %s" % titre


func interagir(_joueur: Node3D) -> void:
	if Interaction.instance == null or Interaction.ouvert():
		return
	var camera := _camera()
	var ecran: EcranArcade = (load(CatalogueArcade.JEUX[id]["ecran"]) as GDScript).new()
	ecran.tree_exited.connect(func() -> void:
		if is_instance_valid(camera):
			camera.queue_free())
	Interaction.ouvrir(ecran, camera)


## La caméra part de la vue du joueur et glisse devant la borne.
func _camera() -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 52.0
	add_child(camera)
	var arrivee := Transform3D(Basis(), OEIL).looking_at(VISEE)
	var actuelle := get_viewport().get_camera_3d()
	if actuelle and actuelle != camera:
		camera.fov = actuelle.fov
		camera.global_transform = actuelle.global_transform
		var t := camera.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(camera, "transform", arrivee, 0.7)
		t.tween_property(camera, "fov", 52.0, 0.7)
	else:
		camera.transform = arrivee
	return camera
