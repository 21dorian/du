## Régie Festival — vitrine graphique Godot.
## Souris : clic droit = tourner, clic molette = déplacer, molette = zoom. ZQSD/WASD = déplacer.
## T = accélérer le temps, 1/2/3/4 = matin/après-midi/coucher/nuit, C = changer de vue.
extends Node3D

var hour := 17.0
var time_speed := 0.0
var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var cam: Camera3D
var world: Node3D
var yaw := 0.4
var pitch := -0.45
var dist := 150.0
var target := Vector3(5, 0, -10)
var views := {
	"vue": [Vector3(5, 0, -15), 0.45, -0.3, 150.0],
	"scene": [Vector3(0, 7, -58), 0.08, -0.06, 42.0],
	"foule": [Vector3(0, 1, -30), PI + 0.35, -0.32, 26.0],
	"food": [Vector3(-32, 1.5, 34), 0.3, -0.3, 27.0],
	"entree": [Vector3(0, 3, 80), 0.3, -0.22, 45.0],
	"aerien": [Vector3(5, 0, -5), 0.2, -1.2, 230.0],
	"route": [Vector3(-8, 0, 104), 0.55, -0.42, 62.0],
	"plan": [Vector3(4, 0, 30), 0.0, -1.45, 300.0],
	"issue": [Vector3(-96, 0, 30), PI / 2 + 0.55, -0.32, 30.0],
	"evac": [Vector3(25, 0, 82), PI - 0.35, -0.6, 80.0],
	"fosse": [Vector3(-48, 0, -48), PI / 4 + 0.2, -0.42, 48.0],
	"files": [Vector3(0, 0, 98), 0.12, -0.62, 36.0],
	"passage": [Vector3(0, 0, 121), 0.85, -0.32, 30.0],
	"gare": [Vector3(6, 0, 138), PI + 0.5, -0.5, 52.0],
	"parkings": [Vector3(0, 0, 190), 0.35, -0.62, 175.0],
	"quais": [Vector3(22, 0, 133), PI + 0.7, -0.55, 32.0],
}
var view_names := ["vue", "scene", "foule", "food", "entree", "aerien"]
var view_i := 0
var mode := "menu"   # menu, play, visit
var ui: CanvasLayer
var game: Node
var info: Label
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_make_env()
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 3000.0
	add_child(cam)
	_make_ui()
	ui = preload("res://scripts/ui.gd").new()
	add_child(ui)
	ui.start_game.connect(_start_game)
	ui.continue_game.connect(_continue_game)
	ui.showcase.connect(_start_visit)
	ui.to_menu.connect(_go_menu)
	ui.quality.connect(set_quality)
	ui.view_req.connect(_set_view)
	if args.has("hour"):
		hour = float(args["hour"])
	if args.has("play"):
		_start_game("Les Nuits du Parc", 1, 3)
		if args.has("auto"):
			game.planner.auto_all()
			var cnt := {}
			for b in game.buildings:
				cnt[b.id] = cnt.get(b.id, 0) + 1
			print("auto: ", cnt, " argent=", game.money, " prévision=", game.forecast(), " UP=", game.safety.exit_up(), "/", game.safety.need_up())
			print("checklist: ", game.checklist())
			print("staff: ", game.staff)
		else:
			_demo_layout()
		if args.has("open"):
			game.open_doors()
			game.speed = 1
			if args.has("jump"):
				var evac_h := float(args.get("evac", "99"))
				while game.phase == "open" and game.minute < float(args["jump"]) * 60.0:
					game._tick()
					if game.minute >= evac_h * 60.0 and not game.safety.active():
						evac_h = 99.0
						game.safety.start_general("exercice")
					if args.has("evac_end") and game.safety.can_end() and game.safety.E.get("swept", {}).size() >= 6:
						if args["evac_end"] == "cancel":
							game.safety.cancel_day()
						else:
							game.safety.resume()
					if args.has("trace") and int(game.minute) % int(args.get("trace", "60")) == 0:
						_trace()
				game.speed = 0
				game._update_crowd_visuals()
				ui.refresh()
		if args.has("cat"):
			ui._toggle_catalog(args["cat"])
		if args.has("ghost"):
			game.start_placing(args["ghost"])
			await get_tree().process_frame
			game.update_ghost(get_viewport().get_visible_rect().size * Vector2(0.55, 0.5))
		if args.has("sel"):
			game.select(game.buildings[int(args["sel"])])
		if args.has("selat"):
			var xz: PackedStringArray = args["selat"].split(",")
			var best = null; var bd := INF
			for b in game.buildings:
				var d: float = Vector2(b.pos.x, b.pos.z).distance_to(Vector2(float(xz[0]), float(xz[1])))
				if d < bd:
					bd = d; best = b
			game.select(best)
		if args.has("dlg"):
			match args["dlg"]:
				"staff": ui._staff_dialog()
				"access": ui._access_dialog()
				"transport": ui._transport_dialog()
				"safety": ui._safety_dialog()
	elif args.has("visit"):
		_start_visit()
	else:
		_go_menu()
	if args.has("hour"):
		hour = float(args["hour"])
	if args.has("view"):
		_set_view(args["view"])
	_apply_time()
	_update_cam()
	if args.has("shot"):
		_shoot(args["shot"], int(args.get("frames", "40")), float(args.get("wait", "0")))
	if args.has("test"):
		_selftest(float(args["test"]))

func _trace() -> void:
	var st := []
	for b in game.buildings:
		if Catalog.is_stage(b.id):
			st.append("%s %d/%d p%.0f" % [b.id.substr(6), b.aud, b.cap, b.get("press", 0.0)])
	var ev := ""
	if game.safety.active():
		var E: Dictionary = game.safety.E
		var dq := 0.0
		for k in E.get("doors", {}):
			dq += E.doors[k].q
		ev = " EVAC %s in=%d portes=%d dehors=%d rass=%d panique=%.2f blessés=%d manquants=%d" % [E.get("phase", ""), game.present, dq, E.get("out", 0), E.get("assembled", 0), E.get("panic", 0), E.get("injured", 0), E.get("missing", 0)]
	if int(game.minute) % 240 == 0: print("   incidents: ", game.stats.incidents)
	print("%s pres=%d sat=%d waits b%.0f m%.0f t%.0f e%.0f sec=%.2f malus=%.1f abandons=%d bag=%d mal=%d | %s%s" % [game.clock_text(), game.present, game.sat,
		game.waits.boire, game.waits.manger, game.waits.toilettes, game.waits.eau, game.sec_ratio, game.malus, game.stats.abandons, game.stats.bagarres, game.stats.malaises, ", ".join(st), ev])

func _selftest(secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		if game:
			print("t=%d %s phase=%s present=%d/%d queue=%d sat=%d money=%d waits=%s over=%.2f" % [t, game.clock_text(), game.phase, game.present, game.expected, game.entry_queue, game.sat, game.money, str(game.waits), game.overflow_ratio])
			if game.access and int(t) % 5 == 0:
				for b in game.access.entries():
					print("   entrée %s lanes=%d Q=%d boxQ=%d wait=%.1f rate=%.0f/min" % [b.id, game.access.kinds(b).size(), b.ent.Q, b.ent.boxQ, game.access.entry_wait(b), b.ent.rate])
				for id in game.access.cross:
					print("   passage %s %s" % [id, str(game.access.cross[id])])
				var T: Node = game.transport
				print("   route: in_q=%.0f out_q=%.0f jam=%.2f dehors=%.0f  modal=%s" % [T.road.in_q, T.road.out_q, T.road.jam, T.road.outside, str(T.modal())])
				for lb in T.lots_list():
					print("   %s (%d,%d) %.0f/%d sortie=%.0f" % [lb.id, lb.pos.x, lb.pos.z, lb.lot.cars, T.lot_cap(lb), lb.lot.out])
				for k in T.ln:
					var S: Dictionary = T.ln[k]
					var sts := {}
					for bb in S.buses:
						sts[bb.st] = sts.get(bb.st, 0) + 1
					print("   ligne %s qO=%.0f qS=%.0f transportés=%.0f attente=%.1f/%.1f bus=%s" % [k, S.qO, S.qS, S.carried, S.wait, S.waitS, str(sts)])
				print("   stats transport ", T.stats)
	get_tree().quit()

# ---------------------------------------------------------------- modes
func _clear_world() -> void:
	if game:
		game.queue_free()
		game = null
	if world:
		world.queue_free()
		world = null

func _go_menu() -> void:
	_clear_world()
	mode = "menu"
	world = preload("res://scripts/world.gd").new()
	add_child(world)
	world.build()
	hour = 22.6
	time_speed = 0.0
	target = Vector3(0, 4, -30); yaw = 0.5; pitch = -0.12; dist = 55.0
	info.visible = false
	ui.show_menu(load("res://scripts/game.gd").has_save())

func _start_visit() -> void:
	_clear_world()
	mode = "visit"
	world = preload("res://scripts/world.gd").new()
	add_child(world)
	world.build()
	hour = 17.0
	_set_view("vue")
	info.visible = true
	ui.menu_root.visible = false
	ui.hud_root.visible = false
	ui.close_modals()

func _new_play_world() -> void:
	_clear_world()
	mode = "play"
	world = preload("res://scripts/world.gd").new()
	add_child(world)
	world.build_base()
	game = preload("res://scripts/game.gd").new()
	game.world = world
	game.cam = cam
	add_child(game)
	info.visible = false
	target = Vector3(0, 0, 10); yaw = 0.0; pitch = -0.75; dist = 140.0

func _start_game(name: String, diff: int, days: int) -> void:
	_new_play_world()
	game.new_game(name, diff, days)
	ui.show_hud(game)
	if ui.auto_new and not args.has("play"):
		game.planner.auto_all()

func _continue_game() -> void:
	_new_play_world()
	ui.show_hud(game)
	if not game.load_game():
		ui.add_notif("Sauvegarde illisible : nouvelle partie.", 1)
		game.new_game("Mon Festival", 1, 3)

## Implantation de démonstration (captures automatiques).
func _demo_layout() -> void:
	var L := [["scene_grande", Vector3(0, 0, -52), 0.0], ["scene_moyenne", Vector3(78, 0, -8), -PI / 2], ["scene_dj", Vector3(-62, 0, -62), PI / 4],
		["bar", Vector3(-50, 0, -36), PI / 2], ["bar", Vector3(-50, 0, -24), PI / 2], ["bar", Vector3(-50, 0, -12), PI / 2],
		["bar", Vector3(44, 0, -44), -PI / 2], ["bar", Vector3(44, 0, -32), -PI / 2], ["bar", Vector3(20, 0, 22), PI],
		["truck_burgers", Vector3(-45, 0, 25), 0.0], ["truck_tacos", Vector3(-36, 0, 25), 0.0], ["truck_pizza", Vector3(-27, 0, 25), 0.0],
		["truck_crepes", Vector3(-54, 0, 25), 0.0], ["truck_frites", Vector3(-45, 0, 46), PI], ["truck_veggie", Vector3(-36, 0, 46), PI],
		["truck_burgers", Vector3(-27, 0, 46), PI], ["truck_frites", Vector3(-54, 0, 46), PI], ["truck_tacos", Vector3(-63, 0, 46), PI],
		["truck_pizza", Vector3(-63, 0, 25), 0.0], ["tables", Vector3(-36, 0, 35.5), 0.0], ["tables", Vector3(-50, 0, 35.5), 0.0],
		["toilettes", Vector3(40, 0, 40), 0.0], ["toilettes", Vector3(40, 0, 32), 0.0], ["toilettes", Vector3(-82, 0, 0), PI / 2],
		["toilettes", Vector3(-82, 0, -25), PI / 2], ["toilettes", Vector3(65, 0, 20), 0.0], ["toilettes", Vector3(-20, 0, 45), 0.0],
		["eau", Vector3(20, 0, 30), 0.0], ["eau", Vector3(-15, 0, 0), PI / 2], ["eau", Vector3(55, 0, -25), 0.0],
		["secours", Vector3(30, 0, 55), PI], ["secours", Vector3(-70, 0, 15), PI / 2], ["securite", Vector3(-30, 0, 58), PI], ["securite", Vector3(60, 0, 55), PI],
		["groupe", Vector3(-20, 0, -82), 0.0], ["groupe", Vector3(-12, 0, -82), 0.0], ["groupe", Vector3(95, 0, -40), PI / 2],
		["lampadaire", Vector3(5, 0, 40), 0.0], ["lampadaire", Vector3(-5, 0, 20), 0.0], ["lampadaire", Vector3(5, 0, 0), 0.0],
		["lampadaire", Vector3(-25, 0, 15), 0.0], ["lampadaire", Vector3(25, 0, 10), 0.0], ["lampadaire", Vector3(-40, 0, 0), 0.0],
		["lampadaire", Vector3(50, 0, 0), 0.0], ["lampadaire", Vector3(-10, 0, 55), 0.0], ["lampadaire", Vector3(10, 0, 60), 0.0],
		["lampadaire", Vector3(-60, 0, 30), 0.0], ["lampadaire", Vector3(30, 0, 45), 0.0], ["lampadaire", Vector3(-20, 0, 30), 0.0],
		["chill", Vector3(15, 0, 50), PI],
		["exitL", Vector3(-98, 0, -40), -PI / 2], ["exitL", Vector3(-98, 0, 30), -PI / 2], ["exitL", Vector3(108, 0, 40), PI / 2],
		["exitL", Vector3(108, 0, -60), PI / 2], ["exit", Vector3(40, 0, 76), 0.0], ["exit", Vector3(-40, 0, -92), PI],
		["assembly", Vector3(-120, 0, 100), 0.0], ["assembly", Vector3(50, 0, 100), 0.0], ["assembly", Vector3(90, 0, 100), 0.0],
		["entryS", Vector3(-70, 0, 76), 0.0],
		["parking", Vector3(0, 0, 194), 0.0], ["parking", Vector3(0, 0, 238), 0.0], ["parking", Vector3(103, 0, 238), 0.0], ["parking", Vector3(-103, 0, 238), 0.0]]
	for e in L:
		var why: String = game.can_place(e[0], e[1], e[2])
		if why != "":
			print("demo: ", e[0], " ", e[1], " -> ", why)
		var nb: Dictionary = game._new_building(e[0], e[1], e[2])
		if Catalog.is_entry(e[0]):
			game.access.build_entry(nb)
	game.access.rebuild_static()
	game._rebuild_crowds()
	game.emit_signal("changed")

func set_quality(q: int) -> void:
	env.ssil_enabled = q >= 2
	env.ssao_enabled = q >= 1
	env.volumetric_fog_enabled = q >= 1
	env.glow_enabled = true
	sun.shadow_enabled = q >= 1
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][q], true)
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]

func _shoot(path: String, frames: int, wait := 0.0) -> void:
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("capture: ", path)
	get_tree().quit()

var plan_view := false
func _set_view(n: String) -> void:
	if not views.has(n):
		return
	if n == "plan" and plan_view and cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		n = "vue"
	plan_view = n == "plan"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL if plan_view else Camera3D.PROJECTION_PERSPECTIVE
	var v: Array = views[n]
	target = v[0]; yaw = v[1]; pitch = v[2]; dist = v[3]

func _make_env() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("pano", load("res://assets/sky/kloofendal_48d_partly_cloudy_puresky.hdr"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 250.0
	env.fog_depth_end = 1700.0
	env.fog_depth_curve = 1.6
	env.fog_density = 0.7
	env.fog_aerial_perspective = 0.25
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_length = 140.0
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_ambient_inject = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 260.0
	sun.directional_shadow_blend_splits = true
	sun.light_angular_distance = 0.4
	sun.shadow_bias = 0.04
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	moon.basis = Basis.looking_at(-Vector3(-0.5, 0.45, 0.6).normalized(), Vector3.UP)
	add_child(moon)

func _apply_time() -> void:
	var f := (hour - 6.0) / 15.5
	var elev := deg_to_rad(60.0 * sin(f * PI))
	var az := deg_to_rad(lerpf(70.0, 290.0, f))
	var d := Vector3(sin(az) * cos(elev), sin(elev), -cos(az) * cos(elev))
	sun.basis = Basis.looking_at(-d, Vector3.UP if absf(d.y) < 0.99 else Vector3.FORWARD)
	var se := sin(elev)
	var day := smoothstep(-0.1, 0.12, se)
	var dusk := clampf(1.0 - absf(rad_to_deg(elev) - 4.0) / 14.0, 0.0, 1.0)
	sun.light_energy = 2.0 * smoothstep(-0.02, 0.15, se)
	sun.light_color = Color(1.0, 0.95, 0.88).lerp(Color(1.0, 0.55, 0.28), dusk)
	sun.visible = se > -0.05
	moon.light_energy = 0.16 * (1.0 - day)
	sky_mat.set_shader_parameter("day", day)
	sky_mat.set_shader_parameter("dusk", dusk)
	sky_mat.set_shader_parameter("exposure", lerpf(0.3, 1.0, day))
	env.ambient_light_energy = lerpf(0.35, 1.0, day)
	env.tonemap_exposure = lerpf(1.5, 0.85, day)
	env.volumetric_fog_density = lerpf(0.02, 0.0025, day)
	env.volumetric_fog_albedo = Color(0.8, 0.8, 0.85)
	env.fog_light_color = Color(0.6, 0.68, 0.8).lerp(Color(0.04, 0.04, 0.07), 1.0 - day)
	world.set_night(1.0 - day)

func _make_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	info = Label.new()
	info.position = Vector2(16, 12)
	info.add_theme_color_override("font_color", Color.WHITE)
	info.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	info.add_theme_font_size_override("font_size", 16)
	cl.add_child(info)

func _update_cam() -> void:
	pitch = clampf(pitch, -1.45, 0.05)
	dist = clampf(dist, 4.0, 400.0)
	var off := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, dist)
	var p := target + off
	p.y = maxf(p.y, 1.6)
	cam.look_at_from_position(p, target, Vector3.UP)
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		cam.size = dist * 0.9

func _unhandled_input(e: InputEvent) -> void:
	if mode == "play" and game:
		if e is InputEventMouseMotion and game.placing != "":
			game.update_ghost(e.position)
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if game.placing != "":
				game.update_ghost(e.position)
				game.confirm_place()
			else:
				game.pick(e.position)
		if e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_R and game.placing != "":
				game.rotate_ghost(-PI / 12 if e.shift_pressed else PI / 12)
				game.update_ghost(get_viewport().get_mouse_position())
				return
			if e.keycode == KEY_ESCAPE:
				if game.placing != "":
					game.cancel_placing()
				elif game.selected != null:
					game.select(null)
				else:
					ui.pause_menu()
				return
			if e.keycode == KEY_SPACE and game.phase == "open":
				game.speed = 0 if game.speed > 0 else 1
				ui.refresh()
				return
	elif mode == "visit" and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_go_menu()
		return
	if mode == "menu":
		return
	if e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			yaw -= e.relative.x * 0.005
			pitch -= e.relative.y * 0.004
		elif e.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var r := Basis(Vector3.UP, yaw)
			target += r * Vector3(-e.relative.x, 0, -e.relative.y) * dist * 0.0015
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist *= 0.9
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist *= 1.1
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_T: if mode == "visit": time_speed = 0.0 if time_speed > 0.0 else 0.25
			KEY_1: if mode == "visit": hour = 10.0
			KEY_2: if mode == "visit": hour = 16.0
			KEY_3: if mode == "visit": hour = 21.0
			KEY_4: if mode == "visit": hour = 23.5
			KEY_C:
				if mode == "visit":
					view_i = (view_i + 1) % view_names.size()
					_set_view(view_names[view_i])
			KEY_F1: info.visible = not info.visible

func _process(dt: float) -> void:
	if world == null:
		return
	if mode == "menu":
		yaw += dt * 0.03
		_apply_time()
		_update_cam()
		return
	if mode == "play" and game:
		hour = 13.0 if game.phase == "prep" else fmod(game.minute / 60.0, 24.0)
		if game.phase == "report":
			hour = 2.0
	var mv := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): mv.z -= 1
	if Input.is_physical_key_pressed(KEY_S): mv.z += 1
	if Input.is_physical_key_pressed(KEY_A): mv.x -= 1
	if Input.is_physical_key_pressed(KEY_D): mv.x += 1
	if Input.is_physical_key_pressed(KEY_Q): yaw += dt * 1.2
	if Input.is_physical_key_pressed(KEY_E): yaw -= dt * 1.2
	target += Basis(Vector3.UP, yaw) * mv * dt * maxf(10.0, dist * 0.6)
	if time_speed > 0.0 and mode == "visit":
		hour = fmod(hour + dt * time_speed, 24.0)
	_apply_time()
	_update_cam()
	info.text = "Échap : menu · RÉGIE FESTIVAL — vitrine   %02d:%02d   (T temps · 1-4 heure · C vue · clic droit tourner · molette zoom · ZQSD déplacer)" % [int(hour), int(fmod(hour, 1.0) * 60.0)]
