class_name SentierGardiens
extends Lieu
## Le Sentier des Gardiens : onze moines de pierre veillent le long du chemin de la forêt, sous un chêne
## millénaire aux lanternes rondes ; une cascade tombe dans la mare.
##
## À découvrir : chaque gardien s'éveille quand on s'approche (lueur sous la capuche, piédestal qui s'allume,
## note qui monte d'un gardien à l'autre). Neuf bordent le sentier, deux se cachent derrière la cascade.
## Les éveiller tous fait monter une sève d'or dans le grand chêne et embrase ses lanternes.
## Les papillons de métal battent des ailes quand on passe près d'eux ; l'eau de la mare éclabousse.

const CHENE_PIED := Vector3(87, 0, 143)
const CHENE_HAUT := 19.0
const MARE_C := PlanLieux.MARE
const CASCADE_DIR := Vector2(0.879, 0.477)      # de la mare vers la cascade
const PIEDESTAL := 1.1
const PORTEE_EVEIL := 6.0
## Gardiens du sentier : abscisses le long du chemin (du couchant au levant).
const GARDIENS_X := [27.0, 35.0, 43.0, 51.0, 59.5, 67.5, 75.5, 83.0, 90.5]
## Les deux gardiens de la source : position et point regardé.
const GARDIENS_SOURCE := [[Vector2(94.6, 150.6), Vector2(78, 146)], [Vector2(91.3, 161.2), Vector2(74, 147)]]
const SOLEIL := Vector3(0.47, 0.62, 0.63)
## La boucle de dalles qui passe par la mare, la source et le chêne.
const BOUCLE := [Vector2(65.6, 139.9), Vector2(68.6, 144.5), Vector2(71.8, 149.5), Vector2(72.6, 154.5), Vector2(75.6, 160),
		Vector2(81.5, 163), Vector2(88.5, 163.6), Vector2(94.5, 162.8), Vector2(99, 159), Vector2(100.8, 152.5),
		Vector2(99.6, 145), Vector2(97, 138), Vector2(93.6, 131.2)]

var _courbe: PackedVector2Array
var _boucle: PackedVector2Array
var _bruit := FastNoiseLite.new()
var _solides: Array[Vector3] = []                # (x, z, rayon) : où ne rien planter
var _mat_pierre: ShaderMaterial
var _mat_ecorce: ShaderMaterial
var _mat_feuilles_chene: ShaderMaterial
var _mat_lanternes_chene: ShaderMaterial
var _feuilles_chene: Array[Transform3D] = []
var _feuilles_chene_c: Array[Color] = []
var _feuilles_bois: Array[Transform3D] = []
var _feuilles_bois_c: Array[Color] = []
var _accroches: Array[Vector3] = []              # où pendent les lanternes du chêne

# Vie
var _gardiens: Array[Dictionary] = []            # {noeud, pos, eveille}
var _eveilles := 0
var _final := false
var _sculptures: Array[Dictionary] = []          # {noeud, pos, repos}
var _lumieres_chene: Array[OmniLight3D] = []
var _lumiere_eveil: OmniLight3D
var _compteur: Label3D
var _lucioles: CPUParticles3D
var _papillons_chene: CPUParticles3D
var _attente := 0.0
var _dans_mare := false
var _elan_chene: Tween


## Petit atelier de maillage : tout ce qui est sculpté ici (statues, chêne, lanternes, papillons).
class Atelier:
	var p := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var g := PackedInt32Array()
	var ix := PackedInt32Array()
	var groupe := 0

	func sommet(pos: Vector3, coul := Color.WHITE, uv := Vector2.ZERO, uv2 := Vector2.ZERO, dur := false) -> int:
		p.append(pos)
		c.append(coul)
		u.append(uv)
		u2.append(uv2)
		g.append(-1 if dur else groupe)
		return p.size() - 1

	## Relie une grille de (nu + 1) × (nv + 1) sommets déjà posés à partir de `debut` (u tourne, v avance).
	func grille(debut: int, nu: int, nv: int) -> void:
		for j in nv:
			for i in nu:
				var a := debut + j * (nu + 1) + i
				var b := a + nu + 1
				ix.append_array([a, a + 1, b, a + 1, b + 1, b])

	## Tuyau le long de `pts` ; `pend` allonge la section vers le bas (manches).
	func tuyau(pts: PackedVector3Array, r: PackedFloat32Array, seg: int, coul: Color, bosse := 0.0, pend := PackedFloat32Array()) -> void:
		var debut := p.size()
		var n := pts.size()
		var t0 := (pts[1] - pts[0]).normalized()
		var nn := (Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT)
		var long := 0.0
		var cotes := float(maxi(4, roundi(TAU * r[0] * 2.4)))
		for j in n:
			var t := (pts[mini(j + 1, n - 1)] - pts[maxi(j - 1, 0)]).normalized()
			nn = (nn - t * nn.dot(t)).normalized()
			var bb := nn.cross(t)
			if j > 0:
				long += pts[j].distance_to(pts[j - 1])
			for i in seg + 1:
				var a := TAU * i / seg
				var rr := r[j] * (1.0 + bosse * sin(a * 3.0 + j * 1.1) * sin(a * 2.0 + long))
				var rayon := nn * cos(a) + bb * sin(a)
				var q := pts[j] + rayon * rr
				if not pend.is_empty():
					q.y -= pend[j] * maxf(-rayon.y, 0.0)
				sommet(q, coul, Vector2(cotes * i / seg, long), Vector2(cotes, 0))
		grille(debut, seg, n - 1)

	func boite(centre: Vector3, taille: Vector3, coul := Color.WHITE, base := Basis(), uv_plein := false) -> void:
		for face: Array in [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.FORWARD], [Vector3.DOWN, Vector3.BACK],
				[Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]:
			var nor: Vector3 = face[0]
			var haut: Vector3 = face[1]
			var cote := haut.cross(nor)
			var d := p.size()
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var q := (nor + cote * k.x + haut * k.y) * 0.5 * taille
				sommet(centre + base * q, coul, (k * Vector2(0.5, -0.5) + Vector2(0.5, 0.5)) if uv_plein else Vector2(0.5, 0.5), Vector2.ZERO, true)
			ix.append_array([d, d + 2, d + 1, d, d + 3, d + 2])

	## Ellipsoïde ; `forme` (facultatif) déplace chaque point de la sphère unité.
	func boule(centre: Vector3, rayon: Vector3, nu: int, nv: int, coul: Color, forme := Callable()) -> void:
		var d := p.size()
		for j in nv + 1:
			var b := -PI * 0.5 + PI * j / nv
			for i in nu + 1:
				var a := TAU * (i % nu) / nu
				var s := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				if j == 0 or j == nv:
					s = Vector3(0, signf(b), 0)
				var q: Vector3 = forme.call(s) if forme.is_valid() else s
				sommet(centre + q * rayon, coul, Vector2(float(i) / nu, float(j) / nv))
		grille(d, nu, nv)

	func deplacer(debut: int, t: Transform3D) -> void:
		for i in range(debut, p.size()):
			p[i] = t * p[i]

	func maille() -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in p.size():
			st.set_smooth_group(g[i])
			st.set_color(c[i])
			st.set_uv(u[i])
			st.set_uv2(u2[i])
			st.add_vertex(p[i])
		for k in ix:
			st.add_index(k)
		st.generate_normals()
		return st.commit()


func construire() -> void:
	_preparer(1150)
	_bruit.seed = 11
	_bruit.frequency = 0.55
	_bruit.fractal_octaves = 3
	_courbe = lisser(PackedVector2Array(PlanLieux.PROMENADE[3][2]))
	_boucle = lisser(PackedVector2Array(BOUCLE))
	_materiaux()
	_poser_gardiens()
	_grand_chene()
	_mare_et_cascade()
	_dalles()
	_cloture()
	_lanternes_du_sentier()
	_etendards()
	_sculptures_papillons()
	_foret()
	_sous_bois()
	_steles()
	_rayons()
	_ambiance()
	_semer("Couronne", _carte(), _mat_feuilles_chene, _feuilles_chene, _feuilles_chene_c)
	_semer("Futaie", _carte(), _m["feuilles_bois"], _feuilles_bois, _feuilles_bois_c)
	_terminer()


func _carte() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	return q


func _shader(nom: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/lieux/gardiens_%s.gdshader" % nom)
	return m


func _materiaux() -> void:
	_mat_pierre = _shader("pierre")
	_mat_pierre.set_shader_parameter("rampe", 1.5)
	_mat_pierre.set_shader_parameter("socle", PIEDESTAL)
	_m["statue"] = _mat_pierre
	var roche := _shader("pierre")
	roche.set_shader_parameter("pierre", Color(0.50, 0.44, 0.37))
	roche.set_shader_parameter("patine", Color(0.25, 0.22, 0.20))
	_m["roche_moussue"] = roche
	_mat_ecorce = _shader("ecorce")
	_mat_ecorce.set_shader_parameter("hauteur", CHENE_HAUT)
	_m["ecorce_chene"] = _mat_ecorce
	var tronc := _shader("ecorce")
	tronc.set_shader_parameter("bois", Color(0.27, 0.19, 0.13))
	_m["ecorce_bois"] = tronc
	_mat_feuilles_chene = _shader("feuilles")
	_mat_feuilles_chene.set_shader_parameter("mailles", 11.0)
	_mat_feuilles_chene.set_shader_parameter("part_doree", 0.24)
	var bois := _shader("feuilles")
	bois.set_shader_parameter("mailles", 13.0)
	bois.set_shader_parameter("part_doree", 0.12)
	_m["feuilles_bois"] = bois
	_m["lanterne"] = _shader("lanterne")
	_mat_lanternes_chene = _shader("lanterne")
	_mat_lanternes_chene.set_shader_parameter("balance", 0.05)
	_m["lanterne_chene"] = _mat_lanternes_chene
	_m["sculpture"] = _shader("papillon")
	_m["rayon_soleil"] = _shader("rayon")
	var chute := (_m["cascade"] as ShaderMaterial).duplicate() as ShaderMaterial
	chute.set_shader_parameter("couleur", Color(1.0, 0.93, 0.82))
	chute.set_shader_parameter("densite", 3.0)
	chute.set_shader_parameter("opacite", 0.95)
	_m["cascade_source"] = chute
	var eau := (_m["eau_lac"] as ShaderMaterial).duplicate() as ShaderMaterial
	eau.set_shader_parameter("couleur_fond", Color("1a2a22"))
	eau.set_shader_parameter("couleur_ciel", Color("e0a468"))
	eau.set_shader_parameter("agitation", 0.7)
	_m["eau_mare"] = eau


# ---------------------------------------------------------------- repères

## Point au bord du sentier, à l'abscisse `x`, à `ecart` m de son axe (positif : côté nord, les gardiens).
func _bord(x: float, ecart: float) -> Vector2:
	for i in _courbe.size() - 1:
		var a := _courbe[i]
		var b := _courbe[i + 1]
		if b.x <= x and a.x >= x:
			var d := (b - a).normalized()
			return a.lerp(b, (a.x - x) / maxf(a.x - b.x, 0.001)) + Vector2(-d.y, d.x) * ecart
	return _courbe[0]


## Direction du nord du sentier à l'abscisse `x`.
func _nord(x: float) -> Vector2:
	return (_bord(x, 1.0) - _bord(x, 0.0)).normalized()


func _pose(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, _sol(p.x, p.y) + y, p.y)


func _reserver(p: Vector2, rayon: float) -> void:
	_solides.append(Vector3(p.x, p.y, rayon))


func _libre(p: Vector2, marge: float) -> bool:
	if p.distance_to(PlanLieux.centre("gardiens")) > 45.0 - minf(marge, 1.5) or p.distance_to(MARE_C) < 5.2 + marge:
		return false
	for s in _solides:
		if Vector2(s.x, s.y).distance_to(p) < s.z + marge:
			return false
	for q in _boucle:
		if q.distance_to(p) < 0.9 + marge:
			return false
	return true


# ---------------------------------------------------------------- les gardiens

func _poser_gardiens() -> void:
	var mailles := [_statue(0), _statue(1)]
	var places: Array = []
	for i in GARDIENS_X.size():
		var x: float = GARDIENS_X[i]
		places.append([_bord(x, 5.25), _bord(x - 2.6, 0.0)])       # tourné vers le chemin et un peu vers le couchant
	places.append_array(GARDIENS_SOURCE)
	for i in places.size():
		var p: Vector2 = places[i][0]
		var d: Vector2 = places[i][1] - p
		var pied := _pose(p, -0.05)
		var base := _ry(atan2(d.x, d.y))
		var mi := _objet(mailles[i % 2], "statue", Transform3D(base, pied))
		mi.name = "Gardien%d" % (i + 1)
		_gardiens.append({"noeud": mi, "pos": pied, "eveille": false})
		_boite_solide(Vector3(1.6, PIEDESTAL, 1.6), Transform3D(base, pied + Vector3(0, PIEDESTAL * 0.5, 0)))
		var corps := CylinderShape3D.new()
		corps.radius = 0.6
		corps.height = 3.0
		_solide(corps, Transform3D(base, pied + Vector3(0, PIEDESTAL + 1.5, 0)))
		_reserver(p, 1.5)
		_habiller_gardien(pied, base, i)


## Lierre, glycine, fleurs et lanternes autour d'un piédestal.
func _habiller_gardien(pied: Vector3, base: Basis, i: int) -> void:
	# Le lierre grimpe par les angles et l'arrière ; la face et son emblème restent lisibles.
	for k in 34:
		var cote := _hasard.randi() % 4
		var h := PIEDESTAL * pow(_hasard.randf(), 1.4)
		var l := _hasard.randf_range(-0.85, 0.85)
		if cote == 0 and absf(l) < 0.5:
			l = signf(l + 0.01) * _hasard.randf_range(0.55, 0.9)
		var f := _ry(PI * 0.5 * cote)
		var d := base * f * Vector3(l, 0, 0.78)
		_feuillage(pied + d + Vector3(0, h + 0.08, 0), _hasard.randf_range(0.28, 0.5), d + Vector3(0, 0.4, 0), 0.0)
	# Une tige de glycine passe derrière l'épaule et laisse tomber ses grappes de chaque côté.
	for s: float in ([-1.0, 1.0] if i % 3 != 1 else [-1.0]):
		for k in 4:
			var haut := base * Vector3(s * _hasard.randf_range(0.62, 0.92), PIEDESTAL + _hasard.randf_range(1.3, 2.1), _hasard.randf_range(-0.45, 0.0))
			_grappe(pied + haut, _hasard.randf_range(0.8, 1.35), _hasard.randf_range(0.24, 0.34))
			_feuillage(pied + haut + Vector3(0, 0.05, 0), _hasard.randf_range(0.3, 0.5), base * Vector3(s, 0.4, -0.3), 0.0)
		for k in 5:
			var q := base * Vector3(s * 0.72, PIEDESTAL + 0.25 * k, -0.5)
			_feuillage(pied + q, _hasard.randf_range(0.35, 0.6), base * Vector3(s, 0.2, -0.6), 0.0)
	# Petites lanternes au pied de la statue.
	for s: float in ([-0.62, 0.62] if i % 2 == 0 else [0.62]):
		_lot(_maille_lanterne(), "lanterne", _t(pied + base * Vector3(s, PIEDESTAL, 0.55), Vector3.ONE * 0.42, base * _ry(s)))
	for s: float in [-1.0, 1.0]:
		var q := pied + base * Vector3(s * _hasard.randf_range(1.5, 1.75), 0, _hasard.randf_range(-0.2, 0.25))
		_massif_fleuri(_au_sol(q), _hasard.randf_range(0.95, 1.25), i + int(s))


func _au_sol(q: Vector3) -> Vector3:
	return Vector3(q.x, _sol(q.x, q.z), q.z)


## Moine de pierre (3 m) sur son piédestal, tourné vers +Z. `genre` : 0 mains jointes, 1 tenant un bâton.
func _statue(genre: int) -> ArrayMesh:
	var a := Atelier.new()
	_robe(a, genre)
	_mozette(a)
	_capuche(a)
	_visage(a, genre)
	_bras(a, genre)
	_cordon(a, genre)
	# Élancé : plus haut que nature.
	a.deplacer(0, Transform3D(Basis.from_scale(Vector3(0.97, 1.14, 1.02)), Vector3(0, PIEDESTAL, 0)))
	_piedestal(a)
	return a.maille()


## Rayon de la robe : [hauteur, demi-largeur, demi-profondeur].
const ROBE := [[0.0, 0.70, 0.62], [0.05, 0.68, 0.60], [0.22, 0.60, 0.54], [0.6, 0.53, 0.47], [1.05, 0.47, 0.41], [1.45, 0.42, 0.355], [1.68, 0.385, 0.325],
		[1.76, 0.385, 0.325], [1.95, 0.43, 0.345], [2.2, 0.465, 0.335], [2.36, 0.42, 0.29], [2.47, 0.28, 0.22], [2.56, 0.16, 0.16]]


static func _profil(table: Array, y: float) -> Vector2:
	for k in table.size() - 1:
		if y <= table[k + 1][0]:
			var f: float = smoothstep(0.0, 1.0, (y - table[k][0]) / (table[k + 1][0] - table[k][0])) * 0.5 + 0.5 * (y - table[k][0]) / (table[k + 1][0] - table[k][0])
			return Vector2(lerpf(table[k][1], table[k + 1][1], f), lerpf(table[k][2], table[k + 1][2], f))
	return Vector2(table[-1][1], table[-1][2])


## Plis : crêtes rondes et creux étroits, irréguliers, qui glissent un peu en descendant. De -1 (creux) à 1.
static func _plis(angle: float, y: float, graine: float) -> float:
	var s := sin(angle * 8.0 + 1.4 * sin(angle * 2.0 + graine) + 0.5 * y)
	var t := sin(angle * 13.0 + 2.0 * sin(angle + graine * 2.0) - 0.8 * y)
	return (1.0 - 2.0 * pow(1.0 - absf(s), 1.6)) * 0.65 + (1.0 - 2.0 * pow(1.0 - absf(t), 2.0)) * 0.35


func _robe(a: Atelier, genre: int) -> void:
	var nu := 50
	var nv := 22
	var d := a.p.size()
	for j in nv + 1:
		var v := float(j) / nv
		var y := 2.56 * (v * 0.75 + v * v * 0.25)
		var r := _profil(ROBE, y)
		# Les plis naissent à la ceinture et s'ouvrent vers l'ourlet.
		var ampleur := 0.028 + 0.085 * pow(clampf(1.0 - y / 1.7, 0.0, 1.0), 0.8) if y < 1.7 else 0.03 * (1.0 - smoothstep(2.1, 2.4, y))
		for i in nu + 1:
			var an := TAU * (i % nu) / nu
			var pli := _plis(an, y, genre * 1.7)
			var devant := maxf(sin(an), 0.0)
			# Le scapulaire : un pan plus lisse, posé devant.
			var x := cos(an)
			var pan := (1.0 - smoothstep(0.30, 0.40, absf(x))) * smoothstep(0.4, 0.7, devant) * smoothstep(0.10, 0.16, y)
			var e := 1.0 + ampleur * pli * (1.0 - 0.75 * pan) + 0.075 * pan
			# Un genou se devine sous l'étoffe : le poids est sur l'autre jambe.
			var genou := exp(-pow((an - PI * (0.36 if genre == 0 else 0.64)) / 0.34, 2.0) - pow((y - 0.98) / 0.36, 2.0)) * 0.10
			var q := Vector3(x * r.x * e, y, sin(an) * r.y * e + genou)
			# L'ourlet casse sur la pierre, plus long derrière.
			if y < 0.25:
				q *= Vector3(1.0 + 0.05 * pli, 1, 1.0 + 0.05 * pli + 0.10 * maxf(-sin(an), 0.0) * (1.0 - y / 0.25))
			q.x += 0.03 * sin(y * 1.9) * (1.0 if genre == 0 else -1.0)
			var creux := clampf(0.62 + 0.38 * pli + pan * 0.3, 0.25, 1.0) * (0.75 + 0.25 * smoothstep(0.0, 0.2, y))
			a.sommet(q, Color(creux, 0, 0.25 * (1.0 - smoothstep(0.1, 0.9, y)) + (0.12 if pli < -0.4 else 0.03)))
	a.grille(d, nu, nv)


## Petite cape qui couvre les épaules, bord ondulé.
func _mozette(a: Atelier) -> void:
	a.groupe = 1
	var nu := 48
	var rangs := [[2.60, 0.17, 0.17], [2.50, 0.29, 0.235], [2.40, 0.40, 0.30], [2.28, 0.475, 0.35], [2.14, 0.52, 0.385], [2.02, 0.545, 0.405], [1.97, 0.545, 0.405], [1.99, 0.51, 0.375], [2.15, 0.45, 0.34]]
	var d := a.p.size()
	for j in range(rangs.size() - 1, -1, -1):
		var r: Array = rangs[j]
		var bas := clampf((2.5 - r[0]) / 0.6, 0.0, 1.0)
		for i in nu + 1:
			var an := TAU * (i % nu) / nu
			var pli := _plis(an, 0.4, 4.0)
			var e := 1.0 + 0.055 * pli * bas
			var y: float = r[0] - 0.10 * bas * maxf(sin(an), 0.0) - 0.06 * bas * maxf(-sin(an), 0.0) + 0.03 * bas * sin(an * 5.0)
			var creux := clampf(0.7 + 0.3 * pli * bas, 0.3, 1.0) * (0.3 if j > 6 else 1.0)
			a.sommet(Vector3(cos(an) * r[1] * e, y, sin(an) * r[2] * e), Color(creux, 0, 0.30))
	a.grille(d, nu, rangs.size() - 1)
	a.groupe = 0


## Capuche profonde : une suite d'arches, de la nuque au bord, qui se retourne vers l'intérieur.
func _capuche(a: Atelier) -> void:
	a.groupe = 2
	var nu := 30
	# [z, demi-largeur, montée, centre y, creux, lueur]
	var arches := [[-0.37, 0.02, 0.02, 2.66, 0.8, 0.0], [-0.355, 0.13, 0.16, 2.66, 0.9, 0.0], [-0.28, 0.235, 0.29, 2.65, 1.0, 0.0], [-0.15, 0.295, 0.37, 2.64, 1.0, 0.0],
			[0.0, 0.318, 0.415, 2.63, 1.0, 0.0], [0.13, 0.318, 0.43, 2.62, 1.0, 0.0], [0.25, 0.305, 0.425, 2.60, 1.0, 0.0], [0.335, 0.29, 0.405, 2.59, 1.0, 0.0],
			[0.365, 0.262, 0.372, 2.59, 0.9, 0.0], [0.335, 0.236, 0.342, 2.59, 0.5, 0.15], [0.22, 0.225, 0.33, 2.60, 0.3, 0.6], [0.05, 0.215, 0.31, 2.62, 0.15, 1.0], [-0.12, 0.17, 0.24, 2.63, 0.08, 1.0], [-0.17, 0.01, 0.01, 2.63, 0.05, 1.0]]
	var d := a.p.size()
	for j in arches.size():
		var r: Array = arches[j]
		for i in nu + 1:
			var th := lerpf(-2.5, 2.5, float(i) / nu)
			var c := cos(th)
			var s := sin(th)
			var evase := 1.0 + 0.42 * smoothstep(1.7, 2.5, absf(th)) * (1.0 if j < 9 else 0.4)      # l'étoffe s'étale sur les épaules
			var pointe := 1.0 + 0.10 * pow(maxf(c, 0.0), 6.0)                                       # et se pince au sommet
			var pli := 1.0 + (0.035 * sin(th * 6.0 + float(j) * 0.55) if j > 1 and j < 8 else 0.0)
			var q := Vector3(s * r[1] * evase * pli, r[3] + c * r[2] * pointe * pli, r[0])
			q.z += 0.075 * maxf(c, 0.0) * smoothstep(0.05, 0.33, r[0]) - 0.06 * smoothstep(1.5, 2.5, absf(th)) * smoothstep(0.0, 0.3, r[0])
			a.sommet(q, Color(r[4] * (0.82 + 0.18 * cos(th * 6.0 + float(j) * 0.55)), r[5], 0.16 if j < 8 else 0.0))
	a.grille(d, nu, arches.size() - 1)
	a.groupe = 0


## Visage baissé, dans l'ombre de la capuche.
func _visage(a: Atelier, genre: int) -> void:
	a.groupe = 3
	var d := a.p.size()
	var forme := func(s: Vector3) -> Vector3:
		var q := s
		var av := smoothstep(0.35, 0.9, s.z)
		q.z += av * (0.30 * exp(-pow(s.x / 0.16, 2.0) - pow((s.y + 0.06) / 0.20, 2.0))                 # nez
				- 0.16 * exp(-pow((absf(s.x) - 0.36) / 0.17, 2.0) - pow((s.y - 0.10) / 0.12, 2.0))         # orbites
				+ 0.10 * exp(-pow((s.y - 0.30) / 0.12, 2.0))                                               # arcade
				+ 0.08 * exp(-pow(s.x / 0.30, 2.0) - pow((s.y + 0.42) / 0.07, 2.0))                        # lèvres
				- 0.05 * exp(-pow(s.x / 0.35, 2.0) - pow((s.y + 0.55) / 0.06, 2.0))
				+ 0.14 * exp(-pow(s.x / 0.28, 2.0) - pow((s.y + 0.78) / 0.15, 2.0)))                       # menton
		q.x *= 1.0 - 0.22 * smoothstep(0.0, -1.0, s.y)
		return q
	a.boule(Vector3.ZERO, Vector3(0.152, 0.215, 0.165), 22, 18, Color(0.62, 0.35, 0.0), forme)
	a.deplacer(d, Transform3D(Basis.from_euler(Vector3(0.26, 0.14 if genre == 0 else -0.10, 0)), Vector3(0, 2.63, 0.135)))
	a.tuyau(PackedVector3Array([Vector3(0, 2.36, 0.02), Vector3(0, 2.46, 0.05), Vector3(0, 2.56, 0.08)]), PackedFloat32Array([0.12, 0.09, 0.09]), 10, Color(0.4, 0.2, 0))
	a.groupe = 0


## Bras pliés dans de larges manches qui pendent, mains jointes devant la poitrine.
func _bras(a: Atelier, genre: int) -> void:
	for s: float in [-1.0, 1.0]:
		var main := Vector3(s * 0.085, 1.80, 0.53)
		if genre == 1:
			main = Vector3(s * 0.05, 1.72 + s * 0.13, 0.55)
		var pts := PackedVector3Array()
		var ra := PackedFloat32Array()
		var pe := PackedFloat32Array()
		var cles := [Vector3(s * 0.33, 2.26, 0.0), Vector3(s * 0.425, 2.02, 0.05), Vector3(s * 0.455, 1.74, 0.16), Vector3(s * 0.34, 1.64, 0.36), main + Vector3(s * 0.12, -0.01, -0.06)]
		for k in 15:
			var t := k / 14.0 * 4.0
			var i := mini(int(t), 3)
			var f := t - i
			pts.append((cles[i] as Vector3).cubic_interpolate(cles[i + 1], cles[maxi(i - 1, 0)], cles[mini(i + 2, 4)], f))
			ra.append(lerpf(0.125, 0.155, k / 14.0) + 0.012 * sin(k * 2.3))
			pe.append(0.34 * smoothstep(0.45, 1.0, k / 14.0) + 0.03 * sin(k * 1.9))
		# La manche se retourne à l'intérieur : bord épais, fond sombre.
		pts.append(pts[14] + (pts[14] - pts[13]) * 0.15)
		ra.append(0.125)
		pe.append(0.31)
		pts.append(pts[12])
		ra.append(0.09)
		pe.append(0.2)
		a.groupe = 4 + int(s)
		var d := a.p.size()
		a.tuyau(pts, ra, 16, Color(0.95, 0, 0.10), 0.05, pe)
		for q in range(a.p.size() - 34, a.p.size()):
			a.c[q] = Color(0.30 if q < a.p.size() - 17 else 0.10, 0, 0)
		for q in range(d, a.p.size() - 34):
			if a.p[q].y < 1.62:
				a.c[q] = Color(0.8, 0, 0.10)
		# Main : paume et quatre doigts repliés sur ceux de l'autre main.
		a.groupe = 7 + int(s)
		var pierre := Color(0.9, 0, 0)
		a.tuyau(PackedVector3Array([pts[12], main + Vector3(s * 0.05, 0, 0)]), PackedFloat32Array([0.05, 0.045]), 8, pierre)
		a.boule(main + Vector3(s * 0.01, 0, 0), Vector3(0.062, 0.085, 0.058), 10, 7, pierre)
		for k in 4:
			var y := main.y + 0.062 - 0.038 * k
			a.tuyau(PackedVector3Array([Vector3(main.x + s * 0.035, y, main.z + 0.035), Vector3(main.x - s * 0.03, y + 0.004, main.z + 0.072), Vector3(main.x - s * 0.105, y - 0.004, main.z + 0.045)]),
					PackedFloat32Array([0.021, 0.021, 0.013]), 6, pierre)
		a.tuyau(PackedVector3Array([Vector3(main.x + s * 0.03, main.y + 0.06, main.z), Vector3(main.x - s * 0.01, main.y + 0.125, main.z + 0.03)]), PackedFloat32Array([0.024, 0.015]), 6, pierre)
	a.groupe = 0


## Corde nouée à la taille, ses deux bouts qui pendent ; le bâton de marche du second modèle.
func _cordon(a: Atelier, genre: int) -> void:
	a.groupe = 10
	var tour := PackedVector3Array()
	var ra := PackedFloat32Array()
	for k in 29:
		var an := TAU * k / 28.0
		var pan := 0.03 * smoothstep(0.8, 1.0, sin(an))
		tour.append(Vector3(cos(an) * 0.405, 1.70 - 0.02 * sin(an), sin(an) * (0.35 + pan)))
		ra.append(0.028)
	a.tuyau(tour, ra, 6, Color(0.95, 0, 0.1))
	for s: float in [-1.0, 1.0]:
		var bout := PackedVector3Array([Vector3(0.10, 1.70, 0.375), Vector3(0.12 + s * 0.03, 1.45, 0.415), Vector3(0.13 + s * 0.035, 1.10 + s * 0.06, 0.46)])
		a.tuyau(bout, PackedFloat32Array([0.022, 0.022, 0.02]), 6, Color(0.95, 0, 0))
		a.boule(bout[2], Vector3(0.036, 0.05, 0.036), 7, 5, Color(0.9, 0, 0))
	if genre == 1:
		a.tuyau(PackedVector3Array([Vector3(0, 0.02, 0.72), Vector3(0, 1.1, 0.67), Vector3(0, 2.02, 0.62)]), PackedFloat32Array([0.036, 0.036, 0.034]), 8, Color(0.95, 0, 0.1))
		a.boule(Vector3(0, 2.07, 0.617), Vector3(0.062, 0.075, 0.062), 10, 7, Color(1, 0, 0))
	a.groupe = 0


func _piedestal(a: Atelier) -> void:
	var usee := Color(0.95, 0, 0.75)
	var base := [[1.74, 0.0, 0.22], [1.56, 0.22, 0.30], [1.36, 0.30, 0.86], [1.50, 0.89, 0.95], [1.64, 0.95, 1.06], [1.52, 1.06, 1.10]]
	for b: Array in base:
		a.boite(Vector3(0, (b[1] + b[2]) * 0.5, 0), Vector3(b[0], b[2] - b[1], b[0]), usee)
	# Joint lumineux sous la corniche.
	a.boite(Vector3(0, 0.875, 0), Vector3(1.40, 0.035, 1.40), Color(1, 0, 0, 0))
	# Papillon gravé sur la face : il s'allume avec le gardien.
	for s: float in [-1.0, 1.0]:
		for aile: Array in [[Vector2(0.17, 0.64), Vector2(0.17, 0.10), 0.55], [Vector2(0.11, 0.49), Vector2(0.11, 0.075), -0.6]]:
			var d := a.sommet(Vector3(s * aile[0].x, aile[0].y, 0.688), Color(1, 0, 0, 0))
			for k in 15:
				var an := TAU * k / 14.0
				var q: Vector2 = (Vector2(cos(an), sin(an)) * aile[1]).rotated(aile[2])
				a.sommet(Vector3(s * (aile[0].x + q.x), aile[0].y + q.y, 0.688), Color(1, 0, 0, 0))
				if k > 0:
					a.ix.append_array([d, d + k, d + k + 1] if s < 0.0 else [d, d + k + 1, d + k])


# ---------------------------------------------------------------- le grand chêne

func _grand_chene() -> void:
	var a := Atelier.new()
	var o := _pose(Vector2(CHENE_PIED.x, CHENE_PIED.z))
	var racines: Array[float] = []
	for k in 11:
		racines.append(TAU * k / 11.0 + _hasard.randf_range(-0.16, 0.16))
	# Tronc : le pied s'évase vers chaque racine, la fourche s'élargit.
	var nu := 72
	var nv := 24
	var d := a.p.size()
	for j in nv + 1:
		var v := float(j) / nv
		var y := -0.4 + 8.4 * pow(v, 1.25)
		var r := 1.72 + 0.35 * smoothstep(5.0, 7.6, y) + 0.6 * exp(-maxf(y, 0.0) / 1.6)
		r = (r + 0.28) * (1.0 - 0.97 * smoothstep(6.6, 8.0, y))       # la fourche se referme entre les branches
		for i in nu + 1:
			var an := TAU * (i % nu) / nu
			var tors := an + 0.07 * y
			var lobe := 0.0
			for k in racines.size():
				lobe = maxf(lobe, exp(-pow(angle_difference(tors, racines[k]) / 0.21, 2.0)))
			var rr := r * (1.0 + 0.07 * sin(tors * 5.0 + 1.0) + 0.04 * sin(tors * 9.0 - y))
			rr += lobe * (1.55 * exp(-maxf(y, 0.0) / 0.95) + 0.30 * exp(-maxf(y, 0.0) / 3.2))
			rr += 0.16 * _bruit.get_noise_3d(cos(an) * 3.0, y * 0.8, sin(an) * 3.0)
			a.sommet(o + Vector3(cos(an) * rr + 0.05 * y, y, sin(an) * rr), Color(0.45 + 0.55 * clampf(lobe + y / 4.0, 0.0, 1.0), 0, 0), Vector2(30.0 * i / nu, y), Vector2(30, 0))
	a.grille(d, nu, nv)
	# Racines : elles serpentent sur le sol, se divisent et s'y enfoncent.
	for k in racines.size():
		_racine(a, o, racines[k], _hasard.randf_range(5.2, 7.8), 0.62)
		if k % 2 == 0:
			_racine(a, o, racines[k] + 0.24, _hasard.randf_range(4.2, 5.8), 0.34)
	var tronc := CylinderShape3D.new()
	tronc.radius = 2.2
	tronc.height = 8.0
	_solide(tronc, Transform3D(Basis(), o + Vector3(0, 4, 0)))
	# Charpente : [azimut (0 = est, PI/2 = sud), hauteur de départ, portée, montée, diamètre].
	var branches := [[PI * 1.07, 5.2, 10.5, 3.2, 0.74], [PI * 1.42, 5.9, 9.0, 4.0, 0.68], [PI * 1.78, 5.7, 8.5, 4.4, 0.60], [0.15, 5.3, 9.0, 3.4, 0.66], [PI * 0.42, 5.8, 8.8, 4.2, 0.62],
			[PI * 0.76, 5.0, 9.4, 3.0, 0.70], [PI * 1.25, 7.0, 5.5, 7.5, 0.72], [PI * 0.2, 7.0, 5.0, 8.0, 0.66], [PI * 1.7, 7.2, 4.0, 8.6, 0.55]]
	for b: Array in branches:
		_branche(a, o, b)
	var chene := _objet(a.maille(), "ecorce_chene", Transform3D())
	chene.name = "GrandChene"
	_reserver(Vector2(o.x, o.z), 5.5)
	_pendre_lanternes()
	# Lierre et mousse pendante sur le tronc, petites lanternes entre les racines.
	for k in 90:
		var an := _hasard.randf() * TAU
		var y := 0.5 + 6.0 * pow(_hasard.randf(), 1.3)
		if absf(sin(an * 2.0 + y * 0.25)) < 0.55:
			continue
		var dir := Vector3(cos(an), 0, sin(an))
		_feuillage(o + dir * (1.9 + 1.0 * exp(-y / 1.1)) + Vector3(0.05 * y, y, 0), _hasard.randf_range(0.4, 0.75), dir + Vector3(0, 0.3, 0), 0.0)
	for k in 7:
		var an := TAU * k / 7.0 + 0.2
		var p := Vector2(o.x + cos(an) * 4.5, o.z + sin(an) * 4.5)
		if p.distance_to(MARE_C) > 6.5:
			_lot(_maille_lanterne(), "lanterne", _t(_pose(p), Vector3.ONE * 0.75, _ry(an)))


func _racine(a: Atelier, o: Vector3, angle: float, longueur: float, rayon: float) -> void:
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var an := angle
	var p := Vector2(cos(an), sin(an)) * 1.5
	var n := 12
	for k in n:
		var t := k / float(n - 1)
		var q := Vector2(o.x, o.z) + p
		var sol := _sol(q.x, q.y)
		pts.append(Vector3(q.x, sol + 1.15 * exp(-t * 5.0) + 0.16 - 0.42 * t * t + 0.10 * sin(t * 9.0 + angle * 3.0), q.y))
		ra.append(rayon * (1.0 - 0.82 * t) * (1.0 + 0.10 * sin(t * 13.0 + angle)))
		an += _hasard.randf_range(-0.17, 0.17)
		p += Vector2(cos(an), sin(an)) * (longueur - 1.5) / (n - 1)
	a.tuyau(pts, ra, 10, Color(0.85, 0, 0), 0.10)
	if rayon > 0.5:
		var c := CapsuleShape3D.new()
		c.radius = 0.36
		c.height = 2.9
		var de := pts[3]
		var a_pt := pts[7]
		_solide(c, Transform3D(_selon(a_pt - de), (de + a_pt) * 0.5 - Vector3(0, 0.05, 0)))


## Une maîtresse branche, ses rameaux et leurs bouquets de feuilles.
func _branche(a: Atelier, o: Vector3, b: Array) -> void:
	var dir := Vector3(cos(b[0]), 0, sin(b[0]))
	var cote := Vector3(-dir.z, 0, dir.x)
	var portee: float = b[2]
	var montee: float = b[3]
	var depart: Vector3 = o + dir * 0.7 + Vector3(0.05 * b[1], b[1], 0)
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var ph := _hasard.randf() * TAU
	var n := 13
	for k in n:
		var t := k / float(n - 1)
		# Elle sort en montant, s'alourdit et s'étale, puis relève la pointe.
		var h := montee * (0.55 * sqrt(t) + 0.45 * t * t * t) - 0.9 * sin(t * PI) * (1.0 if portee > 7.0 else 0.0)
		var s := sin(t * 5.0 + ph) * 0.55 * t + sin(t * 9.0 + ph * 2.0) * 0.22 * t
		pts.append(depart + dir * portee * t + cote * s + Vector3(0, h + 0.18 * sin(t * 8.0 + ph), 0))
		ra.append(lerpf(b[4], b[4] * 0.24, pow(t, 0.8)))
	a.tuyau(pts, ra, 11, Color(0.95, 0, 0), 0.09)
	if portee > 7.0:
		_accroches.append(pts[5])
		_accroches.append(pts[8])
		_accroches.append(pts[11])
	for k in [5, 7, 9, 10, 12]:
		var sens := 1.0 if k % 2 == 0 else -1.0
		var d2 := (dir * _hasard.randf_range(0.5, 1.0) + cote * sens * _hasard.randf_range(0.5, 1.0) + Vector3(0, _hasard.randf_range(0.35, 0.8), 0)).normalized()
		var l := _hasard.randf_range(2.6, 3.8)
		_rameau(a, o, pts[k], d2, l, ra[k] * 0.62, 2)


func _rameau(a: Atelier, o: Vector3, de: Vector3, dir: Vector3, longueur: float, rayon: float, niveau: int) -> void:
	var courbure := Vector3(_hasard.randf_range(-0.5, 0.5), _hasard.randf_range(-0.1, 0.5), _hasard.randf_range(-0.5, 0.5))
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	for k in 6:
		var t := k / 5.0
		pts.append(de + dir * longueur * t + courbure * longueur * 0.4 * t * t)
		ra.append(rayon * (1.0 - 0.7 * t))
	a.tuyau(pts, ra, 6, Color(0.9, 0, 0))
	if niveau > 0:
		for k in [3, 5]:
			var d2 := (dir + Vector3(_hasard.randf_range(-0.9, 0.9), _hasard.randf_range(-0.15, 0.7), _hasard.randf_range(-0.9, 0.9))).normalized()
			if niveau > 1 or k == 5:
				_rameau(a, o, pts[k], d2, longueur * 0.62, ra[k] * 0.75, niveau - 1)
	var coeur := o + Vector3(0, 8.5, 0)
	for k in (13 if niveau == 0 else 7):
		var p := pts[5 if niveau == 0 else 4] + Vector3(_hasard.randf_range(-1.3, 1.3), _hasard.randf_range(-0.5, 0.9), _hasard.randf_range(-1.3, 1.3))
		if Vector2(p.x, p.z).distance_to(PlanLieux.centre("gardiens")) > 47.5 or p.y < 6.6:
			continue
		_carte_feuilles(_feuilles_chene, _feuilles_chene_c, p, _hasard.randf_range(1.5, 2.4), p - coeur)


func _carte_feuilles(t: Array[Transform3D], c: Array[Color], p: Vector3, taille: float, dehors: Vector3) -> void:
	var d := (dehors.normalized() + Vector3(0, 0.35, 0)).normalized()
	var b := Basis.from_euler(Vector3(_hasard.randf_range(-1.1, 1.1), _hasard.randf() * TAU, _hasard.randf() * TAU))
	t.append(Transform3D(b.scaled(Vector3.ONE * taille), p))
	c.append(Color(d.x * 0.5 + 0.5, d.y * 0.5 + 0.5, d.z * 0.5 + 0.5, _hasard.randf()))


func _pendre_lanternes() -> void:
	var rang := 0
	for q in _accroches:
		rang += 1
		var taille := _hasard.randf_range(0.95, 1.3) if rang % 3 != 0 else 0.75
		var sol := _sol(q.x, q.z)
		# Le bas de la lanterne reste au-dessus des têtes, à des hauteurs variées.
		var chaine := clampi(roundi((q.y - sol - _hasard.randf_range(3.2, 4.8) - 1.2 * taille) / taille), 1, 5)
		_lot(_maille_lanterne_ronde(chaine), "lanterne_chene", _t(q, Vector3.ONE * taille, _ry(rang)))


## Grande lanterne ronde : chaîne de `chaine` m depuis l'origine, puis la cage de bronze bombée et son verre.
func _maille_lanterne_ronde(chaine: int) -> Mesh:
	var cle := "ronde:%d" % chaine
	if _meshes.has(cle):
		return _meshes[cle]
	var a := Atelier.new()
	var bronze := Color(0, 0, 0)
	var y0 := -float(chaine)
	a.tuyau(PackedVector3Array([Vector3(0, 0.1, 0), Vector3(0, y0, 0)]), PackedFloat32Array([0.018, 0.018]), 4, bronze)
	var cercles := [[-0.16, 0.20], [-0.28, 0.38], [-0.62, 0.45], [-0.96, 0.38], [-1.08, 0.20]]
	for k: Array in cercles:
		var tour := PackedVector3Array()
		var ra := PackedFloat32Array()
		for i in 13:
			var an := TAU * i / 12.0
			tour.append(Vector3(cos(an) * k[1], y0 + k[0], sin(an) * k[1]))
			ra.append(0.018)
		a.tuyau(tour, ra, 3, bronze)
	for i in 8:
		var an := TAU * i / 8.0
		var barre := PackedVector3Array([Vector3(0, y0, 0)])
		var ra := PackedFloat32Array([0.012])
		for k: Array in cercles:
			barre.append(Vector3(cos(an) * k[1], y0 + k[0], sin(an) * k[1]))
			ra.append(0.014)
		a.tuyau(barre, ra, 4, bronze)
	# Chapeau plein, plateau et verre lumineux.
	var d := a.p.size()
	for r: Array in [[0.0, -1.10, 0.0], [0.24, -1.06, 0.0], [0.24, -1.02, 0.0], [0.20, -1.0, 1.0], [0.23, -0.75, 1.0], [0.23, -0.5, 1.0], [0.18, -0.3, 1.0], [0.30, -0.28, 0.0], [0.10, -0.12, 0.0], [0.03, 0.04, 0.0]]:
		for i in 13:
			var an := TAU * (i % 12) / 12.0
			a.sommet(Vector3(cos(an) * r[0], y0 + r[1], sin(an) * r[0]), Color(r[2], 0, 0), Vector2(0.5 + 0.5 * cos(an * 2.0) * 0.4, (r[1] + 1.0) / 0.7))
	a.grille(d, 12, 9)
	a.boule(Vector3(0, y0 - 1.17, 0), Vector3(0.05, 0.07, 0.05), 6, 4, bronze)
	_meshes[cle] = a.maille()
	return _meshes[cle]


## Lanterne de sentier posée au sol, haute de 1 m (à réduire).
func _maille_lanterne() -> Mesh:
	if _meshes.has("sentier"):
		return _meshes["sentier"]
	var a := Atelier.new()
	var bronze := Color(0, 0, 0)
	a.boite(Vector3(0, 0.04, 0), Vector3(0.56, 0.08, 0.56), bronze)
	a.boite(Vector3(0, 0.37, 0), Vector3(0.36, 0.56, 0.36), Color(1, 0, 0), Basis(), true)
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.2, 0.2]:
			a.boite(Vector3(x, 0.37, z), Vector3(0.05, 0.6, 0.05), bronze)
	for k in 4:
		var f := _ry(PI * 0.5 * k)
		for s: float in [-1.0, 1.0]:
			a.boite(f * Vector3(0, 0.37, 0.195), Vector3(0.018, 0.62, 0.018), bronze, f * Basis(Vector3.BACK, s * 0.56))
	a.boite(Vector3(0, 0.68, 0), Vector3(0.54, 0.05, 0.54), bronze)
	var d := a.p.size()
	for k in 4:
		var an := PI * 0.25 + PI * 0.5 * k
		var an2 := an + PI * 0.5
		a.sommet(Vector3(cos(an) * 0.37, 0.70, sin(an) * 0.37), bronze, Vector2.ZERO, Vector2.ZERO, true)
		a.sommet(Vector3(cos(an2) * 0.37, 0.70, sin(an2) * 0.37), bronze, Vector2.ZERO, Vector2.ZERO, true)
		a.sommet(Vector3(0, 0.94, 0), bronze, Vector2.ZERO, Vector2.ZERO, true)
		a.ix.append_array([d + k * 3, d + k * 3 + 1, d + k * 3 + 2])
	var anneau := PackedVector3Array()
	var ra := PackedFloat32Array()
	for i in 9:
		anneau.append(Vector3(cos(TAU * i / 8.0) * 0.07, 0.99 + sin(TAU * i / 8.0) * 0.07, 0))
		ra.append(0.013)
	a.tuyau(anneau, ra, 4, bronze)
	_meshes["sentier"] = a.maille()
	return _meshes["sentier"]


# ---------------------------------------------------------------- mare et cascade

func _cascade_vers(avance: float, cote := 0.0, y := 0.0) -> Vector3:
	var l := Vector2(-CASCADE_DIR.y, CASCADE_DIR.x)
	var p := MARE_C + CASCADE_DIR * avance + l * cote
	return Vector3(p.x, y, p.y)


func _mare_et_cascade() -> void:
	var contour := PackedVector2Array()
	for i in 26:
		contour.append(MARE_C + Vector2.from_angle(TAU * i / 26.0) * 5.6)
	_plan_eau(contour, PlanLieux.EAU, "eau_mare")
	# Le mur de rochers : gros blocs au pied, dalles plates en haut, d'où l'eau déborde.
	for r: Array in [
		# [avance, côté, y du centre, taille]
		[5.9, -0.1, 0.3, Vector3(2.2, 2.6, 2.4)], [5.7, -2.3, 0.2, Vector3(2.1, 2.5, 2.0)], [5.65, 2.3, 0.15, Vector3(2.0, 2.3, 2.1)],
		[6.3, -4.2, 0.35, Vector3(2.5, 2.9, 2.4)], [6.2, 4.3, 0.3, Vector3(2.4, 2.6, 2.5)], [7.6, 1.6, 0.5, Vector3(2.6, 2.8, 2.6)],
		[7.6, -1.9, 0.6, Vector3(2.6, 3.0, 2.5)], [4.6, -5.3, 0.1, Vector3(1.7, 1.7, 1.8)], [4.3, 5.2, 0.1, Vector3(1.8, 1.6, 1.7)],
		[8.6, -0.2, 0.4, Vector3(2.4, 2.9, 2.8)], [8.2, -4.3, 0.2, Vector3(2.0, 2.2, 2.2)], [8.0, 4.4, 0.1, Vector3(2.0, 2.0, 2.2)]]:
		var p := _cascade_vers(r[0], r[1], r[2])
		_bloc_roche(p, r[3], true)
	for r: Array in [[5.6, -1.75, 1.60, Vector3(1.5, 0.75, 1.4)], [5.5, 1.75, 1.55, Vector3(1.5, 0.7, 1.4)], [7.3, 0.0, 1.50, Vector3(2.6, 0.9, 2.8)],
			[6.2, -3.6, 1.62, Vector3(1.9, 0.7, 1.6)], [6.0, 3.6, 1.35, Vector3(1.8, 0.7, 1.7)]]:
		_bloc_roche(_cascade_vers(r[0], r[1], r[2]), r[3], false)
	# Rochers de rive et pierres dans l'eau.
	for k in 17:
		var an := TAU * k / 17.0 + _hasard.randf_range(-0.1, 0.1)
		var dir := Vector2.from_angle(an)
		if dir.dot(CASCADE_DIR) > 0.62:
			continue
		var p := MARE_C + dir * _hasard.randf_range(4.7, 5.6)
		var t := _hasard.randf_range(0.8, 1.5)
		_bloc_roche(_pose(p, 0.10), Vector3(t, t * 0.75, t * _hasard.randf_range(0.8, 1.1)), k % 2 == 0)
	for q: Vector2 in [Vector2(3.4, -2.6), Vector2(3.3, 2.5), Vector2(2.7, -3.2), Vector2(1.6, 3.4)]:
		_bloc_roche(_cascade_vers(q.x, q.y, PlanLieux.EAU - 0.05), Vector3.ONE * _hasard.randf_range(0.6, 1.0), false)
	# L'eau : un bassin en haut, une grande chute et deux filets.
	var haut := PackedVector2Array()
	for i in 14:
		var v := _cascade_vers(6.15 + 1.25 * cos(TAU * i / 14.0), 1.25 * sin(TAU * i / 14.0))
		haut.append(Vector2(v.x, v.z))
	_plan_eau(haut, 1.93, "eau_mare")
	var a := Atelier.new()
	_nappe(a, 4.30, 0.0, 2.0, 1.97)
	_nappe(a, 4.20, -2.55, 0.6, 1.62)
	_nappe(a, 4.20, 2.40, 0.5, 1.52)
	var chute := _objet(a.maille(), "cascade_source", Transform3D())
	chute.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chute.name = "Cascade"
	_nenuphars(Vector2(79.6, 150.6), 4, 1)
	_nenuphars(Vector2(80.0, 154.2), 3, 1)
	_lueur(_cascade_vers(3.6, 0.2, 0.35), Color("ffae55"), 2.2, 7.0)
	for q: Array in [[4.9, -1.35, 2.0, 0.55], [5.0, 1.5, 1.95, 0.5], [4.6, -4.6, 1.0, 0.7], [4.0, 4.3, 0.75, 0.7]]:
		_lot(_maille_lanterne(), "lanterne", _t(_cascade_vers(q[0], q[1], q[2]), Vector3.ONE * q[3], _ry(q[1])))
	# Bruine au pied de la chute.
	var bruine := _particules(16, 1.6, _cascade_vers(4.0, 0, PlanLieux.EAU + 0.2), Vector3(0.8, 0.1, 0.8), _quad_maillage(0.9, _mat_halo(Color(1.0, 0.86, 0.68, 0.10), false)), Vector3(0, 0.15, 0), 0.5)
	bruine.name = "Bruine"
	bruine.visibility_range_end = 60.0
	_reserver(Vector2(_cascade_vers(7.0).x, _cascade_vers(7.0).z), 4.6)


## Nappe d'eau qui déborde d'un rocher : à plat, puis arrondie, puis verticale.
func _nappe(a: Atelier, avance: float, cote: float, largeur: float, haut: float) -> void:
	var bas := PlanLieux.EAU - 0.05
	var profil := [[1.5, haut], [0.35, haut - 0.01], [0.12, haut - 0.07], [0.0, haut - 0.25], [-0.06, haut - 0.6], [-0.10, lerpf(haut, bas, 0.5)], [-0.13, lerpf(haut, bas, 0.75)], [-0.15, bas]]
	var d := a.p.size()
	for j in profil.size():
		for i in 9:
			var s := i / 8.0 - 0.5
			var l := largeur * (1.0 + 0.12 * j / 7.0)
			var q := _cascade_vers(avance + profil[j][0] + 0.10 * cos(s * 7.0), cote + s * l, profil[j][1])
			a.sommet(q, Color.WHITE, Vector2(i / 8.0, j / 7.0))
	a.grille(d, 8, profil.size() - 1)


## Bloc de rocher moussu (trois formes), `taille` en mètres.
func _bloc_roche(p: Vector3, taille: Vector3, solide: bool) -> void:
	var genre := _hasard.randi() % 3
	var angle := _hasard.randf() * TAU
	_lot(_maille_roche(genre), "roche_moussue", _t(p, taille, _ry(angle)))
	if solide:
		var f := SphereShape3D.new()
		f.radius = minf(taille.x, minf(taille.y, taille.z)) * 0.5
		_solide(f, Transform3D(Basis(), p))


func _maille_roche(genre: int) -> Mesh:
	var cle := "roche:%d" % genre
	if _meshes.has(cle):
		return _meshes[cle]
	var a := Atelier.new()
	var forme := func(s: Vector3) -> Vector3:
		# Sphère taillée par quelques plans, puis bosselée : des faces, pas une patate.
		var e := 1.0
		for k in 11:
			var n := Vector3(sin(k * 2.4 + genre), cos(k * 1.7 + genre * 2.0) * 0.8, sin(k * 4.1 + genre * 0.7)).normalized()
			var c := s.dot(n)
			if c > 0.05:
				e = minf(e, (0.74 + 0.10 * sin(k * 3.3 + genre)) / c)
		return s * e * (1.0 + 0.10 * _bruit.get_noise_3dv(s * 2.6 + Vector3.ONE * genre * 9.0))
	a.boule(Vector3.ZERO, Vector3.ONE * 0.62, 16, 11, Color(0.95, 0, 0.62), forme)
	_meshes[cle] = a.maille()
	return _meshes[cle]


## La boucle de dalles posées dans la mousse.
func _dalles() -> void:
	var fait := 0.0
	for i in range(1, _boucle.size()):
		fait += _boucle[i].distance_to(_boucle[i - 1])
		if fait < 1.05:
			continue
		fait = 0.0
		var d := (_boucle[i] - _boucle[i - 1]).normalized()
		var p := _boucle[i] + Vector2(-d.y, d.x) * _hasard.randf_range(-0.28, 0.28)
		if PlanLieux.distance_promenade(p) < 2.0:
			continue
		_lot(_maille_dalle(), "roche_moussue", _t(_pose(p, 0.03), Vector3(_hasard.randf_range(0.95, 1.25), 1, _hasard.randf_range(0.75, 1.0)), _ry(_hasard.randf() * TAU)))


func _maille_dalle() -> Mesh:
	if _meshes.has("dalle"):
		return _meshes["dalle"]
	var a := Atelier.new()
	var d := a.p.size()
	for r: Array in [[0.50, -0.14], [0.50, 0.0], [0.45, 0.045], [0.0, 0.055]]:
		for i in 10:
			var an := TAU * (i % 9) / 9.0
			var k: float = r[0] * (1.0 + 0.14 * sin(an * 2.0 + 1.0) + 0.08 * sin(an * 5.0))
			a.sommet(Vector3(cos(an) * k, r[1], sin(an) * k), Color(0.95, 0, 0.35))
	a.grille(d, 9, 3)
	_meshes["dalle"] = a.maille()
	return _meshes["dalle"]


# ---------------------------------------------------------------- clôture, lanternes, étendards, sculptures

## Poteaux de bois et cordes, côté mare ; des ouvertures laissent passer vers la boucle de dalles.
func _cloture() -> void:
	for troncon: Array in [[42.5, 63.0], [68.6, 90.5]]:
		var avant := Vector3.INF
		var n := roundi((troncon[1] - troncon[0]) / 2.5)
		for k in n + 1:
			var x := lerpf(troncon[0], troncon[1], float(k) / n)
			var pied := _pose(_bord(x, -3.85), 0.0)
			var h := 1.02 + _hasard.randf_range(-0.06, 0.08)
			var penche := Vector3(_hasard.randf_range(-0.05, 0.05), 1, _hasard.randf_range(-0.05, 0.05))
			_segment(pied - penche * 0.2, pied + penche * h, 0.21, "ecorce")
			_lot(_cyl_unite, "bois_ponton", _t(pied + penche * (h + 0.01), Vector3(0.18, 0.03, 0.18)))
			var tete := pied + penche * (h - 0.20)
			for j in 3:
				_lot(_maille_anneau(), "corde", _t(tete + Vector3(0, 0.045 * (j - 1), 0), Vector3.ONE, _selon(penche)))
			var forme := CylinderShape3D.new()
			forme.radius = 0.14
			forme.height = 1.1
			_solide(forme, Transform3D(Basis(), pied + Vector3(0, 0.55, 0)))
			if avant != Vector3.INF:
				_corde_entre(avant, tete)
				_boite_solide(Vector3(0.12, 0.9, avant.distance_to(tete)), Transform3D(Basis.looking_at(((tete - avant) * Vector3(1, 0, 1)).normalized(), Vector3.UP), (avant + tete) * 0.5 - Vector3(0, 0.4, 0)))
			avant = tete


## Tour de corde autour d'un poteau.
func _maille_anneau() -> Mesh:
	if not _meshes.has("tour_corde"):
		var t := TorusMesh.new()
		t.inner_radius = 0.09
		t.outer_radius = 0.14
		t.rings = 10
		t.ring_segments = 5
		_meshes["tour_corde"] = t
	return _meshes["tour_corde"]


## Boule d'hortensia légère : il y en a des centaines.
func _maille_fleur() -> Mesh:
	if not _meshes.has("boule_fleur"):
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 10
		s.rings = 4
		_meshes["boule_fleur"] = s
	return _meshes["boule_fleur"]


## Corde molle entre deux poteaux (maille unité : de 0 à 1 en X, flèche de 1 vers le bas).
func _corde_entre(a: Vector3, b: Vector3) -> void:
	if not _meshes.has("corde"):
		var at := Atelier.new()
		var n := 12
		for k in n + 1:
			var t := k / float(n)
			for i in 7:
				var an := TAU * (i % 6) / 6.0
				# En Y, la corde est mise à l'échelle par la flèche (0,26) : on compense son épaisseur.
				at.sommet(Vector3(t, -4.0 * t * (1.0 - t) + cos(an) * 0.027 / 0.26, -sin(an) * 0.027), Color.WHITE, Vector2(i / 6.0, t))
		for j in n:
			for i in 6:
				var p := j * 7 + i
				at.ix.append_array([p, p + 1, p + 7, p + 1, p + 8, p + 7])
		_meshes["corde"] = at.maille()
	var d := b - a
	var z := d.cross(Vector3.UP).normalized()
	_lot(_meshes["corde"], "corde", Transform3D(Basis(d, Vector3(0, 0.26, 0), z), a))


func _lanternes_du_sentier() -> void:
	var rang := 0
	for q: Array in [[29.0, -3.2], [37.5, 3.0], [46.0, -3.0], [54.6, 3.0], [57.0, -3.1], [63.4, -4.4], [62.8, 3.1], [71.6, 3.0], [70.6, -2.9], [77.4, -3.0], [79.4, 3.0], [85.8, -2.9], [87.0, 3.1], [92.6, -3.4]]:
		rang += 1
		var p := _bord(q[0], q[1])
		_lot(_maille_lanterne(), "lanterne", _t(_pose(p), Vector3.ONE * _hasard.randf_range(0.62, 0.85), _ry(rang * 0.7)))
		_reserver(p, 0.4)
	# Vraies lumières : quatre sur le sentier, trois sous le chêne.
	for x: float in [33.0, 50.0, 66.0, 82.0]:
		_lueur(_pose(_bord(x, 2.4), 1.3), OR_CHAUD, 1.7, 9.5)
	for q: Vector2 in [Vector2(80.5, 139.0), Vector2(93.0, 138.5), Vector2(89.5, 149.0)]:
		_lumieres_chene.append(_lueur(_pose(q, 3.4), OR_CHAUD, 1.6, 11.0))
	_lumiere_eveil = _lueur(_pose(_bord(60.0, 3.0), 2.0), Color("ffc36a"), 0.0, 9.0)
	# Petites lanternes rondes pendues aux arbres du fond : voir _foret().


func _etendards() -> void:
	for q: Array in [[31.2, 6.0, 5.6, 1.35], [47.2, 6.1, 5.6, 1.35], [63.6, 5.7, 6.4, 1.65], [79.4, 6.2, 5.8, 1.4], [87.0, 6.2, 5.6, 1.3]]:
		var p := _bord(q[0], q[1])
		var vers := _bord(q[0] - 9.0, 0.0) - p
		_etendard(_pose(p), _ry(atan2(vers.x, vers.y)), q[2], q[3])
		_reserver(p, 0.9)
	for q: Array in [[Vector2(97.8, 155.2), Vector2(70, 140)], [Vector2(92.2, 165.4), Vector2(74, 150)]]:
		var vers: Vector2 = q[1] - q[0]
		_etendard(_pose(q[0]), _ry(atan2(vers.x, vers.y)), 6.0, 1.4)
		_reserver(q[0], 0.9)


func _sculptures_papillons() -> void:
	for q: Array in [[_bord(64.0, 4.25), _bord(54.0, -1.0), 1.0, 1.45], [_bord(39.2, 4.2), _bord(31.0, -1.0), 0.8, 1.2], [_bord(93.6, -4.3), _bord(97.0, 4.0), 0.8, 1.2]]:
		var p: Vector2 = q[0]
		var h: float = q[2]
		_bloc_roche(_pose(p, h * 0.22), Vector3(h * 1.9, h * 1.25, h * 1.6), true)
		_sculpture(_pose(p, h * 0.82), q[1], q[3])
		_reserver(p, 1.2)
		_lot(_maille_lanterne(), "lanterne", _t(_pose(p + (q[1] - p).normalized() * 1.15 + Vector2(0.25, 0)), Vector3.ONE * 0.6, _ry(0.5)))
	_sculpture(_cascade_vers(7.2, -1.2, 1.9), Vector2(66, 140), 1.9)


func _sculpture(pied: Vector3, vers: Vector2, envergure: float) -> void:
	var d := vers - Vector2(pied.x, pied.z)
	var s := envergure * 0.5
	var mi := _objet(_maille_papillon(), "sculpture", Transform3D(_ry(atan2(d.x, d.y)) * Basis(Vector3.RIGHT, -0.12) * Basis.from_scale(Vector3.ONE * s), pied + Vector3(0, 0.62 * s, 0)))
	mi.name = "Papillon%d" % (_sculptures.size() + 1)
	_sculptures.append({"noeud": mi, "pos": mi.position, "repos": 0.0})


## Papillon de métal, ailes dans le plan XY (le shader les ouvre), envergure 2, corps sur l'axe Y.
func _maille_papillon() -> Mesh:
	if _meshes.has("papillon"):
		return _meshes["papillon"]
	var a := Atelier.new()
	var ailes := [
		[Vector2(0.05, 0.02), Vector2(0.16, 0.34), Vector2(0.42, 0.70), Vector2(0.74, 0.92), Vector2(0.96, 0.92), Vector2(1.0, 0.68), Vector2(0.88, 0.40), Vector2(0.70, 0.14), Vector2(0.36, 0.0)],
		[Vector2(0.05, -0.02), Vector2(0.34, -0.02), Vector2(0.66, 0.06), Vector2(0.80, -0.14), Vector2(0.74, -0.40), Vector2(0.58, -0.58), Vector2(0.40, -0.60), Vector2(0.22, -0.46), Vector2(0.09, -0.22)]]
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var bord := PackedVector2Array()
			var cles: Array = ailes[k]
			var n := cles.size()
			for i in n:
				for j in 3:
					bord.append((cles[i] as Vector2).cubic_interpolate(cles[(i + 1) % n], cles[(i + n - 1) % n], cles[(i + 2) % n], j / 3.0))
			# Panneaux d'émail en éventail depuis la racine, en deux anneaux pour le dégradé.
			var racine: Vector2 = cles[0]
			var z := 0.02 * k
			var d := a.p.size()
			for f: float in [0.0, 0.55, 0.86, 1.0]:
				for i in bord.size() + 1:
					var q := racine.lerp(bord[i % bord.size()], f)
					a.sommet(Vector3(q.x * s, q.y, z + 0.05 * sin(f * PI) * 0.6), Color(1, f, 0), q)
			a.grille(d, bord.size(), 3)
			var tour := PackedVector3Array()
			var ra := PackedFloat32Array()
			for i in bord.size() + 1:
				var q := bord[i % bord.size()]
				tour.append(Vector3(q.x * s, q.y, z))
				ra.append(0.022)
			a.tuyau(tour, ra, 5, Color(0, 1, 0))
			for i in range(2, n - 1):
				var q: Vector2 = cles[i]
				var m := racine.lerp(q, 0.5) + (q - racine).orthogonal() * 0.06
				a.tuyau(PackedVector3Array([Vector3(racine.x * s, racine.y, z + 0.01), Vector3(m.x * s, m.y, z + 0.045), Vector3(q.x * s, q.y, z)]), PackedFloat32Array([0.018, 0.013, 0.009]), 4, Color(0, 0, 0))
	a.boule(Vector3(0, -0.05, 0.02), Vector3(0.028, 0.36, 0.05), 8, 8, Color(0, 0, 0))
	a.boule(Vector3(0, 0.34, 0.03), Vector3(0.029, 0.06, 0.05), 8, 6, Color(0, 0, 0))
	for s: float in [-1.0, 1.0]:
		a.tuyau(PackedVector3Array([Vector3(s * 0.01, 0.38, 0.03), Vector3(s * 0.024, 0.58, 0.07), Vector3(s * 0.028, 0.74, 0.16)]), PackedFloat32Array([0.01, 0.008, 0.012]), 4, Color(0, 0, 0))
	_meshes["papillon"] = a.maille()
	return _meshes["papillon"]


# ---------------------------------------------------------------- forêt et sous-bois

func _foret() -> void:
	var troncs: Array[Vector2] = []
	var essais := 0
	while troncs.size() < 98 and essais < 3000:
		essais += 1
		var p := PlanLieux.centre("gardiens") + Vector2.from_angle(_hasard.randf() * TAU) * 44.0 * sqrt(_hasard.randf())
		if PlanLieux.distance_promenade(p) < 7.4 or not _libre(p, 1.6):
			continue
		# Pas de tronc planté dans la couronne du chêne ni devant lui.
		if p.distance_to(Vector2(CHENE_PIED.x, CHENE_PIED.z)) < 10.0:
			continue
		# La vue reste ouverte du sentier vers la mare et la cascade.
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, Vector2(54, 142), Vector2(82, 153))) < 4.5:
			continue
		var serre := false
		for q in troncs:
			serre = serre or q.distance_to(p) < 3.5
		if serre:
			continue
		troncs.append(p)
		if troncs.size() % 16 == 0:
			_plante(["arbre_2", "arbre_5"][troncs.size() / 16 % 2], _pose(p, -0.15), _hasard.randf_range(9.0, 12.5), 0.0, Color(0.36, 0.42, 0.10))
			_tronc_solide(p, 0.45)
		else:
			_grand_arbre(p)
	# La lisière : un rang serré tout autour, qui ferme la vue derrière la cascade et les gardiens.
	for k in 52:
		var p := PlanLieux.centre("gardiens") + Vector2.from_angle(TAU * k / 52.0 + _hasard.randf_range(-0.03, 0.03)) * _hasard.randf_range(41.0, 44.0)
		var pres := false
		for q in troncs:
			pres = pres or q.distance_to(p) < 2.4
		if pres or PlanLieux.distance_promenade(p) < 6.0 or not _libre(p, 0.7):
			continue
		troncs.append(p)
		_grand_arbre(p)
		for i in 5:
			var d := Vector3(_hasard.randf_range(-1.8, 1.8), _hasard.randf_range(0.5, 1.9), _hasard.randf_range(-1.8, 1.8))
			_feuillage(_pose(p) + d, _hasard.randf_range(1.3, 2.1), d, 0.0)
	for p in troncs:
		_reserver(p, 0.7)
	# Glycines grimpantes sur les troncs les plus proches du sentier.
	troncs.sort_custom(func(a: Vector2, b: Vector2) -> bool: return PlanLieux.distance_promenade(a) < PlanLieux.distance_promenade(b))
	for p in troncs.slice(0, 13):
		var o := _pose(p)
		for k in 9:
			var an := _hasard.randf() * TAU
			var dir := Vector3(cos(an), 0, sin(an))
			var q := o + dir * _hasard.randf_range(0.45, 0.9) + Vector3(0, _hasard.randf_range(2.2, 5.0), 0)
			_grappe(q, _hasard.randf_range(0.8, 1.6), _hasard.randf_range(0.26, 0.36))
			_feuillage(q + Vector3(0, 0.1, 0), _hasard.randf_range(0.6, 1.0), dir, 1.0 if k % 3 == 0 else 0.0)


## Arbre de futaie : un long tronc et, là-haut, des bouquets de feuilles. Très léger.
func _grand_arbre(p: Vector2) -> void:
	var h := _hasard.randf_range(13.0, 19.0)
	var r := _hasard.randf_range(0.30, 0.52)
	var o := _pose(p, -0.2)
	var penche := Basis.from_euler(Vector3(_hasard.randf_range(-0.04, 0.04), _hasard.randf() * TAU, _hasard.randf_range(-0.04, 0.04)))
	_lot(_maille_tronc(_hasard.randi() % 2), "ecorce_bois", _t(o, Vector3(r, h, r), penche))
	_tronc_solide(p, r)
	var loin := p.distance_to(PlanLieux.centre("gardiens")) > 34.0
	for k in (30 if loin else 36):
		var an := _hasard.randf() * TAU
		# Du bas de la couronne (rameaux isolés) à la cime.
		var t := pow(_hasard.randf(), 0.8)
		var rayon := 3.3 * sqrt(_hasard.randf()) * (1.0 - 0.55 * t)
		var q := o + penche * Vector3(0, lerpf(h * 0.50, h * 1.04, t), 0) + Vector3(cos(an), 0, sin(an)) * rayon
		if Vector2(q.x, q.z).distance_to(PlanLieux.centre("gardiens")) > 47.0:
			continue
		_carte_feuilles(_feuilles_bois, _feuilles_bois_c, q, _hasard.randf_range(2.0, 3.3), q - (o + Vector3(0, h * 0.7, 0)))


func _tronc_solide(p: Vector2, r: float) -> void:
	var f := CylinderShape3D.new()
	f.radius = r
	f.height = 4.0
	_solide(f, Transform3D(Basis(), _pose(p, 2.0)))


## Tronc unité (rayon 1 au pied, haut de 1) avec quelques moignons de branches.
func _maille_tronc(genre: int) -> Mesh:
	var cle := "tronc:%d" % genre
	if _meshes.has(cle):
		return _meshes[cle]
	var a := Atelier.new()
	var d := a.p.size()
	for j in 9:
		var t := j / 8.0
		var r := lerpf(1.0, 0.28, t) + 0.75 * exp(-t * 26.0)
		for i in 11:
			var an := TAU * (i % 10) / 10.0
			var rr := r * (1.0 + 0.10 * sin(an * 3.0 + genre * 2.0 + t * 3.0) + 0.25 * exp(-t * 26.0) * sin(an * 4.0 + genre))
			a.sommet(Vector3(cos(an) * rr + 0.35 * sin(t * 4.0 + genre), t, sin(an) * rr + 0.3 * sin(t * 3.0 + genre * 2.0)), Color.WHITE, Vector2(9.0 * i / 10.0, t * 15.0), Vector2(9, 0))
	a.grille(d, 10, 8)
	for k in 5:
		var t := 0.48 + 0.11 * k
		var an := k * 2.4 + genre
		var c := Vector3(0.35 * sin(t * 4.0 + genre), t, 0.3 * sin(t * 3.0 + genre * 2.0))
		var dir := Vector3(cos(an), 0, sin(an))
		a.tuyau(PackedVector3Array([c, c + dir * 2.6 + Vector3(0, 0.05, 0), c + dir * 5.5 + Vector3(0, 0.13, 0)]), PackedFloat32Array([0.0, 0.0, 0.0]), 5, Color.WHITE)
		# Le tronc est très étiré en hauteur : on donne aux branches leur épaisseur dans chaque direction.
		var n := a.p.size()
		for i in range(n - 18, n):
			var rang := (i - (n - 18)) / 6
			var b := TAU * ((i - (n - 18)) % 6) / 5.0
			var ep: float = [0.30, 0.20, 0.05][rang]
			a.p[i] += Vector3(-dir.z, 0, dir.x) * cos(b) * ep + Vector3(0, sin(b) * ep * 0.026, 0)
	_meshes[cle] = a.maille()
	return _meshes[cle]


## Plante du kit rangée dans un seul lot par modèle (le lieu est petit : pas de découpe en paquets).
func _plante(nom: String, pied: Vector3, hauteur: float, fin: float, teinte := Color.WHITE) -> void:
	var m := maillage_modele(KIT + nom + ".res")
	if m == null:
		return
	var cle := "gardiens:" + nom
	if not _lots.has(cle):
		_lots[cle] = {"maillage": m, "materiau": "", "t": [], "c": [], "fin": fin, "sans_ombre": fin > 0.0}
	_lots[cle]["t"].append(Transform3D(_ry(_hasard.randf() * TAU).scaled(Vector3.ONE * hauteur / maxf(m.get_aabb().size.y, 0.01)), pied))
	var c: Color = m.get_meta("feuillage", Color.WHITE) if teinte == Color.WHITE else teinte
	_lots[cle]["c"].append(c.srgb_to_linear() / GRIS_FEUILLAGE if c != Color.WHITE else Color.WHITE)


const FLEURS_BLANCHES: Array[Color] = [Color("fbf6ea"), Color("f3efff"), Color("f6ead2")]
const FLEURS_VIOLETTES: Array[Color] = [Color("9a72e0"), Color("7e58cf"), Color("b48cf0"), Color("8f7be8")]


## Hortensia du sous-bois, blanc ou violet selon `genre` (parité), en boules légères.
func _massif_fleuri(p: Vector3, taille: float, genre: int) -> void:
	var couleurs := FLEURS_BLANCHES if posmod(genre, 2) == 0 else FLEURS_VIOLETTES
	for i in 6:
		var an := TAU * i / 6.0 + _hasard.randf()
		var d := Vector3(cos(an) * 0.5, _hasard.randf_range(0.12, 0.42), sin(an) * 0.5) * taille
		_feuillage(p + d, taille * _hasard.randf_range(0.7, 1.0), d, 0.0)
	var n := 13 + _hasard.randi() % 5
	if not _lots.has("gardiens:fleurs"):
		_lots["gardiens:fleurs"] = {"maillage": _maille_fleur(),"materiau": "fleur_boule", "t": [], "c": [], "fin": 120.0, "sans_ombre": true}
	for i in n:
		var an := i * 2.4
		var r := 0.66 * sqrt(float(i) / n)
		var diam := _hasard.randf_range(0.24, 0.34) * taille
		var q := p + Vector3(cos(an) * r, 0.74 - r * r * 0.75 + _hasard.randf_range(-0.05, 0.06), sin(an) * r) * taille
		_lots["gardiens:fleurs"]["t"].append(_t(q, Vector3(diam, diam * 0.85, diam), _ry(_hasard.randf() * TAU)))
		_lots["gardiens:fleurs"]["c"].append(couleurs[_hasard.randi() % couleurs.size()].srgb_to_linear())


func _sous_bois() -> void:
	# Les deux rives du sentier : fougères basses au bord, fleurs derrière.
	var x := 18.0
	while x < 95.0:
		for s: float in [-1.0, 1.0]:
			var p := _bord(x + _hasard.randf_range(-0.5, 0.5), s * _hasard.randf_range(2.35, 2.75))
			if _libre(p, 0.25) and p.distance_to(PlanLieux.centre("gardiens")) < 45.0:
				if _hasard.randf() < 0.45:
					_plante("fougere", _pose(p, -0.03), _hasard.randf_range(0.26, 0.40), 90.0)
				else:
					_feuillage(_pose(p, 0.12), _hasard.randf_range(0.45, 0.75), Vector3.UP, 1.0 if _hasard.randf() < 0.25 else 0.0)
		x += 1.15
	# Massifs d'hortensias du côté de la mare et du chêne.
	for q: Array in [[47.5, -5.0, 1.2], [52.0, -4.8, 1.1], [56.5, -5.2, 1.35], [60.5, -5.0, 1.2], [70.6, -5.0, 1.3], [73.2, -5.3, 1.45], [76.0, -5.0, 1.25], [79.2, -5.4, 1.35], [82.4, -4.9, 1.2],
			[38.0, -4.6, 1.2], [33.0, -4.6, 1.1]]:
		var p := _bord(q[0], q[1])
		if _libre(p, 0.3):
			_massif_fleuri(_pose(p), q[2], int(q[0]))
			_reserver(p, 0.7)
	for q: Array in [[Vector2(75.6, 146.0), 1.3], [Vector2(78.8, 144.2), 1.2], [Vector2(74.8, 157.4), 1.1], [Vector2(88.6, 149.8), 1.2], [Vector2(92.4, 147.6), 1.1], [Vector2(84.0, 160.2), 1.2], [Vector2(93.4, 154.2), 1.1]]:
		_massif_fleuri(_pose(q[0]), q[1], int(q[0].x * 3.0))
		_reserver(q[0], 0.6)
	# Tapis du sous-bois : serré près du sentier et de la mare, plus lâche au fond.
	for k in 1000:
		var p := PlanLieux.centre("gardiens") + Vector2.from_angle(_hasard.randf() * TAU) * 44.5 * sqrt(_hasard.randf())
		var dp := PlanLieux.distance_promenade(p)
		if dp < 4.2 or not _libre(p, 0.35) or (dp > 16.0 and _hasard.randf() < 0.45):
			continue
		var pied := _pose(p, -0.03)
		var tirage := _hasard.randf()
		if tirage < 0.15:
			_plante("fougere", pied, _hasard.randf_range(0.45, 0.85), 90.0)
		elif tirage < 0.163:
			_plante("champignons", pied, _hasard.randf_range(0.25, 0.45), 45.0)
		else:
			# Buisson : quelques touffes, de temps en temps fleuries de violet.
			var t := _hasard.randf_range(0.7, 1.3)
			for i in 4:
				var d := Vector3(_hasard.randf_range(-0.5, 0.5), _hasard.randf_range(0.15, 0.55), _hasard.randf_range(-0.5, 0.5)) * t
				_feuillage(pied + d, t * _hasard.randf_range(0.7, 1.1), d, 1.0 if tirage > 0.93 and i < 2 else 0.0)
	# Rideau sombre derrière les gardiens : il détache la pierre claire.
	var xr := 22.0
	while xr < 95.0:
		for k in 3:
			var p := _bord(xr + _hasard.randf_range(-0.6, 0.6), _hasard.randf_range(6.8, 8.6))
			if _libre(p, 0.2):
				_feuillage(_pose(p, _hasard.randf_range(0.5, 1.5)), _hasard.randf_range(1.3, 2.0), Vector3(0, 0.5, 1), 0.0)
		xr += 1.1
	# Pierres moussues éparses.
	for k in 26:
		var p := PlanLieux.centre("gardiens") + Vector2.from_angle(_hasard.randf() * TAU) * 42.0 * sqrt(_hasard.randf())
		if PlanLieux.distance_promenade(p) > 4.6 and _libre(p, 0.7):
			var t := _hasard.randf_range(0.5, 1.3)
			_bloc_roche(_pose(p, t * 0.12), Vector3(t * 1.3, t * 0.85, t * 1.1), t > 0.9)


## Pierres gravées aux deux entrées : elles disent quoi chercher.
func _steles() -> void:
	for q: Array in [[_bord(23.6, -4.3), Vector2(14, 141)], [_bord(87.6, -4.6), Vector2(94, 125)]]:
		var p: Vector2 = q[0]
		var d: Vector2 = q[1] - p
		var base := _ry(atan2(d.x, d.y)) * Basis(Vector3.RIGHT, -0.10)
		var pied := _pose(p)
		_lot(_maille_stele(), "roche_moussue", Transform3D(base, pied))
		_boite_solide(Vector3(1.7, 1.5, 0.4), Transform3D(base, pied + Vector3(0, 0.75, 0)))
		for ligne: Array in [["Sentier des Gardiens", 1.18, 42, Color("ffdf9e")], ["Onze veilleurs dorment sous la pierre.\nNeuf gardent le chemin, deux gardent la source.\nApproche-les tous : le Grand Chêne s'éveillera.", 0.72, 24, Color("f6e6c8")]]:
			var l := Label3D.new()
			l.text = ligne[0]
			l.font = load("res://polices/Cinzel.ttf")
			l.font_size = ligne[2]
			l.pixel_size = 0.0028
			l.outline_size = 8
			l.modulate = ligne[3]
			l.outline_modulate = Color("2a1a0c")
			l.double_sided = false
			l.visibility_range_end = 25.0
			l.transform = Transform3D(base, pied + base * Vector3(0, ligne[1], 0.185))
			add_child(l)
		_reserver(p, 1.0)
		_lot(_maille_lanterne(), "lanterne", _t(_au_sol(pied + base * Vector3(1.15, 0, 0.35)), Vector3.ONE * 0.7, _ry(0.4)))


func _maille_stele() -> Mesh:
	if _meshes.has("stele"):
		return _meshes["stele"]
	var a := Atelier.new()
	var pierre := Color(0.95, 0, 0.35)
	# Dalle au sommet arrondi : un contour, deux faces et la tranche.
	var contour := PackedVector2Array([Vector2(-0.85, -0.3), Vector2(0.85, -0.3), Vector2(0.88, 0.6), Vector2(0.84, 1.1), Vector2(0.62, 1.38), Vector2(0.2, 1.50), Vector2(-0.25, 1.47), Vector2(-0.66, 1.34), Vector2(-0.84, 1.08), Vector2(-0.87, 0.5)])
	var n := contour.size()
	for s: float in [1.0, -1.0]:
		var d := a.p.size()
		for q in contour:
			a.sommet(Vector3(q.x, q.y, s * 0.17), pierre, Vector2.ZERO, Vector2.ZERO, true)
		for i in range(1, n - 1):
			a.ix.append_array([d, d + i + 1, d + i] if s > 0.0 else [d, d + i, d + i + 1])
	for i in n:
		var q := contour[i]
		var r := contour[(i + 1) % n]
		var d := a.p.size()
		for v: Vector3 in [Vector3(q.x, q.y, 0.17), Vector3(r.x, r.y, 0.17), Vector3(r.x, r.y, -0.17), Vector3(q.x, q.y, -0.17)]:
			a.sommet(v, pierre, Vector2.ZERO, Vector2.ZERO, true)
		a.ix.append_array([d, d + 1, d + 2, d, d + 2, d + 3])
	_meshes["stele"] = a.maille()
	return _meshes["stele"]


# ---------------------------------------------------------------- lumière et air

func _rayons() -> void:
	var q := _carte()
	var axe := SOLEIL.normalized()
	for r: Array in [[Vector2(49, 137), 2.6, 15.0], [Vector2(61, 136), 2.2, 14.0], [Vector2(70, 141), 3.2, 16.0], [Vector2(76, 134), 2.4, 15.0], [Vector2(79, 149), 2.8, 15.0], [Vector2(86, 134), 2.0, 14.0], [Vector2(34, 141), 2.6, 15.0], [Vector2(94, 148), 2.4, 14.0]]:
		_lot(q, "rayon_soleil", _t(_pose(r[0], -0.5) + axe * r[2] * 0.5, Vector3(r[1], r[2], 1.0), _selon(axe)))


func _ambiance() -> void:
	_lucioles = _particules(70, 6.0, Vector3(66, 1.9, 144), Vector3(30, 1.7, 15), _quad_maillage(0.11, _mat_halo(Color(2.6, 1.9, 0.6))), Vector3(0, 0.02, 0), 0.35)
	_lucioles.name = "Lucioles"
	_lucioles.scale_amount_curve = _cloche()
	# Feuilles d'or et de roux qui descendent en tournant.
	var feuille := Atelier.new()
	for q: Vector3 in [Vector3(0, -0.09, 0), Vector3(0.045, 0, 0.012), Vector3(0, 0.09, 0), Vector3(-0.045, 0, 0.012)]:
		feuille.sommet(q)
	feuille.ix = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var maille := feuille.maille()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d99a35")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.7
	mat.backlight_enabled = true
	mat.backlight = Color(0.6, 0.35, 0.08)
	maille.surface_set_material(0, mat)
	var feuilles := _particules(46, 9.0, Vector3(72, 8.5, 141), Vector3(26, 2.5, 13), maille, Vector3(-0.05, -0.12, 0.03), 0.5)
	feuilles.name = "FeuillesMortes"
	feuilles.particle_flag_rotate_y = true
	feuilles.angle_max = 360.0
	feuilles.angular_velocity_min = -140.0
	feuilles.angular_velocity_max = 140.0
	feuilles.damping_min = 0.02
	feuilles.damping_max = 0.08
	# Papillons d'or autour du chêne : seulement quand il est éveillé.
	_papillons_chene = _particules(34, 5.0, CHENE_PIED + Vector3(0, 6, 0), Vector3(8, 3.5, 8), _quad_maillage(0.26, _mat_papillon(Color("ffc657"), 3.0)), Vector3(0, 0.05, 0), 0.8)
	_papillons_chene.name = "PapillonsChene"
	_papillons_chene.scale_amount_curve = _cloche()
	_papillons_chene.emitting = false
	for p: CPUParticles3D in [_lucioles, feuilles, _papillons_chene]:
		p.visibility_range_end = 130.0
	_compteur = Label3D.new()
	_compteur.font = load("res://polices/Cinzel.ttf")
	_compteur.font_size = 72
	_compteur.pixel_size = 0.006
	_compteur.outline_size = 14
	_compteur.modulate = Color(1.0, 0.87, 0.6, 0.0)
	_compteur.outline_modulate = Color(0.16, 0.08, 0.03, 0.0)
	_compteur.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_compteur.visible = false
	add_child(_compteur)


static func _cloche() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0))
	c.add_point(Vector2(0.25, 1))
	c.add_point(Vector2(0.7, 0.8))
	c.add_point(Vector2(1, 0))
	return c


# ---------------------------------------------------------------- vie

func _process(delta: float) -> void:
	_attente -= delta
	if _attente > 0.0:
		return
	_attente = 0.1
	var j := _joueur()
	if j == null:
		return
	for i in _gardiens.size():
		if not _gardiens[i]["eveille"] and _joueur_pres(_gardiens[i]["pos"], PORTEE_EVEIL):
			_eveiller(i)
			break
	for s in _sculptures:
		s["repos"] = maxf(s["repos"] - 0.1, 0.0)
		if s["repos"] <= 0.0 and _joueur_pres(s["pos"], 3.6):
			s["repos"] = 14.0
			_battre_des_ailes(s)
	var dedans := _joueur_pres(_v3(MARE_C), 4.4) and j.global_position.y < 0.0
	if dedans and not _dans_mare:
		_son("eclaboussure", j.global_position, 1.1, -6.0)
	_dans_mare = dedans
	# Une fois la fête finie et le joueur parti loin, tout se rendort : on pourra recommencer.
	if _final and not _joueur_pres(CHENE_PIED, 110.0):
		_rendormir()


func _eveiller(i: int) -> void:
	var g := _gardiens[i]
	g["eveille"] = true
	_eveilles += 1
	var noeud: MeshInstance3D = g["noeud"]
	var pos: Vector3 = g["pos"]
	var t := create_tween().set_parallel()
	t.tween_method(_regler_eveil.bind(noeud), 0.0, 1.0, 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# La pierre tressaille, comme si le gardien inspirait.
	t.tween_property(noeud, "scale", Vector3(1.0, 1.0, 1.0), 1.4).from(Vector3(1.03, 0.975, 1.03)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var devant := noeud.basis.z.normalized()
	_lumiere_eveil.position = pos + devant * 1.7 + Vector3(0, 2.4, 0)
	var l := create_tween()
	l.tween_property(_lumiere_eveil, "light_energy", 5.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	l.tween_property(_lumiere_eveil, "light_energy", 1.3, 2.2).set_trans(Tween.TRANS_SINE)
	# Une note grave, qui monte la gamme d'un gardien à l'autre.
	var degre: int = Son.PENTATONIQUE[clampi(_eveilles - 1, 0, Son.PENTATONIQUE.size() - 1)]
	_son("note", pos + Vector3(0, 2.5, 0), pow(2.0, (degre - 21) / 12.0), 4.0)
	_son("lumiere_vers_monument", pos + Vector3(0, 2.5, 0), 0.55 + 0.04 * _eveilles, 2.0)
	_envolee(pos + Vector3(0, PIEDESTAL + 2.2, 0) + devant * 0.5, 12 + _eveilles, 2.6)
	_annoncer("%d / %d" % [_eveilles, _gardiens.size()], pos + Vector3(0, PIEDESTAL + 3.5, 0))
	if _eveilles == _gardiens.size():
		_grande_envolee()


func _regler_eveil(v: float, noeud: MeshInstance3D) -> void:
	noeud.set_instance_shader_parameter("eveil", v)


func _annoncer(texte: String, pos: Vector3, duree := 1.6) -> void:
	_compteur.text = texte
	_compteur.position = pos
	_compteur.visible = true
	var t := create_tween()
	t.tween_method(_fondre_compteur, 0.0, 1.0, 0.3)
	t.parallel().tween_property(_compteur, "scale", Vector3.ONE, 0.5).from(Vector3.ONE * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(_compteur, "position", pos + Vector3(0, 0.6, 0), duree + 1.0).set_trans(Tween.TRANS_SINE)
	t.tween_interval(0.01)
	t.tween_method(_fondre_compteur, 1.0, 0.0, 0.7)
	t.tween_callback(_compteur.hide)


func _fondre_compteur(a: float) -> void:
	_compteur.modulate.a = a
	_compteur.outline_modulate.a = a


## Les ailes de métal battent trois fois et l'émail s'allume.
func _battre_des_ailes(s: Dictionary) -> void:
	var noeud: MeshInstance3D = s["noeud"]
	var pos: Vector3 = s["pos"]
	var ailes := func(v: float) -> void: noeud.set_instance_shader_parameter("battement", v)
	var lueur := func(v: float) -> void: noeud.set_instance_shader_parameter("lueur", v)
	var t := create_tween()
	for k in 3:
		t.tween_method(ailes, 0.0, 0.75, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.tween_method(ailes, 0.75, 0.0, 0.5 if k < 2 else 1.4).set_trans(Tween.TRANS_ELASTIC if k == 2 else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var l := create_tween()
	l.tween_method(lueur, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	l.tween_method(lueur, 1.0, 0.12, 4.0).set_trans(Tween.TRANS_SINE)
	_son("elan", pos, 1.5, -8.0)
	_son("note", pos, 1.26, -6.0)
	_envolee(pos, 8, 1.8)


## Tous éveillés : les gardiens se répondent, la sève d'or monte dans le chêne, ses lanternes s'embrasent.
func _grande_envolee() -> void:
	_final = true
	var sommet := CHENE_PIED + Vector3(0, 8.0, 0)
	if _elan_chene:
		_elan_chene.kill()
	_elan_chene = create_tween()
	var t := _elan_chene
	t.tween_interval(1.1)
	# L'onde court d'une statue à l'autre.
	for g in _gardiens:
		t.tween_callback(_sursaut.bind(g["noeud"]))
		t.tween_interval(0.07)
	t.tween_callback(func() -> void:
		_son("palier", CHENE_PIED + Vector3(0, 3, 0), 0.8, 4.0)
		_envolee(CHENE_PIED + Vector3(0, 1.0, 0), 40, 6.0))
	t.tween_method(_regler_chene, 0.0, 1.0, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_callback(func() -> void:
		_son("attraper_legendaire", sommet, 0.9, 4.0)
		_papillons_chene.emitting = true
		_lucioles.speed_scale = 1.6
		_annoncer("Le Grand Chêne s'éveille", CHENE_PIED + Vector3(-4.5, 5.6, -5.5), 4.0))
	# Une gerbe à chaque lanterne, en tournant autour du tronc.
	for k in mini(8, _accroches.size()):
		t.tween_callback(_envolee.bind(_accroches[(k * 2) % _accroches.size()] - Vector3(0, 2.0, 0), 16, 3.0))
		t.tween_interval(0.14)


func _sursaut(noeud: MeshInstance3D) -> void:
	var t := create_tween()
	t.tween_method(_regler_eveil.bind(noeud), 1.0, 2.2, 0.12)
	t.tween_method(_regler_eveil.bind(noeud), 2.2, 1.0, 1.2).set_trans(Tween.TRANS_SINE)


func _regler_chene(v: float) -> void:
	_mat_ecorce.set_shader_parameter("eveil", v)
	_mat_feuilles_chene.set_shader_parameter("eveil", smoothstep(0.45, 1.0, v))
	_mat_lanternes_chene.set_shader_parameter("eveil", smoothstep(0.35, 0.9, v))
	_mat_lanternes_chene.set_shader_parameter("balance", 0.05 + 0.05 * sin(v * PI))
	for l in _lumieres_chene:
		l.light_energy = 1.6 + 2.6 * v


func _rendormir() -> void:
	_final = false
	_eveilles = 0
	if _elan_chene:
		_elan_chene.kill()
	for g in _gardiens:
		g["eveille"] = false
		_regler_eveil(0.0, g["noeud"])
	_regler_chene(0.0)
	_lumiere_eveil.light_energy = 0.0
	_papillons_chene.emitting = false
	_lucioles.speed_scale = 1.0
