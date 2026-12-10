class_name HabitantsCite
extends Batisseur
## La vie de la Cité de la Chrysalide : des habitants qui se promènent dans les rues et sur la Grande Place,
## discutent par petits groupes, un marchand derrière son étal ; des pigeons autour de la fontaine,
## des chats dans les jardins, des chiens qui suivent leur maître ; un âne attelé à sa charrette près de la
## Porte de l'Ouest, un cheval devant le Grand Hall, et une petite ferme hors les murs.
##
## Enfant de la Grande Place (coordonnées de la place, sol des rues à y = 0) : masqué avec elle au loin.
## Habitants et animaux libres (CC0) : Quaternius, téléchargés sur poly.pizza (voir README).

const H := "res://modeles/habitants/"
const A := "res://modeles/animaux/"
const SOL := 0.05                       # dessus des pavés et des dalles

## [modèle, hauteur, objets à masquer]
const MODELES_HABITANTS := [
	["fermier", 1.78, []], ["villageois", 1.72, []], ["voyageur_sac", 1.80, []],
	["voyageur_capuche", 1.80, ["Sword"]], ["noble", 1.82, []], ["herboriste", 1.85, []],
]
const PEAUX := [Color(1, 1, 1), Color(0.93, 0.82, 0.74), Color(0.78, 0.62, 0.5), Color(0.58, 0.43, 0.33), Color(0.42, 0.3, 0.24)]
const TENUES := [Color(1, 1, 1), Color(0.85, 0.75, 1.1), Color(1.1, 0.85, 0.95), Color(0.8, 0.95, 1.1), Color(1.1, 1.0, 0.8), Color(0.9, 1.05, 0.85)]

var joueur: Node3D


func construire() -> void:
	_preparer(4242)
	_promeneurs_des_rues()
	_grande_place()
	_animaux_de_la_cite()
	_ferme_hors_les_murs()
	_terminer()


# ---------------------------------------------------------------- habitants

func _habitant(pos: Vector3, trajet: Array[Vector3] = [], rayon := 6.0, pauses := Vector2(2, 7)) -> Figurant:
	var m: Array = MODELES_HABITANTS[_hasard.randi() % MODELES_HABITANTS.size()]
	var f := _f(H + m[0] + ".glb", m[1] * _hasard.randf_range(0.93, 1.04), Figurant.Genre.HABITANT, pos)
	f.trajet = trajet
	f.rayon = rayon
	f.pauses = pauses
	f.vitesse = _hasard.randf_range(1.0, 1.4)
	f.caches.assign(m[2])
	f.peau = PEAUX[_hasard.randi() % PEAUX.size()]
	f.teinte = TENUES[_hasard.randi() % TENUES.size()]
	f.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_Neutral"], "fuite": ["Run"], "salut": ["Wave"]}
	return f


## Figurant de la Cité : il marche sur les pavés (hauteur fixe), sauf à la ferme (voir _animal_de_ferme).
func _f(modele: String, hauteur: float, genre: Figurant.Genre, pos: Vector3) -> Figurant:
	var f := _figurant(modele, hauteur, genre, pos, false, SOL)
	f.joueur = joueur
	return f


## Dans chaque rue, des passants qui vont et viennent sur l'un des trottoirs (un pour ~16 m de rue).
func _promeneurs_des_rues() -> void:
	for r in Ville.RUES:
		var a: Vector2 = r[1]
		var b: Vector2 = r[2]
		var largeur: float = r[3]
		var d := b - a
		var n := Vector2(-d.normalized().y, d.normalized().x)
		var nb := maxi(1, int(d.length() / 24.0))
		for k in nb:
			var cote := 1.0 if _hasard.randf() < 0.5 else -1.0
			var decal := n * cote * (largeur * 0.5 - 1.1)
			var trajet: Array[Vector3] = []
			var t0 := _hasard.randf_range(0.0, 0.5)
			var t1 := clampf(t0 + _hasard.randf_range(0.3, 0.6), 0.0, 1.0)
			for i in 4:
				var p := a + d * lerpf(t0, t1, i / 3.0) + decal
				trajet.append(Vector3(p.x, SOL, p.y))
			# Les rues qui traversent la place : on reste hors de la place.
			if not Rect2(-44, -80, 88, 117).has_point(Vector2(trajet[0].x, trajet[0].z)) or \
					not Rect2(-44, -80, 88, 117).has_point(Vector2(trajet[3].x, trajet[3].z)):
				var f := _habitant(trajet[0], trajet, 6.0, Vector2(1.0, 5.0))
				# Un promeneur sur quatre a son chien.
				if k % 4 == 1:
					_chien(f)


func _chien(maitre: Figurant) -> void:
	var chien := _f(A + ("chien_shiba.glb" if _hasard.randf() < 0.6 else "chien_husky.glb"),
			_hasard.randf_range(0.55, 0.75), Figurant.Genre.CALME, maitre.position + Vector3(1.0, 0, 1.0))
	chien.maitre = maitre
	chien.vitesse = 1.3
	chien.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_2", "Idle_2_HeadLow"], "fuite": ["Gallop"], "salut": []}


# ---------------------------------------------------------------- la Grande Place

func _grande_place() -> void:
	# Flâneurs entre la fontaine et la Grande-Rue.
	for i in 9:
		var p := Vector3(_hasard.randf_range(-14, 14), SOL, _hasard.randf_range(2, 28))
		var f := _habitant(p, [], 12.0, Vector2(3, 9))
		f.centre = Vector3(0, SOL, 15)
	# Petits groupes qui discutent (ils se tournent les uns vers les autres et restent sur place).
	for g: Vector3 in [Vector3(-9, SOL, 12), Vector3(10, SOL, 20), Vector3(14, SOL, -14), Vector3(-6, SOL, 29)]:
		var nb := 2 + _hasard.randi() % 2
		for k in nb:
			var a := TAU * k / nb
			var f := _habitant(g + Vector3(cos(a), 0, sin(a)) * 1.1, [], 0.35, Vector2(6, 14))
			f.centre = g + Vector3(cos(a), 0, sin(a)) * 1.1
			f.point_de_regard = g
	# Un étal de fruits et de fleurs avec sa marchande, et des caisses.
	var etal := Vector3(12, 0, 9)
	var base := _ry(-PI * 0.35)
	_bloc(Vector3(3.2, 0.9, 1.2), etal + Vector3(0, 0.45, 0), "bois", true, base)
	for c: float in [-1.5, 1.5]:
		_colonne(0.12, 2.6, etal + base * Vector3(c, 1.3, -0.5), "bois")
	_bloc(Vector3(3.8, 0.08, 2.0), etal + base * Vector3(0, 2.65, 0.1), "etendard_etal", false, base * Basis(Vector3.RIGHT, 0.2))
	for i in 9:
		var q := etal + base * Vector3(-1.2 + (i % 3) * 1.2, 0.98, -0.3 + (i / 3) * 0.3)
		_boule(Vector3(0.5, 0.25, 0.3), q, ["fleurs_roses", "fleurs", "or", "feuillage"][i % 4])
	var caisse := "res://modeles/kit_village/Prop_Crate.gltf"
	for i in 3:
		_modele(caisse, _ry(_hasard.randf() * TAU).scaled(Vector3.ONE * 0.7), etal + base * Vector3(2.4 + i * 0.2, i * 0.0, 0.6 - i * 0.9))
	var marchande := _habitant(etal + base * Vector3(0, SOL, -1.3), [], 0.6, Vector2(5, 12))
	marchande.anims["repos"] = ["Idle", "Interact", "Idle_Neutral"]
	marchande.point_de_regard = etal + base * Vector3(0, 0, 2.0)
	_m["etendard_etal"] = _pierre(Color("b75fd0"), 0.9, 0.3, 1.0) if etape >= 2 else _gris


# ---------------------------------------------------------------- animaux de la Cité

func _animaux_de_la_cite() -> void:
	# Pigeons devant la fontaine : ils picorent, et s'envolent en sautillant quand on approche.
	for i in 12:
		var p := Vector3(_hasard.randf_range(-6, 6), SOL, _hasard.randf_range(1, 7))
		var f := _f(A + "pigeon.glb", _hasard.randf_range(0.22, 0.27), Figurant.Genre.OISEAU, p)
		f.rayon = 5.0
		f.centre = Vector3(0, SOL, 4)
		f.vitesse = 0.45
		f.vitesse_fuite = 4.0
		f.pauses = Vector2(1.0, 4.0)
		f.anims = {"marche": ["Walk"], "repos": ["Idle", "Bite_Front"], "fuite": ["Jump"], "salut": []}
	# Chats : dans le Jardin des Cerisiers, rue des Glycines, devant le Grand Hall.
	for p: Vector3 in [Vector3(-60, SOL, -60), Vector3(-30, SOL, 44.5), Vector3(40, SOL, 40), Vector3(-8, SOL, 72)]:
		var f := _f(A + "chat_tigre.glb", _hasard.randf_range(0.36, 0.42), Figurant.Genre.CALME, p)
		f.rayon = 5.0
		f.vitesse = 0.7
		f.pauses = Vector2(6.0, 16.0)
		f.teinte = [Color(1, 1, 1), Color(0.6, 0.6, 0.65), Color(1.15, 1.05, 0.95)][_hasard.randi() % 3]
		f.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_Eating"], "fuite": ["Run"], "salut": []}
	# L'âne et sa charrette, dans l'espace libre devant la Porte de l'Ouest.
	var charrette := Vector3(-89, 0, 21)
	_modele("res://modeles/kit_village/Prop_Wagon.gltf", _ry(PI * 0.5), charrette)
	_boite_solide(Vector3(2.0, 1.6, 3.6), Transform3D(_ry(PI * 0.5), charrette + Vector3(0, 0.8, 0)))
	var ane := _f(A + "ane.glb", 1.35, Figurant.Genre.CALME, charrette + Vector3(3.2, SOL, 0.5))
	ane.rayon = 1.5
	ane.pauses = Vector2(8, 18)
	ane.anims = {"marche": ["Walk"], "repos": ["Idle", "Eating", "Idle_Headlow"], "fuite": ["Gallop"], "salut": []}
	var cocher := _habitant(charrette + Vector3(-1.0, SOL, 2.4), [], 2.0, Vector2(5, 12))
	cocher.anims["repos"] = ["Idle", "Interact"]
	# Le cheval du Grand Hall.
	var cheval := _f(A + "cheval.scn", 2.25, Figurant.Genre.CALME, Vector3(10, SOL, 74))
	cheval.rayon = 2.0
	cheval.pauses = Vector2(8, 16)
	cheval.anims = {"marche": ["Walk"], "repos": ["Idle", "Idle_2", "Eating"], "fuite": ["Gallop"], "salut": []}
	cheval.montable = true
	# Le relais des chevaux, devant la Porte de l'Ouest : une barre d'attache, un abreuvoir et deux
	# chevaux sellés (un bai, un bai brun) pour galoper jusqu'au Pont des Arches.
	var relais := Vector3(-139, 0, 14)
	for k in 3:
		_colonne(0.22, 1.3, relais + Vector3(0, 0.65, -3.0 + k * 3.0), "bois", true)
	_bloc(Vector3(0.14, 0.14, 6.4), relais + Vector3(0, 1.2, 0), "bois", false)
	_bloc(Vector3(1.0, 0.7, 2.4), relais + Vector3(-1.6, 0.35, 4.6), "bois")
	_bloc(Vector3(0.8, 0.1, 2.2), relais + Vector3(-1.6, 0.66, 4.6), "eau", false)
	for k in 2:
		# Le modèle est déjà bai : la teinte ne fait qu'assombrir la robe du second.
		var robe := Color.WHITE if k == 0 else Color(0.62, 0.55, 0.5)
		var c := _f(A + "cheval.scn", 2.25, Figurant.Genre.CALME, relais + Vector3(1.8, SOL, -1.5 + k * 3.0))
		c.rayon = 1.5
		c.pauses = Vector2(8, 16)
		c.teinte = robe
		c.anims = cheval.anims
		c.montable = true


# ---------------------------------------------------------------- la ferme hors les murs

## Un enclos de moutons et de vaches avec un poulailler, au bord de la route du Pont des Arches.
func _ferme_hors_les_murs() -> void:
	var mini := Vector2(-136, 24)
	var maxi := Vector2(-114, 44)
	var sol := func(x: float, z: float) -> float: return Relief.hauteur(x, z) - _y_place()
	# Clôture de bois : poteaux et deux lisses, une ouverture côté route.
	var coins := [mini, Vector2(maxi.x, mini.y), maxi, Vector2(mini.x, maxi.y), mini]
	for c in 4:
		var a: Vector2 = coins[c]
		var b: Vector2 = coins[c + 1]
		var n := int(a.distance_to(b) / 2.5)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			if c == 0 and absf(p.x - (-125.0)) < 2.0:
				continue      # barrière ouverte face à la route
			_bloc(Vector3(0.2, 1.3, 0.2), Vector3(p.x, sol.call(p.x, p.y) + 0.65, p.y), "bois", true)
		var d := b - a
		var base := Basis.looking_at(Vector3(d.x, 0, d.y).normalized(), Vector3.UP)
		var m := (a + b) * 0.5
		for h: float in [0.55, 1.05]:
			_bloc(Vector3(0.08, 0.12, d.length()), Vector3(m.x, sol.call(m.x, m.y) + h, m.y), "bois", false, base)
		if c != 0:
			_boite_solide(Vector3(0.3, 1.3, d.length()), Transform3D(base, Vector3(m.x, sol.call(m.x, m.y) + 0.65, m.y)))
	var centre := (mini + maxi) * 0.5
	var c3 := Vector3(centre.x, 0, centre.y)
	# Poulailler, abreuvoir et botte de foin.
	var poulailler := Vector3(-132, 0, 40)
	poulailler.y = sol.call(poulailler.x, poulailler.z)
	_modele(A + "poulailler.glb", _ry(PI * 0.25).scaled(Vector3.ONE * 0.9), poulailler)
	_boite_solide(Vector3(2.0, 1.7, 2.0), Transform3D(_ry(PI * 0.25), poulailler + Vector3(0, 0.85, 0)))
	var abreuvoir := Vector3(-118, 0, 30)
	abreuvoir.y = sol.call(abreuvoir.x, abreuvoir.z)
	_bloc(Vector3(2.4, 0.5, 0.8), abreuvoir + Vector3(0, 0.25, 0), "bois", true)
	_bloc(Vector3(2.2, 0.04, 0.6), abreuvoir + Vector3(0, 0.46, 0), "eau", false)
	_objet(_cylindre(0.8, 0.8, 1.2, 16), "parchemin", Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-131, sol.call(-131, 28) + 0.8, 28)))
	# Les bêtes.
	for i in 5:
		var p := c3 + Vector3(_hasard.randf_range(-7, 7), 0, _hasard.randf_range(-6, 6))
		var f := _f(A + "mouton.glb", _hasard.randf_range(1.0, 1.15), Figurant.Genre.CALME, p)
		_animal_de_ferme(f, c3, 7.0)
		f.anims = {"marche": ["Idle"], "repos": ["Idle"], "fuite": ["Jump"], "salut": []}
		f.vitesse = 0.5
	for i in 2:
		var p := c3 + Vector3(_hasard.randf_range(-6, 6), 0, _hasard.randf_range(-5, 5))
		var f := _f(A + "vache.glb", 1.45, Figurant.Genre.CALME, p)
		_animal_de_ferme(f, c3, 6.0)
		f.anims = {"marche": ["Walk"], "repos": ["Idle", "Eating", "Idle_Headlow"], "fuite": ["Gallop"], "salut": []}
	for i in 7:
		var p := Vector3(-129, 0, 37) + Vector3(_hasard.randf_range(-3, 3), 0, _hasard.randf_range(-3, 3))
		var poussin := i >= 5
		var f := _f(A + ("poussin.glb" if poussin else "poule.glb"), 0.2 if poussin else 0.45, Figurant.Genre.CALME, p)
		_animal_de_ferme(f, Vector3(-128, 0, 36), 4.0)
		f.vitesse = 0.6
		f.pauses = Vector2(1, 4)
		f.anims = {"marche": ["Run"], "repos": ["Idle", "Idle_Peck"], "fuite": ["Run"], "salut": []}
		if poussin:
			f.vitesse = 0.4
	# La fermière.
	var fermiere := _habitant(c3 + Vector3(3, 0, -4), [], 6.0, Vector2(4, 10))
	fermiere.sol_relief = true
	fermiere.centre = c3
	fermiere.anims["repos"] = ["Idle", "Interact"]
	_lumiere(c3 + Vector3(0, 4, -9), Color("ffbf6a"), 1.0, 12.0)


func _animal_de_ferme(f: Figurant, centre: Vector3, rayon: float) -> void:
	f.sol_relief = true
	f.centre = centre
	f.rayon = rayon
	f.pauses = Vector2(5, 14)


## Hauteur de la place (le nœud est enfant de la Grande Place, posée sur le terrain).
func _y_place() -> float:
	var p := get_parent() as Node3D
	return p.position.y if p else 0.0
