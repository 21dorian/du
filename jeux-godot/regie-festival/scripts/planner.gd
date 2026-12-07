extends Node
## Régie automatique : implante le site, dimensionne les services, prépare le plan d'évacuation
## et propose les effectifs, à partir de la fréquentation prévue. Le joueur peut tout reprendre ensuite.

var game: Node
var placed := []        # [nom, coût] de la dernière passe
var spent := 0.0
var cand: Array = []    # grille de points candidats (Vector3)

func setup(g: Node) -> void:
	game = g

# ================================================================ géométrie utile
static func fan_hw(it: Dictionary, z: float) -> float:
	return it.fosse[0] / 2.0 + 2.0 + z * 0.42

## Le point est-il dans une fosse (ou juste derrière, là où le public déborde) ?
func in_fan(p: Vector3, margin := 3.0) -> bool:
	for b in game.buildings:
		if not Catalog.is_stage(b.id):
			continue
		var it: Dictionary = Catalog.item(b.id)
		var lp: Vector3 = Basis(Vector3.UP, b.yaw).inverse() * (p - b.pos)
		if lp.z > 0.0 and lp.z < it.fosse[1] + 6.0 and absf(lp.x) < fan_hw(it, lp.z) + margin:
			return true
	return false

## Allées à garder libres : axe de chaque entrée vers le cœur du site, voie pompiers le long de la clôture.
func in_lane(p: Vector3) -> bool:
	if p.x < -91.0 or p.x > 101.0 or p.z < -86.0 or p.z > 66.0:
		return true
	for b in game.access.entries():
		if absf(p.x - b.pos.x) < 9.0 and p.z > 8.0:
			return true
	return false

func fan_center(b: Dictionary, f := 0.5) -> Vector3:
	return b.pos + Basis(Vector3.UP, b.yaw) * Vector3(0, 0, Catalog.item(b.id).fosse[1] * f)

func stages() -> Array:
	return game.buildings.filter(func(b): return Catalog.is_stage(b.id))

static func face(p: Vector3, target: Vector3) -> float:
	var d := target - p
	var y := atan2(d.x, d.z)
	return snappedf(y, PI / 2)

func _grid() -> void:
	cand.clear()
	var z := -86.0
	while z <= 66.0:
		var x := -91.0
		while x <= 101.0:
			cand.append(Vector3(x, 0, z))
			x += 3.0
		z += 3.0

## Pose `id` au plus près de `anchor`, tourné vers `look` (ou dans l'orientation donnée). Retourne le bâtiment ou {}.
func place_near(id: String, anchor: Vector3, look = null, yaw_fixed = null, avoid := 0.0) -> Dictionary:
	var lst := cand.duplicate()
	lst.sort_custom(func(a, c): return a.distance_squared_to(anchor) < c.distance_squared_to(anchor))
	var tries := 0
	for p in lst:
		if tries > 500:
			break
		if in_fan(p) or in_lane(p):
			continue
		if avoid > 0.0 and _too_close(id, p, avoid):
			continue
		tries += 1
		var yaws := [yaw_fixed] if yaw_fixed != null else [face(p, look if look != null else anchor)]
		if yaw_fixed == null:
			yaws.append(yaws[0] + PI / 2)
			yaws.append(yaws[0] - PI / 2)
		for y in yaws:
			if _corners_ok(id, p, y) and game.can_place(id, p, y) == "":
				return _put(id, p, y)
	return {}

func _too_close(id: String, p: Vector3, d: float) -> bool:
	for b in game.buildings:
		if b.id == id and b.pos.distance_to(p) < d:
			return true
	return false

## Aucune partie de l'installation dans une fosse ou une allée.
func _corners_ok(id: String, p: Vector3, y: float) -> bool:
	for c in game._obb_corners(game.footprint(id, p, y)):
		var q := Vector3(c.x, 0, c.y)
		if in_fan(q, 1.0):
			return false
		for b in game.access.entries():
			if absf(q.x - b.pos.x) < 8.0 and q.z > 8.0:
				return false
	return true

func _put(id: String, p: Vector3, y: float) -> Dictionary:
	var cost: int = Catalog.item(id).cout
	game.money -= cost
	game.stats["construction"] = game.stats.get("construction", 0.0) + cost
	spent += cost
	var b: Dictionary = game._new_building(id, p, y)
	if Catalog.is_entry(id):
		game.access.build_entry(b)
	placed.append(Catalog.item(id).nom)
	return b

func _begin() -> void:
	placed.clear()
	spent = 0.0
	_grid()

func _finish(what: String) -> void:
	game.access.rebuild_static()
	game._rebuild_crowds()
	var counts := {}
	for n in placed:
		counts[n] = counts.get(n, 0) + 1
	var parts := []
	for n in counts:
		parts.append("%d × %s" % [counts[n], n] if counts[n] > 1 else n)
	if parts.is_empty():
		game.emit_signal("notify", "%s : rien à ajouter, le site est déjà dimensionné." % what, 0)
	else:
		game.emit_signal("notify", "%s (%s) : %s." % [what, Catalog.euros(spent), ", ".join(parts)], 0)
	game.emit_signal("changed")

# ================================================================ besoins calculés
func needs(f: int) -> Dictionary:
	var std_lanes := ceili(f / 1250.0)
	return {
		"bar": ceili(f * 0.55 * 0.7 / 700.0),
		"toilettes": ceili(f * 0.3 * 0.85 / 450.0),
		"manger": f * 0.14,
		"eau": maxi(1, ceili(f / 4500.0)),
		"secours": maxi(1, ceili(f / 8000.0)),
		"securite": maxi(1, ceili((f / 250.0 - 14.0) / 25.0)),
		"lampadaire": ceili(f / 650.0),
		"tables": maxi(1, ceili(f / 6000.0)),
		"chill": maxi(1, ceili(f / 12000.0)),
		"lanes": std_lanes,
	}

func _have_lanes() -> int:
	var n := 0
	for b in game.access.entries():
		n += game.access.kinds(b).count("std")
	return n

# ================================================================ implantation complète
## Complète le site : ce qui existe est conservé, ce qui manque est posé au bon endroit.
func complete_site() -> void:
	if game.phase != "prep":
		return
	_begin()
	_stages()
	var f: int = game.forecast()
	var N := needs(f)
	_entries(N.lanes)
	# bars : de part et d'autre de chaque fosse, à l'arrière (on boit entre deux sets)
	var bar_anchors := []
	for s in stages():
		var it: Dictionary = Catalog.item(s.id)
		var bas := Basis(Vector3.UP, s.yaw)
		var zz: float = it.fosse[1] * 0.7
		for sx in [-1.0, 1.0]:
			bar_anchors.append([s.pos + bas * Vector3(sx * (fan_hw(it, zz) + 9.0), 0, zz), fan_center(s, 0.7)])
	bar_anchors.append([Vector3(25, 0, 30), Vector3(0, 0, 30)])
	var i := 0
	while game.count("bar") < N.bar and i < N.bar * 3:
		var a: Array = bar_anchors[i % bar_anchors.size()]
		if place_near("bar", a[0], a[1], null, 7.0).is_empty() and game.money < Catalog.item("bar").cout:
			break
		i += 1
	# restauration : un « food court » autour de tables, à mi-chemin entre l'entrée et les scènes
	var court := _court_center()
	var trucks := ["truck_burgers", "truck_frites", "truck_tacos", "truck_pizza", "truck_crepes", "truck_veggie"]
	var cap_food: float = game._cap("manger")
	i = 0
	while cap_food < N.manger and i < 40:
		var id: String = trucks[i % trucks.size()]
		var b := place_near(id, court, court)
		i += 1
		if not b.is_empty():
			cap_food += Catalog.item(id).debit
		elif game.money < 900:
			break
	while game.count("tables") < N.tables:
		if place_near("tables", court, null, 0.0).is_empty():
			break
	# eau : près des bars et du food court
	i = 0
	while game.count("eau") < N.eau and i < 10:
		var a2: Array = bar_anchors[(i * 3 + 1) % bar_anchors.size()]
		place_near("eau", (a2[0] as Vector3).lerp(a2[1], 0.3), a2[1], null, 20.0)
		i += 1
	# toilettes : réparties (scènes, food court, entrée), à l'écart des bars
	var wc_anchors := [court + Vector3(-18, 0, 8)]
	for s in stages():
		var it2: Dictionary = Catalog.item(s.id)
		var bas2 := Basis(Vector3.UP, s.yaw)
		wc_anchors.append(s.pos + bas2 * Vector3(0, 0, it2.fosse[1] + 14.0))
	for b in game.access.entries():
		wc_anchors.append(Vector3(b.pos.x + 30.0, 0, 48))
	i = 0
	while game.count("toilettes") < N.toilettes and i < N.toilettes * 3:
		var a3: Vector3 = wc_anchors[i % wc_anchors.size()]
		place_near("toilettes", a3, a3 + Vector3(0, 0, 10), null, 10.0)
		i += 1
	# secours et PC sécurité : près des entrées et derrière la grande scène
	var ent: Vector3 = game.access.entries()[0].pos if not game.access.entries().is_empty() else Vector3(0, 0, 76)
	var sec_anchors := [Vector3(ent.x + 26, 0, 56)]
	if not stages().is_empty():
		sec_anchors.append(fan_center(stages()[0], 1.0) + Vector3(30, 0, 0))
	i = 0
	while game.count("secours") < N.secours and i < 6:
		place_near("secours", sec_anchors[i % sec_anchors.size()], Vector3(0, 0, 30), null, 25.0)
		i += 1
	var pc_anchors := [Vector3(ent.x - 28, 0, 58), Vector3(60, 0, 52), Vector3(-60, 0, -20)]
	i = 0
	while game.count("securite") < N.securite and i < 6:
		place_near("securite", pc_anchors[i % pc_anchors.size()], Vector3(0, 0, 30), null, 25.0)
		i += 1
	# confort
	while game.count("chill") < N.chill:
		if place_near("chill", Vector3(ent.x + 22, 0, 44), Vector3(ent.x, 0, 40)).is_empty():
			break
	# électricité : groupes derrière les scènes, avec 15 % de marge
	i = 0
	while game.power_need() * 1.15 > game.power_prod() and i < 12:
		var s: Dictionary = stages()[i % stages().size()] if not stages().is_empty() else {}
		var anc: Vector3 = Vector3(-20, 0, -84) if s.is_empty() else s.pos + Basis(Vector3.UP, s.yaw) * Vector3(12, 0, -16)
		if place_near("groupe", anc, null, s.get("yaw", 0.0) if not s.is_empty() else 0.0).is_empty():
			if place_near("groupe", Vector3(0, 0, -84)).is_empty():
				break
		i += 1
	_lights(N.lampadaire)
	_parkings(f)
	_guards(f)
	_finish("Implantation complétée par la régie")
	auto_safety(true)

## Parkings : assez de places pour les voitures attendues, au plus près de la route.
func _parkings(f: int) -> void:
	var T: Node = game.transport
	var cars: float = f * T.modal().car / 2.4
	var guard := 0
	while T.park_capacity() < cars * 1.05 and guard < 8:
		guard += 1
		var ok := false
		var z := 150.0
		while z <= 250.0 and not ok:
			for x in [0.0, 66.0, -66.0, 103.0, -103.0, 30.0, -30.0]:
				var p: Vector3 = T.snap("parking", Vector3(x, 0, z))
				if game.can_place("parking", p, 0.0) == "":
					_put("parking", p, 0.0)
					ok = true
					break
			z += 4.0
		if not ok:
			break

## Fosses qui vont déborder : la régie y met une ligne de stadiers et prévient.
func _guards(f: int) -> void:
	var wsum := 0.0
	for s in stages():
		wsum += game.stage_weight(s)
	for s in stages():
		var want: float = f * 0.74 * game.stage_weight(s) / maxf(wsum, 0.01)
		if want > s.cap * 0.95 and not s.get("guard", false):
			s["guard"] = true
			game.emit_signal("notify", "%s : ~%d personnes attendues pour une fosse de %d. La régie y place une ligne de stadiers (accès filtré)." % [Catalog.item(s.id).nom, want, s.cap], 1)

func _court_center() -> Vector3:
	for b in game.buildings:
		if (b.id as String).begins_with("truck_"):
			return b.pos
	var ent: Vector3 = game.access.entries()[0].pos if not game.access.entries().is_empty() else Vector3(0, 0, 76)
	return Vector3(ent.x - 42.0 if ent.x > -30 else ent.x + 42.0, 0, 34)

func _stages() -> void:
	if not stages().is_empty():
		return
	var slots := [["scene_grande", Vector3(0, 0, -52), 0.0], ["scene_dj", Vector3(-62, 0, -62), PI / 4], ["scene_moyenne", Vector3(78, 0, -8), -PI / 2]]
	for sl in slots:
		# on garde de quoi payer le reste (≈ 40 % du budget)
		if game.money - Catalog.item(sl[0]).cout < 120000 and not stages().is_empty():
			continue
		if game.can_place(sl[0], sl[1], sl[2]) == "":
			_put(sl[0], sl[1], sl[2])
	game._rebuild_crowds()

func _entries(lanes: int) -> void:
	var guard := 0
	while _have_lanes() < lanes and guard < 6:
		guard += 1
		var missing := lanes - _have_lanes()
		var id := "entryL" if missing > 6 else ("entry" if missing > 2 else "entryS")
		var ok := false
		for k in 60:
			var x: float = (k / 2 + 1) * 4.0 * (1.0 if k % 2 == 0 else -1.0)
			var p := Vector3(x, 0, 76)
			if game.can_place(id, p, 0.0) == "":
				_put(id, p, 0.0)
				ok = true
				break
		if not ok:
			break

## Lampadaires le long des cheminements entrée → scènes et entrée → food court.
func _lights(n: int) -> void:
	var dests := []
	for s in stages():
		dests.append(fan_center(s, 1.05))
	dests.append(_court_center())
	var i := 0
	var t := 0
	for b in game.access.entries():
		for d in dests:
			var a := Vector3(b.pos.x, 0, 64)
			var L: float = a.distance_to(d)
			var k := 1
			while k * 20.0 < L and game.count("lampadaire") < n:
				var p := a.lerp(d, k * 20.0 / L)
				var side: Vector3 = (d - a).normalized().cross(Vector3.UP) * (6.0 if i % 2 == 0 else -6.0)
				i += 1
				var q: Vector3 = (p + side).round()
				if not in_fan(q, 0.0) and game.can_place("lampadaire", q, 0.0) == "":
					_put("lampadaire", q, 0.0)
				k += 1
				t += 1
	if game.count("lampadaire") < n:
		var k2 := 0
		while game.count("lampadaire") < n and k2 < 40:
			k2 += 1
			if place_near("lampadaire", Vector3(game.rng.randf_range(-70, 80), 0, game.rng.randf_range(-60, 50)), null, 0.0, 18.0).is_empty():
				break

# ================================================================ plan d'évacuation automatique
func auto_safety(quiet := false) -> void:
	if game.phase != "prep":
		return
	if not quiet:
		_begin()
	var S: Node = game.safety
	var f: int = game.forecast()
	var need := int(ceil(f / 100.0 * 1.15))
	# issues : d'abord au plus près de chaque fosse, puis réparties sur les côtés libres
	var targets := []
	for s in stages():
		targets.append([fan_center(s, 0.75), s])
	targets.append([Vector3(-60, 0, 40), null])
	targets.append([Vector3(80, 0, 40), null])
	targets.append([Vector3(0, 0, -20), null])
	var i := 0
	while S.exit_up() < need and i < 24:
		var tgt: Vector3 = targets[i % targets.size()][0]
		var tst = targets[i % targets.size()][1]
		i += 1
		var best := []
		for side in ["w", "e", "n", "s"]:
			var a := -98.0
			while a <= 108.0:
				var p: Vector3
				match side:
					"s": p = Vector3(a, 0, S.Z1)
					"n": p = Vector3(a, 0, S.Z0)
					"w": p = Vector3(S.X0, 0, clampf(a, S.Z0 + 4, S.Z1 - 4))
					_: p = Vector3(S.X1, 0, clampf(a, S.Z0 + 4, S.Z1 - 4))
				a += 2.0
				var spread := 0.0
				for e in S.exits():
					spread += maxf(0.0, 40.0 - e.pos.distance_to(p)) * 3.0
				# jamais derrière une scène (il faudrait contourner le plateau)
				for st in stages():
					if st == tst or st.pos.distance_to(p) < 45.0:
						spread += S.behind_penalty(st, p)
				best.append([p.distance_to(tgt) + spread, p, S.side_yaw(side)])
		best.sort_custom(func(x, y): return x[0] < y[0])
		for c in best:
			var id := "exitL" if need - S.exit_up() > 12 else "exit"
			if game.can_place(id, c[1], c[2]) == "":
				_put(id, c[1], c[2])
				break
	# points de rassemblement : sur le parvis, de part et d'autre des entrées
	var asm_need := int(ceil(f * 0.7 / S.ASM_CAP))
	var xs := [-60, 60, -110, 110, -30, 30, -85, 85, 130, -130]
	i = 0
	while S.assemblies().size() < asm_need and i < xs.size():
		for zz in [100.0, 104.0, 96.0]:
			var p := Vector3(xs[i], 0, zz)
			if game.can_place("assembly", p, 0.0) == "":
				_put("assembly", p, 0.0)
				break
		i += 1
	# options du plan
	S.plan.zones = true
	S.plan.messages = true
	S.plan.posts = true
	S.plan.briefing = f > 5000
	S.plan.light = f > 3000
	game.access.rebuild_static()
	if not quiet:
		_finish("Plan d'évacuation préparé")
	else:
		game.emit_signal("notify", "Plan d'évacuation : %d UP pour %d exigées, %d point(s) de rassemblement, messages, postes%s%s." % [
			S.exit_up(), S.need_up(), S.assemblies().size(), ", briefing" if S.plan.briefing else "", ", éclairage de sécurité" if S.plan.light else ""], 0)
	S.show_plan(true)
	game.emit_signal("changed")

# ================================================================ effectifs conseillés
func recommended_staff() -> Dictionary:
	var f: int = game.forecast() if game.phase == "prep" else game.expected
	var A: Node = game.access
	var lanes := _have_lanes()
	var cap := 0
	for s in stages():
		cap += s.cap
	var T: Node = game.transport
	var r := {
		"scanners": ceili(lanes * 4.6 / 14.0) + 1,
		"secuIn": ceili(lanes * 1.2),
		"stewards": maxi(ceili(f / 450.0), 2 * A.entries().size() + game.safety.exits().size()),
		"boxOffice": 0,
		"crossAg": 0 if A.road_mode == "filter" else 2 * A.crossings().size(),
		"polTraffic": 0,
		"polRoad": 4 if A.road_mode == "filter" else 0,
		"traffic": mini(T.lots_list().size() * 3, 120),
		"shuttleAg": 2 * T.active_lines(true).size() + (2 if not T.hub().is_empty() else 0),
		"secuStage": ceili(cap / 250.0),
		"secuPatrol": 2 * ceili(f / 2000.0),
		"medics": 2 * ceili(f / 3000.0),
	}
	for b in A.entries():
		r.boxOffice += int(b.box) * 2
	for role in Catalog.ROLES:
		r[role.k] = clampi(r[role.k], 0, role.max)
	return r

func apply_staff() -> void:
	var r := recommended_staff()
	var before: int = game.staff_cost()
	for k in r:
		game.staff[k] = r[k]
	game.emit_signal("notify", "Effectifs ajustés par la régie : personnel %s / jour (avant %s)." % [Catalog.euros(game.staff_cost()), Catalog.euros(before)], 0)
	game.emit_signal("changed")

## Tout en un : site, sécurité, personnel.
func auto_all() -> void:
	complete_site()
	apply_staff()
