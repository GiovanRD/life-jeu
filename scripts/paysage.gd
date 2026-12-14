class_name Paysage
extends Batisseur
## Tout ce qui entoure les trois régions et donne l'impression que le monde continue au-delà :
##   - la campagne autour de la Cité, entre les remparts et les collines : bosquets, haies, herbes hautes ;
##   - des lisières serrées tout autour des régions, et des bois de plus en plus clairsemés sur les pentes
##     des montagnes (versions légères des chênes et cerisiers : ils sont surtout vus de loin) ;
##   - une couronne de montagnes lointaines, au-delà du terrain, qui ferme l'horizon ;
##   - la limite invisible de la zone jouable, au pied des montagnes (voir Relief.LIMITE).
## Le relief lui-même (collines, montagnes, gorge, falaise) est dans le terrain (voir Relief.hauteur).

## Couche de collision de la limite : le joueur s'y heurte, la caméra la traverse.
const COUCHE_LIMITE := 1 << 4
const PAS_LIMITE := 4.0
## Les arbres de décor poussent jusqu'à cette altitude (au-dessus : roche des montagnes).
const LIMITE_ARBRES := 150.0
const NB_LISIERE := 4200       # arbres serrés, juste autour des régions
const NB_PENTES := 1600        # arbres clairsemés sur les pentes
## Paquets d'arbres de décor : grands (ils sont vus de loin), pour limiter les appels de dessin.
const PAQUET_DECOR := 220.0
## Paquets de la lisière, que le joueur longe : plus petits, pour ne détailler que les arbres proches.
const PAQUET_LISIERE := 70.0
const DISTANCE_SILHOUETTE := 90.0
## Silhouettes très légères (voir outils/faire_silhouettes.gd).
const CHENE_SILHOUETTE := "res://modeles/nature/chene_silhouette.res"
const CERISIER_SILHOUETTE := "res://modeles/nature/cerisier_silhouette.res"
var _bois := {}
## Couronne de montagnes lointaines (autour du centre du terrain).
const HORIZON_DEBUT := 1150.0
const HORIZON_FIN := 3000.0


func construire() -> void:
	_preparer(4242)
	_limite()
	_campagne()
	_rideaux_d_arbres()
	_terminer()
	if etape >= 2:
		_montagnes_lointaines()
	_construire_bois()
	sans_ombres(self)
	Portee.automatique(self)


# ---------------------------------------------------------------- limite de la zone jouable

## Un ruban de blocs invisibles là où la distance à la zone jouable vaut Relief.LIMITE.
func _limite() -> void:
	var corps := StaticBody3D.new()
	corps.name = "Limite"
	corps.collision_layer = COUCHE_LIMITE
	corps.collision_mask = 0
	add_child(corps)
	var forme := BoxShape3D.new()
	forme.size = Vector3(PAS_LIMITE + 1.4, 14.0, PAS_LIMITE + 1.4)
	var bande := PAS_LIMITE * 1.45     # assez large pour qu'il n'y ait pas de trou en diagonale
	var x := -940.0
	while x < 320.0:
		var z := -680.0
		while z < 420.0:
			var d := Relief.distance_hors_jeu(x, z)
			if d >= Relief.LIMITE and d < Relief.LIMITE + bande:
				var cs := CollisionShape3D.new()
				cs.shape = forme
				cs.position = Vector3(x, Relief.hauteur(x, z) + 4.0, z)
				corps.add_child(cs)
			elif d > Relief.LIMITE + 60.0:
				z += PAS_LIMITE * 6.0     # loin de la limite : on avance plus vite
				continue
			z += PAS_LIMITE
		x += PAS_LIMITE


# ---------------------------------------------------------------- rideaux d'arbres

## Les collines autour des régions se couvrent d'arbres serrés : on ne voit jamais un grand vide,
## et les lignes de vue se ferment sur des lisières. Rien ne pousse dans la zone jouable elle-même
## (les régions ont leur propre végétation), ni sur les passages, ni dans la rivière.
func _rideaux_d_arbres() -> void:
	var chene := maillage_modele(CHENE_LOIN)
	var cerisier := maillage_modele(CERISIER_LOIN)
	if chene == null:
		return
	var tronc := CylinderShape3D.new()
	tronc.radius = 0.55
	tronc.height = 6.0
	var lisiere := 0
	var pentes := 0
	var essais := 0
	while (lisiere < NB_LISIERE or pentes < NB_PENTES) and essais < 90000:
		essais += 1
		var p := Vector2(_hasard.randf_range(-1000.0, 1000.0), _hasard.randf_range(-1000.0, 1000.0))
		var d := Relief.distance_hors_jeu(p.x, p.y)
		# Lisière serrée dès le bord des régions (elle cache la limite et les montagnes la prolongent),
		# puis des bois de plus en plus clairsemés en montant.
		if d < 3.0:
			continue
		if d < 110.0:
			if lisiere >= NB_LISIERE:
				continue
		elif pentes >= NB_PENTES or _hasard.randf() > 1.0 - 0.8 * smoothstep(110.0, 520.0, d):
			continue
		if absf(p.x - Relief.riviere_x(p.y)) < 24.0 or Relief.distance_ponts(p.x, p.y) < 26.0:
			continue
		var h := Relief.hauteur(p.x, p.y)
		if h > LIMITE_ARBRES or h < Relief.RIVIERE_EAU + 1.0:
			continue
		# Près des Jardins, des cerisiers en fleurs ; ailleurs surtout des chênes.
		var pres_jardins := p.distance_to(Relief.JARDINS) < 420.0
		var m: Mesh = cerisier if cerisier and (pres_jardins and _hasard.randf() < 0.6 or _hasard.randf() < 0.08) else chene
		var boite := m.get_aabb()
		var hauteur := _hasard.randf_range(9.0, 15.0) * (1.0 - 0.35 * smoothstep(40.0, LIMITE_ARBRES, h))
		var s := hauteur / boite.size.y
		var b := _ry(_hasard.randf() * TAU).scaled(Vector3(s, s * _hasard.randf_range(0.9, 1.15), s))
		var decal := Vector3(boite.get_center().x, boite.position.y, boite.get_center().z)
		_planter(m == cerisier, d < Relief.LIMITE + 50.0, Transform3D(b, Vector3(p.x, h - 0.4, p.y) - b * decal))
		# Les arbres que le joueur peut atteindre (avant la limite) ont un tronc solide.
		if d < Relief.LIMITE + 3.0:
			_solide(tronc, Transform3D(Basis(), Vector3(p.x, h + 2.5, p.y)))
		if d < 110.0:
			lisiere += 1
		else:
			pentes += 1


# ---------------------------------------------------------------- campagne de la Cité

## Vrai si la campagne peut pousser en p : entre les remparts et le bord de la région, loin des routes,
## des passages, de la Porte de l'Ouest (ferme, relais des chevaux) et du pied de l'escalier.
func _champ_libre(p: Vector2, marge := 0.0) -> bool:
	if maxf(absf(p.x), absf(p.y)) < 116.0 + marge:
		return false
	if Relief.exces("cite", p) > -4.0 - marge:
		return false
	if p.x < -88.0 and absf(p.y) < 62.0:
		return false
	if PlanLieux.occupe(p, marge):
		return false
	if Relief.distance_routes(p.x, p.y) < 10.0 + marge or Relief.distance_ponts(p.x, p.y) < 16.0 + marge:
		return false
	return p.distance_to(Relief.ESCALIER_BAS) > 24.0 + marge


func _campagne() -> void:
	# Bosquets de chênes, avec quelques cerisiers.
	for i in 22:
		var c := Vector2.ZERO
		var trouve := false
		for essai in 40:
			var a := _hasard.randf() * TAU
			c = Vector2(cos(a), sin(a)) * _hasard.randf_range(128.0, 196.0)
			if _champ_libre(c, 6.0):
				trouve = true
				break
		if not trouve:
			continue
		for k in 3 + _hasard.randi() % 5:
			var p := c + Vector2.from_angle(_hasard.randf() * TAU) * _hasard.randf_range(0.0, 11.0)
			if not _champ_libre(p, 1.0):
				continue
			var pied := Vector3(p.x, Relief.hauteur(p.x, p.y) - 0.2, p.y)
			if _hasard.randf() < 0.25:
				_cerisier(pied, _hasard.randf_range(0.9, 1.3))
			else:
				_chene(pied, _hasard.randf_range(1.0, 1.6))
	if not kit_present():
		return
	# Haies de buissons, en lignes un peu tordues.
	for i in 16:
		var a := _hasard.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * _hasard.randf_range(124.0, 190.0)
		var dir := Vector2.from_angle(a + PI * 0.5 + _hasard.randf_range(-0.5, 0.5))
		for k in 10 + _hasard.randi() % 12:
			p += dir * _hasard.randf_range(1.6, 2.4)
			dir = dir.rotated(_hasard.randf_range(-0.12, 0.12))
			if not _champ_libre(p):
				continue
			var nom := "buisson_fleuri" if _hasard.randf() < 0.3 else "buisson"
			_nature(nom, Vector3(p.x, Relief.hauteur(p.x, p.y) - 0.1, p.y), _hasard.randf_range(1.4, 2.2), _hasard.randf() * TAU, 140.0)
	# Herbes hautes, fleurs et rochers semés dans les prés.
	var faites := 0
	var essais := 0
	while faites < 1500 and essais < 6000:
		essais += 1
		var a := _hasard.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * _hasard.randf_range(116.0, 205.0)
		if not _champ_libre(p):
			continue
		faites += 1
		var pied := Vector3(p.x, Relief.hauteur(p.x, p.y) - 0.05, p.y)
		if faites % 40 == 0:
			_nature(KIT_ROCHERS[_hasard.randi() % 3], pied - Vector3(0, 0.2, 0), _hasard.randf_range(0.6, 1.6), _hasard.randf() * TAU, 160.0)
		elif faites % 6 == 0:
			_nature("fleurs_1" if faites % 12 else "fleurs_2", pied, 0.0, _hasard.randf() * TAU, 55.0, Color.WHITE, _hasard.randf_range(0.7, 1.1), false)
		else:
			_nature(KIT_HERBES[_hasard.randi() % KIT_HERBES.size()], pied, 0.0, _hasard.randf() * TAU, 55.0,
					Color.WHITE, _hasard.randf_range(0.9, 1.5), false)


## Range un arbre de décor dans son paquet. `approchable` : le joueur peut venir près, il faut alors les deux
## versions (arbre léger de près, silhouette au loin) ; sinon la silhouette suffit toujours.
func _planter(cerisier: bool, approchable: bool, t: Transform3D) -> void:
	var pas := PAQUET_LISIERE if approchable else PAQUET_DECOR
	var cle := "%s:%s:%d:%d" % [cerisier, approchable, floori(t.origin.x / pas), floori(t.origin.z / pas)]
	if not _bois.has(cle):
		_bois[cle] = {"cerisier": cerisier, "approchable": approchable, "t": []}
	_bois[cle]["t"].append(t)


func _construire_bois() -> void:
	for cle: String in _bois:
		var bois: Dictionary = _bois[cle]
		var leger := maillage_modele(CERISIER_LOIN if bois["cerisier"] else CHENE_LOIN)
		var silhouette := maillage_modele(CERISIER_SILHOUETTE if bois["cerisier"] else CHENE_SILHOUETTE)
		if silhouette == null:
			silhouette = leger
		var boite: AABB = Portee.mesurer(leger, bois["t"])[0]
		var loin := _paquet_bois(silhouette, bois["t"], boite)
		if bois["approchable"] and silhouette != leger:
			var pres := _paquet_bois(leger, bois["t"], boite)
			var rayon := boite.size.length() * 0.5
			Portee.regler(pres, DISTANCE_SILHOUETTE, rayon, Portee.Mode.JUSQUA, 3.0, true)
			Portee.regler(loin, DISTANCE_SILHOUETTE, rayon, Portee.Mode.A_PARTIR, 3.0, true)
	_bois.clear()


## Les deux versions d'un paquet ont la même boîte : elles se relaient exactement à la même distance.
func _paquet_bois(m: Mesh, liste: Array, boite: AABB) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = m
	multi.instance_count = liste.size()
	for i in liste.size():
		multi.set_instance_transform(i, liste[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multi
	instance.custom_aabb = boite
	if garder_lots:
		instance.set_meta("lots", [liste, []])
	add_child(instance)
	return instance


# ---------------------------------------------------------------- montagnes lointaines

## Une couronne de crêtes au-delà du terrain, en couleurs de lointain (bleu-violet, sommets dorés par
## le couchant) : peinte dans les sommets du maillage, sans lumière ni ombre, très bon marché.
func _montagnes_lointaines() -> void:
	var cretes := FastNoiseLite.new()
	cretes.seed = 77
	cretes.frequency = 2.2
	cretes.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	cretes.fractal_octaves = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 320
	var anneaux := 8
	var pied := Color("6e5a8e")
	var lointain := Color("b59ac2")
	var sommet_dore := Color("f0b48a")
	for j in anneaux:
		var t := float(j) / (anneaux - 1)
		var r := lerpf(HORIZON_DEBUT, HORIZON_FIN, t)
		for i in n + 1:
			var a := TAU * i / n
			var dir := Vector2(cos(a), sin(a))
			var c := cretes.get_noise_2d(dir.x * (1.0 + t), dir.y * (1.0 + t)) * 0.5 + 0.5
			# Les rangées du fond sont plus hautes : on voit plusieurs plans de montagnes.
			var y := lerpf(40.0, 260.0 + 420.0 * t, c) * (0.25 + 0.75 * smoothstep(0.0, 0.25, t))
			var couleur := pied.lerp(lointain, t).lerp(sommet_dore, clampf((c - 0.55) * 1.6, 0.0, 0.6) * (1.0 - t * 0.5))
			st.set_color(couleur)
			st.add_vertex(Vector3(dir.x * r, y - 30.0, dir.y * r))
	for j in anneaux - 1:
		for i in n:
			var a := j * (n + 1) + i
			var b := a + 1
			var c := a + (n + 1)
			var d := c + 1
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true      # la brume est déjà peinte dans les couleurs
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "MontagnesLointaines"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
