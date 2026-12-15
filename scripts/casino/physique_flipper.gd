class_name PhysiqueFlipper
extends RefCounted
## Le flipper, sans aucun affichage : une bille, des murs, deux batteurs, des bumpers, des cibles, un lanceur,
## et le score. `avancer(delta)` fait le calcul par petits pas fixes : une bille parcourt au plus la moitié
## de son rayon par pas, elle ne peut donc pas traverser un mur.
##
## Repère : plateau de 440 × 610, y vers le bas. Les chocs intéressants sont rangés dans `evenements`
## ([genre, position]) ; l'écran les lit puis vide la liste.

const LARGEUR := 440.0
const HAUTEUR := 610.0
const RAYON := 9.0
const PAS := 1.0 / 300.0
const SEGMENTS_ARCHE := 32
const GRAVITE := 620.0
const VITESSE_MAX := 1400.0
const BILLES := 3
const PIECES_MAX := 60

const LONGUEUR_BATTEUR := 70.0
const RAYON_BATTEUR := 7.0
const PIVOTS: Array[Vector2] = [Vector2(118, 518), Vector2(292, 518)]
const ANGLE_REPOS := 0.48
const ANGLE_HAUT := -0.52
const VITESSE_BATTEUR := 15.0

const BUMPERS: Array[Vector2] = [Vector2(142, 205), Vector2(268, 205), Vector2(205, 290)]
const RAYON_BUMPER := 25.0
## Lettres L I F E, à survoler.
const LETTRES: Array[Vector2] = [Vector2(100, 128), Vector2(170, 92), Vector2(240, 92), Vector2(310, 128)]
const RAYON_LETTRE := 17.0
## Cibles plates : milieu, direction vers laquelle elles regardent. Trois à gauche, trois à droite.
const CIBLES: Array[Vector2] = [Vector2(14, 280), Vector2(14, 316), Vector2(14, 352), Vector2(396, 280), Vector2(396, 316), Vector2(396, 352)]
const DEMI_CIBLE := 14.0
## Triangles élastiques au-dessus des batteurs (le côté A-C renvoie la bille).
static var TRIANGLES: Array[PackedVector2Array] = [
	PackedVector2Array([Vector2(60, 378), Vector2(60, 434), Vector2(110, 466)]),
	PackedVector2Array([Vector2(350, 378), Vector2(350, 434), Vector2(300, 466)]),
]
const DEPART := Vector2(415, 570)
const HAUT_COULOIR := 150.0

enum Etat { PRETE, EN_JEU, FINIE }

var etat := Etat.PRETE
var bille := DEPART
var vitesse := Vector2.ZERO
## Batteurs levés par le joueur : gauche, droite.
var appuis: Array[bool] = [false, false]
var angles: Array[float] = [ANGLE_REPOS, ANGLE_REPOS]
var score := 0
var multiplicateur := 1
var billes_restantes := BILLES
var lettres: Array[bool] = [false, false, false, false]
var cibles: Array[bool] = [false, false, false, false, false, false]
var evenements: Array = []
## Secondes pendant lesquelles une bille perdue est rendue.
var protection := 0.0
var secousses := 0

var _murs: Array[PackedVector2Array] = []
var _cadres: Array[Rect2] = []
var _couloir := true           # la bille est dans le couloir de lancement : la porte du haut est ouverte
var _reste := 0.0
var _vitesses_batteurs: Array[float] = [0.0, 0.0]
var _deja_rendue := false
var _immobile := 0.0
var _repere := Vector2.ZERO
var _tient := false             # posée sur un batteur levé : ce n'est pas une bille coincée
var _hasard := RandomNumberGenerator.new()


func _init(graine := -1) -> void:
	if graine < 0:
		_hasard.randomize()
	else:
		_hasard.seed = graine
	_murs = murs()
	for m in _murs:
		_cadres.append(Rect2(m[0], Vector2.ZERO).expand(m[1]).grow(RAYON + 1.0))


## Les murs fixes, en segments (servent aussi au dessin).
static func murs() -> Array[PackedVector2Array]:
	var m: Array[PackedVector2Array] = []
	var arche := contour_haut()
	for i in arche.size() - 1:
		m.append(PackedVector2Array([arche[i], arche[i + 1]]))
	m.append(PackedVector2Array([Vector2(10, 200), Vector2(10, 450)]))
	m.append(PackedVector2Array([Vector2(10, 450), PIVOTS[0] + Vector2(-2, -6)]))
	m.append(PackedVector2Array([Vector2(400, HAUT_COULOIR), Vector2(400, 610)]))
	m.append(PackedVector2Array([Vector2(400, 450), PIVOTS[1] + Vector2(2, -6)]))
	m.append(PackedVector2Array([Vector2(430, 200), Vector2(430, 610)]))
	for t in TRIANGLES:
		m.append(PackedVector2Array([t[0], t[1]]))
		m.append(PackedVector2Array([t[1], t[2]]))
	return m


static func contour_haut() -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 33:
		var a := PI + PI * i / 32.0
		p.append(Vector2(220.0 + 210.0 * cos(a), 200.0 + 190.0 * sin(a)))
	return p


## Pièces gagnées pour un score : une pièce tous les 400 points, 60 au plus.
static func pieces(points: int) -> int:
	return clampi(points / 400, 0, PIECES_MAX)


func dans_couloir() -> bool:
	return etat == Etat.PRETE or (_couloir and bille.x > 400.0)


## Lance la bille. `force` de 0 à 1.
func lancer(force: float) -> void:
	if etat != Etat.PRETE:
		return
	etat = Etat.EN_JEU
	vitesse = Vector2(0, -lerpf(820.0, 1250.0, clampf(force, 0.0, 1.0)))
	if not _deja_rendue:
		protection = 10.0
	_couloir = true
	_immobile = 0.0
	evenements.append(["lancer", bille])


## Avance de `delta` secondes. Le temps en trop (image très longue) est abandonné.
func avancer(delta: float) -> void:
	_reste = minf(_reste + delta, 0.1)
	while _reste >= PAS:
		_reste -= PAS
		_pas()


func extremite(cote: int) -> Vector2:
	var a := angles[cote]
	return PIVOTS[cote] + Vector2(cos(a) * (1.0 if cote == 0 else -1.0), sin(a)) * LONGUEUR_BATTEUR


func _pas() -> void:
	for i in 2:
		var cible := ANGLE_HAUT if appuis[i] else ANGLE_REPOS
		var avant := angles[i]
		angles[i] = move_toward(avant, cible, VITESSE_BATTEUR * PAS)
		_vitesses_batteurs[i] = (angles[i] - avant) / PAS
	if etat != Etat.EN_JEU:
		return
	protection = maxf(protection - PAS, 0.0)
	vitesse.y += GRAVITE * PAS
	vitesse = vitesse.limit_length(VITESSE_MAX)
	bille += vitesse * PAS
	if bille.x < 400.0 - RAYON:
		_couloir = false

	_tient = false
	# L'arche n'est examinée que tout près d'elle, les autres murs que si la bille est dans leur cadre.
	var dans_arche := Vector2((bille.x - 220.0) / 196.0, (bille.y - 200.0) / 176.0)
	if bille.y < 215.0 and dans_arche.length_squared() > 1.0:
		for i in SEGMENTS_ARCHE:
			_segment(_murs[i][0], _murs[i][1], 0.45)
	for i in range(SEGMENTS_ARCHE, _murs.size()):
		if _cadres[i].has_point(bille):
			_segment(_murs[i][0], _murs[i][1], 0.45)
	if not _couloir:         # la porte du couloir s'est refermée
		_segment(Vector2(400, 90), Vector2(400, HAUT_COULOIR), 0.4)
	for i in 2:
		var t := TRIANGLES[i]
		if _segment(t[0], t[2], 0.5) and vitesse.length() > 90.0:
			vitesse += Vector2(0.86 if i == 0 else -0.86, -0.5) * 260.0
			_marquer(20, "triangle", (t[0] + t[2]) * 0.5)
	for c in BUMPERS:
		var d := bille - c
		if d.length() < RAYON_BUMPER + RAYON:
			var n := d.normalized() if d.length() > 0.01 else Vector2.UP
			bille = c + n * (RAYON_BUMPER + RAYON)
			vitesse = vitesse.bounce(n) * 0.5 if vitesse.dot(n) < 0.0 else vitesse
			vitesse += n * 380.0
			_marquer(100, "bumper", c)
	for i in CIBLES.size():
		var c := CIBLES[i]
		if _segment(c - Vector2(0, DEMI_CIBLE), c + Vector2(0, DEMI_CIBLE), 0.6) and not cibles[i]:
			cibles[i] = true
			_marquer(150, "cible", c)
			if not cibles.has(false):
				cibles.fill(false)
				_marquer(2000, "cibles", c)
	for i in LETTRES.size():
		if not lettres[i] and bille.distance_to(LETTRES[i]) < RAYON_LETTRE:
			lettres[i] = true
			_marquer(200, "lettre", LETTRES[i])
			if not lettres.has(false):
				lettres.fill(false)
				_marquer(1000, "life", LETTRES[i])
				multiplicateur = mini(multiplicateur + 1, 4)
	for i in 2:
		_batteur(i)

	# Garde-fou : quoi qu'il arrive, la bille reste dans le cadre.
	bille.x = clampf(bille.x, 10.0 + RAYON, 430.0 - RAYON)
	bille.y = maxf(bille.y, 10.0 + RAYON)
	_surveiller()
	if _couloir and bille.x > 400.0 and bille.y >= DEPART.y and vitesse.y >= 0.0:
		bille = DEPART         # lancer trop faible : elle revient sur le lanceur
		vitesse = Vector2.ZERO
		etat = Etat.PRETE
	elif bille.y > HAUTEUR + RAYON * 2.0:
		_perdue()


## Repousse la bille d'un segment. Vrai s'il y a eu un choc.
func _segment(a: Vector2, b: Vector2, rebond: float) -> bool:
	var ab := b - a
	var p := a + ab * clampf((bille - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := bille - p
	var l := d.length()
	if l >= RAYON:
		return false
	var n := d / l if l > 0.001 else ab.orthogonal().normalized()
	bille = p + n * RAYON
	var v := vitesse.dot(n)
	if v >= 0.0:
		return false
	# Les petits chocs ne rebondissent pas : la bille roule.
	vitesse -= n * v * (1.0 + (rebond if v < -60.0 else 0.0))
	if v < -160.0:
		evenements.append(["mur", p])
	return true


func _batteur(i: int) -> void:
	var a := PIVOTS[i]
	var b := extremite(i)
	var ab := b - a
	var p := a + ab * clampf((bille - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var d := bille - p
	var l := d.length()
	if l >= RAYON + RAYON_BATTEUR:
		return
	var n := d / l if l > 0.001 else Vector2.UP
	bille = p + n * (RAYON + RAYON_BATTEUR)
	var omega := _vitesses_batteurs[i] * (1.0 if i == 0 else -1.0)
	var r := p - a
	var surface := Vector2(-r.y, r.x) * omega
	var v := (vitesse - surface).dot(n)
	_tient = appuis[i]
	if v < 0.0:
		vitesse -= n * v * (1.0 + (0.35 if v < -80.0 else 0.0))
		if absf(omega) > 1.0:
			evenements.append(["frappe", p])


func _marquer(points: int, genre: String, ou: Vector2) -> void:
	score += points * multiplicateur
	evenements.append([genre, ou])


## Une bille qui ne bouge presque plus pendant une seconde et demie reçoit une petite secousse.
func _surveiller() -> void:
	if _tient or dans_couloir() or bille.distance_to(_repere) > 14.0:
		_repere = bille
		_immobile = 0.0
		return
	_immobile += PAS
	if _immobile > 1.5:
		_immobile = 0.0
		secousses += 1
		vitesse = Vector2(_hasard.randf_range(-260, 260), -_hasard.randf_range(260, 420))
		evenements.append(["secousse", bille])


func _perdue() -> void:
	var rendue := protection > 0.0
	evenements.append(["rendue" if rendue else "perdue", Vector2(205, HAUTEUR - 20)])
	_deja_rendue = rendue          # une seule fois par bille
	if not rendue:
		billes_restantes -= 1
	protection = 0.0
	bille = DEPART
	vitesse = Vector2.ZERO
	_couloir = true
	etat = Etat.FINIE if billes_restantes <= 0 else Etat.PRETE
