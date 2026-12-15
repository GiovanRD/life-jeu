class_name EffetsCasino
extends Control
## Les effets par-dessus un écran de jeu : pièces qui volent jusqu'au solde, éclats, papillons, chiffres qui
## montent. Un seul dessin, redessiné seulement quand quelque chose bouge.

const MAXIMUM := 90

class Grain:
	extends RefCounted
	var genre := ""
	var depart := Vector2.ZERO
	var arrivee := Vector2.ZERO
	var vitesse := Vector2.ZERO
	var age := 0.0
	var duree := 1.0
	var taille := 20.0
	var angle := 0.0
	var tour := 0.0
	var teinte := Color.WHITE
	var texte := ""

var _grains: Array[Grain] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func _ajouter(g: Grain) -> void:
	if _grains.size() >= MAXIMUM:
		_grains.pop_front()
	_grains.append(g)
	set_process(true)


## Pièces qui jaillissent de `de` puis filent vers `vers`.
func pieces(de: Vector2, vers: Vector2, nombre: int) -> void:
	for i in nombre:
		var g := Grain.new()
		g.genre = "vol"
		g.depart = de + Vector2(randf_range(-30, 30), randf_range(-20, 20))
		g.arrivee = vers
		g.vitesse = Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(60, 170)
		g.age = -i * 0.025
		g.duree = randf_range(0.65, 0.9)
		g.taille = randf_range(22, 32)
		g.tour = randf_range(5, 10)
		_ajouter(g)


## Petits éclats d'étoiles.
func eclats(ou: Vector2, nombre := 12, teinte := Color("ffd98a"), force := 220.0) -> void:
	for i in nombre:
		var g := Grain.new()
		g.genre = "eclat"
		g.depart = ou
		g.vitesse = Vector2.from_angle(randf() * TAU) * randf_range(0.3, 1.0) * force
		g.duree = randf_range(0.35, 0.75)
		g.taille = randf_range(12, 30)
		g.angle = randf() * TAU
		g.teinte = teinte
		_ajouter(g)


## Papillons qui s'envolent (beau gain).
func papillons(ou: Vector2, nombre := 10) -> void:
	for i in nombre:
		var g := Grain.new()
		g.genre = "papillon"
		g.depart = ou + Vector2(randf_range(-120, 120), randf_range(-30, 30))
		g.vitesse = Vector2(randf_range(-110, 110), randf_range(-230, -110))
		g.age = -randf() * 0.3
		g.duree = randf_range(1.2, 2.0)
		g.taille = randf_range(30, 56)
		g.tour = randf_range(9, 15)
		g.texte = "papillon" if randf() < 0.5 else "papillon_or"
		_ajouter(g)


## Chiffre ou mot qui monte et s'efface.
func annonce(ou: Vector2, texte: String, teinte := Color("ffe6a3"), taille := 34.0) -> void:
	var g := Grain.new()
	g.genre = "texte"
	g.depart = ou
	g.vitesse = Vector2(0, -60)
	g.duree = 1.1
	g.taille = taille
	g.teinte = teinte
	g.texte = texte
	_ajouter(g)


func _process(delta: float) -> void:
	for i in range(_grains.size() - 1, -1, -1):
		_grains[i].age += delta
		if _grains[i].age >= _grains[i].duree:
			_grains.remove_at(i)
	set_process(not _grains.is_empty())
	queue_redraw()


func _draw() -> void:
	peindre(self)


func peindre(ci: Variant) -> void:
	for g in _grains:
		if g.age < 0.0:
			continue
		var u := g.age / g.duree
		match g.genre:
			"vol":
				var p := g.depart + g.vitesse * u * (1.0 - u) * 2.0
				p = p.lerp(g.arrivee, ease(u, 3.2))
				DessinCasino.poser(ci, "piece", p, g.taille * (1.0 - 0.3 * u), 0.0, Vector2(0.25 + 0.75 * absf(cos(g.age * g.tour)), 1.0))
			"eclat":
				var p := g.depart + g.vitesse * (1.0 - pow(1.0 - u, 2.5)) * g.duree
				DessinCasino.poser(ci, "eclat", p, g.taille * (1.0 - u * 0.6), g.angle, Vector2.ONE, Color(g.teinte, 1.0 - u))
			"papillon":
				var p := g.depart + g.vitesse * g.age + Vector2(sin(g.age * 4.0 + g.depart.x) * 18.0, 0)
				DessinCasino.poser(ci, g.texte, p, g.taille, sin(g.age * 3.0) * 0.25, Vector2(0.35 + 0.65 * absf(cos(g.age * g.tour)), 1.0), Color(1, 1, 1, 1.0 - ease(u, 3.0)))
			"texte":
				var e := 1.0 + 0.4 * maxf(0.0, 1.0 - u * 6.0)
				DessinCasino.texte(ci, g.texte, g.depart + g.vitesse * u, int(g.taille * e), Color(g.teinte, 1.0 - ease(u, 3.0)), Color(DessinCasino.ENCRE, 1.0 - ease(u, 3.0)))
