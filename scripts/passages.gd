class_name Passages
extends Batisseur
## Les passages qui partent de la Cité (fiche projet, page « Les passages entre les lieux ») :
##   a · le Pont des Arches : un long pont de pierre blanche au-dessus de la rivière, bordé de lanternes,
##       vers la Forêt des Murmures ;
##   f · l'Escalier du Crépuscule : un escalier monumental de marbre, aux marches ourlées de lumière,
##       qui monte vers les Jardins du Crépuscule (dans l'histoire, il apparaît à la fin du chapitre 5 ;
##       ici il est visible pour les essais).
## Plus les routes depuis la place et la rivière.
##
## Les passages restent toujours chargés : ils sont légers, et c'est pendant qu'on les traverse
## que la région suivante se charge en arrière-plan (voir GestionZones).

const LARGEUR_PONT := 7.0
const VOLEES := 8                         # 32 m de dénivelé : 8 volées de 4 m
const MARCHES_PAR_VOLEE := 16             # 25 cm de hauteur par marche
const GIRON := 0.5                        # profondeur d'une marche
const DEPART := 6.0                       # palier de départ, avant la première volée
const ARRIVEE := 6.0                      # palier d'arrivée, sur le plateau des Jardins
const LARGEUR_ESCALIER := 7.0

var escalier_visible := true


func construire() -> void:
	_preparer(77)
	_routes()
	_pont_des_arches()
	if escalier_visible:
		_escalier_du_crepuscule()
	_pont_des_lucioles()
	_terminer()


# ---------------------------------------------------------------- routes et rivière

func _routes() -> void:
	for route in Relief.ROUTES:
		for i in route.size() - 1:
			var a: Vector2 = route[i]
			var b: Vector2 = route[i + 1]
			var d := b - a
			var base := Basis.looking_at(Vector3(d.x, 0, d.y).normalized(), Vector3.UP)
			var milieu := (a + b) * 0.5
			_bloc(Vector3(6.0, 0.3, d.length()), Vector3(milieu.x, -0.12, milieu.y), "paves", false, base)
			_objet(_cylindre(3.0, 3.0, 0.3, 20), "paves", Transform3D(Basis(), Vector3(b.x, -0.12, b.y)))
			# Lanternes le long de la route, d'un seul côté.
			var n := int(d.length() / 24.0)
			for k in n:
				var p := a + d * ((k + 0.5) / n)
				var cote := Vector2(-d.y, d.x).normalized() * 4.0
				_lanterne(Vector3(p.x + cote.x, 0, p.y + cote.y))
	# Le carrefour à la sortie de la Porte de l'Ouest : un poteau dont chaque flèche montre la vraie
	# direction de sa destination.
	var carrefour := Vector3(-116.5, 0, 9.5)
	_poteau(carrefour, [
		["Pont des Arches · Forêt des Murmures", Relief.PONT_EST],
		["Escalier du Crépuscule · Jardins du Crépuscule", Vector2(-118, -60)],
		["Cité de la Chrysalide", Vector2(-100, 13)],
	])
	# Bornes et petites lanternes le long des chemins, juste après le carrefour.
	for p: Vector2 in [Vector2(-119, -2), Vector2(-108.5, -3.5), Vector2(-122, -25), Vector2(-113, -24)]:
		_lanterne(Vector3(p.x, 0, p.y))
	_lumiere(carrefour + Vector3(0, 4.5, 0), Color("ffbf6a"), 1.5, 14.0)


## Poteau indicateur : une planche-flèche par destination [texte, point visé], tournée vers ce point.
func _poteau(pied: Vector3, destinations: Array) -> void:
	_colonne(0.24, 4.4, pied + Vector3(0, 2.2, 0), "bois", true)
	_boule(Vector3.ONE * 0.34, pied + Vector3(0, 4.45, 0), "or")
	var h := 3.9
	for d: Array in destinations:
		var cible: Vector2 = d[1]
		var dir := (Vector3(cible.x, 0, cible.y) - pied)
		dir.y = 0.0
		dir = dir.normalized()
		var base := Basis.looking_at(dir, Vector3.UP)   # -Z de base = vers la destination
		var longueur := 2.6
		var centre := pied + Vector3(0, h, 0) + dir * (longueur * 0.5 + 0.1)
		_bloc(Vector3(0.1, 0.55, longueur), centre, "bois", false, base)
		_prisme(Vector3(0.1, 0.55, 0.55), centre + dir * (longueur * 0.5 + 0.27), "bois", base * Basis(Vector3.RIGHT, -PI * 0.5))
		for cote: float in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = d[0]
			l.font_size = 30
			l.pixel_size = 0.004
			l.outline_size = 8
			l.modulate = Color("fff3d6")
			l.outline_modulate = Color("2a1844")
			l.double_sided = false
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.width = 560.0
			var normale := base.x * cote
			l.transform = Transform3D(Basis.looking_at(-normale, Vector3.UP), centre + normale * 0.07)
			add_child(l)
		h -= 0.75


## Mur invisible au-dessus d'une balustrade (de a à b, au niveau du sol de la balustrade) :
## au-dessus du vide, on ne peut pas sauter par-dessus.
func _mur_invisible(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var base := Basis.looking_at(d.normalized(), Vector3.UP)
	_boite_solide(Vector3(0.4, 3.0, d.length() + 0.3), Transform3D(base, (a + b) * 0.5 + Vector3(0, 2.6, 0)))


## Pendentif sous une pile suspendue dans le vide : cône de pierre la pointe en bas, boule d'or lumineuse.
func _pendentif(haut: Vector3, largeur: float, longueur: float) -> void:
	_cone(Vector3(largeur, longueur, largeur), haut - Vector3(0, longueur * 0.5, 0), "marbre", true, Basis(Vector3.RIGHT, PI) * _ry(PI * 0.25))
	_boule(Vector3.ONE * largeur * 0.3, haut - Vector3(0, longueur + largeur * 0.1, 0), "or_lumineux")


# ---------------------------------------------------------------- a · le Pont des Arches

func _pont_des_arches() -> void:
	var est := Relief.PONT_EST
	var ouest := Relief.PONT_OUEST
	var y := Relief.PONT_Y
	var z := est.y
	var longueur := est.x - ouest.x
	var cx := (est.x + ouest.x) * 0.5

	# Tablier pavé, corniches de marbre, balustrades.
	_bloc(Vector3(longueur, 0.6, LARGEUR_PONT), Vector3(cx, y - 0.3, z), "paves")
	for s: float in [-1.0, 1.0]:
		_bloc(Vector3(longueur, 0.5, 0.5), Vector3(cx, y - 0.65, z + s * (LARGEUR_PONT * 0.5 + 0.1)), "marbre", false)
		var a := Vector3(est.x, y, z + s * (LARGEUR_PONT * 0.5 - 0.25))
		var b := Vector3(ouest.x, y, z + s * (LARGEUR_PONT * 0.5 - 0.25))
		_balustrade(a, b)
		_mur_invisible(a, b)

	# Au-dessus du vide entre les deux îles : des arches suspendues, chaque pile finie par un pendentif.
	var hauteur := 11.0
	var bas := y - 0.6 - hauteur
	var arcade := Formes.arcade(15.0, hauteur, 11.0, 3.0, LARGEUR_PONT - 0.6)
	var n := int(ceil(longueur / 15.0))
	for k in n:
		var x := est.x - 7.5 - 15.0 * k
		if Relief.sur_ile(x, z, -4.0):
			continue      # au-dessus d'une île, le pont est posé au sol
		_lot(arcade, "marbre", Transform3D(Basis(), Vector3(x, bas, z)))
		for px: float in [x - 7.5, x + 7.5]:
			for s: float in [-1.0, 1.0]:
				_pendentif(Vector3(px, bas, z + s * (LARGEUR_PONT * 0.5 - 0.9)), 1.6, 5.0)

	# Lanternes de part et d'autre, en quinconce.
	var nb := 10
	for k in nb + 1:
		var x := est.x - longueur * k / nb
		var s := 1.0 if k % 2 == 0 else -1.0
		var p := Vector3(x, y, z + s * (LARGEUR_PONT * 0.5 - 0.9))
		_lanterne(p)
		if k % 3 == 0:
			_lumiere(p + Vector3(0, 3.95, 0), Color("ffbf6a"), 1.4, 11.0)

	# Portes d'entrée aux deux bouts, avec le nom du pont.
	var porte := Formes.arcade(LARGEUR_PONT + 2.0, 7.5, LARGEUR_PONT - 0.4, 4.0, 1.4)
	for x: float in [est.x, ouest.x]:
		_lot(porte, "marbre", Transform3D(_ry(PI * 0.5), Vector3(x, y, z)))
		_bloc(Vector3(1.6, 0.3, LARGEUR_PONT + 2.4), Vector3(x, y + 7.6, z), "or", false)
		for s: float in [-1.0, 1.0]:
			_boule(Vector3.ONE * 0.8, Vector3(x, y + 8.2, z + s * (LARGEUR_PONT * 0.5 + 0.4)), "or")
			_boite_solide(Vector3(1.4, 7.5, 1.2), Transform3D(Basis(), Vector3(x, y + 3.75, z + s * (LARGEUR_PONT * 0.5 + 0.4))))
	_etiquette("Pont des Arches", Vector3(est.x + 0.5, y + 9.6, z), 72)


# ---------------------------------------------------------------- f · l'Escalier du Crépuscule

## Un escalier monumental de marbre, du même style que le Pont des Arches : 8 volées de 16 marches
## posées sur de grosses piles, séparées par des paliers portés par des arches (jusqu'au fond de la
## gorge quand il passe au-dessus de la rivière). La magie du Crépuscule reste dans les détails :
## nez de marche lumineux, anneaux de lumière qu'on traverse sur les paliers, poussière dorée.
## Deux paliers servent de belvédère (bancs, fleurs) avec la vue sur la Cité.
func _escalier_du_crepuscule() -> void:
	_m["etendard"] = _pierre(Color("6b3c9e"), 0.9, 0.3, 1.0) if etape >= 2 else _gris
	var b2 := Relief.ESCALIER_BAS
	var h2 := Relief.ESCALIER_HAUT
	var bas := Vector3(b2.x, 0.0, b2.y)
	var haut := Vector3(h2.x, Relief.JARDINS_Y, h2.y)
	var plat := Vector3(haut.x - bas.x, 0, haut.z - bas.z)
	var dir := plat.normalized()
	var L := plat.length()
	var base := Basis.looking_at(dir, Vector3.UP)    # -Z = vers le haut de l'escalier
	var droite := base.x
	var W := LARGEUR_ESCALIER

	# Découpage le long de l'axe : départ, puis (volée, palier) × 7, volée, arrivée.
	var volee := MARCHES_PAR_VOLEE * GIRON
	var palier := (L - DEPART - ARRIVEE - VOLEES * volee) / (VOLEES - 1)
	var montee := Relief.JARDINS_Y / VOLEES
	var contremarche := montee / MARCHES_PAR_VOLEE
	var s := DEPART
	var y := 0.0
	# Palier de départ, au niveau de la route.
	_tablier(bas, dir, 0.0, DEPART, 0.0, base)
	for v in VOLEES:
		_volee(bas, dir, s, y, contremarche, base, droite)
		s += volee
		y += montee
		var longueur := palier if v < VOLEES - 1 else ARRIVEE
		_tablier(bas, dir, s, longueur, y, base)
		if v < VOLEES - 1:
			_arche_sous_palier(bas, dir, s, longueur, y, base)
			_decor_palier(bas, dir, s, longueur, y, base, droite, v)
		s += longueur

	# Pied de l'escalier : dalle ronde pavée, deux colonnes coiffées d'or lumineux, le nom.
	_objet(_cylindre(6.5, 6.7, 0.4, 32), "paves", Transform3D(Basis(), bas - Vector3(0, 0.15, 0)))
	for c: float in [-1.0, 1.0]:
		var pied := bas - dir * 2.0 + droite * c * (W * 0.5 + 1.2)
		_colonne(0.9, 5.0, pied + Vector3(0, 2.5, 0), "marbre", true)
		_bloc(Vector3(1.3, 0.4, 1.3), pied + Vector3(0, 0.2, 0), "pierre", false)
		_bloc(Vector3(1.2, 0.3, 1.2), pied + Vector3(0, 5.1, 0), "or", false)
		_boule(Vector3.ONE * 1.0, pied + Vector3(0, 5.75, 0), "or_lumineux")
		_massif(bas - dir * 4.5 + droite * c * (W * 0.5 + 2.6))
	_lumiere(bas + Vector3(0, 4.0, 0) - dir * 2.0, Color("ffcf80"), 1.3, 12.0)
	_etiquette("Escalier du Crépuscule", bas + Vector3(0, 7.4, 0) - dir * 2.0, 72)

	# Arrivée : seuil de pierre claire qui rejoint le belvédère des Jardins.
	_bloc(Vector3(W + 4.0, 1.2, 10), haut - Vector3(0, 0.6, 0) + dir * 4.0, "ruine")

	if etape >= 3:
		var poussiere := _quad_maillage(0.12, _mat_halo(Color(2.0, 1.5, 0.7)))
		for k in 5:
			var c := bas.lerp(haut, (k + 0.5) / 5.0) + Vector3(0, 2.5, 0)
			_particules(50, 8.0, c, Vector3(12, 3, 12), poussiere, Vector3(0, 0.15, 0), 0.3)


## Point de l'axe de l'escalier à la distance `s` du pied, à la hauteur `y`.
func _axe(bas: Vector3, dir: Vector3, s: float, y: float) -> Vector3:
	return bas + dir * s + Vector3(0, y, 0)


## Dessous d'un tronçon de l'escalier : (sol le plus bas, 0) s'il est au-dessus d'une île — piles et
## arches descendent jusqu'au terrain —, ou (y - 7, 1) s'il passe au-dessus du vide : elles pendent.
func _dessous(bas: Vector3, dir: Vector3, s: float, longueur: float, largeur: float, y: float) -> Vector2:
	var droite := dir.cross(Vector3.UP).normalized()
	var mini := INF
	for i in 6:
		for c: float in [-0.5, 0.0, 0.5]:
			var p := _axe(bas, dir, s + longueur * i / 5.0, 0.0) + droite * c * largeur
			if not Relief.sur_ile(p.x, p.z, -1.0):
				return Vector2(y - 7.0, 1.0)
			mini = minf(mini, Relief.hauteur(p.x, p.z))
	return Vector2(mini, 0.0)


## Une volée de marches posée sur sa pile, avec rampes sur balustres et collision en pente douce.
func _volee(bas: Vector3, dir: Vector3, s: float, y: float, contremarche: float, base: Basis, droite: Vector3) -> void:
	var W := LARGEUR_ESCALIER
	var volee := MARCHES_PAR_VOLEE * GIRON
	var montee := contremarche * MARCHES_PAR_VOLEE
	# La pile sous la volée, jusqu'au sol (un peu enterrée) avec une plinthe et un bandeau ;
	# au-dessus du vide, elle pend et finit par un pendentif.
	var dessous := _dessous(bas, dir, s, volee, W + 1.6, y)
	var sol := dessous.x - 1.0
	var h := y - 0.3 - sol
	if h > 0.2:
		var c := _axe(bas, dir, s + volee * 0.5, sol + h * 0.5)
		_bloc(Vector3(W + 1.6, h, volee + 0.4), c, "marbre", true, base)
		if dessous.y > 0.5:
			_pendentif(_axe(bas, dir, s + volee * 0.5, sol), 3.6, 9.0)
		else:
			_bloc(Vector3(W + 2.0, minf(h, 1.6), volee + 0.8), _axe(bas, dir, s + volee * 0.5, sol + minf(h, 1.6) * 0.5), "pierre", false, base)
		if h > 6.0:
			# Étendards violets sur les deux flancs des hautes piles.
			for cote: float in [-1.0, 1.0]:
				var p := _axe(bas, dir, s + volee * 0.5, y - 3.4) + droite * cote * (W * 0.5 + 0.85)
				_bloc(Vector3(0.08, 5.0, 2.2), p, "etendard", false, base)
				_bloc(Vector3(0.16, 0.2, 2.6), p + Vector3(0, 2.6, 0), "or", false, base)
				_boule(Vector3(0.4, 0.4, 0.4), p + Vector3(0, -2.75, 0), "or", base)
	# Les marches : chaque bloc descend jusqu'au dessus de la pile ; nez de marche lumineux.
	for k in MARCHES_PAR_VOLEE:
		var haut_marche := y + contremarche * (k + 1)
		var epaisseur := haut_marche - (y - 0.3)
		var c := _axe(bas, dir, s + GIRON * (k + 0.5), haut_marche - epaisseur * 0.5)
		_bloc(Vector3(W, epaisseur, GIRON + 0.02), c, "marbre", false, base)
		_bloc(Vector3(W - 0.9, 0.04, 0.07), _axe(bas, dir, s + GIRON * k + 0.05, haut_marche + 0.01), "lumiere", false, base)
	# Rampes : socle en pente et balustrade, de chaque côté.
	var a := _axe(bas, dir, s, y)
	var b := _axe(bas, dir, s + volee, y + montee)
	for cote: float in [-1.0, 1.0]:
		var d := droite * cote * (W * 0.5 - 0.25)
		_balustrade(a + d, b + d)
		_mur_invisible(a + d, b + d)
	# Collision : une rampe lisse (le personnage glisse dessus sans buter sur chaque marche).
	var pente := (b - a)
	var base_pente := Basis.looking_at(pente.normalized(), Vector3.UP)
	_boite_solide(Vector3(W, 0.4, pente.length() + 0.3), Transform3D(base_pente, (a + b) * 0.5 - base_pente.y * 0.2))


## Dalle d'un palier (ou du départ / de l'arrivée), pavée, bordée de marbre.
func _tablier(bas: Vector3, dir: Vector3, s: float, longueur: float, y: float, base: Basis) -> void:
	if longueur <= 0.0:
		return
	var W := LARGEUR_ESCALIER
	var c := _axe(bas, dir, s + longueur * 0.5, y)
	_bloc(Vector3(W, 0.6, longueur + 0.02), c - Vector3(0, 0.3, 0), "paves", true, base)
	for cote: float in [-1.0, 1.0]:
		_bloc(Vector3(0.5, 0.5, longueur), c + base.x * cote * (W * 0.5 + 0.1) - Vector3(0, 0.65, 0), "marbre", false, base)


## Arche sous un palier, du sol jusqu'au tablier (au-dessus de la rivière, elle plonge dans la gorge).
func _arche_sous_palier(bas: Vector3, dir: Vector3, s: float, longueur: float, y: float, base: Basis) -> void:
	var W := LARGEUR_ESCALIER
	var dessous := _dessous(bas, dir, s, longueur, W, y)
	var sol := dessous.x - 1.0
	var h := y - 0.6 - sol
	if h < 0.3:
		return
	var milieu := _axe(bas, dir, s + longueur * 0.5, 0.0)
	var base_arche := base * _ry(PI * 0.5)    # X local de l'arcade = le long de l'escalier
	var ouverture := minf(longueur - 4.0, 2.0 * (h - 2.6))
	if ouverture < 3.0:
		# Trop bas pour une arche : un simple mur plein.
		_bloc(Vector3(W - 0.4, h, longueur), Vector3(milieu.x, sol + h * 0.5, milieu.z), "marbre", false, base)
		return
	var naissance := h - ouverture * 0.5 - 1.6
	_lot(Formes.arcade(longueur, h, ouverture, naissance, W - 0.4), "marbre", Transform3D(base_arche, Vector3(milieu.x, sol, milieu.z)))
	# Au-dessus du vide : les piles de l'arche finissent par des pendentifs.
	if dessous.y > 0.5:
		for k: float in [-0.5, 0.5]:
			var p := milieu + dir * k * longueur
			for cote: float in [-1.0, 1.0]:
				_pendentif(Vector3(p.x, sol, p.z) + base.x * cote * (W * 0.5 - 0.9), 1.8, 5.5)


## Décor d'un palier : balustrades, lanternes, et selon le palier un anneau de lumière à traverser
## ou un belvédère (bancs tournés vers la vue, jardinières de fleurs).
func _decor_palier(bas: Vector3, dir: Vector3, s: float, longueur: float, y: float, base: Basis, droite: Vector3, v: int) -> void:
	var W := LARGEUR_ESCALIER
	for cote: float in [-1.0, 1.0]:
		var d := droite * cote * (W * 0.5 - 0.25)
		_balustrade(_axe(bas, dir, s, y) + d, _axe(bas, dir, s + longueur, y) + d)
		_mur_invisible(_axe(bas, dir, s, y) + d, _axe(bas, dir, s + longueur, y) + d)
	# Lanternes aux deux bouts, en quinconce ; une lumière sur deux paliers.
	for k in 2:
		var cote := 1.0 if (k + v) % 2 == 0 else -1.0
		var p := _axe(bas, dir, s + (1.2 if k == 0 else longueur - 1.2), y) + droite * cote * (W * 0.5 - 0.9)
		_lanterne(p)
		if k == 0 and v % 2 == 0:
			_lumiere(p + Vector3(0, 3.95, 0), Color("ffbf6a"), 1.3, 11.0)
	var milieu := _axe(bas, dir, s + longueur * 0.5, y)
	if v == 1 or v == 4:
		# Belvédère : deux bancs tournés vers la vue (vers la balustrade), et des jardinières.
		for cote: float in [-1.0, 1.0]:
			var pied := milieu + droite * cote * (W * 0.5 - 0.95)
			_banc(pied, Basis.looking_at(droite * cote, Vector3.UP) * _ry(PI))
			for k: float in [-1.0, 1.0]:
				_bloc(Vector3(0.9, 0.5, 1.6), pied + dir * k * 3.2 + Vector3(0, 0.25, 0), "pierre", true, base)
				_massif(pied + dir * k * 3.2 + Vector3(0, 0.2, 0))
	else:
		# Anneau de lumière qu'on traverse en montant.
		var c := milieu + Vector3(0, 3.4, 0)
		_tore(3.4, 3.7, c, "lumiere", base * Basis(Vector3.RIGHT, PI * 0.5))
		if v % 2 == 0:
			_lumiere(c, Color("ffcf80"), 1.0, 10.0)


# ---------------------------------------------------------------- le Pont des Lucioles

## De la Forêt des Murmures (au sol) au bord de l'île des Jardins, 32 m plus haut : une longue rampe
## de pierre claire aux « marches » de lumière, bordée de lanternes à lucioles. Posée sur des piles
## au-dessus de la forêt, suspendue au-dessus du vide.
func _pont_des_lucioles() -> void:
	var a2 := Relief.LUCIOLES_BAS
	var b2 := Relief.LUCIOLES_HAUT
	var W := Relief.LARGEUR_LUCIOLES
	var plat := Vector3(b2.x - a2.x, 0, b2.y - a2.y)
	var dir := plat.normalized()
	var L := plat.length()
	var base := Basis.looking_at(dir, Vector3.UP)
	var droite := base.x
	var pied := Vector3(a2.x, 0.0, a2.y)
	var rampe := L - 6.0                         # puis 6 m de palier d'arrivée, à niveau
	var haut_rampe := pied + dir * rampe + Vector3(0, Relief.JARDINS_Y, 0)
	var arrivee := Vector3(b2.x, Relief.JARDINS_Y, b2.y)
	var pente := haut_rampe - pied
	var base_pente := Basis.looking_at(pente.normalized(), Vector3.UP)

	# Tablier en pente, bordures de marbre, collision lisse ; palier d'arrivée.
	_bloc(Vector3(W, 0.6, pente.length() + 0.4), (pied + haut_rampe) * 0.5 - base_pente.y * 0.3, "paves", false, base_pente)
	_boite_solide(Vector3(W, 0.4, pente.length() + 0.3), Transform3D(base_pente, (pied + haut_rampe) * 0.5 - base_pente.y * 0.2))
	_bloc(Vector3(W + 0.8, 1.4, pente.length()), (pied + haut_rampe) * 0.5 - base_pente.y * 1.25, "marbre", false, base_pente)
	_bloc(Vector3(W, 0.6, 6.4), (haut_rampe + arrivee) * 0.5 - Vector3(0, 0.3, 0), "paves", true, base)
	# Bandes de lumière en travers du tablier, tous les 3 m : on monte sur des marches de lumière.
	var n := int(rampe / 3.0)
	for k in n:
		var p := pied.lerp(haut_rampe, (k + 0.5) / n)
		_bloc(Vector3(W - 1.0, 0.04, 0.12), p + base_pente.y * 0.02, "lumiere", false, base_pente)
	# Balustrades (et murs invisibles) des deux côtés.
	for cote: float in [-1.0, 1.0]:
		var d := droite * cote * (W * 0.5 - 0.25)
		_balustrade(pied + d, haut_rampe + d)
		_mur_invisible(pied + d, haut_rampe + d)
		_balustrade(haut_rampe + d, arrivee + d)
		_mur_invisible(haut_rampe + d, arrivee + d)

	# Piles : jusqu'au sol de la forêt, ou suspendues au-dessus du vide (avec pendentif).
	var piles := int(rampe / 12.0)
	for k in range(1, piles + 1):
		var p := pied.lerp(haut_rampe, float(k) / (piles + 0.5))
		var dessous := p.y - 1.9
		if Relief.sur_ile(p.x, p.z, -1.0):
			var sol := Relief.hauteur(p.x, p.z) - 0.5
			if dessous - sol > 0.5:
				_bloc(Vector3(W * 0.55, dessous - sol, 2.0), Vector3(p.x, (dessous + sol) * 0.5, p.z), "marbre", true, base)
				_bloc(Vector3(W * 0.7, 1.0, 2.6), Vector3(p.x, sol + 0.5, p.z), "pierre", false, base)
		else:
			_bloc(Vector3(W * 0.55, 5.0, 2.0), Vector3(p.x, dessous - 2.5, p.z), "marbre", false, base)
			_pendentif(Vector3(p.x, dessous - 5.0, p.z), 2.4, 7.0)

	# Lanternes à lucioles, en quinconce, et un peu de lumière.
	var nb := int(L / 10.0)
	for k in nb + 1:
		var t := float(k) / nb
		var s := minf(t * L, rampe)
		var p := pied + dir * (t * L) + Vector3(0, Relief.JARDINS_Y * s / rampe, 0)
		var cote := 1.0 if k % 2 == 0 else -1.0
		var q := p + droite * cote * (W * 0.5 - 0.9)
		_lanterne(q, "champignon")
		if k % 2 == 0:
			_lumiere(q + Vector3(0, 3.95, 0), Color("9fe6ff"), 1.1, 10.0)

	# Portes aux deux bouts, avec le nom du pont.
	var porte := Formes.arcade(W + 2.0, 7.0, W - 0.4, 3.8, 1.2)
	for bout: Vector3 in [pied - dir * 1.0, arrivee - dir * 0.6]:
		_lot(porte, "marbre", Transform3D(base, bout))
		for cote: float in [-1.0, 1.0]:
			_boule(Vector3.ONE * 0.7, bout + droite * cote * (W * 0.5 + 0.4) + Vector3(0, 7.6, 0), "champignon")
			_boite_solide(Vector3(1.2, 7.0, 1.2), Transform3D(base, bout + droite * cote * (W * 0.5 + 0.4) + Vector3(0, 3.5, 0)))
	_etiquette("Pont des Lucioles", pied - dir * 1.0 + Vector3(0, 9.0, 0), 64)
	_etiquette("Pont des Lucioles", arrivee - dir * 0.6 + Vector3(0, 9.0, 0), 64)

	if etape >= 3:
		var lucioles := _quad_maillage(0.1, _mat_halo(Color(0.7, 1.6, 1.2)))
		for k in 4:
			var c := pied.lerp(haut_rampe, (k + 0.5) / 4.0) + Vector3(0, 2.0, 0)
			_particules(40, 7.0, c, Vector3(6, 2.5, 10), lucioles, Vector3(0, 0.05, 0), 0.25)
