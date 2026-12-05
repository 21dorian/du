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
var ui: Label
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
}
var view_names := ["vue", "scene", "foule", "food", "entree", "aerien"]
var view_i := 0

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_make_env()
	world = preload("res://scripts/world.gd").new()
	add_child(world)
	world.build()
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 3000.0
	add_child(cam)
	_make_ui()
	if args.has("hour"):
		hour = float(args["hour"])
	if args.has("view"):
		_set_view(args["view"])
	_apply_time()
	_update_cam()
	if args.has("shot"):
		_shoot(args["shot"], int(args.get("frames", "40")))

func _shoot(path: String, frames: int) -> void:
	ui.visible = false
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("capture: ", path)
	get_tree().quit()

func _set_view(n: String) -> void:
	if not views.has(n):
		return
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
	ui = Label.new()
	ui.position = Vector2(16, 12)
	ui.add_theme_color_override("font_color", Color.WHITE)
	ui.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	ui.add_theme_font_size_override("font_size", 16)
	cl.add_child(ui)

func _update_cam() -> void:
	pitch = clampf(pitch, -1.45, 0.05)
	dist = clampf(dist, 4.0, 400.0)
	var off := Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3(0, 0, dist)
	var p := target + off
	p.y = maxf(p.y, 1.6)
	cam.look_at_from_position(p, target, Vector3.UP)

func _unhandled_input(e: InputEvent) -> void:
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
			KEY_T: time_speed = 0.0 if time_speed > 0.0 else 0.25
			KEY_1: hour = 10.0
			KEY_2: hour = 16.0
			KEY_3: hour = 21.0
			KEY_4: hour = 23.5
			KEY_C:
				view_i = (view_i + 1) % view_names.size()
				_set_view(view_names[view_i])
			KEY_F1: ui.visible = not ui.visible

func _process(dt: float) -> void:
	var mv := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): mv.z -= 1
	if Input.is_physical_key_pressed(KEY_S): mv.z += 1
	if Input.is_physical_key_pressed(KEY_A): mv.x -= 1
	if Input.is_physical_key_pressed(KEY_D): mv.x += 1
	if Input.is_physical_key_pressed(KEY_Q): yaw += dt * 1.2
	if Input.is_physical_key_pressed(KEY_E): yaw -= dt * 1.2
	target += Basis(Vector3.UP, yaw) * mv * dt * maxf(10.0, dist * 0.6)
	if time_speed > 0.0:
		hour = fmod(hour + dt * time_speed, 24.0)
	_apply_time()
	_update_cam()
	ui.text = "RÉGIE FESTIVAL — vitrine   %02d:%02d   (T temps · 1-4 heure · C vue · clic droit tourner · molette zoom · ZQSD déplacer)" % [int(hour), int(fmod(hour, 1.0) * 60.0)]
