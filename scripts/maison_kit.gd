class_name MaisonKit
extends RefCounted
## Maisons de la Cité assemblées avec le kit modulaire « Medieval Village MegaKit » (Quaternius, CC0) :
## murs de 2 m, étages de 3 m, portes, fenêtres, volets, planchers, escaliers, toits de tuiles rondes.
##
## Chaque maison est une vraie maison : la porte d'entrée est ouverte, on peut entrer au rez-de-chaussée,
## et dans les maisons assez profondes un escalier mène aux étages (planchers solides, murs solides).
## Quelques maisons sont meublées et éclairées de l'intérieur.
##
## Rendu : toutes les pièces identiques d'un même quartier (carré de 40 m) sont dessinées en une fois
## (MultiMesh). L'enduit des murs et les tuiles des toits prennent une teinte par maison
## (couleur d'instance), aux couleurs pastel de LIFE.
##
## Repère d'une maison : façade (porte) vers +Z, largeur W selon X, profondeur L selon Z, sol à y = 0.

const DOSSIER := "res://modeles/kit_village/"
const ETAGE := 3.0
const QUARTIER := 40.0
## Tailles possibles (largeur sur rue × profondeur), qui ont un toit dans le kit.
const TAILLES := [Vector2i(4, 4), Vector2i(4, 6), Vector2i(4, 8), Vector2i(6, 4), Vector2i(6, 6), Vector2i(6, 8),
		Vector2i(6, 10), Vector2i(8, 8), Vector2i(8, 10)]
const ENDUITS := [Color("fff6ea"), Color("f3e4f6"), Color("e6e9fb"), Color("fbe6ec"), Color("eef2e2"), Color("f7ecd6")]
const TUILES := [Color(1, 1, 1), Color(0.95, 0.85, 0.85), Color(0.78, 0.66, 0.95), Color(0.7, 0.62, 0.86), Color(1.0, 0.9, 0.8)]

## Les matériaux qui prennent la teinte de la maison.
const TEINTABLES := ["MI_Plaster", "MI_RoundTiles"]

## Au-delà de cette distance (en qualité haute, voir Portee), un quartier est remplacé par des maisons très
## simples : un bloc par étage de même couleur, un toit, des fenêtres peintes.
const DISTANCE_LOIN := 85.0
## Couleurs moyennes des textures du kit, pour que les deux versions aient la même teinte.
const MOYENNE_ENDUIT := Color("af9e7f")
const MOYENNE_PIERRE := Color("887a68")
const MOYENNE_TUILES := Color("b35530")
const FENETRE_LOIN := Color("5a4a4a")

static var _formes := {}
static var _pieces := {}
static var _materiaux := {}
static var _verrou := Mutex.new()

var _b: Batisseur
var _lots := {}      # "quartier|pièce|détail" -> {maillage, t: [], c: []}
var _quartier := Vector2i.ZERO
var nb_maisons := 0
var nb_meublees := 0


func _init(batisseur: Batisseur) -> void:
	_b = batisseur


static func kit_present() -> bool:
	return ResourceLoader.exists(DOSSIER + "Wall_Plaster_Straight.gltf")


## Maillage d'une pièce du kit, avec des matériaux partagés entre toutes les pièces
## (l'enduit et les tuiles acceptent la couleur d'instance).
static func piece(nom: String) -> Mesh:
	_verrou.lock()
	var m: Mesh = _pieces.get(nom)
	_verrou.unlock()
	if m:
		return m
	var chemin := DOSSIER + nom + ".gltf"
	if not ResourceLoader.exists(chemin):
		push_warning("Pièce du kit manquante : " + nom)
		return null
	var scene := (load(chemin) as PackedScene).instantiate()
	var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var source := mi.mesh as ArrayMesh
	var copie := ArrayMesh.new()
	for i in source.get_surface_count():
		copie.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(i))
		var mat := source.surface_get_material(i)
		copie.surface_set_material(copie.get_surface_count() - 1, _materiau_partage(mat))
	scene.free()
	_verrou.lock()
	_pieces[nom] = copie
	_verrou.unlock()
	return copie


static func _materiau_partage(mat: Material) -> Material:
	if mat == null:
		return null
	var nom := mat.resource_name
	_verrou.lock()
	var partage: Material = _materiaux.get(nom)
	if partage == null:
		partage = mat.duplicate()
		if partage is BaseMaterial3D and nom in TEINTABLES:
			(partage as BaseMaterial3D).vertex_color_use_as_albedo = true
			(partage as BaseMaterial3D).vertex_color_is_srgb = true
		_materiaux[nom] = partage
	_verrou.unlock()
	return partage


func _poser(nom: String, t: Transform3D, teinte := Color.WHITE, detail := false) -> void:
	var m := piece(nom)
	if m == null:
		return
	var q := _quartier
	var cle := "%d,%d|%s|%s" % [q.x, q.y, nom, detail]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": m, "t": [], "c": [], "detail": detail, "boite": _boite_quartier(q)}
	_lots[cle]["t"].append(t)
	_lots[cle]["c"].append(teinte)


## Construit les MultiMesh (à appeler une fois toutes les maisons posées).
func terminer() -> void:
	for cle in _lots:
		var lot: Dictionary = _lots[cle]
		var liste: Array = lot["t"]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = lot["maillage"]
		multi.instance_count = liste.size()
		for i in liste.size():
			multi.set_instance_transform(i, liste[i])
			multi.set_instance_color(i, lot["c"][i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		if _b.etape == 1:
			instance.material_override = _b._gris
		# Tous les lots d'un quartier ont la même boîte : ils passent à la version lointaine au même moment.
		instance.custom_aabb = lot["boite"]
		if Batisseur.garder_lots:
			instance.set_meta("lots", [liste, (lot["c"] as Array).map(func(c: Color) -> Color: return c.srgb_to_linear())])
		var rayon: float = (lot["boite"] as AABB).size.length() * 0.5
		if lot.get("loin", false):
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Portee.regler(instance, DISTANCE_LOIN, rayon, Portee.Mode.A_PARTIR, 3.0, true)
		elif lot["detail"]:
			# Les petits détails (volets, portes, meubles, lierre) disparaissent de loin.
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Portee.regler(instance, 90.0, rayon, Portee.Mode.JUSQUA, 5.0)
		else:
			Portee.regler(instance, DISTANCE_LOIN, rayon, Portee.Mode.JUSQUA, 3.0, true)
		_b.add_child(instance)
	_lots.clear()


## Boîte commune à tout ce qui est posé dans un quartier (les maisons débordent un peu du carré).
static func _boite_quartier(q: Vector2i) -> AABB:
	return AABB(Vector3(q.x * QUARTIER - 9.0, -1.0, q.y * QUARTIER - 9.0), Vector3(QUARTIER + 18.0, 19.0, QUARTIER + 18.0))


## Ajoute une forme simple à la version lointaine du quartier (une seule teinte par forme).
func _poser_loin(forme: String, t: Transform3D, teinte: Color) -> void:
	_verrou.lock()
	if _formes.is_empty():
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.9
		var mur := BoxMesh.new()
		mur.material = mat
		var toit := PrismMesh.new()
		toit.material = mat
		var fenetre := QuadMesh.new()
		fenetre.material = mat
		_formes = {"mur": mur, "toit": toit, "fenetre": fenetre}
	var m: Mesh = _formes[forme]
	_verrou.unlock()
	var q := _quartier
	var cle := "%d,%d|loin|%s" % [q.x, q.y, forme]
	if not _lots.has(cle):
		_lots[cle] = {"maillage": m, "t": [], "c": [], "detail": false, "loin": true, "boite": _boite_quartier(q)}
	_lots[cle]["t"].append(t)
	_lots[cle]["c"].append(teinte)


# ---------------------------------------------------------------- une maison

## Pose une maison. `base` : transformation (origine au sol, au centre ; façade vers +Z).
func maison(base: Transform3D, taille: Vector2i, etages: int, h: RandomNumberGenerator) -> void:
	nb_maisons += 1
	# Toute la maison appartient au même quartier, même si elle déborde : elle change de version d'un bloc.
	_quartier = Vector2i(floori(base.origin.x / QUARTIER), floori(base.origin.z / QUARTIER))
	var w := taille.x
	var l := taille.y
	var enduit: Color = ENDUITS[h.randi() % ENDUITS.size()]
	var tuiles: Color = TUILES[h.randi() % TUILES.size()]
	var rez_pierre := h.randf() < 0.45
	var colombages := h.randf() < 0.5
	var volets := h.randf() < 0.65
	var colonnes := w / 2
	var escalier := etages >= 2 and l >= 8
	var col_escalier := colonnes - 1
	var col_porte := h.randi() % colonnes
	if escalier and col_porte == col_escalier:
		col_porte = maxi(0, col_escalier - 1)
	var porte_ronde := h.randf() < 0.6
	var style_fenetre: String = ["Wide_Round", "Thin_Round", "Wide_Flat"][h.randi() % 3]

	for e in etages:
		var y := e * ETAGE
		var pierre := e == 0 and rez_pierre
		var prefixe := "Wall_UnevenBrick_" if pierre else "Wall_Plaster_"
		# Les quatre côtés : [rotation, nombre de modules, position du module k].
		for cote in 4:
			var n := colonnes if cote % 2 == 0 else l / 2
			for k in n:
				var t := _module(base, cote, k, w, l, y)
				var nom := "Straight"
				var fenetre := ""
				if cote == 0 and e == 0 and k == col_porte:
					nom = "Door_Round" if porte_ronde else "Door_Flat"
				else:
					var tirage := h.randf()
					var chance := 0.85 if cote == 0 else (0.45 if cote == 2 else 0.35)
					if tirage < chance:
						var s: String = style_fenetre if cote == 0 else ["Thin_Round", style_fenetre][h.randi() % 2]
						nom = "Window_" + s
						fenetre = s
					elif not pierre and colombages and e > 0:
						nom = "WoodGrid"
				_poser(prefixe + nom, t, enduit)
				if fenetre != "":
					var cadre := "Window_%s1" % fenetre
					_poser(cadre, t)
					_poser_loin("fenetre", t * Transform3D(Basis.from_scale(Vector3(0.75 if "Thin" in fenetre else 1.4, 1.4, 1.0)),
							Vector3(0, 1.75, 0.2)), FENETRE_LOIN)
					if volets and cote == 0 and h.randf() < 0.7:
						_poser("WindowShutters_%s_%s" % [fenetre, "Open" if h.randf() < 0.75 else "Closed"], t, Color.WHITE, true)
				if nom.begins_with("Door"):
					# Porte ouverte vers l'intérieur : on peut entrer.
					var battant := t * Transform3D(Basis(Vector3.UP, 1.45), Vector3(-0.58, 0, -0.1))
					_poser("Door_1_Round" if porte_ronde else "Door_1_Flat", battant, Color.WHITE, true)
		# Poteaux d'angle.
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_poser("Corner_Exterior_Wood", base * Transform3D(Basis(), Vector3(sx * w * 0.5, y, sz * l * 0.5)))
		# Planchers : carrelage au rez-de-chaussée, bois aux étages (troués au-dessus de l'escalier).
		var sol_rez: String = ["Floor_RedBrick", "Floor_UnevenBrick", "Floor_WoodLight"][h.randi() % 3]
		for cx in colonnes:
			for cz in l / 2:
				var px := -w * 0.5 + 1.0 + cx * 2.0
				var pz := -l * 0.5 + 1.0 + cz * 2.0
				if e > 0 and escalier and cx == col_escalier and pz > l * 0.5 - 6.0:
					continue
				_poser(sol_rez if e == 0 else "Floor_WoodDark", base * Transform3D(Basis(), Vector3(px, y + 0.02, pz)))
		if escalier and e < etages - 1:
			var z0 := l * 0.5 - 1.65
			var xs := w * 0.5 - 1.1
			_poser("Stair_Interior_Solid", base * Transform3D(Basis(), Vector3(xs, y, z0)), Color.WHITE, true)
			# Rampe invisible (une boîte inclinée suit les marches).
			var bas := Vector3(xs, y + 0.05, z0 + 0.3)
			var haut := Vector3(xs, y + ETAGE, z0 - 3.7)
			var d := haut - bas
			var bt := Basis.looking_at(-d.normalized(), Vector3.UP)
			_b._boite_solide(Vector3(1.7, 0.12, d.length() + 0.2), base * Transform3D(bt, (bas + haut) * 0.5 - bt.y * 0.06))
			_b._boite_solide(Vector3(1.7, 0.12, 0.8), base * Transform3D(Basis(), Vector3(xs, y + ETAGE - 0.06, z0 - 4.0)))
		_collisions_etage(base, w, l, y, e, col_porte, escalier, etages)

	# Toit et pignons.
	var haut_murs := etages * ETAGE
	# Version lointaine : rez-de-chaussée en pierre ou en enduit, étages, toit.
	var h_pierre := ETAGE if rez_pierre else 0.0
	if rez_pierre:
		_poser_loin("mur", base * Transform3D(Basis.from_scale(Vector3(w + 0.2, h_pierre, l + 0.2)), Vector3(0, h_pierre * 0.5, 0)), MOYENNE_PIERRE)
	if haut_murs > h_pierre:
		_poser_loin("mur", base * Transform3D(Basis.from_scale(Vector3(w + 0.2, haut_murs - h_pierre, l + 0.2)),
				Vector3(0, (haut_murs + h_pierre) * 0.5, 0)), MOYENNE_ENDUIT * enduit)
	_poser_loin("toit", base * Transform3D(Basis.from_scale(Vector3(w + 2.2, 5.6, l + 2.0)), Vector3(0, haut_murs + 2.05, 0)), MOYENNE_TUILES * tuiles)
	_poser("Roof_RoundTiles_%dx%d" % [w, l], base * Transform3D(Basis(), Vector3(0, haut_murs, 0)), tuiles)
	_poser("Roof_Front_Brick%d" % w, base * Transform3D(Basis(), Vector3(0, haut_murs, l * 0.5)), enduit)
	_poser("Roof_Front_Brick%d" % w, base * Transform3D(Basis(Vector3.UP, PI), Vector3(0, haut_murs, -l * 0.5)), enduit)
	if h.randf() < 0.6:
		var cx := (w * 0.5 - 1.2) * (1.0 if h.randf() < 0.5 else -1.0)
		var pente := 4.89 / (w * 0.5 + 1.1)
		var y_toit := haut_murs + 4.89 - absf(cx) * pente
		_poser("Prop_Chimney", base * Transform3D(Basis(), Vector3(cx, y_toit - 1.6, -l * 0.25)))
	# Lierre sur la façade.
	if h.randf() < 0.45:
		var k := h.randi() % colonnes
		var vigne: String = ["Prop_Vine1", "Prop_Vine2", "Prop_Vine4", "Prop_Vine5", "Prop_Vine6", "Prop_Vine9"][h.randi() % 6]
		_poser(vigne, base * Transform3D(Basis(), Vector3(-w * 0.5 + 1.0 + k * 2.0, minf(haut_murs, 6.0) - 0.2, l * 0.5 + 0.1)), Color.WHITE, true)
	# Un tonneau, une caisse devant certaines maisons.
	if h.randf() < 0.3:
		var cote := 1.0 if col_porte < colonnes / 2.0 else -1.0
		_poser("Prop_Crate", base * Transform3D(Basis(Vector3.UP, h.randf() * 0.6), Vector3(cote * (w * 0.5 - 0.8), 0, l * 0.5 + 0.75)), Color.WHITE, true)
		_b._boite_solide(Vector3(1.0, 1.0, 1.0), base * Transform3D(Basis(), Vector3(cote * (w * 0.5 - 0.8), 0.5, l * 0.5 + 0.75)))
	if h.randf() < 0.4:
		_interieur(base, w, l, etages, escalier, col_porte, h)


## Transformation du module k d'un côté (0 = façade, 1 = droite +X, 2 = arrière, 3 = gauche).
func _module(base: Transform3D, cote: int, k: int, w: int, l: int, y: float) -> Transform3D:
	match cote:
		0:
			return base * Transform3D(Basis(), Vector3(-w * 0.5 + 1.0 + k * 2.0, y, l * 0.5))
		1:
			return base * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(w * 0.5, y, l * 0.5 - 1.0 - k * 2.0))
		2:
			return base * Transform3D(Basis(Vector3.UP, PI), Vector3(w * 0.5 - 1.0 - k * 2.0, y, -l * 0.5))
		_:
			return base * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-w * 0.5, y, -l * 0.5 + 1.0 + k * 2.0))


## Murs solides (avec l'ouverture de la porte) et plancher solide de l'étage.
## Les étages sans escalier n'ont pas besoin de collisions (on ne peut pas y monter).
func _collisions_etage(base: Transform3D, w: int, l: int, y: float, e: int, col_porte: int, escalier: bool, etages: int) -> void:
	if e > 0 and not escalier:
		return
	var ep := 0.2
	var hm := ETAGE
	# Façade : de part et d'autre de la porte, et le linteau.
	if e == 0:
		var xp := -w * 0.5 + 1.0 + col_porte * 2.0
		var g := xp - 0.62 - (-w * 0.5)
		var d := w * 0.5 - (xp + 0.62)
		if g > 0.01:
			_b._boite_solide(Vector3(g, hm, ep), base * Transform3D(Basis(), Vector3(-w * 0.5 + g * 0.5, y + hm * 0.5, l * 0.5 - ep * 0.5)))
		if d > 0.01:
			_b._boite_solide(Vector3(d, hm, ep), base * Transform3D(Basis(), Vector3(w * 0.5 - d * 0.5, y + hm * 0.5, l * 0.5 - ep * 0.5)))
		_b._boite_solide(Vector3(1.24, 0.6, ep), base * Transform3D(Basis(), Vector3(xp, y + 2.7, l * 0.5 - ep * 0.5)))
	else:
		_b._boite_solide(Vector3(w, hm, ep), base * Transform3D(Basis(), Vector3(0, y + hm * 0.5, l * 0.5 - ep * 0.5)))
	_b._boite_solide(Vector3(w, hm, ep), base * Transform3D(Basis(), Vector3(0, y + hm * 0.5, -l * 0.5 + ep * 0.5)))
	for s: float in [-1.0, 1.0]:
		_b._boite_solide(Vector3(ep, hm, l), base * Transform3D(Basis(), Vector3(s * (w * 0.5 - ep * 0.5), y + hm * 0.5, 0)))
	# Plancher de l'étage au-dessus (sauf le trou de l'escalier).
	if escalier and e < etages - 1:
		var yp := y + ETAGE - 0.06
		if w > 2:
			_b._boite_solide(Vector3(w - 2.0, 0.12, l), base * Transform3D(Basis(), Vector3(-1.0, yp, 0)))
		var reste := l - 6.0
		if reste > 0.01:
			_b._boite_solide(Vector3(2.0, 0.12, reste), base * Transform3D(Basis(), Vector3(w * 0.5 - 1.0, yp, -l * 0.5 + reste * 0.5)))


## Quelques meubles (blocs de bois) et une lumière chaude : la maison paraît habitée.
func _interieur(base: Transform3D, w: int, l: int, etages: int, escalier: bool, col_porte: int, h: RandomNumberGenerator) -> void:
	nb_meublees += 1
	var b := base.basis
	var o := func(p: Vector3) -> Vector3: return base * p
	# Table et deux bancs, au fond du rez-de-chaussée (côté opposé à l'escalier).
	var tx := -w * 0.5 + 1.4 if escalier or w <= 4 else -0.8
	var tz := -l * 0.5 + 1.6
	_b._bloc(Vector3(1.4, 0.08, 0.8), o.call(Vector3(tx, 0.78, tz)), "bois", true, b)
	for lx: float in [-0.6, 0.6]:
		for lz: float in [-0.3, 0.3]:
			_b._bloc(Vector3(0.08, 0.74, 0.08), o.call(Vector3(tx + lx, 0.37, tz + lz)), "bois", false, b)
	for s: float in [-1.0, 1.0]:
		_b._bloc(Vector3(1.3, 0.06, 0.3), o.call(Vector3(tx, 0.45, tz + s * 0.7)), "bois", false, b)
		_b._bloc(Vector3(1.2, 0.42, 0.06), o.call(Vector3(tx, 0.21, tz + s * 0.7)), "bois", false, b)
	# Une nappe violette et une bougie.
	_b._bloc(Vector3(0.5, 0.01, 0.82), o.call(Vector3(tx, 0.83, tz)), "etendard", false, b)
	_b._bloc(Vector3(0.06, 0.16, 0.06), o.call(Vector3(tx, 0.92, tz)), "verre_lanterne", false, b)
	# Étagère contre le mur du fond et caisses dans un coin.
	_b._bloc(Vector3(1.6, 1.9, 0.35), o.call(Vector3(w * 0.5 - 1.1 if not escalier else -w * 0.5 + 1.0, 0.95, -l * 0.5 + 0.4)), "bois", true, b)
	_poser("Prop_Crate", base * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-w * 0.5 + 0.8, 0, l * 0.5 - 0.9)), Color.WHITE, true)
	# Un lit à l'étage, s'il est accessible.
	if escalier:
		var y := ETAGE
		var lx := -w * 0.5 + 1.3
		var lz := -l * 0.5 + 1.4
		_b._bloc(Vector3(1.2, 0.4, 2.0), o.call(Vector3(lx, y + 0.2, lz)), "bois", true, b)
		_b._bloc(Vector3(1.1, 0.15, 1.9), o.call(Vector3(lx, y + 0.47, lz)), "parchemin", false, b)
		_b._bloc(Vector3(1.12, 0.06, 1.2), o.call(Vector3(lx, y + 0.56, lz + 0.35)), "etendard", false, b)
		_b._bloc(Vector3(1.2, 0.9, 0.1), o.call(Vector3(lx, y + 0.45, lz - 1.0)), "bois", false, b)
	if _b.etape >= 3:
		_b._lumiere(o.call(Vector3(tx, 2.3, tz)), Color("ffb860"), 1.3, 6.5)
