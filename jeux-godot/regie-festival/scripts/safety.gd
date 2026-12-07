extends Node3D
## Sécurité du public : pression devant les scènes, issues de secours, points de rassemblement,
## départs de feu et protocole d'évacuation (générale ou de zone), décidé par la régie.

const UP_RATE := 45.0          # personnes / minute par unité de passage (UP)
const X0 := -98.0
const X1 := 108.0
const Z0 := -92.0
const Z1 := 76.0
const PLAN_COST := {"messages": 600, "posts": 0, "briefing": 1500, "light": 3500}
const PLAN_TXT := {
	"zones": ["Affectation des zones", "Chaque fosse a son issue (la plus proche), indiquée par les stadiers."],
	"messages": ["Messages préenregistrés", "Annonce claire au micro et sur les écrans dès le code rouge."],
	"posts": ["Postes des stadiers", "Chaque stadier connaît son issue et son secteur (moins de panique)."],
	"briefing": ["Briefing évacuation", "Exercice avec les équipes avant l'ouverture : issues ouvertes plus vite."],
	"light": ["Éclairage de sécurité", "Blocs autonomes et projecteurs sur groupe dédié : on voit les sorties la nuit."],
}
const ASM_CAP := 3000

var game: Node
var world: Node3D
var access: Node3D
var plan := {"zones": true, "messages": false, "posts": false, "briefing": false, "light": false}
var E := {}            # évacuation / mesure en cours, vide sinon
var fire := {}         # départ de feu en cours, vide sinon
var warned := {}
var door_vis := {}     # id porte → MultiMeshInstance3D
var out_vis: MultiMeshInstance3D
var out_pts := 0
var floods: Array = []
var t_anim := 0.0

func setup(g: Node, w: Node3D, a: Node3D) -> void:
	game = g; world = w; access = a

# ================================================================ issues de secours (sur la clôture)
func exits() -> Array:
	return game.buildings.filter(func(b): return Catalog.item(b.id).has("up"))

func assemblies() -> Array:
	return game.buildings.filter(func(b): return b.id == "assembly")

static func exit_w(id: String) -> float:
	return maxf(1.4, Catalog.item(id).up * 0.6)

static func side_of(pos: Vector3) -> String:
	if absf(pos.z - Z1) < 0.5: return "s"
	if absf(pos.z - Z0) < 0.5: return "n"
	if absf(pos.x - X0) < 0.5: return "w"
	return "e"

static func side_yaw(s: String) -> float:
	match s:
		"n": return PI
		"e": return PI / 2
		"w": return -PI / 2
	return 0.0

## Coordonnée le long du côté (x pour nord/sud, z pour est/ouest).
static func along(pos: Vector3) -> float:
	var s := side_of(pos)
	return pos.x if s in ["s", "n"] else pos.z

## Accroche sur le côté de clôture le plus proche.
func snap(p: Vector3) -> Array:
	var cands := [
		[absf(p.z - Z1), Vector3(clampf(round(p.x), X0 + 4, X1 - 4), 0, Z1), "s"],
		[absf(p.z - Z0), Vector3(clampf(round(p.x), X0 + 4, X1 - 4), 0, Z0), "n"],
		[absf(p.x - X0), Vector3(X0, 0, clampf(round(p.z), Z0 + 4, Z1 - 4)), "w"],
		[absf(p.x - X1), Vector3(X1, 0, clampf(round(p.z), Z0 + 4, Z1 - 4)), "e"]]
	cands.sort_custom(func(a, c): return a[0] < c[0])
	return [cands[0][1], side_yaw(cands[0][2])]

func can_place_exit(id: String, pos: Vector3, ignore) -> String:
	var s := side_of(pos)
	var w := exit_w(id)
	var a := along(pos)
	var lo := X0 if s in ["s", "n"] else Z0
	var hi := X1 if s in ["s", "n"] else Z1
	if a - w / 2 < lo + 2.0 or a + w / 2 > hi - 2.0:
		return "Trop près d'un angle de la clôture"
	for b in exits():
		if b != ignore and side_of(b.pos) == s and absf(along(b.pos) - a) < (w + exit_w(b.id)) / 2 + 3.0:
			return "Trop près d'une autre issue de secours"
	if s == "s":
		for b in access.entries():
			if absf(b.pos.x - a) < access.half_width(b) + w / 2 + 3.0:
				return "Sur une entrée : placez l'issue ailleurs sur la clôture"
	return ""

## Ouvertures à laisser dans la clôture, par côté.
func gaps() -> Dictionary:
	var g := {"s": [], "n": [], "w": [], "e": []}
	for b in exits():
		var a := along(b.pos); var w := exit_w(b.id)
		g[side_of(b.pos)].append([a - w / 2 - 0.3, a + w / 2 + 0.3])
	return g

static func entry_up(b: Dictionary) -> int:
	return int(floor(float(Catalog.item(b.id).w) * 2.0 / 0.6 * 0.5))

func exit_up() -> int:
	var up := 0
	for b in exits():
		up += int(Catalog.item(b.id).up)
	for b in access.entries():
		up += entry_up(b)
	return up

func need_up() -> int:
	var n: int = game.expected if game.phase == "open" else game.forecast()
	return int(ceil(n / 100.0))

func plan_cost() -> int:
	var c := 0
	for k in PLAN_COST:
		if plan[k]:
			c += PLAN_COST[k]
	return c

func plan_score() -> float:
	return (30.0 if plan.zones else 0.0) + (20.0 if plan.messages else 0.0) + (20.0 if plan.posts else 0.0) + (15.0 if plan.briefing else 0.0) + (15.0 if plan.light else 0.0)

# ================================================================ visuels : issue, point de rassemblement
func build_exit(b: Dictionary) -> void:
	var n: Node3D = b.node
	var w := exit_w(b.id)
	var prev: Node3D = world.root
	world.root = n
	var k := MeshKit.new()
	for sx in [-1.0, 1.0]:
		k.tube(Vector3(sx * (w / 2 + 0.15), 0, 0), Vector3(sx * (w / 2 + 0.15), 3.2, 0), 0.07, 8)
	k.tube(Vector3(-w / 2 - 0.15, 3.2, 0), Vector3(w / 2 + 0.15, 3.2, 0), 0.06, 8)
	n.add_child(k.node(world.col(Color(0.55, 0.57, 0.6), 0.4, 0.8)))
	# panneau lumineux vert (pictogramme évacuation)
	var ks := MeshKit.new()
	ks.boxp(Vector3(0, 3.65, 0), Vector3(minf(w, 4.2), 0.7, 0.12))
	var green: StandardMaterial3D = world.col(Color(0.05, 0.62, 0.25), 0.5)
	green.emission_enabled = true
	green.emission = Color(0.1, 0.9, 0.35)
	green.emission_energy_multiplier = 0.6
	n.add_child(ks.node(green))
	world.label("SORTIE DE SECOURS", Vector3(0, 3.65, 0.07), 0.34, Color.WHITE, n, 0.0)
	world.label("SORTIE DE SECOURS", Vector3(0, 3.65, -0.07), 0.34, Color.WHITE, n, PI)
	world.label("%d UP" % Catalog.item(b.id).up, Vector3(0, 3.1, -0.1), 0.3, Color(0.75, 1.0, 0.8), n, PI)
	# deux vantaux en barrières Heras, pivotant vers l'extérieur
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.name = "leafL" if sx < 0 else "leafR"
		piv.position = Vector3(sx * w / 2, 0, 0)
		n.add_child(piv)
		world.root = piv
		world.heras_line([Vector3.ZERO, Vector3(-sx * w / 2, 0, 0)], 2.0)
	world.root = prev
	var l: OmniLight3D = world.omni(Vector3(0, 3.6, -1.2), Color(0.3, 1.0, 0.5), 0.0, 9.0, n)
	l.name = "glow"
	b["open"] = false
	b["gate"] = 0.0

func build_assembly(b: Dictionary) -> void:
	var n: Node3D = b.node
	var prev: Node3D = world.root
	world.root = n
	var k := MeshKit.new()
	k.boxp(Vector3(0, 0.03, 0), Vector3(16, 0.04, 10))
	var m: StandardMaterial3D = world.col(Color(0.16, 0.6, 0.3), 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.45
	n.add_child(k.node(m, false))
	var kp := MeshKit.new()
	for c in [Vector3(-8, 0, -5), Vector3(8, 0, -5), Vector3(8, 0, 5), Vector3(-8, 0, 5)]:
		kp.tube(c, c + Vector3(0, 1.1, 0), 0.05, 6)
	kp.tube(Vector3(0, 0, -5.2), Vector3(0, 3.4, -5.2), 0.06, 6)
	n.add_child(kp.node(world.col(Color(0.9, 0.9, 0.92), 0.5, 0.5)))
	var ks := MeshKit.new()
	ks.boxp(Vector3(0, 3.5, -5.2), Vector3(3.6, 1.4, 0.08))
	n.add_child(ks.node(world.col(Color(0.06, 0.55, 0.22), 0.5)))
	world.label("POINT DE", Vector3(0, 3.75, -5.15), 0.36, Color.WHITE, n, 0.0)
	world.label("RASSEMBLEMENT", Vector3(0, 3.3, -5.15), 0.36, Color.WHITE, n, 0.0)
	world.label("POINT DE RASSEMBLEMENT", Vector3(0, 3.5, -5.25), 0.3, Color.WHITE, n, PI)
	# rubalise entre les piquets
	var kr := MeshKit.new()
	var cs := [Vector3(-8, 1.0, -5), Vector3(8, 1.0, -5), Vector3(8, 1.0, 5), Vector3(-8, 1.0, 5), Vector3(-8, 1.0, -5)]
	for i in 4:
		kr.tube(cs[i], cs[i + 1], 0.02, 4)
	n.add_child(kr.node(world.col(Color(0.95, 0.95, 0.95), 0.6), false))
	world.root = prev
	if n.has_meta("is_ghost"):
		return
	var pts := []
	var r: RandomNumberGenerator = world.rng
	for i in 600:
		var p: Vector3 = Vector3(r.randf_range(-7.5, 7.5), 0, r.randf_range(-4.5, 4.5))
		pts.append(world.human_transform(p, r.randf_range(-0.6, 0.6) + PI))
	var mi: MultiMeshInstance3D = world.crowd_group(pts, 0.0)
	mi.reparent(n, false)
	b["asm_vis"] = mi

func can_place_assembly(corners: Array, ignore) -> String:
	var plaza := true
	for c in corners:
		if c.y < Z1 + 4.0 or c.y > 118.0 or absf(c.x) > 140.0:
			plaza = false
	if plaza:
		for b in access.entries():
			for c in corners:
				if absf(c.x - b.pos.x) < access.half_width(b) + 3.0:
					return "Devant une entrée : les files d'attente passent ici"
		return ""
	return game.transport.can_place_out("assembly", corners, ignore)

# ================================================================ scènes : pression de la foule
func stage_target(b: Dictionary, want: float) -> float:
	var cap := float(b.cap)
	if cap <= 0.0:
		return 0.0
	# la fosse a une limite physique : seul un très fort afflux la fait déborder (jusqu'à +30 %)
	var a := minf(want, cap * (1.0 + clampf((want / cap - 1.0) * 0.35, 0.0, 0.3)))
	if b.get("guard", false) and game.staff.get("stewards", 0) >= 4:
		a = minf(a, cap * 0.97)
	return a

func stage_step(b: Dictionary, nstages: int) -> void:
	var cap := float(b.cap)
	if cap <= 0.0:
		return
	var d: float = b.aud / cap
	var secu_per: float = game.staff.get("secuStage", 0) / maxf(1.0, nstages)
	var guard := 1.6 if b.get("guard", false) else 1.0
	var dark := 6.0 if b.cut > 0.0 and b.aud > 1200 else 0.0
	var p: float = b.get("press", 0.0)
	# au-delà de ~105 % de la fosse, la densité dépasse 4 pers./m² contre la barrière : la pression monte
	if d > 1.05 or dark > 0.0:
		p += (maxf(0.0, d - 1.05) * 22.0 + dark) / (1.0 + 0.3 * secu_per) / guard
	else:
		p = maxf(0.0, p - 3.0)
	b["press"] = p
	var key := "p%d" % b.node.get_instance_id()
	if p >= 60.0 and not warned.get(key, false):
		warned[key] = true
		game.emit_signal("notify", "Pression dangereuse devant %s (%d %% de la fosse). Filtrez l'accès, renforcez la sécurité scène ou évacuez la zone." % [_name(b), d * 100.0], 1)
	if p < 25.0:
		warned[key] = false
	if p >= 100.0:
		b["press"] = 40.0
		b["hold"] = game.minute + 15.0
		var n: int = 1 + game.rng.randi() % 3
		game.stats.crush = game.stats.get("crush", 0) + 1
		_injure(n, "Mouvement de foule devant " + _name(b))
		game.malus += 10.0
		game.reputation -= 2.5
		game.emit_signal("notify", "MOUVEMENT DE FOULE devant %s : %d blessé(s). Le régisseur coupe le son 15 min, les agents dégagent la barrière." % [_name(b), n], 2)

func stage_stopped(b: Dictionary) -> bool:
	if b.get("hold", 0.0) > game.minute:
		return true
	if not E.is_empty() and (E.kind == "general" or (E.kind == "zone" and E.stage == b)):
		return true
	return false

func _name(b: Dictionary) -> String:
	return Catalog.item(b.id)["nom"]

func _hm() -> String:
	var m := int(game.minute) % (24 * 60)
	return "%02d:%02d" % [m / 60, m % 60]

func _injure(n: int, why: String) -> void:
	game.stats.blesses = game.stats.get("blesses", 0) + n
	var cap: float = game.count("secours") * 8000.0 * clampf(game.staff.medics / maxf(1.0, game.present / 1500.0), 0.0, 1.0)
	if cap < game.present:
		game.malus += 3.0 * n
		game.reputation -= 0.5 * n
	game.stats.incidents.append("%s %s (%d blessé%s)" % [_hm(), why, n, "s" if n > 1 else ""])

# ================================================================ départ de feu (rare)
func fire_step() -> void:
	if not fire.is_empty():
		var t: float = game.minute
		if fire.phase == "small" and t >= fire.t_ext:
			if fire.ok:
				game.emit_signal("notify", "Feu éteint par les équipes avec les extincteurs (%s)." % fire.where, 0)
				game.stats.incidents.append("%s Départ de feu maîtrisé — %s" % [_hm(), fire.where])
				fire = {}
				return
			fire.phase = "big"
			fire.t_pomp = t + game.rng.randf_range(12.0, 18.0)
			game.emit_signal("notify", "Le feu se propage (%s) ! Pompiers appelés, arrivée dans ~%d min. Fumée sur le site." % [fire.where, fire.t_pomp - t], 2)
		elif fire.phase == "big" and t >= fire.t_pomp:
			fire.phase = "pomp"
			fire.t_out = t + game.rng.randf_range(8.0, 14.0)
			game.emit_signal("notify", "Les pompiers sont sur place et attaquent le feu.", 1)
		elif fire.phase == "pomp" and t >= fire.t_out:
			game.emit_signal("notify", "Feu éteint par les pompiers (%s)." % fire.where, 0)
			game.stats.incidents.append("%s Incendie éteint par les pompiers — %s" % [_hm(), fire.where])
			fire = {}
		elif fire.phase in ["big", "pomp"] and (E.is_empty() or E.kind != "general"):
			# personnes exposées à la fumée tant que la zone n'est pas évacuée
			if game.rng.randf() < 0.04:
				_injure(1, "Intoxication fumée — " + fire.where)
			game.malus += 0.15
		return
	if game.present < 500 or game.minute < 16 * 60:
		return
	var trucks: Array = game.buildings.filter(func(b): return (b.id as String).begins_with("truck_"))
	if trucks.is_empty() or game.rng.randf() > 0.035 / 60.0:
		return
	var b: Dictionary = trucks[game.rng.randi() % trucks.size()]
	var ext := 0.75 if game.count("securite") > 0 else 0.5
	fire = {"b": b, "where": _name(b), "pos": b.pos, "phase": "small", "t0": game.minute,
		"t_ext": game.minute + game.rng.randf_range(4.0, 9.0), "ok": game.rng.randf() < ext}
	game.emit_signal("notify", "DÉPART DE FEU dans le %s (friteuse / gaz). Les équipes attaquent à l'extincteur. Évacuer la zone ?" % fire.where, 2)

func smoke() -> float:
	return 0.15 if not fire.is_empty() and fire.phase != "small" else 0.0

# ================================================================ protocole d'évacuation
func active() -> bool:
	return not E.is_empty()

func general() -> bool:
	return not E.is_empty() and E.kind == "general"

func real_danger() -> bool:
	return not fire.is_empty()

func start_zone(b: Dictionary) -> void:
	if not E.is_empty():
		game.emit_signal("notify", "Une mesure est déjà en cours.", 1)
		return
	E = {"kind": "zone", "stage": b, "t0": game.minute, "phase": "move", "just": real_danger()}
	game.emit_signal("notify", "Évacuation de la zone de %s : musique coupée sur cette scène, stadiers en ligne, le public est dirigé vers les autres espaces." % _name(b), 1)
	game.emit_signal("changed")

func start_general(reason := "décision de la régie") -> void:
	if game.phase != "open":
		return
	if not E.is_empty():
		if E.kind == "general":
			return
		E = {}
	var just := real_danger()
	var stew := clampf(game.staff.get("stewards", 0) / maxf(1.0, game.present / 500.0), 0.0, 1.0)
	var screens := 0.8 if game.count("scene_grande") > 0 else 0.0
	var pre := clampf(4.5 - screens - stew * 1.2 - (1.0 if plan.messages else 0.0) - (0.5 if plan.posts else 0.0), 1.0, 6.0)
	var t: float = game.minute
	E = {"kind": "general", "reason": reason, "just": just, "t0": t, "phase": "alert", "t_move": t + pre, "pre": pre,
		"lag": 0.0, "injured": 0, "panic": 0.15 + (0.15 if just else 0.0), "doors": {}, "clusters": [],
		"out": 0.0, "assembled": 0.0, "counted": 0.0, "n0": game.present, "open_at": {}, "swept": {}, "missing": 0,
		"score": plan_score() / 100.0, "said": {}}
	for b in exits():
		var key := _did(b)
		if game.staff.get("stewards", 0) > 0:
			E.open_at[key] = t + (0.6 if plan.briefing else 1.8) + game.rng.randf_range(0.0, 0.8 if plan.posts else 2.5)
		else:
			E.open_at[key] = t + game.rng.randf_range(5.0, 9.0)
	# entrées fermées : la file dehors reste dehors
	for b in access.entries():
		b.ent.closed = true
		E.out += b.ent.Q + b.ent.boxQ
		b.ent.Q = 0.0; b.ent.boxQ = 0.0
	for k in game.queues:
		game.queues[k] = 0.0
	game.sat = maxf(0.0, game.sat - (4.0 if just else 25.0))
	game.stats.evacs = game.stats.get("evacs", 0) + 1
	game.stats.incidents.append("%s Évacuation générale (%s)%s" % [_hm(), reason, "" if just else " sans danger avéré"])
	game.emit_signal("notify", "CODE ROUGE : évacuation générale%s. Son coupé, lumière blanche, message %s, entrées fermées. Le public bouge dans ~%d min." % [
		"" if just else " sans danger avéré : le public ne comprend pas", "préenregistré" if plan.messages else "improvisé au micro", roundi(pre)], 2)
	if game.staff.get("stewards", 0) == 0:
		game.emit_signal("notify", "Aucun stadier : personne n'est posté pour ouvrir les issues de secours !", 2)
	_build_evac_vis()
	show_plan(true)
	game.emit_signal("changed")

func _did(b: Dictionary) -> String:
	return "%s@%d,%d" % [b.id, b.pos.x, b.pos.z]

## Portes utilisables : issues ouvertes, puis les entrées (à contre-sens) après 1 min.
func _doors() -> Array:
	var out := []
	for b in exits():
		if b.get("open", false):
			var o: Vector3 = Basis(Vector3.UP, b.yaw) * Vector3(0, 0, 1)
			out.append({"id": _did(b), "b": b, "rate": Catalog.item(b.id).up * UP_RATE, "p": b.pos - o * 3.0, "o": o})
	if game.minute >= E.t0 + 1.0:
		for b in access.entries():
			out.append({"id": _did(b), "b": b, "rate": entry_up(b) * UP_RATE * 0.6, "p": Vector3(b.pos.x, 0, Z1 - 3.0), "o": Vector3(0, 0, 1)})
	return out

func _clusters() -> Array:
	var cl := []
	var used := 0.0
	var tot: float = game.present
	for b in game.buildings:
		if Catalog.is_stage(b.id) and b.aud > 1.0:
			var n := minf(b.aud, tot - used)
			if n > 0.0:
				var it: Dictionary = Catalog.item(b.id)
				cl.append({"p": b.pos + Basis(Vector3.UP, b.yaw) * Vector3(0, 0, it.fosse[1] * 0.45), "n": n, "stage": b})
				used += n
	var pts := []
	for b in game.buildings:
		var it: Dictionary = Catalog.item(b.id)
		if it.has("service") or b.id in ["tables", "chill"]:
			pts.append(b.pos + Basis(Vector3.UP, b.yaw) * Vector3(0, 0, 4.0))
	var rest := maxf(0.0, tot - used)
	if pts.is_empty():
		pts.append(Vector3(0, 0, 40))
	for p in pts:
		cl.append({"p": p, "n": rest / pts.size(), "stage": null})
	return cl

func _assign(c: Dictionary, ds: Array, guided: bool) -> void:
	c.door = ""
	if ds.is_empty():
		return
	if plan.zones and c.stage != null and game.rng.randf() < (0.95 if plan.posts else 0.75):
		# issue affectée à la zone : la plus proche de la fosse
		var bd := INF
		for d in ds:
			if d.b.has("up"):
				var dd: float = (d.p as Vector3).distance_to(c.p) + behind_penalty(c.stage, d.p)
				if dd < bd:
					bd = dd; c.door = d.id; c.dist = dd * 1.25
		if c.door != "":
			return
	var bv := INF
	for d in ds:
		var dist: float = (d.p as Vector3).distance_to(c.p) * 1.25
		var q: float = E.doors[d.id].q if E.doors.has(d.id) else 0.0
		var v: float = dist / 22.0 + (q / d.rate if guided else 0.0)
		if v < bv:
			bv = v; c.door = d.id; c.dist = dist

func _short_up() -> float:
	return clampf(1.0 - exit_up() / maxf(1.0, ceil(E.n0 / 100.0)), 0.0, 1.0)

## Une minute d'évacuation. Retourne le nombre de personnes encore sur le site.
func step() -> void:
	fire_step()
	if E.is_empty():
		return
	var t: float = game.minute
	if E.kind == "zone":
		var b: Dictionary = E.stage
		b.aud = maxf(0.0, b.aud - maxf(150.0, b.aud * 0.25))
		if b.aud < 40.0 and E.phase == "move":
			E.phase = "clear"
			game.emit_signal("notify", "Zone de %s évacuée et tenue par les stadiers. Elle reste fermée tant que vous ne la rouvrez pas." % _name(b), 0)
		return
	var stew := clampf(game.staff.get("stewards", 0) / maxf(1.0, E.n0 / 500.0), 0.0, 1.0)
	for b in exits():
		var key := _did(b)
		if E.open_at.has(key) and t >= E.open_at[key]:
			b.open = true
			E.open_at.erase(key)
	var ds := _doors()
	for d in ds:
		if not E.doors.has(d.id):
			E.doors[d.id] = {"q": 0.0, "out": 0.0, "rate": d.rate, "p": d.p, "o": d.o, "name": _name(d.b)}
		E.doors[d.id].rate = d.rate
		E.doors[d.id].open = true
	var short := _short_up()
	if short > 0.05 and not E.said.has("short"):
		E.said["short"] = true
		game.emit_signal("notify", "Les issues de secours ne suffisent pas pour %d personnes (%d UP pour %d) : les sorties vont saturer." % [E.n0, exit_up(), ceil(E.n0 / 100.0)], 2)
	if E.phase == "alert":
		if t >= E.t_move:
			E.phase = "move"
			E.clusters = _clusters()
			E.lag = game.present * (0.025 + (1.0 - stew) * 0.02) * (1.0 - E.score * 0.4)
			for c in E.clusters:
				_assign(c, ds, game.rng.randf() < stew)
			game.emit_signal("notify", "Le public se dirige vers les sorties%s." % (", guidé par les stadiers à leurs postes" if plan.posts else ""), 1)
		return
	if E.phase == "move":
		var remaining := 0.0
		for c in E.clusters:
			if c.n <= 0.5:
				continue
			if c.door == "" or not E.doors.has(c.door):
				_assign(c, ds, game.rng.randf() < stew)
			if c.door == "":
				remaining += c.n
				continue
			var dq: Dictionary = E.doors[c.door]
			if dq.q / dq.rate > 5.0 and game.rng.randf() < stew * 0.3:
				_assign(c, ds, true)
				dq = E.doors[c.door]
			var T := maxf(1.0, c.dist / 22.0)
			var mv := minf(c.n, c.n / T * 1.6 + 30.0)
			c.n -= mv
			dq.q += mv
			remaining += c.n
			if c.stage != null:
				c.stage.aud = c.n
		var in_doors := 0.0
		var maxp := 0.0
		for id in E.doors:
			var dq: Dictionary = E.doors[id]
			var r: float = dq.rate * (1.0 - 0.3 * E.panic) * (1.08 if game.staff.get("stewards", 0) > 0 else 0.92)
			var o := minf(dq.q, r)
			dq.q -= o; dq.out += o; E.out += o
			dq["last"] = o
			in_doors += dq.q
			var p: float = dq.q / maxf(1.0, dq.rate)
			maxp = maxf(maxp, p)
			var crush: bool = (p > 6.0 - 3.0 * short and E.panic > 0.45 - 0.3 * short and game.rng.randf() < 0.12 * E.panic * (1.0 + 2.5 * short)) \
				or (short > 0.15 and p > 3.0 and game.rng.randf() < 0.18 * short * minf(2.0, p / 4.0))
			if crush:
				E.injured += 1
				if short > 0.05 and game.rng.randf() < short * 0.5:
					game.stats.crush = game.stats.get("crush", 0) + 1
				_injure(1, "Bousculade à " + dq.name)
				game.emit_signal("notify", "Bousculade à %s : un blessé." % dq.name, 2)
		var dark := 0.0
		if t / 60.0 > 21.8 or game.power_factor < 1.0:
			dark = 0.02 if plan.light else 0.1
		E.panic = clampf(0.1 + 0.3 * short + smoke() + dark + clampf((maxp - 3.0) / 10.0, 0.0, 0.5) - stew * 0.15
			- (0.06 if plan.messages else 0.0) - (0.05 if plan.posts else 0.0), 0.0, 1.0)
		if E.out > E.n0 * 0.5 and E.lag > 0.0:
			var sw := minf(E.lag, game.staff.get("stewards", 0) * 3.0 + 5.0)
			E.lag -= sw
			for id in E.doors:
				E.doors[id].q += sw
				break
		var asm := assemblies().size() * ASM_CAP
		E.assembled = minf(E.out, asm)
		if asm < E.out * 0.6 and not E.said.has("road"):
			E.said["road"] = true
			game.emit_signal("notify", "Points de rassemblement trop petits ou absents : le public évacué déborde sur la départementale !", 2)
			if game.transport and game.transport.road.has("jam"):
				game.transport.road.jam = maxf(game.transport.road.jam, 1.0)
		in_doors = 0.0
		for id in E.doors:
			in_doors += E.doors[id].q
		var left: float = remaining + in_doors + E.lag
		if t - E.t0 > 30.0 and left >= 1.0:
			E.out += left
			E.lag = 0.0
			for c in E.clusters:
				c.n = 0.0
				if c.stage != null:
					c.stage.aud = 0.0
			for id in E.doors:
				E.doors[id].q = 0.0
			game.emit_signal("notify", "Les stadiers raccompagnent les %d derniers retardataires vers la sortie." % left, 1)
			left = 0.0
		game.present = maxf(0.0, left)
		if left < 1.0:
			for id in E.doors:
				E.out += E.doors[id].q
				E.doors[id].q = 0.0
			E.phase = "count"
			E.t_out = t
			game.present = 0.0
			game.stats.evac_min = roundi(t - E.t0)
			E.missing = roundi(E.n0 * 0.0012 * (1.0 - E.score) + game.rng.randf_range(0.0, 4.0))
			game.emit_signal("notify", "Sortie terminée en %d min. Comptage aux points de rassemblement et balayage des zones." % (t - E.t0), 0)
	if E.phase == "count":
		var every := 3.0 if game.staff.get("stewards", 0) > 0 else 6.0
		if t >= E.get("next_sw", E.t_out + every):
			E.next_sw = t + every
			var zs := sweep_zones().filter(func(z): return not E.swept.has(z.id))
			if not zs.is_empty():
				var z: Dictionary = zs[0]
				var fd := mini(E.missing, int(ceil(E.missing / float(zs.size()))))
				E.swept[z.id] = true
				E.missing -= fd
				game.emit_signal("notify", "Balayage : %s%s" % [z.n.to_lower(), (" — %d retardataire(s) raccompagné(s)." % fd) if fd > 0 else " — personne."], 0)
	if E.phase in ["count", "move"]:
		var na := assemblies().size()
		E.counted = minf(E.assembled, E.counted + ((900.0 if plan.posts else 450.0) * na))

func sweep_zones() -> Array:
	var z := []
	for b in game.buildings:
		if Catalog.is_stage(b.id):
			z.append({"id": _did(b), "n": "Zone " + _name(b)})
	z.append({"id": "bars", "n": "Bars et restauration"})
	z.append({"id": "wc", "n": "Sanitaires et recoins"})
	z.append({"id": "back", "n": "Backstage et zone technique"})
	return z

## Avis avant la fin d'alerte : la régie décide.
func advice() -> Array:
	var out := []
	var left := 0
	if not E.is_empty() and E.kind == "general":
		for z in sweep_zones():
			if not E.swept.has(z.id):
				left += 1
	var miss: int = E.get("missing", 0) if not E.is_empty() else 0
	var txt := "Site balayé, comptage terminé : on peut rouvrir."
	if left > 0:
		txt = "%d zone(s) pas encore balayée(s)%s." % [left, (", %d personne(s) non retrouvée(s)" % miss) if miss > 0 else ""]
	elif miss > 0:
		txt = "%d personne(s) toujours manquante(s)." % miss
	out.append({"who": "Chef de sécurité", "ok": left == 0 and miss == 0, "txt": txt})
	var f := not fire.is_empty()
	out.append({"who": "Pompiers", "ok": not f, "txt": "Le feu n'est pas éteint : ne faites pas revenir le public." if f else "Rien à signaler de notre côté."})
	out.append({"who": "Police", "ok": true, "txt": "Pas d'objection à la reprise."})
	var late: bool = game.minute > 25.6 * 60.0 - 45.0
	out.append({"who": "Programmation", "ok": not late, "txt": "Il reste moins de 45 min de concerts : la reprise vaut-elle le coup ?" if late else "Les artistes sont prêts à remonter sur scène."})
	return out

func can_end() -> bool:
	return not E.is_empty() and (E.kind == "zone" or E.phase == "count")

## Reprise : une partie du public refait la file avec un nouveau contrôle, le reste rentre.
func resume() -> void:
	if E.is_empty():
		return
	if E.kind == "zone":
		game.emit_signal("notify", "La zone de %s est rouverte." % _name(E.stage), 0)
		E = {}
		game.emit_signal("changed")
		return
	var risky := advice().filter(func(a): return not a.ok and a.who != "Programmation")
	var back: float = E.out * (0.6 if risky.size() > 0 else 0.8)
	var gone: float = E.out - back
	_close_all()
	var es: Array = access.entries()
	for b in es:
		b.ent.Q += back / es.size()
	if es.is_empty():
		game.present += back
	game.transport.depart(gone)
	access.depart(gone)
	game.emit_signal("notify", "Fin d'alerte : reprise. %d personnes refont la file avec un nouveau contrôle, %d rentrent chez elles." % [back, gone], 0)
	if risky.size() > 0:
		game.reputation -= 4.0 * risky.size()
		game.sat = maxf(0.0, game.sat - 6.0)
		game.emit_signal("notify", "Reprise contre l'avis de : %s. La presse s'en empare." % ", ".join(risky.map(func(a): return a.who.to_lower())), 2)
		if not fire.is_empty():
			_injure(2, "Reprise malgré le feu")
	if E.missing > 0:
		game.reputation -= 2.0
		game.emit_signal("notify", "%d personne(s) jamais retrouvée(s) au comptage : les familles appellent la régie." % E.missing, 1)
	E = {}
	game.emit_signal("changed")

## Arrêt de la journée : remboursement partiel, tout le monde rentre.
func cancel_day() -> void:
	if E.is_empty():
		return
	var left := clampf((25.6 * 60.0 - game.minute) / ((25.6 - 14.0) * 60.0), 0.0, 1.0)
	var rf: float = game.stats.billets * left * 0.5
	game.money -= rf
	game.stats.rembourse = rf
	var gone: float = E.out + game.present
	game.transport.depart(gone)
	access.depart(gone)
	_close_all()
	E = {}
	game.present = 0.0
	game.emit_signal("notify", "La régie arrête la journée : billets remboursés à %d %% (%s)." % [left * 50.0, Catalog.euros(rf)], 1)
	game._end_day()

func _close_all() -> void:
	_close_all_vis()
	for b in exits():
		b.open = false
	for b in access.entries():
		b.ent.closed = false
	for k in door_vis:
		if is_instance_valid(door_vis[k]):
			door_vis[k].queue_free()
	door_vis.clear()
	if out_vis and is_instance_valid(out_vis):
		out_vis.queue_free()
	out_vis = null

func reset_day() -> void:
	_close_all()
	E = {}
	fire = {}
	warned.clear()
	for b in game.buildings:
		b.erase("press"); b.erase("hold")

func outside() -> float:
	return E.get("out", 0.0) if not E.is_empty() else 0.0

# ================================================================ visuels d'évacuation
func _build_evac_vis() -> void:
	_close_all_vis()
	var r: RandomNumberGenerator = world.rng
	var doors := []
	for b in exits():
		var o: Vector3 = Basis(Vector3.UP, b.yaw) * Vector3(0, 0, 1)
		doors.append([_did(b), b.pos, o])
	for b in access.entries():
		doors.append([_did(b), Vector3(b.pos.x, 0, Z1), Vector3(0, 0, 1)])
	for d in doors:
		var pts := []
		var p0: Vector3 = d[1]
		var o: Vector3 = d[2]
		var side := Vector3(o.z, 0, -o.x)
		for i in 400:
			# éventail devant la porte, dense au goulot
			var rr: float = sqrt(float(i) / 400.0) * 16.0 + r.randf_range(0.0, 0.5)
			var ang: float = r.randf_range(-1.2, 1.2)
			var p: Vector3 = p0 - o * (1.2 + rr * cos(ang)) + side * rr * sin(ang)
			pts.append([rr, world.human_transform(p, atan2(o.x, o.z) + PI + r.randf_range(-0.4, 0.4))])
		pts.sort_custom(func(a, c): return a[0] < c[0])
		door_vis[d[0]] = world.crowd_group(pts.map(func(e): return e[1]), 0.0)
	var op := []
	for i in 1500:
		var p: Vector3 = Vector3(r.randf_range(-95.0, 105.0), 0, r.randf_range(Z1 + 3.0, 116.0))
		op.append(world.human_transform(p, r.randf() * TAU))
	out_vis = world.crowd_group(op, 0.0)
	out_pts = op.size()
	# « lumière blanche » : la régie allume tous les projecteurs de travail
	var spots := [Vector3(0, 0, 40), Vector3(0, 0, 95)]
	for b in game.buildings:
		if Catalog.is_stage(b.id):
			spots.append(b.pos + Basis(Vector3.UP, b.yaw) * Vector3(0, 0, Catalog.item(b.id).fosse[1] * 0.5))
	for b in exits():
		spots.append(b.pos - Basis(Vector3.UP, b.yaw) * Vector3(0, 0, 10))
	for b in assemblies():
		spots.append(b.pos)
	for p in spots:
		var l: OmniLight3D = world.omni((p as Vector3) + Vector3(0, 16, 0), Color(0.95, 0.97, 1.0), 6.0, 60.0, self)
		l.omni_attenuation = 0.6
		floods.append(l)

func _close_all_vis() -> void:
	for l in floods:
		if is_instance_valid(l):
			l.queue_free()
	floods.clear()
	for k in door_vis:
		if is_instance_valid(door_vis[k]):
			door_vis[k].queue_free()
	door_vis.clear()
	if out_vis and is_instance_valid(out_vis):
		out_vis.queue_free()
	out_vis = null

func update_visuals() -> void:
	for b in assemblies():
		if b.get("asm_vis") != null and is_instance_valid(b.asm_vis):
			var share := 0.0
			if general():
				share = E.assembled / maxf(1.0, assemblies().size())
			(b.asm_vis as MultiMeshInstance3D).multimesh.visible_instance_count = clampi(int(share / 5.0), 0, 600)
	if not general():
		return
	for id in door_vis:
		var q: float = (E.doors[id].q + E.doors[id].get("last", 0.0) * 0.5) if E.doors.has(id) else 0.0
		(door_vis[id] as MultiMeshInstance3D).multimesh.visible_instance_count = clampi(int(q / 3.0), 0, 400)
	if out_vis:
		out_vis.multimesh.visible_instance_count = clampi(int((E.out - E.assembled) / 8.0), 0, out_pts)

func _process(dt: float) -> void:
	t_anim += dt
	var night: bool = game != null and game.minute / 60.0 > 20.5
	for b in exits():
		if not is_instance_valid(b.node):
			continue
		var tgt := 1.0 if b.get("open", false) else 0.0
		b.gate = move_toward(b.get("gate", 0.0), tgt, dt * 0.8)
		var l: Node3D = b.node.get_node_or_null("leafL")
		var r: Node3D = b.node.get_node_or_null("leafR")
		if l: l.rotation.y = -PI / 2 * b.gate
		if r: r.rotation.y = PI / 2 * b.gate
		var g: OmniLight3D = b.node.get_node_or_null("glow")
		if g:
			g.light_energy = (2.5 if b.get("open", false) else 0.8) if night else 0.0

# ================================================================ plan d'évacuation affiché sur le terrain
var plan_node: Node3D
var plan_on := false

## Une issue derrière la scène oblige à contourner le plateau : à éviter.
static func behind_penalty(stage: Dictionary, p: Vector3) -> float:
	var lp: Vector3 = Basis(Vector3.UP, stage.yaw).inverse() * (p - stage.pos)
	return 400.0 if lp.z < 4.0 else 0.0

## Issue affectée à une fosse : la plus proche (c'est aussi celle qu'indiquent les stadiers).
func zone_exit(stage: Dictionary) -> Dictionary:
	var c: Vector3 = stage.pos + Basis(Vector3.UP, stage.yaw) * Vector3(0, 0, Catalog.item(stage.id).fosse[1] * 0.45)
	var best := {}
	var bd := INF
	for b in exits():
		var d: float = b.pos.distance_to(c) + behind_penalty(stage, b.pos)
		if d < bd:
			bd = d; best = b
	return best

func show_plan(on: bool) -> void:
	plan_on = on
	if plan_node and is_instance_valid(plan_node):
		plan_node.queue_free()
	plan_node = null
	if not on:
		return
	plan_node = Node3D.new()
	add_child(plan_node)
	var ribbon := MeshKit.new()
	var arrows := MeshKit.new()
	var ex := exits()
	for i in ex.size():
		var b: Dictionary = ex[i]
		var o: Vector3 = Basis(Vector3.UP, b.yaw) * Vector3(0, 0, 1)
		_tag(world.label("ISSUE %d · %d UP" % [i + 1, Catalog.item(b.id).up], b.pos - o * 2.0 + Vector3(0, 5.2, 0), 1.0, Color(0.4, 1.0, 0.55), plan_node))
	var zi := 0
	for s in game.buildings:
		if not Catalog.is_stage(s.id):
			continue
		zi += 1
		var e := zone_exit(s)
		if e.is_empty():
			continue
		var it: Dictionary = Catalog.item(s.id)
		var start: Vector3 = s.pos + Basis(Vector3.UP, s.yaw) * Vector3(0, 0, it.fosse[1] * 0.45)
		var o: Vector3 = Basis(Vector3.UP, e.yaw) * Vector3(0, 0, 1)
		var pts := [start, e.pos - o * 6.0, e.pos + o * 8.0]
		var asm := {}
		var ad := INF
		for a in assemblies():
			var d: float = a.pos.distance_to(e.pos)
			if d < ad and d < 140.0:
				ad = d; asm = a
		if not asm.is_empty():
			pts.append(asm.pos)
		_path(ribbon, arrows, pts)
		_tag(world.label("ZONE %d → ISSUE %d" % [zi, ex.find(e) + 1], start + Vector3(0, 4.0, 0), 1.2, Color(0.5, 1.0, 0.6), plan_node))
	for a in assemblies():
		_tag(world.label("RASSEMBLEMENT", a.pos + Vector3(0, 4.5, 0), 1.0, Color(0.5, 1.0, 0.6), plan_node))
	# le reste du public : vers l'entrée la plus proche et les issues du sud
	for b in access.entries():
		var p := Vector3(b.pos.x, 0, Z1)
		_path(ribbon, arrows, [p + Vector3(0, 0, -30), p + Vector3(0, 0, -3), p + Vector3(0, 0, 10)])
	var m1 := StandardMaterial3D.new()
	m1.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m1.albedo_color = Color(0.1, 0.9, 0.35, 0.4)
	m1.cull_mode = BaseMaterial3D.CULL_DISABLED
	plan_node.add_child(ribbon.node(m1, false))
	var m2 := m1.duplicate()
	m2.albedo_color = Color(0.6, 1.0, 0.7, 0.85)
	plan_node.add_child(arrows.node(m2, false))

## Étiquette lisible à toute distance (vue plan comme vue 3D).
func _tag(l: Label3D) -> void:
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.00034
	l.outline_size = 18
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.no_depth_test = true

func _path(ribbon: MeshKit, arrows: MeshKit, pts: Array) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]; var b: Vector3 = pts[i + 1]
		a.y = 0.12; b.y = 0.12
		var d := (b - a)
		var L := d.length()
		if L < 0.5:
			continue
		var dir := d / L
		var side := dir.cross(Vector3.UP) * 2.4
		ribbon.quad(a + side, b + side, b - side, a - side, Vector3.UP)
		var k := 4.0
		while k < L - 2.0:
			var c := a + dir * k + Vector3(0, 0.03, 0)
			var sd := dir.cross(Vector3.UP)
			arrows.quad(c + dir * 2.2, c + dir * 2.2, c - dir * 1.0 + sd * 1.9, c - dir * 1.0 - sd * 1.9, Vector3.UP)
			k += 7.0
