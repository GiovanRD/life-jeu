class_name JeuRegicide
extends Node3D
## Les cartes de Régicide posées sur la table ronde de la Bibliothèque des Souvenirs : le Château, la Taverne,
## le premier Roi et quelques cartes jouées. S'approcher et appuyer sur E ouvre l'écran de TableRegicide.
##
## Origine : au sol, au centre de la table, les cartes tournées vers +Z. `creer` peut être appelé dans un autre fil.

const PLATEAU := 0.906             # dessus de la table, au-dessus du sol
const OEIL := Vector3(0.0, 2.5, 1.75)
const VISEE := Vector3(0.0, 0.9, -0.35)

static var _maillage: ArrayMesh
static var _verrou := Mutex.new()

var portee_interaction := 3.1


static func creer() -> JeuRegicide:
	var j := JeuRegicide.new()
	j.name = "JeuRegicide"
	j.add_to_group(Interaction.GROUPE)
	var mi := MeshInstance3D.new()
	mi.name = "Cartes"
	mi.mesh = _construire()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	j.add_child(mi)
	return j


static func _construire() -> ArrayMesh:
	_verrou.lock()
	if _maillage == null:
		var a := AtelierCasino.new()
		# Sous-main violet bordé d'or.
		a.tour("or", PackedVector2Array([Vector2(0.70, 0.0), Vector2(0.69, 0.008), Vector2(0.66, 0.008)]), _pose(Vector3(0, PLATEAU, 0)), [AtelierCasino.OR], 48)
		a.disque("tissu", Vector2(0.665, 0.665), _pose(Vector3(0, PLATEAU + 0.006, 0)), Color("5a2d86"), Color("2c1148"), 48)
		var y := PLATEAU + 0.009
		for p: Array in [[Vector3(0.30, 0, -0.30), 12, 0.06], [Vector3(0.48, 0, -0.06), 20, -0.08]]:      # Château et Taverne
			var h: float = p[1] * 0.0016
			a.boite("laque", Vector3(0.15, h, 0.213), Transform3D(Basis(Vector3.UP, p[2]), p[0] + Vector3(0, y + h * 0.5, 0)), Color("f0e4d2"))
			a.dessin("laque", DessinCasino.trace("dos_carte"), _couche(p[0] + Vector3(0, y + h + 0.001, 0), 0.153, p[2]))
		_carte(a, Vector3(-0.10, y, -0.24), 0.25, ReglesRegicide.PIQUE * 13 + 12, 0.0)
		var i := 0
		for c: int in [ReglesRegicide.COEUR * 13 + 6, ReglesRegicide.TREFLE * 13 + 8, ReglesRegicide.CARREAU * 13 + 4, ReglesRegicide.BOUFFON]:
			_carte(a, Vector3(-0.33 + i * 0.20, y, 0.16 + absf(i - 1.5) * 0.02), 0.15, c, 0.12 - i * 0.08)
			i += 1
		_maillage = a.maillage()
	_verrou.unlock()
	return _maillage


static func _pose(p: Vector3) -> Transform3D:
	return Transform3D(Basis(), p)


static func _couche(p: Vector3, taille: float, angle: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP) * Basis.from_scale(Vector3.ONE * taille), p)


static func _carte(a: AtelierCasino, p: Vector3, largeur: float, c: int, angle: float) -> void:
	var b := Basis(Vector3.UP, angle)
	var bouffon := ReglesRegicide.est_bouffon(c)
	var figure := ReglesRegicide.est_figure(c)
	a.dessin("laque", DessinRegicide.trace("fond_sombre" if bouffon or figure else "fond_clair"), _couche(p, largeur, angle))
	var dessus := Vector3(0, 0.004, 0)
	if bouffon:
		a.dessin("laque", DessinRegicide.trace("bouffon"), _couche(p + dessus, largeur * 0.86, angle))
		return
	var f := ReglesRegicide.famille(c)
	var symbole := DessinRegicide.trace("famille_%d" % f)
	a.dessin("laque", DessinRegicide.trace("figure_%d" % c) if figure else symbole, _couche(p + dessus + b * Vector3(0.04, 0, 0.08) * largeur, largeur * (1.0 if figure else 0.58), angle))
	a.dessin("laque", symbole, _couche(p + dessus + b * Vector3(-0.31, 0, -0.245) * largeur, largeur * 0.19, angle))
	a.texte("laque", ReglesRegicide.RANGS[ReglesRegicide.rang(c)], largeur * 0.30, _couche(p + dessus + b * Vector3(-0.31, 0, -0.50) * largeur, 1.0, angle),
			DessinCasino.OR_CLAIR if figure else DessinRegicide.COULEURS[f][1])


# ---------------------------------------------------------------- interaction

func texte_interaction() -> String:
	return TableRegicide.instance.texte() if TableRegicide.instance else ""


func interagir(_joueur: Node3D) -> void:
	if Interaction.instance == null or Interaction.ouvert() or TableRegicide.instance == null:
		return
	var camera := _camera()
	var ecran := EcranRegicide.new()
	ecran.tree_exited.connect(func() -> void:
		if is_instance_valid(camera):
			camera.queue_free())
	Interaction.ouvrir(ecran, camera)


## La caméra part de la vue du joueur et glisse au-dessus de la table.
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
