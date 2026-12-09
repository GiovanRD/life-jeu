class_name Passages
extends Batisseur
## Les passages qui partent de la Cité (fiche projet, page « Les passages entre les lieux ») :
##   a · le Pont des Arches : un long pont de pierre blanche au-dessus de la rivière, bordé de lanternes,
##       vers la Forêt des Murmures ;
##   f · l'Escalier du Crépuscule : un escalier de lumière qui monte vers les Jardins du Crépuscule
##       (dans l'histoire, il apparaît à la fin du chapitre 5 ; ici il est visible pour les essais).
## Plus les routes depuis la place et la rivière.
##
## Les passages restent toujours chargés : ils sont légers, et c'est pendant qu'on les traverse
## que la région suivante se charge en arrière-plan (voir GestionZones).

const LARGEUR_PONT := 7.0
const MARCHES := 128                      # 32 m de dénivelé, 25 cm par marche
const LARGEUR_ESCALIER := 6.0

var escalier_visible := true


func construire() -> void:
	_preparer(77)
	if etape >= 2:
		_m["marche"] = _lumineux(Color("fff4dd"), Color("ffcf80"), 0.9)
	else:
		_m["marche"] = _mat("lumiere")
	_routes()
	_riviere()
	_pont_des_arches()
	if escalier_visible:
		_escalier_du_crepuscule()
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


## La rivière qui coule dans sa gorge, du nord au sud de la carte.
func _riviere() -> void:
	var z := -1000.0
	while z < 1000.0:
		var a := Vector3(Relief.riviere_x(z), Relief.RIVIERE_EAU, z)
		var b := Vector3(Relief.riviere_x(z + 25.0), Relief.RIVIERE_EAU, z + 25.0)
		_bande_eau(a, b, 34.0)
		z += 25.0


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
		_balustrade(Vector3(est.x, y, z + s * (LARGEUR_PONT * 0.5 - 0.25)), Vector3(ouest.x, y, z + s * (LARGEUR_PONT * 0.5 - 0.25)))

	# Les arches, jusqu'au fond de la gorge.
	var bas := Relief.RIVIERE_FOND - 1.5
	var hauteur := (y - 0.6) - bas
	var arcade := Formes.arcade(15.0, hauteur, 11.0, hauteur - 8.0, LARGEUR_PONT - 0.6)
	var n := int(ceil(longueur / 15.0))
	for k in n:
		_lot(arcade, "marbre", Transform3D(Basis(), Vector3(est.x - 7.5 - 15.0 * k, bas, z)))
		# Avant-becs des piles, côté amont et aval, qui fendent le courant.
		for s: float in [-1.0, 1.0]:
			var px := est.x - 15.0 * k
			_cone(Vector3(2.2, hauteur * 0.5, 2.2), Vector3(px, bas + hauteur * 0.25, z + s * (LARGEUR_PONT * 0.5)), "pierre", true, _ry(PI * 0.25))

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

func _escalier_du_crepuscule() -> void:
	var b2 := Relief.ESCALIER_BAS
	var h2 := Relief.ESCALIER_HAUT
	var bas := Vector3(b2.x, 0.0, b2.y)
	var haut := Vector3(h2.x, Relief.JARDINS_Y, h2.y)
	var plat := Vector3(haut.x - bas.x, 0, haut.z - bas.z)
	var dir := plat.normalized()
	var giron := plat.length() / MARCHES
	var contremarche := Relief.JARDINS_Y / MARCHES
	var base := Basis.looking_at(dir, Vector3.UP)
	var droite := base.x

	# Les marches de lumière, qui flottent au-dessus de la rivière.
	for i in MARCHES:
		var p := bas + dir * giron * (i + 0.5) + Vector3(0, contremarche * (i + 1) - 0.12, 0)
		_bloc(Vector3(LARGEUR_ESCALIER, 0.24, giron + 0.05), p, "marche", false, base)
		_bloc(Vector3(LARGEUR_ESCALIER, 0.05, 0.08), p + Vector3(0, 0.13, 0) + dir * (giron * 0.5 - 0.06), "lumiere", false, base)

	# Rampes de lumière, par tronçons qui suivent la pente.
	var pente := (haut - bas)
	var base_pente := Basis.looking_at(pente.normalized(), Vector3.UP)
	var troncons := 16
	for t in troncons:
		var a := bas + pente * (float(t) / troncons)
		var b := bas + pente * (float(t + 1) / troncons)
		for s: float in [-1.0, 1.0]:
			var decale := droite * s * (LARGEUR_ESCALIER * 0.5 - 0.1) + Vector3(0, 1.0, 0)
			_bloc(Vector3(0.12, 0.12, a.distance_to(b) + 0.05), (a + b) * 0.5 + decale, "lumiere", false, base_pente)
			_colonne(0.06, 1.0, a + decale - Vector3(0, 0.5, 0), "lumiere")

	# Anneaux de lumière qu'on traverse en montant.
	for k: int in [24, 56, 88, 120]:
		var c := bas + dir * giron * k + Vector3(0, contremarche * k + 2.0, 0)
		_tore(4.2, 4.5, c, "lumiere", base * Basis(Vector3.RIGHT, PI * 0.5))
		_lumiere(c, Color("ffcf80"), 1.2, 12.0)

	# Collision : une rampe lisse sous les marches, et des garde-corps invisibles.
	var longueur := pente.length()
	var milieu := (bas + haut) * 0.5
	_boite_solide(Vector3(LARGEUR_ESCALIER, 0.4, longueur + 1.0), Transform3D(base_pente, milieu - base_pente.y * 0.2))
	for s: float in [-1.0, 1.0]:
		_boite_solide(Vector3(0.3, 1.4, longueur), Transform3D(base_pente, milieu + droite * s * (LARGEUR_ESCALIER * 0.5) + Vector3(0, 0.7, 0)))

	# Paliers en bas et en haut.
	_objet(_cylindre(6.0, 6.2, 0.4, 32), "paves", Transform3D(Basis(), bas - Vector3(0, 0.15, 0)))
	_bloc(Vector3(12, 1.2, 10), haut - Vector3(0, 0.6, 0) + dir * 4.0, "ruine")
	for s: float in [-1.0, 1.0]:
		var pied := bas - dir * 3.0 + droite * s * 4.2
		_colonne(0.9, 5.0, pied + Vector3(0, 2.5, 0), "marbre", true)
		_boule(Vector3.ONE * 1.0, pied + Vector3(0, 5.5, 0), "or_lumineux")
	_etiquette("Escalier du Crépuscule", bas + Vector3(0, 7.0, 0) - dir * 3.0, 72)

	if etape >= 3:
		var poussiere := _quad_maillage(0.12, _mat_halo(Color(2.0, 1.5, 0.7)))
		for k in 4:
			var c := bas.lerp(haut, (k + 0.5) / 4.0) + Vector3(0, 2.0, 0)
			_particules(60, 8.0, c, Vector3(14, 3, 14), poussiere, Vector3(0, 0.15, 0), 0.3)
