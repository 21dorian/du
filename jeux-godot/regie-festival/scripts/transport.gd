## Gare routière, navettes et parkings : port de Sim.hubGeo / busStep / hubBus / roadStep / modal de l'ancien jeu.
## Côté sud de la départementale : routes d'accès en gravier, parkings entre elles, gare routière face à l'entrée.
extends Node3D

const ROAD_Z := 123.0
const LANE_E := 125.5            # voie vers l'est (côté parkings)
const LANE_W := 120.5            # voie vers l'ouest (côté festival)
const ACC_X := [-148.0, -58.0, 58.0, 148.0]
const LOTS_Z0 := 128.0
const LOTS_Z1 := 270.0
const BACK_Z := 274.0
const LOTS_X := 144.0
const HUB_Z := 137.0
const PPC := 2.4                  # personnes par voiture
const CLOSE := 25.5 * 60.0        # fin de soirée (minutes de jeu)
const FAR := 335.0

var game: Node
var world: Node3D
var A: Node
var rng := RandomNumberGenerator.new()

# configuration (sauvegardée)
var lines := {
	"gare": {"on": true, "bus": "std", "fleet": 4},
	"centre": {"on": true, "bus": "std", "fleet": 3},
	"relais": {"on": false, "bus": "artic", "fleet": 3},
}
var last_h := 26.0
var park_price := 5
var drop_bays := 2
var guide := true

# état d'une journée
var ln := {}
var road := {"in_q": 0.0, "out_q": 0.0, "jam": 0.0, "outside": 0.0}
var mix := {"car": 0.0, "other": 0.0, "gare": 0.0, "centre": 0.0, "relais": 0.0}
var walkq: Array = []            # [minute, personnes, x, clé d'origine]
var backq: Array = []            # [minute, personnes, ligne] : retour vers la gare routière
var bays := {}
var picks := {}
var warned := {}
var stats := {"stranded": 0.0, "jam_max": 0.0, "carried": 0.0, "parking": 0.0, "transport": 0.0, "outside": 0.0}
var origins := {}                # clé -> [position, poids] pour les piétons visibles
var dests := {}

# visuels
var static_node: Node3D
var bus_node: Node3D
var car_pool: Array = []
var car_spawn := 0.0
var car_out_spawn := 0.0
var park_flow := 0.0
var out_flow := 0.0
var queue_vis := {}
var t_vis := 0.0

func setup(g: Node, w: Node3D, acc: Node) -> void:
	game = g
	world = w
	A = acc
	rng.randomize()
	static_node = Node3D.new(); add_child(static_node)
	bus_node = Node3D.new(); add_child(bus_node)
	_build_tracks()
	_init_car_pool()
	reset_day()

# ================================================================ requêtes
func hub() -> Dictionary:
	for b in game.buildings:
		if b.id == "busHub":
			return b
	return {}

func lots_list(type := "") -> Array:
	return game.buildings.filter(func(b): return b.id.begins_with("parking") and (type == "" or Catalog.item(b.id).ptype == type))

func lot_cap(b: Dictionary) -> float:
	return float(Catalog.item(b.id).places)

func hub_geo(b: Dictionary) -> Dictionary:
	var x0: float = b.pos.x - 45.0; var x1: float = b.pos.x + 45.0; var z0 := HUB_Z - 9.0
	var G := {"x0": x0, "x1": x1, "z0": z0, "zPlat0": z0 + 1.0, "zPlat1": z0 + 8.6, "zBay": z0 + 10.8, "zPass": z0 + 14.6,
		"xIn": x0 + 3.0, "xOut": x1 - 3.0, "walkX": x0 + 45.0, "drop": [], "pick": {}}
	for i in drop_bays:
		G.drop.append(x0 + 8.0 + (i + 0.5) * 34.0 / drop_bays)
	for j in Catalog.LINEK.size():
		G.pick[Catalog.LINEK[j]] = x0 + 53.0 + j * 14.0
	return G

## Points où le public traverse la route en venant de la gare routière et des parkings publics.
func cross_points() -> Array:
	var xs := []
	var h := hub()
	if not h.is_empty():
		xs.append(h.pos.x)
	for b in lots_list("public"):
		xs.append(b.pos.x)
	return xs

## Ouvertures dans le garde-corps sud : bretelles d'accès et entrée/sortie de la gare routière.
func rail_gaps() -> Array:
	var g := []
	for vx in ACC_X:
		g.append([vx - 5.0, vx + 5.0])
	var h := hub()
	if not h.is_empty():
		var G := hub_geo(h)
		g.append([G.xIn - 5.0, G.xIn + 4.0])
		g.append([G.xOut - 4.0, G.xOut + 5.0])
	return g

func road_rects() -> Array:
	var r := []
	for vx in ACC_X:
		r.append(Rect2(vx - 4.0, LOTS_Z0, 8.0, BACK_Z + 4.0 - LOTS_Z0))
	r.append(Rect2(-152.0, BACK_Z - 4.0, 304.0, 8.0))
	return r

func snap(id: String, p: Vector3) -> Vector3:
	if id == "busHub":
		return Vector3(round(p.x / 2.0) * 2.0, 0, HUB_Z)
	return Vector3(round(p.x / 2.0) * 2.0, 0, round(p.z / 2.0) * 2.0)

func can_place_out(id: String, corners: Array, ignore) -> String:
	for c in corners:
		if absf(c.x) > LOTS_X or c.y < LOTS_Z0 - 0.5 or c.y > LOTS_Z1:
			return "Hors de la zone des parkings (au sud de la route, entre les routes d'accès)"
	var mn := Vector2(INF, INF); var mx := Vector2(-INF, -INF)
	for c in corners:
		mn = Vector2(minf(mn.x, c.x), minf(mn.y, c.y)); mx = Vector2(maxf(mx.x, c.x), maxf(mx.y, c.y))
	var rr := Rect2(mn, mx - mn)
	for r in road_rects():
		if rr.intersects(r):
			return "Sur une route d'accès aux parkings"
	if id == "busHub":
		for b in game.buildings:
			if b != ignore and b.id == "busHub":
				return "Une seule gare routière"
	return ""

func cycle(k: String) -> float:
	return 2.0 * Catalog.LINES[k].trip + Catalog.BUS[lines[k].bus].dwell * 2.0 + 3.0

func headway(k: String) -> float:
	return cycle(k) / maxf(1.0, lines[k].fleet)

func active_lines(relay := false) -> Array:
	if hub().is_empty():
		return []
	return Catalog.LINEK.filter(func(k): return lines[k].on and (relay or not Catalog.LINES[k].get("relay", false)))

## Part modale : voiture, navette (gare + centre), parking relais, autres (à pied, vélo, taxi, dépose).
func modal() -> Dictionary:
	var car := 0.46; var bus := 0.27; var oth := 0.27
	var act := active_lines()
	if act.is_empty():
		car += bus * 0.7; oth += bus * 0.3; bus = 0.0
	else:
		var hw := 0.0
		for k in act:
			hw += headway(k)
		hw /= act.size()
		var hf := clampf(1.3 - hw / 40.0, 0.4, 1.2)
		var nb := bus * hf
		car += (bus - nb) * 0.7; oth += (bus - nb) * 0.3; bus = nb
	var pp := clampf(pow(10.0 / (park_price + 5.0), 0.4), 0.6, 1.15)
	var nc := car * pp
	oth += car - nc; car = nc
	var rel := 0.0
	if lines.relais.on and not hub().is_empty():
		rel = car * clampf(0.15 + (park_price - 3.0) / 40.0, 0.05, 0.5)
		car -= rel
	var tot := car + bus + oth + rel
	return {"car": car / tot, "bus": bus / tot, "other": oth / tot, "relais": rel / tot}

func park_capacity() -> float:
	var c := 0.0
	for b in lots_list():
		c += lot_cap(b)
	return c

func bus_cost_h() -> float:
	var c := 0.0
	for k in active_lines(true):
		c += lines[k].fleet * Catalog.BUS[lines[k].bus].costH
	return c

func lot_rate() -> float:
	var n := maxf(1.0, lots_list().size())
	return minf(18.0, 5.0 + game.staff.get("traffic", 0) / n * 2.5)

# ================================================================ journée
func reset_day() -> void:
	ln.clear()
	for k in Catalog.LINEK:
		ln[k] = {"qO": 0.0, "qS": 0.0, "carried": 0.0, "back": 0.0, "buses": [], "wait": 0.0, "waitS": 0.0, "qOT": -1.0, "last_orig": -999.0, "sat_logged": false, "boosted": false}
	road = {"in_q": 0.0, "out_q": 0.0, "jam": 0.0, "outside": 0.0}
	mix = {"car": 0.0, "other": 0.0, "gare": 0.0, "centre": 0.0, "relais": 0.0}
	walkq.clear(); backq.clear(); bays.clear(); picks.clear(); warned.clear()
	origins.clear(); dests.clear()
	stats = {"stranded": 0.0, "jam_max": 0.0, "carried": 0.0, "parking": 0.0, "transport": 0.0, "outside": 0.0}
	for b in lots_list():
		b["lot"] = {"cars": 0.0, "out": 0.0}
	for c in bus_node.get_children():
		c.queue_free()
	for c in car_pool:
		c.on = false; c.node.visible = false
	_update_parked()

func start_day() -> void:
	reset_day()
	var start: float = 14.0 * 60.0 - 45.0
	for k in active_lines(true):
		var hw := headway(k)
		for i in int(lines[k].fleet):
			_add_bus(k, start + i * hw)

func _add_bus(k: String, t_next: float) -> void:
	var L: Dictionary = lines[k]
	var bus := {"k": k, "type": L.bus, "st": "origin", "tNext": t_next, "load": 0.0, "tArr": 0.0, "side": Catalog.LINES[k].side,
		"unl": 0.0, "back": 0.0, "bay": -1, "tStop": 0.0, "slot": 0, "vis": null, "id": "%s%d" % [k, ln[k].buses.size()]}
	ln[k].buses.append(bus)

# ================================================================ simulation (une minute de jeu)
func arrive(n: float) -> void:
	if n <= 0.0:
		return
	var M := modal()
	var carP: float = n * M.car; var busP: float = n * M.bus; var othP: float = n * M.other; var relP: float = n * M.relais
	road.in_q += carP / PPC
	mix.car += carP
	if relP > 0.0:
		ln.relais.qO += relP
		mix.relais += relP
		var rc: float = relP / PPC * 3.0
		game.money += rc; stats.parking += rc
	var act := active_lines()
	if busP > 0.0:
		var ws := 0.0
		for k in act:
			ws += Catalog.LINES[k].w
		for k in act:
			var f: float = Catalog.LINES[k].w / ws
			ln[k].qO += busP * f
			mix[k] += busP * f
	if othP > 0.0:
		mix.other += othP
		for s in [-1.0, 1.0]:
			_walk(othP * 0.35, 3.0, s * (A.DV - 8.0), "edge%d" % int(s), Vector3(s * (A.DV - 8.0), 0, ROAD_Z + 9.0))
		_walk(othP * 0.3, 1.0, 0.0, "drop", Vector3(rng.randf_range(-20, 20), 0, ROAD_Z + 8.0))

func _walk(n: float, delay: float, x: float, key: String, p: Vector3) -> void:
	if n <= 0.0:
		return
	walkq.append([game.minute + delay, n, x, key])
	if not origins.has(key):
		origins[key] = [p, 0.0]
	origins[key][0] = p
	origins[key][1] += n

func depart(n: float) -> void:
	if n <= 0.0:
		return
	var tot: float = mix.car + mix.other + mix.gare + mix.centre + mix.relais
	if tot <= 0.0:
		return
	var carN: float = n * mix.car / tot
	var lts := lots_list()
	var cars_in := 0.0
	for b in lts:
		cars_in += b.lot.cars
	if cars_in > 0.0:
		for b in lts:
			var part: float = carN * b.lot.cars / cars_in
			b.lot.out += part / PPC
			_dest("lot%d" % b.node.get_instance_id(), Vector3(b.pos.x, 0, b.pos.z - Catalog.item(b.id).taille.y / 2.0 + 1.0), part)
	for k in Catalog.LINEK:
		var part2: float = n * mix[k] / tot
		if part2 > 0.0:
			backq.append([game.minute + 5.0, part2, k])
			var h := hub()
			if not h.is_empty():
				var G := hub_geo(h)
				_dest("hub", Vector3(G.pick[k], 0, G.zPlat0 + 2.0), part2)
	_dest("edge", Vector3(rng.randf_range(-1, 1) * (A.DV - 8.0), 0, ROAD_Z + 9.0), n * mix.other / tot)

func _dest(key: String, p: Vector3, w: float) -> void:
	if not dests.has(key):
		dests[key] = [p, 0.0]
	dests[key][0] = p
	dests[key][1] += w

func step(t: float) -> void:
	# piétons qui arrivent à pied au passage le plus proche
	var keep := []
	for w in walkq:
		if t >= w[0]:
			A.arrive(w[1], w[2])
		else:
			keep.append(w)
	walkq = keep
	var keep2 := []
	for w in backq:
		if t >= w[0]:
			ln[w[2]].qS += w[1]
		else:
			keep2.append(w)
	backq = keep2
	_road_step(t)
	if not hub().is_empty():
		_bus_step(t)
	for k in origins:
		origins[k][1] *= 0.92
	for k in dests:
		dests[k][1] *= 0.92

func _road_step(t: float) -> void:
	var lts := lots_list()
	var rate := lot_rate()
	var moved := 0.0
	if road.in_q > 0.01:
		var capT := 0.0
		var free := 0.0
		for b in lts:
			if lot_cap(b) - b.lot.cars >= 1.0:
				capT += rate
				free += lot_cap(b) - b.lot.cars
		capT *= A.cap_f * (1.0 + minf(0.2, game.staff.get("polTraffic", 0) * 0.02))
		var flow: float = minf(road.in_q, capT)
		# PMR d'abord vers leur parking, puis les plus proches des entrées
		var order := lts.duplicate()
		order.sort_custom(func(a, c): return _lot_rank(a) < _lot_rank(c))
		var pmr_want: float = flow * 0.012
		var left := flow
		for b in order:
			if left <= 0.0:
				break
			var want := left
			if Catalog.item(b.id).ptype == "pmr":
				want = minf(left, pmr_want)
			var put: float = minf(want, lot_cap(b) - b.lot.cars)
			if put <= 0.0:
				continue
			b.lot.cars += put
			left -= put
			moved += put
			var front: float = b.pos.z - Catalog.item(b.id).taille.y / 2.0
			_walk(put * PPC, 1.0 + (front - ROAD_Z) / 70.0, b.pos.x, "lot%d" % b.node.get_instance_id(), Vector3(b.pos.x + rng.randf_range(-8, 8), 0, front + 1.0))
			if Catalog.item(b.id).ptype == "public":
				var fee: float = put * park_price * 0.9
				game.money += fee; stats.parking += fee
		road.in_q -= moved
		# plus de place (ou pas de parking) : les voitures se garent dans le quartier
		var excess: float = road.in_q - free
		if excess > 0.5:
			var nb: float = minf(excess, 15.0)
			road.in_q -= nb
			road.outside += nb
			stats.outside += nb
			var s := -1.0 if rng.randf() < 0.5 else 1.0
			_walk(nb * PPC, 10.0, s * (A.DV - 8.0), "edge%d" % int(s), Vector3(s * (A.DV - 8.0), 0, ROAD_Z + 9.0))
			game.malus += nb * 0.004
			if not warned.has("full"):
				warned["full"] = true
				game.emit_signal("notify", "Parkings pleins : les voitures se garent n'importe où dans le quartier (riverains furieux, longues marches)." if lts.size() > 0 else "Aucun parking : les voitures se garent le long des routes du quartier !", 2)
	park_flow = lerpf(park_flow, moved, 0.3)
	# sortie des parkings
	var outT := 0.0
	var outF: float = A.cap_f * (1.25 if A.road_mode == "filter" else 1.0)
	road.out_q = 0.0
	for b in lts:
		if b.lot.out > 0.0:
			var o: float = minf(b.lot.out, minf(rate * outF, b.lot.cars))
			b.lot.out -= o; b.lot.cars -= o; outT += o
			if b.lot.cars <= 0.01:
				b.lot.out = 0.0
			road.out_q += b.lot.out
	out_flow = lerpf(out_flow, outT, 0.3)
	road.jam = clampf(road.in_q / 250.0 + road.out_q / 600.0 + (1.0 - A.cap_f) * 0.5, 0.0, 1.5)
	stats.jam_max = maxf(stats.jam_max, road.in_q)
	if road.in_q > 260.0 and not warned.has("jam"):
		warned["jam"] = true
		game.emit_signal("notify", "Bouchon : %d voitures attendent d'entrer aux parkings. Plus d'agents de parking, plus de parkings ou plus de navettes !" % int(road.in_q), 2)
	if road.out_q > 300.0 and not warned.has("jamout"):
		warned["jamout"] = true
		game.emit_signal("notify", "Sortie des parkings saturée : %d voitures attendent. Renforcez les agents de parking." % int(road.out_q), 1)

func _lot_rank(b: Dictionary) -> float:
	var d := INF
	for e in A.entries():
		d = minf(d, absf(e.pos.x - b.pos.x))
	return d + b.pos.z * 0.5

func _free_bay() -> int:
	for i in drop_bays:
		if not bays.has(i):
			return i
	return -1

func _bus_step(t: float) -> void:
	var last := last_h * 60.0
	var nact := maxf(1.0, active_lines(true).size())
	var ag: float = game.staff.get("shuttleAg", 0)
	var cost := 0.0
	for k in Catalog.LINEK:
		var L: Dictionary = lines[k]
		var S: Dictionary = ln[k]
		if not L.on:
			S.wait = 0.0
			continue
		var B: Dictionary = Catalog.BUS[L.bus]
		var cap: float = B.cap
		var capF := 1.5 if cap > 120 else (0.5 if cap < 30 else (0.6 if cap < 70 else 1.0))
		var trip: float = Catalog.LINES[k].trip * (1.35 if road.jam > 0.7 else 1.0)
		if not picks.has(k):
			picks[k] = []
		# renfort de fin de soirée : deux bus de plus
		if t >= CLOSE - 120.0 and not S.boosted and S.buses.size() > 0:
			S.boosted = true
			for i in 2:
				_add_bus(k, t + i * 3.0)
		if S.qO > 0.5:
			if S.qOT < 0.0:
				S.qOT = t
		else:
			S.qOT = -1.0
		for bus in S.buses:
			match bus.st:
				"origin":
					if t < bus.tNext or t > last - trip:
						continue
					var seats := 0.0
					for b2 in S.buses:
						if b2.st in ["toSite", "queue", "drop", "toPick", "board"]:
							seats += cap - (b2.back if b2.st == "board" else 0.0)
					var go_out: bool = S.qO >= cap * 0.7 or (S.qO > 3.0 and S.qOT >= 0.0 and t - S.qOT >= maxf(6.0, headway(k) * 1.5))
					var go_back: bool = S.qS - seats > cap * 0.5 or (t >= CLOSE - 60.0 and (game.present > 300.0 or S.qS - seats > 0.0))
					if not go_out and not go_back:
						bus.tNext = t + 0.5
						continue
					var hwk: float = minf(headway(k), 2.5)
					if t < S.last_orig + hwk and t >= S.last_orig:
						continue
					S.last_orig = t
					var take: float = minf(cap, S.qO)
					S.qO -= take
					bus.load = take
					bus.st = "toSite"; bus.tArr = t + trip
				"toSite", "queue":
					if bus.st == "toSite" and t < bus.tArr:
						continue
					var bay := _free_bay()
					if bay >= 0:
						bays[bay] = bus.id
						bus.bay = bay; bus.st = "drop"; bus.unl = bus.load; bus.load = 0.0
						bus.tStop = t + 0.8
					elif bus.st != "queue":
						bus.st = "queue"
					else:
						road.jam = minf(1.5, road.jam + 0.004)
						if not warned.has("busq"):
							warned["busq"] = true
							game.emit_signal("notify", "Les navettes font la queue sur la route : tous les quais de dépose sont pris. Ajoutez un quai.", 1)
				"drop":
					if t < bus.tStop:
						continue
					var rate: float = (70.0 if ag >= 2.0 * nact else (58.0 if ag >= nact else 45.0)) * capF
					var n: float = minf(bus.unl, rate)
					if n > 0.0:
						var h := hub(); var G := hub_geo(h)
						_walk(n, 1.5, G.walkX, "hub", Vector3(G.walkX + rng.randf_range(-3, 3), 0, G.zPlat0 + 1.0))
						bus.unl -= n
						S.carried += n
						stats.carried += n
					if bus.unl <= 0.5 and t - bus.tStop >= B.dwell * 0.5:
						bays.erase(bus.bay)
						bus.bay = -1
						var pk: Array = picks[k]
						if (S.qS > 15.0 or t >= CLOSE - 45.0) and pk.size() < 1:
							pk.append(bus.id)
							bus.slot = 0
							bus.st = "toPick"; bus.tNext = t + 0.6
						else:
							bus.st = "toOrigin"; bus.tArr = t + trip
				"toPick":
					if t >= bus.tNext:
						bus.st = "board"; bus.tStop = t; bus.back = 0.0
				"board":
					var agL: float = ag / (2.0 * nact)
					var brate: float = (45.0 if agL >= 1.0 else 28.0) * (1.4 if cap > 120 else (0.6 if cap < 70 else 1.0))
					var m: float = maxf(0.0, minf(S.qS, minf(brate, cap - bus.back)))
					S.qS -= m; bus.back += m
					if agL < 1.0 and S.qS > 250.0 and rng.randf() < 1.0 - exp(-0.02 * S.qS / 250.0) and not warned.has("crush%d" % int(t / 20.0)):
						warned["crush%d" % int(t / 20.0)] = true
						game.malus += 4.0
						game.stats.incidents.append("%s Bousculade au quai de la ligne %s" % [game.clock_text(), Catalog.LINES[k].n])
						game.emit_signal("notify", "Bousculade au quai de la ligne %s : le sas n'est pas tenu (agents navettes), une personne au sol." % Catalog.LINES[k].n, 2)
					if bus.back >= cap - 0.5 or (S.qS < 1.0 and t - bus.tStop >= 1.5) or t - bus.tStop > 14.0:
						picks[k].erase(bus.id)
						bus.st = "toOrigin"; bus.tArr = t + trip
				"toOrigin":
					if t >= bus.tArr:
						bus.st = "origin"; bus.back = 0.0; bus.tNext = t + 2.0
			if bus.st != "origin" or t < last:
				cost += B.costH / 60.0
		var capH: float = S.buses.size() * cap / cycle(k) if S.buses.size() > 0 else 0.0
		S.wait = S.qO / capH if capH > 0.0 else (99.0 if S.qO > 0.0 else 0.0)
		S.waitS = S.qS / capH if capH > 0.0 else 0.0
		# trop d'attente à la gare de départ : une partie abandonne (taxi, voiture d'un ami)
		if S.wait > 40.0 and S.qO > 50.0:
			var give: float = S.qO * 0.01
			S.qO -= give
			_walk(give * 0.5, 20.0, -A.DV + 8.0, "edge-1", Vector3(-A.DV + 8.0, 0, ROAD_Z + 9.0))
		if S.qS > cap * 4.0 and not S.sat_logged:
			S.sat_logged = true
			game.emit_signal("notify", "Radio : « Gare routière saturée, %d personnes sur le quai de la ligne %s. Il faut plus de bus. »" % [int(S.qS), Catalog.LINES[k].n], 1)
		if S.qS < cap:
			S.sat_logged = false
		# dernier départ passé : ceux qui restent sont bloqués
		if t >= last and S.qS > 0.5 and not S.buses.any(func(b): return b.st == "board"):
			var st: float = S.qS
			S.qS = 0.0
			stats.stranded += st
			if st > 50.0:
				game.malus += minf(6.0, st / 150.0)
				game.emit_signal("notify", "%d personnes sans navette pour rentrer (ligne %s) : taxis hors de prix, colère sur les réseaux." % [int(st), Catalog.LINES[k].n], 2)
	game.money -= cost
	stats.transport += cost

func end_day() -> void:
	for k in Catalog.LINEK:
		stats.stranded += ln[k].qS
		ln[k].qS = 0.0

## Pénalité de satisfaction liée aux transports (bouchons, attentes aux navettes).
func sat_penalty() -> float:
	var p: float = clampf(road.jam - 0.3, 0.0, 1.2) * 8.0
	var w := 0.0; var n := 0
	for k in active_lines(true):
		w += maxf(ln[k].wait, ln[k].waitS); n += 1
	if n > 0:
		p += clampf(w / n - 15.0, 0.0, 40.0) * 0.2
	return p

func line_people_waiting() -> float:
	var s := 0.0
	for k in Catalog.LINEK:
		s += ln[k].qS
	return s

# ================================================================ piétons visibles : origines et destinations
func pick_origin() -> Vector3:
	return _pick(origins)

func pick_dest() -> Vector3:
	return _pick(dests)

func _pick(d: Dictionary) -> Vector3:
	var tot := 0.0
	for k in d:
		tot += d[k][1]
	if tot <= 0.0:
		return Vector3(INF, 0, 0)
	var r := rng.randf() * tot
	for k in d:
		r -= d[k][1]
		if r <= 0.0:
			var p: Vector3 = d[k][0]
			return p + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-1, 1))
	return Vector3(INF, 0, 0)

# ================================================================ visuels fixes
func _gravel() -> Material:
	var m: ORMMaterial3D = world.pbr("gravel_floor", Color(0.82, 0.78, 0.72), 1.0)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	return m

func _build_tracks() -> void:
	var k := MeshKit.new()
	for vx in ACC_X:
		var hw := 3.6
		k.quad(Vector3(vx - hw, 0.028, LOTS_Z0), Vector3(vx + hw, 0.028, LOTS_Z0), Vector3(vx + hw, 0.028, BACK_Z + hw), Vector3(vx - hw, 0.028, BACK_Z + hw), Vector3.UP)
	k.quad(Vector3(-151.6, 0.027, BACK_Z - 3.6), Vector3(151.6, 0.027, BACK_Z - 3.6), Vector3(151.6, 0.027, BACK_Z + 3.6), Vector3(-151.6, 0.027, BACK_Z + 3.6), Vector3.UP)
	var n := k.node(_gravel(), false)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	static_node.add_child(n)
	# panneaux d'entrée des bretelles
	for vx in ACC_X:
		var pole := MeshKit.new()
		var sx: float = vx + (5.0 if vx > 0 else -5.0)
		pole.tube(Vector3(sx, 0, LOTS_Z0 + 2.0), Vector3(sx, 2.6, LOTS_Z0 + 2.0), 0.05, 6)
		static_node.add_child(pole.node(world.col(Color(0.6, 0.62, 0.65), 0.4, 0.8)))
		var pan := MeshKit.new()
		pan.boxp(Vector3(sx, 2.9, LOTS_Z0 + 2.0), Vector3(1.3, 1.3, 0.06))
		static_node.add_child(pan.node(world.col(Color(0.1, 0.3, 0.75), 0.5)))
		world.label("P", Vector3(sx, 2.9, LOTS_Z0 + 1.95), 1.0, Color.WHITE, static_node, PI)

## Construit les visuels d'une gare routière ou d'un parking dans `n` (bâtiment posé ou fantôme de placement).
func build_out(id: String, n: Node3D) -> void:
	var prev: Node3D = world.root
	world.root = n
	if id == "busHub":
		_build_hub(n)
	else:
		_build_lot(id, n)
	world.root = prev

func _build_hub(n: Node3D) -> void:
	var asphalt: ORMMaterial3D = world.pbr("asphalt_02", Color(0.9, 0.9, 0.9), 1.0)
	asphalt.uv1_triplanar = true
	asphalt.uv1_scale = Vector3(0.2, 0.2, 0.2)
	var ka := MeshKit.new()
	ka.quad(Vector3(-45, 0.032, -9), Vector3(45, 0.032, -9), Vector3(45, 0.032, 9), Vector3(-45, 0.032, 9), Vector3.UP)
	# bretelles vers la route
	ka.quad(Vector3(-46, 0.031, -14.5), Vector3(-38, 0.031, -14.5), Vector3(-38, 0.031, -8), Vector3(-46, 0.031, -8), Vector3.UP)
	ka.quad(Vector3(38, 0.031, -14.5), Vector3(46, 0.031, -14.5), Vector3(46, 0.031, -8), Vector3(38, 0.031, -8), Vector3.UP)
	var an := ka.node(asphalt, false)
	an.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(an)
	# quai piéton surélevé (côté route) et bordures
	var pav: ORMMaterial3D = world.pbr("rectangular_paving", Color(0.85, 0.85, 0.85), 1.0)
	pav.uv1_triplanar = true
	pav.uv1_scale = Vector3(0.35, 0.35, 0.35)
	var kp := MeshKit.new()
	kp.boxp(Vector3(0, 0.09, -4.2), Vector3(84, 0.18, 7.6))
	n.add_child(kp.node(pav))
	var kc := MeshKit.new()
	kc.boxp(Vector3(0, 0.1, -0.35), Vector3(84.2, 0.2, 0.25))
	kc.boxp(Vector3(0, 0.1, -8.05), Vector3(84.2, 0.2, 0.25))
	n.add_child(kc.node(world.col(Color(0.7, 0.7, 0.68), 0.8)))
	# marquages au sol : quais de dépose (blanc), reprise par ligne (couleur), flèches de sens unique
	var km := MeshKit.new()
	for i in drop_bays:
		var bx: float = -45.0 + 8.0 + (i + 0.5) * 34.0 / drop_bays
		km.boxp(Vector3(bx, 0.045, 1.8), Vector3(14.0, 0.01, 0.15))
		km.boxp(Vector3(bx - 7.0, 0.045, 1.8 + 1.5), Vector3(0.15, 0.01, 3.0))
		km.boxp(Vector3(bx + 7.0, 0.045, 1.8 + 1.5), Vector3(0.15, 0.01, 3.0))
	for x in range(-40, 44, 8):
		km.boxp(Vector3(x, 0.045, 5.6), Vector3(3.0, 0.01, 0.15))
	n.add_child(km.node(world.col(Color(0.92, 0.92, 0.9), 0.8), false))
	for j in Catalog.LINEK.size():
		var k: String = Catalog.LINEK[j]
		var px := -45.0 + 53.0 + j * 14.0
		var kl := MeshKit.new()
		kl.boxp(Vector3(px, 0.045, 1.0), Vector3(12.0, 0.01, 0.2))
		var zz := 0.6
		while zz < 3.4:
			kl.boxp(Vector3(px, 0.046, zz), Vector3(11.5, 0.01, 0.12), Color.WHITE, 0.5)
			zz += 1.0
		n.add_child(kl.node(world.col(Catalog.LINES[k].col, 0.7), false))
		# file d'attente en barrières Vauban (3 allers-retours) et sas
		var kv := MeshKit.new()
		for r in 4:
			var z := -7.6 + r * 1.6
			A._vauban_unit(kv, Vector3(px - 5.5, 0.18, z), Vector3(px + 5.5 - (2.0 if r % 2 == 0 else 0.0), 0.18, z))
		A._vauban_unit(kv, Vector3(px - 1.2, 0.18, -1.2), Vector3(px - 1.2, 0.18, -0.4))
		A._vauban_unit(kv, Vector3(px + 1.2, 0.18, -1.2), Vector3(px + 1.2, 0.18, -0.4))
		n.add_child(kv.node(world.col(Color(0.75, 0.77, 0.8), 0.35, 0.9)))
		_sign(n, Vector3(px, 0, -0.9), Catalog.LINES[k].n.to_upper(), Catalog.LINES[k].col)
	# abris voyageurs
	var ks := MeshKit.new(); var kg := MeshKit.new()
	for sx in [-30.0, -14.0, 8.0, 22.0, 36.0]:
		for e in [-3.6, 3.6]:
			ks.tube(Vector3(sx + e, 0.18, -2.0), Vector3(sx + e, 2.7, -2.0), 0.06, 6)
			ks.tube(Vector3(sx + e, 0.18, -4.0), Vector3(sx + e, 2.6, -4.0), 0.06, 6)
		ks.boxp(Vector3(sx, 2.75, -3.0), Vector3(7.8, 0.12, 2.8))
		kg.boxp(Vector3(sx, 1.4, -4.05), Vector3(7.2, 2.3, 0.04))
		ks.boxp(Vector3(sx, 0.62, -3.6), Vector3(4.0, 0.08, 0.5))
	n.add_child(ks.node(world.col(Color(0.22, 0.24, 0.28), 0.4, 0.7)))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.85, 0.9, 0.25)
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	n.add_child(kg.node(glass, false))
	_sign(n, Vector3(-45.0 + 8.0 + 17.0, 0, -0.9), "DÉPOSE", Color(0.85, 0.85, 0.85))
	# portique d'accueil côté route
	var kt := MeshKit.new()
	for sx in [-4.0, 4.0]:
		kt.tube(Vector3(sx, 0.18, -8.6), Vector3(sx, 4.4, -8.6), 0.1, 8)
	kt.boxp(Vector3(0, 4.6, -8.6), Vector3(9.0, 1.0, 0.2))
	n.add_child(kt.node(world.col(Color(0.12, 0.13, 0.16), 0.5, 0.4)))
	world.label("GARE ROUTIÈRE · NAVETTES", Vector3(0, 4.6, -8.72), 0.5, Color(1, 0.85, 0.3), n, PI)
	# éclairage
	for sx in [-34.0, -6.0, 22.0]:
		var kl2 := MeshKit.new()
		kl2.tube(Vector3(sx, 0.18, -6.5), Vector3(sx, 7.5, -6.5), 0.09, 6)
		kl2.boxp(Vector3(sx, 7.6, -5.8), Vector3(0.5, 0.15, 1.6))
		n.add_child(kl2.node(world.col(Color(0.4, 0.42, 0.45), 0.4, 0.8)))
		var head := MeshKit.new()
		head.boxp(Vector3(sx, 7.5, -5.4), Vector3(0.4, 0.04, 0.9))
		n.add_child(head.node(world.glow(Color(1, 0.9, 0.75), 3.0, 0.0), false))
		world.omni(Vector3(sx, 7.0, -4.0), Color(1, 0.88, 0.7), 7.0, 30.0, n)
	# files de voyageurs visibles (une par ligne)
	if n.has_meta("is_ghost"):
		return
	for j in Catalog.LINEK.size():
		var k2: String = Catalog.LINEK[j]
		var px2 := -45.0 + 53.0 + j * 14.0
		var pts := []
		for r in 5:
			for i in 16:
				var x: float = px2 - 5.0 + i * 0.66 if r % 2 == 0 else px2 + 5.0 - i * 0.66
				pts.append(world.human_transform(Vector3(x + rng.randf_range(-0.12, 0.12), 0.18, -0.8 - r * 1.6 + rng.randf_range(-0.25, 0.25)), PI if r % 2 == 0 else 0.0))
		var qv: MultiMeshInstance3D = world.crowd_group(pts, 0.0)
		qv.reparent(n, false)
		qv.multimesh.visible_instance_count = 0
		queue_vis[k2] = qv

func _sign(n: Node3D, p: Vector3, txt: String, c: Color) -> void:
	var k := MeshKit.new()
	k.tube(p, p + Vector3(0, 3.2, 0), 0.05, 6)
	n.add_child(k.node(world.col(Color(0.5, 0.52, 0.55), 0.4, 0.8)))
	var kp := MeshKit.new()
	kp.boxp(p + Vector3(0, 3.4, 0), Vector3(3.2, 0.7, 0.08))
	n.add_child(kp.node(world.col(c.darkened(0.35), 0.6)))
	world.label(txt, p + Vector3(0, 3.4, -0.06), 0.36, Color.WHITE, n, PI)
	world.label(txt, p + Vector3(0, 3.4, 0.06), 0.36, Color.WHITE, n, 0.0)

func _build_lot(id: String, n: Node3D) -> void:
	var it: Dictionary = Catalog.item(id)
	var hx: float = it.taille.x / 2.0; var hz: float = it.taille.y / 2.0
	var gm: ORMMaterial3D = world.pbr("grass_path_2", Color(0.95, 0.95, 0.9), 1.0)
	gm.uv1_triplanar = true
	gm.uv1_scale = Vector3(0.12, 0.12, 0.12)
	var kg := MeshKit.new()
	kg.quad(Vector3(-hx, 0.022, -hz), Vector3(hx, 0.022, -hz), Vector3(hx, 0.022, hz), Vector3(-hx, 0.022, hz), Vector3.UP)
	var gn := kg.node(gm, false)
	gn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(gn)
	# allées de circulation en gravier
	var kd := MeshKit.new()
	for az in _aisles(id):
		kd.quad(Vector3(-hx, 0.026, az - 3.0), Vector3(hx, 0.026, az - 3.0), Vector3(hx, 0.026, az + 3.0), Vector3(-hx, 0.026, az + 3.0), Vector3.UP)
	var dn := kd.node(_gravel(), false)
	dn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(dn)
	# piquets et rubalise, ouverte côté route et côté bretelle
	var kpost := MeshKit.new(); var ktape := MeshKit.new()
	var ring := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz), Vector3(-hx, 0, -hz)]
	for i in 4:
		var a: Vector3 = ring[i]; var b: Vector3 = ring[i + 1]
		var L := a.distance_to(b)
		var steps := int(L / 4.0)
		for s in steps + 1:
			var p := a.lerp(b, float(s) / steps)
			var gap := false
			if i == 0 and absf(p.x) < 4.0:
				gap = true
			if (i == 1 or i == 3) and absf(p.z - (_aisles(id)[0] if _aisles(id).size() > 0 else 0.0)) < 3.5:
				gap = true
			if gap:
				continue
			kpost.tube(p, p + Vector3(0, 1.0, 0), 0.025, 4)
			if s < steps:
				var q := a.lerp(b, float(s + 1) / steps)
				var q_gap := (i == 0 and absf(q.x) < 4.0) or ((i == 1 or i == 3) and absf(q.z - (_aisles(id)[0] if _aisles(id).size() > 0 else 0.0)) < 3.5)
				if not q_gap:
					ktape.tube(p + Vector3(0, 0.9, 0), q + Vector3(0, 0.9, 0), 0.012, 3)
	n.add_child(kpost.node(world.col(Color(0.9, 0.9, 0.88), 0.6)))
	n.add_child(ktape.node(world.col(Color(0.9, 0.12, 0.08), 0.6)))
	# panneau
	var pm: bool = it.ptype == "pmr"
	_sign(n, Vector3(6.0, 0, -hz + 0.5), "PARKING PMR" if pm else "PARKING", Color(0.1, 0.3, 0.75))
	# mât d'éclairage mobile
	var kl := MeshKit.new()
	kl.boxp(Vector3(-hx + 3.0, 0.5, -hz + 3.0), Vector3(1.6, 1.0, 2.6))
	kl.tube(Vector3(-hx + 3.0, 1.0, -hz + 3.0), Vector3(-hx + 3.0, 8.0, -hz + 3.0), 0.08, 6)
	kl.boxp(Vector3(-hx + 3.0, 8.1, -hz + 3.0), Vector3(2.0, 0.5, 0.3))
	n.add_child(kl.node(world.col(Color(0.85, 0.7, 0.1), 0.5, 0.3)))
	var lh := MeshKit.new()
	lh.boxp(Vector3(-hx + 3.0, 8.1, -hz + 3.17), Vector3(1.8, 0.4, 0.04))
	n.add_child(lh.node(world.glow(Color(1, 0.95, 0.85), 3.0, 0.0), false))
	world.omni(Vector3(-hx + 10.0, 7.5, -hz + 10.0), Color(1, 0.92, 0.8), 6.0, 42.0 if not pm else 24.0, n)
	if n.has_meta("is_ghost"):
		return
	# voitures garées (multimesh, une instance par place visible)
	var slots := _slots(id)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _car_mesh()
	mm.instance_count = slots.size()
	var pal := [Color(0.8, 0.8, 0.82), Color(0.06, 0.06, 0.07), Color(0.55, 0.06, 0.05), Color(0.12, 0.22, 0.45), Color(0.92, 0.92, 0.92), Color(0.36, 0.37, 0.4), Color(0.45, 0.47, 0.5), Color(0.2, 0.3, 0.25)]
	var order := range(slots.size())
	var r2 := RandomNumberGenerator.new(); r2.seed = hash(n.get_instance_id())
	for i in range(order.size() - 1, 0, -1):
		var j := r2.randi() % (i + 1)
		var tmp = order[i]; order[i] = order[j]; order[j] = tmp
	for i in slots.size():
		var s: Array = slots[order[i]]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, s[1] + r2.randf_range(-0.06, 0.06)), s[0] + Vector3(r2.randf_range(-0.15, 0.15), 0, r2.randf_range(-0.2, 0.2))))
		mm.set_instance_color(i, pal[r2.randi() % pal.size()])
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.35
	mat.metallic = 0.4
	mi.material_override = mat
	mi.name = "parked"
	n.add_child(mi)

func _aisles(id: String) -> Array:
	return [-1.5] if id == "parking_pmr" else [-10.0, 6.0]

## Places : rangées de part et d'autre de chaque allée, voitures perpendiculaires (nez vers l'allée).
func _slots(id: String) -> Array:
	var it: Dictionary = Catalog.item(id)
	var hx: float = it.taille.x / 2.0
	var pitch := 3.6 if id == "parking_pmr" else 2.5
	var out := []
	for az in _aisles(id):
		for side in [-1.0, 1.0]:
			var z: float = az + side * 5.6
			var x := -hx + 2.5
			while x <= hx - 2.5:
				# voiture : avant vers -z ; nez vers l'allée
				out.append([Vector3(x, 0, z), 0.0 if side > 0 else PI])
				x += pitch
	return out

var _cm: ArrayMesh
func _car_mesh() -> ArrayMesh:
	if _cm:
		return _cm
	var k := MeshKit.new()
	k.rbox(Vector3(0, 0.62, 0), Vector3(1.8, 0.64, 4.3), 0.2)
	k.rbox(Vector3(0, 1.12, 0.25), Vector3(1.55, 0.55, 2.3), 0.25, Color(0.15, 0.17, 0.2))
	k.boxp(Vector3(0, 0.3, 1.3), Vector3(1.86, 0.55, 0.7), Color(0.04, 0.04, 0.04))
	k.boxp(Vector3(0, 0.3, -1.4), Vector3(1.86, 0.55, 0.7), Color(0.04, 0.04, 0.04))
	_cm = k.mesh()
	return _cm

func _update_parked() -> void:
	for b in lots_list():
		if not b.has("lot") or b.node == null:
			continue
		var mi := b.node.get_node_or_null("parked") as MultiMeshInstance3D
		if mi == null:
			continue
		var mm := mi.multimesh
		mm.visible_instance_count = clampi(int(round(mm.instance_count * b.lot.cars / lot_cap(b))), 0, mm.instance_count)

# ================================================================ voitures et bus en mouvement
func _init_car_pool() -> void:
	for i in 16:
		var prev: Node3D = world.root
		var n := Node3D.new()
		add_child(n)
		world.root = n
		world._car(Vector3.ZERO, 0.0)
		world.root = prev
		n.visible = false
		car_pool.append({"node": n, "on": false, "pts": [], "seg": 0, "u": 0.0, "v": 0.0, "vmax": 8.3, "front": -1.0, "hold": false})

func _start_path(e: Dictionary, pts: Array, vmax: float, hold: bool) -> void:
	e.pts = pts; e.seg = 0; e.u = 0.0; e.vmax = vmax; e.hold = hold; e.on = true
	e.node.visible = true
	e.node.position = pts[0]

func _car_path_in(b: Dictionary) -> Array:
	var vx := _nearest_access(b.pos.x)
	var from_w := vx < 0.0 or (vx > 0.0 and rng.randf() < 0.3)
	var lane := LANE_E if from_w else LANE_W
	var sx := -FAR if from_w else FAR
	var hx: float = Catalog.item(b.id).taille.x / 2.0
	var ex: float = b.pos.x + (hx if vx > b.pos.x else -hx)
	var az: float = b.pos.z + _aisles(b.id)[0]
	return [Vector3(sx, 0, lane), Vector3(vx, 0, lane), Vector3(vx + (1.5 if vx > b.pos.x else -1.5), 0, az), Vector3(ex, 0, az), Vector3(b.pos.x + rng.randf_range(-hx * 0.6, hx * 0.6), 0, az)]

func _car_path_out(b: Dictionary) -> Array:
	var p := _car_path_in(b)
	p.reverse()
	# repartir sur la bonne voie
	var to_e := rng.randf() < 0.5
	var vx: float = p[3].x
	p[3] = Vector3(vx, 0, LANE_E if to_e else LANE_W)
	p[4] = Vector3(FAR if to_e else -FAR, 0, LANE_E if to_e else LANE_W)
	return p

func _nearest_access(x: float) -> float:
	var best: float = ACC_X[0]
	for vx in ACC_X:
		if absf(vx - x) < absf(best - x):
			best = vx
	return best

func _drive(e: Dictionary, dt: float, k: float) -> void:
	var pts: Array = e.pts
	if e.seg >= pts.size() - 1:
		e.on = false
		e.node.visible = e.hold
		return
	var a: Vector3 = pts[e.seg]; var b: Vector3 = pts[e.seg + 1]
	var L := maxf(0.01, a.distance_to(b))
	var pos := a.lerp(b, e.u)
	var rem: float = (1.0 - e.u) * L
	for i in range(e.seg + 1, pts.size() - 1):
		rem += (pts[i] as Vector3).distance_to(pts[i + 1])
	var target: float = e.vmax
	# virages : ralentir avant un changement de direction
	if e.seg + 2 < pts.size():
		var d1 := (b - a).normalized(); var d2 := ((pts[e.seg + 2] as Vector3) - b).normalized()
		if d1.dot(d2) < 0.8:
			target = minf(target, maxf(3.0, sqrt(2.0 * 2.5 * maxf(0.0, (1.0 - e.u) * L - 1.0)) + 3.0))
	if e.hold:
		target = minf(target, sqrt(2.0 * 3.0 * maxf(0.0, rem - 0.3)))
	# sur la départementale : arrêt aux passages piétons occupés
	if absf(pos.z - ROAD_Z) < 4.0 and absf(b.x - a.x) > 1.0:
		var dx := signf(b.x - a.x)
		for id in A.cross_vis:
			var cv: Dictionary = A.cross_vis[id]
			var ahead: float = (cv.x - dx * 6.5 - pos.x) * dx
			if ahead > 0.0 and ahead < 25.0 and (cv.ped or cv.on_road > 0):
				target = minf(target, sqrt(2.0 * 3.5 * maxf(0.0, ahead - 1.0)))
	e.v = move_toward(e.v, target, (2.5 if target > e.v else 6.0) * dt * k)
	var mv: float = e.v * dt * k
	while mv > 0.0 and e.seg < pts.size() - 1:
		a = pts[e.seg]; b = pts[e.seg + 1]
		L = maxf(0.01, a.distance_to(b))
		var left: float = (1.0 - e.u) * L
		if mv < left:
			e.u += mv / L
			mv = 0.0
		else:
			mv -= left
			e.seg += 1
			e.u = 0.0
	if e.seg >= pts.size() - 1:
		e.node.position = pts[pts.size() - 1]
		if not e.hold:
			e.on = false
			e.node.visible = false
		return
	a = pts[e.seg]; b = pts[e.seg + 1]
	var p2 := a.lerp(b, e.u)
	var dir := b - a
	if dir.length() > 0.01:
		var yaw := atan2(dir.x * e.front, dir.z * e.front)
		e.node.rotation.y = lerp_angle(e.node.rotation.y, yaw, minf(1.0, dt * k * 6.0))
	e.node.position = p2

func _process(dt: float) -> void:
	if game == null:
		return
	var open: bool = game.phase == "open"
	var gm_per_s: float = [0.0, 2.0, 6.0, 16.0][game.speed] if open else 0.0
	var k := maxf(1.0, gm_per_s * 0.6) if open else 1.0
	if open and game.speed == 0:
		k = 0.0
	t_vis += dt
	# voitures qui entrent dans les parkings / en sortent (1 visible ≈ 6 voitures)
	var lts := lots_list()
	if open and lts.size() > 0:
		car_spawn += park_flow / 6.0 * gm_per_s * dt
		car_out_spawn += out_flow / 6.0 * gm_per_s * dt
		var guard := 0
		while car_spawn >= 1.0 and guard < 4:
			car_spawn -= 1.0; guard += 1
			var b: Dictionary = lts[rng.randi() % lts.size()]
			for e in car_pool:
				if not e.on:
					e.v = 13.9
					_start_path(e, _car_path_in(b), 13.9, false)
					break
		guard = 0
		while car_out_spawn >= 1.0 and guard < 4:
			car_out_spawn -= 1.0; guard += 1
			var b2: Dictionary = lts[rng.randi() % lts.size()]
			for e in car_pool:
				if not e.on:
					e.v = 0.0
					_start_path(e, _car_path_out(b2), 13.9, false)
					break
		car_spawn = minf(car_spawn, 3.0); car_out_spawn = minf(car_out_spawn, 3.0)
	for e in car_pool:
		if e.on:
			_drive(e, dt, k)
	# bus
	var h := hub()
	if not h.is_empty():
		var G := hub_geo(h)
		var qi := {1: 0, -1: 0}
		for kl in Catalog.LINEK:
			for bus in ln[kl].buses:
				_bus_visual(bus, G, qi, open)
				var v = bus.vis
				if v != null and v.on:
					_drive(v, dt, k)
		# voyageurs en attente sur les quais
		for kl in queue_vis:
			var qv: MultiMeshInstance3D = queue_vis[kl]
			if is_instance_valid(qv):
				qv.multimesh.visible_instance_count = clampi(int(ln[kl].qS / 4.0), 0, qv.multimesh.instance_count)
	if Engine.get_process_frames() % 20 == 0:
		_update_parked()

func _bus_visual(bus: Dictionary, G: Dictionary, qi: Dictionary, open: bool) -> void:
	var t: float = game.minute
	var mode := ""
	match bus.st:
		"toSite":
			if t >= bus.tArr - 1.0:
				mode = "approach"
		"queue":
			mode = "queue"
		"drop":
			mode = "bay"
		"toPick", "board":
			mode = "pick"
		"toOrigin":
			mode = "leave"
	if bus.vis == null:
		if mode == "" or mode == "leave":
			return
		var prev: Node3D = world.root
		var n := Node3D.new()
		bus_node.add_child(n)
		world.root = n
		world._coach(Vector3.ZERO, 0.0, Catalog.LINES[bus.k].col)
		world.root = prev
		var lab := Label3D.new()
		lab.text = Catalog.LINES[bus.k].n
		lab.font_size = 64; lab.pixel_size = 0.01
		lab.position = Vector3(1.3, 2.6, 2.0); lab.rotation.y = PI / 2
		lab.modulate = Color(1, 0.8, 0.2)
		n.add_child(lab)
		bus.vis = {"node": n, "on": false, "pts": [], "seg": 0, "u": 0.0, "v": 12.0, "vmax": 12.0, "front": 1.0, "hold": true, "mode": ""}
		n.visible = false
	var v: Dictionary = bus.vis
	if mode == v.mode:
		return
	var side: int = bus.side
	var lane_in := LANE_E if side < 0 else LANE_W
	var far_in := Vector3(G.xIn - 160.0 if side < 0 else G.xIn + 160.0, 0, lane_in)
	var was_hidden: bool = not v.node.visible
	var cur: Vector3 = v.node.position if v.node.visible else far_in
	var pts := [cur]
	var queue_pt := Vector3(G.xIn - 14.0 if side < 0 else G.xIn + 12.0, 0, lane_in)
	match mode:
		"approach", "queue":
			var i: int = qi[side]
			qi[side] = i + 1
			pts.append(queue_pt + Vector3((-14.0 if side < 0 else 14.0) * i, 0, 0))
			_start_path(v, pts, 12.0, true)
		"bay":
			var bx: float = G.drop[clampi(bus.bay, 0, G.drop.size() - 1)]
			if not v.node.visible:
				pts = [far_in, Vector3(G.xIn, 0, lane_in)]
			elif absf(cur.z - ROAD_Z) < 4.0:
				pts.append(Vector3(G.xIn, 0, cur.z))
			if (pts[pts.size() - 1] as Vector3).z < G.zPass - 1.0:
				pts.append(Vector3(G.xIn, 0, G.zPass))
				pts.append(Vector3(maxf(G.xIn + 2.0, bx - 14.0), 0, G.zPass))
			pts.append(Vector3(bx - 3.0, 0, G.zBay))
			pts.append(Vector3(bx + 3.0, 0, G.zBay))
			_start_path(v, pts, 8.0, true)
		"pick":
			var px: float = G.pick[bus.k]
			if not v.node.visible:
				pts = [far_in, Vector3(G.xIn, 0, lane_in), Vector3(G.xIn, 0, G.zPass), Vector3(px - 16.0, 0, G.zPass)]
			pts.append(Vector3(px - 3.0, 0, G.zBay))
			pts.append(Vector3(px + 3.0, 0, G.zBay))
			_start_path(v, pts, 7.0, true)
		"leave":
			if not v.node.visible:
				v.mode = mode
				return
			var out_lane := LANE_W if side < 0 else LANE_E
			if cur.x < G.xOut - 20.0:
				pts.append(Vector3(cur.x + 8.0, 0, G.zPass))
				pts.append(Vector3(G.xOut - 8.0, 0, G.zPass))
			pts.append(Vector3(G.xOut, 0, G.zBay))
			pts.append(Vector3(G.xOut, 0, out_lane))
			pts.append(Vector3(-FAR if side < 0 else FAR, 0, out_lane))
			_start_path(v, pts, 12.0, false)
	v.mode = mode
	# déjà à quai dans la simulation (avance rapide, jeu en pause) : on le pose directement
	if was_hidden and mode in ["queue", "bay", "pick"] and v.pts.size() > 0:
		var end: Vector3 = v.pts[v.pts.size() - 1]
		var dir_x := 1.0 if mode != "queue" or side < 0 else -1.0
		v.pts = [end - Vector3(dir_x, 0, 0), end]
		v.seg = 0; v.u = 1.0
		v.node.position = end
		v.node.rotation.y = atan2(dir_x, 0.0)
