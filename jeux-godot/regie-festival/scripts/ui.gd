## Interface : menu principal, nouvelle partie, options, HUD de jeu, construction, billetterie, bilans.
extends CanvasLayer

signal view_req(name: String)
var auto_new := true
signal start_game(name: String, diff: int, days: int)
signal continue_game
signal showcase
signal to_menu
signal quality(level: int)

const ACC := Color(1.0, 0.72, 0.25)
const BG := Color(0.06, 0.07, 0.1, 0.92)
var game: Node = null
var th := Theme.new()
var menu_root: Control
var hud_root: Control
var modal_layer: Control
# HUD
var lbl := {}
var speed_btns := []
var cat_box: HBoxContainer
var catalog_panel: PanelContainer
var catalog_list: HBoxContainer
var info_panel: PanelContainer
var info_box: VBoxContainer
var notif_box: VBoxContainer
var phase_btn: Button
var hint: Label
var cur_cat := ""
var quality_level := 2

func _ready() -> void:
	layer = 10
	_make_theme()
	var base := Control.new()
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.theme = th
	add_child(base)
	menu_root = Control.new(); menu_root.set_anchors_preset(Control.PRESET_FULL_RECT); menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root = Control.new(); hud_root.set_anchors_preset(Control.PRESET_FULL_RECT); hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_layer = Control.new(); modal_layer.set_anchors_preset(Control.PRESET_FULL_RECT); modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.add_child(menu_root); base.add_child(hud_root); base.add_child(modal_layer)
	hud_root.visible = false

# ---------------------------------------------------------------- thème
func _sb(c: Color, radius := 8, border := Color(1, 1, 1, 0.08), bw := 1, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = pad; s.content_margin_right = pad
	s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	return s

func _make_theme() -> void:
	th.default_font_size = 15
	th.set_stylebox("panel", "PanelContainer", _sb(BG, 10))
	th.set_stylebox("normal", "Button", _sb(Color(0.13, 0.15, 0.2), 7))
	th.set_stylebox("hover", "Button", _sb(Color(0.2, 0.23, 0.3), 7, ACC, 1))
	th.set_stylebox("pressed", "Button", _sb(Color(0.35, 0.25, 0.08), 7, ACC, 2))
	th.set_stylebox("focus", "Button", _sb(Color(0, 0, 0, 0), 7, ACC, 1))
	th.set_stylebox("disabled", "Button", _sb(Color(0.1, 0.1, 0.12), 7))
	th.set_color("font_color", "Button", Color(0.92, 0.93, 0.95))
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_pressed_color", "Button", ACC)
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.5))
	th.set_color("font_color", "Label", Color(0.9, 0.91, 0.94))
	th.set_stylebox("normal", "LineEdit", _sb(Color(0.1, 0.11, 0.15), 6, Color(1, 1, 1, 0.15)))
	th.set_stylebox("normal", "OptionButton", _sb(Color(0.13, 0.15, 0.2), 7))
	th.set_stylebox("hover", "OptionButton", _sb(Color(0.2, 0.23, 0.3), 7, ACC, 1))
	th.set_stylebox("pressed", "OptionButton", _sb(Color(0.2, 0.23, 0.3), 7, ACC, 1))
	th.set_stylebox("panel", "PopupMenu", _sb(Color(0.1, 0.11, 0.15, 0.98), 6))

func _label(t: String, size := 15, c := Color(0.9, 0.91, 0.94)) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l

func _button(t: String, cb: Callable, size := 15, minw := 0.0) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size.x = minw
	b.pressed.connect(cb)
	return b

func _panel(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v

## Ancre un contrôle dans un coin : il grandit vers l'intérieur de l'écran.
func _corner(c: Control, right: bool, bottom: bool, mx := 14.0, my := 14.0) -> void:
	c.anchor_left = 1.0 if right else 0.0
	c.anchor_right = c.anchor_left
	c.anchor_top = 1.0 if bottom else 0.0
	c.anchor_bottom = c.anchor_top
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if right else Control.GROW_DIRECTION_END
	c.grow_vertical = Control.GROW_DIRECTION_BEGIN if bottom else Control.GROW_DIRECTION_END
	c.offset_left = -mx if right else mx
	c.offset_right = c.offset_left
	c.offset_top = -my if bottom else my
	c.offset_bottom = c.offset_top

# ---------------------------------------------------------------- modales
func _modal(title: String, width := 460.0) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_layer.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(cc)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(width, 0)
	p.add_theme_stylebox_override("panel", _sb(Color(0.07, 0.08, 0.11, 0.98), 12, Color(ACC, 0.5), 1, 22))
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label(title, 24, ACC))
	return v

func close_modals() -> void:
	for c in modal_layer.get_children():
		c.queue_free()

func has_modal() -> bool:
	return modal_layer.get_child_count() > 0

# ---------------------------------------------------------------- menu principal
func show_menu(can_continue: bool) -> void:
	close_modals()
	hud_root.visible = false
	for c in menu_root.get_children():
		c.queue_free()
	menu_root.visible = true
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.85)); g.set_color(1, Color(0, 0, 0, 0.0))
	gt.gradient = g; gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	grad.custom_minimum_size.x = 620
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(grad)
	var v := VBoxContainer.new()
	v.position = Vector2(70, 110)
	v.add_theme_constant_override("separation", 12)
	menu_root.add_child(v)
	v.add_child(_label("RÉGIE", 72, ACC))
	v.add_child(_label("FESTIVAL", 72, Color.WHITE))
	v.add_child(_label("Concevez, programmez et faites tourner votre festival.", 18, Color(0.8, 0.82, 0.88)))
	var sp := Control.new(); sp.custom_minimum_size.y = 30; v.add_child(sp)
	var b1 := _button("Nouvelle partie", _new_game_dialog, 22, 320)
	v.add_child(b1)
	var b2 := _button("Continuer", func(): emit_signal("continue_game"), 22, 320)
	b2.disabled = not can_continue
	v.add_child(b2)
	v.add_child(_button("Visite libre du site", func(): emit_signal("showcase"), 22, 320))
	v.add_child(_button("Options", _options_dialog, 22, 320))
	v.add_child(_button("Quitter", func(): get_tree().quit(), 22, 320))
	var foot := _label("Modèles et textures : Poly Haven (CC0) · Moteur : Godot 4", 13, Color(1, 1, 1, 0.5))
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.position = Vector2(70, -40)
	menu_root.add_child(foot)
	b1.grab_focus()

func _new_game_dialog() -> void:
	var v := _modal("Nouvelle partie")
	v.add_child(_label("Nom du festival"))
	var le := LineEdit.new()
	le.text = "Les Nuits du Parc"
	le.max_length = 28
	v.add_child(le)
	v.add_child(_label("Difficulté"))
	var od := OptionButton.new()
	od.add_item("Facile — 450 000 €, bonne réputation")
	od.add_item("Normal — 300 000 €")
	od.add_item("Difficile — 180 000 €, festival inconnu")
	od.select(1)
	v.add_child(od)
	v.add_child(_label("Durée"))
	var dd := OptionButton.new()
	dd.add_item("1 jour"); dd.add_item("3 jours (week-end)"); dd.add_item("5 jours")
	dd.select(1)
	v.add_child(dd)
	var ac := CheckBox.new()
	ac.text = "La régie prépare le site (scènes, services, évacuation, personnel)"
	ac.tooltip_text = "Implantation complète dimensionnée pour le public prévu. Tout reste modifiable : déplacer, démonter, ajouter."
	ac.button_pressed = auto_new
	ac.toggled.connect(func(on: bool): auto_new = on)
	v.add_child(ac)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 10)
	h.add_child(_button("Annuler", close_modals))
	h.add_child(_button("Commencer", func():
		close_modals()
		emit_signal("start_game", le.text, od.selected, [1, 3, 5][dd.selected]), 17))
	v.add_child(h)

func _options_dialog() -> void:
	var v := _modal("Options")
	v.add_child(_label("Qualité graphique"))
	var oq := OptionButton.new()
	oq.add_item("Basse (ordinateur modeste)"); oq.add_item("Moyenne"); oq.add_item("Haute (effets complets)")
	oq.select(quality_level)
	oq.item_selected.connect(func(i):
		quality_level = i
		emit_signal("quality", i))
	v.add_child(oq)
	var fs := CheckBox.new()
	fs.text = "Plein écran"
	fs.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.toggled.connect(func(on): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	v.add_child(fs)
	v.add_child(_label("Commandes caméra : clic droit = tourner · clic molette ou ZQSD = déplacer · molette = zoom · A/E = pivoter", 13, Color(0.7, 0.72, 0.78)))
	v.add_child(_button("Fermer", close_modals))

# ---------------------------------------------------------------- HUD
var safety_btn: Button
func show_hud(g: Node) -> void:
	game = g
	menu_root.visible = false
	close_modals()
	for c in hud_root.get_children():
		c.queue_free()
	hud_root.visible = true
	lbl.clear()
	speed_btns.clear()
	# barre du haut
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.add_theme_stylebox_override("panel", _sb(BG, 0, Color(1, 1, 1, 0.06), 1, 12))
	hud_root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 11)
	top.add_child(hb)
	for k in ["nom", "jour", "heure", "argent", "public", "satisf", "secu", "rep"]:
		var l := _label("", 15 if k != "nom" else 17, ACC if k == "nom" else Color(0.92, 0.93, 0.95))
		lbl[k] = l
		hb.add_child(l)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.add_child(sp)
	for i in 4:
		var b := _button(["II", ">", ">>", ">>>"][i], func(): game.speed = i; refresh(), 14, 38)
		b.toggle_mode = true
		speed_btns.append(b)
		hb.add_child(b)
	hb.add_child(_button("Personnel", _staff_dialog, 14))
	hb.add_child(_button("Accès", _access_dialog, 14))
	hb.add_child(_button("Navettes", _transport_dialog, 14))
	safety_btn = _button("Sécurité", _safety_dialog, 14)
	hb.add_child(safety_btn)
	hb.add_child(_button("Billets", _ticket_dialog, 14))
	hb.add_child(_button("Plan", func():
		game.safety.show_plan(true)
		emit_signal("view_req", "plan"), 14))
	hb.add_child(_button("Menu", pause_menu, 14))
	# notifications
	notif_box = VBoxContainer.new()
	notif_box.position = Vector2(14, 62)
	notif_box.custom_minimum_size.x = 430
	notif_box.add_theme_constant_override("separation", 6)
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(notif_box)
	# barre de construction
	var bottom := PanelContainer.new()
	hud_root.add_child(bottom)
	_corner(bottom, false, true)
	cat_box = HBoxContainer.new()
	cat_box.add_theme_constant_override("separation", 8)
	bottom.add_child(cat_box)
	cat_box.add_child(_label("CONSTRUIRE ", 14, ACC))
	for c in Catalog.CATS:
		cat_box.add_child(_button(c, func(): _toggle_catalog(c)))
	catalog_panel = PanelContainer.new()
	hud_root.add_child(catalog_panel)
	catalog_panel.visible = false
	catalog_list = HBoxContainer.new()
	catalog_list.add_theme_constant_override("separation", 8)
	catalog_panel.add_child(catalog_list)
	# panneau d'info (droite)
	info_panel = PanelContainer.new()
	info_panel.custom_minimum_size = Vector2(330, 0)
	hud_root.add_child(info_panel)
	_corner(info_panel, true, false, 14, 64)
	info_box = VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 6)
	info_panel.add_child(info_box)
	# bouton de phase
	phase_btn = _button("OUVRIR LES PORTES", _on_phase, 20, 280)
	phase_btn.custom_minimum_size.y = 52
	hud_root.add_child(phase_btn)
	_corner(phase_btn, true, true)
	hint = _label("", 14, Color(1, 1, 1, 0.9))
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 1)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_root.add_child(hint)
	hint.anchor_left = 0.0; hint.anchor_right = 1.0; hint.anchor_top = 0.0; hint.anchor_bottom = 0.0
	hint.offset_top = 60; hint.offset_bottom = 84
	game.notify.connect(add_notif)
	game.changed.connect(refresh)
	game.changed.connect(func():
		if game.phase == "prep" and game.selected == null and not has_modal():
			refresh_info())
	game.day_report.connect(_report_dialog)
	game.selection_changed.connect(func(_b): refresh_info())
	refresh()
	refresh_info()

func add_notif(text: String, level: int) -> void:
	if notif_box == null:
		return
	if notif_box.get_child_count() > 0:
		var top := notif_box.get_child(0)
		if top.get_meta("txt", "") == text and top.modulate.a > 0.5:
			var n: int = top.get_meta("n", 1) + 1
			top.set_meta("n", n)
			(top.get_child(0) as Label).text = ("" if level == 0 else "! ") + text + "  (x%d)" % n
			return
	var p := PanelContainer.new()
	var c: Color = [Color(0.08, 0.1, 0.14, 0.9), Color(0.3, 0.2, 0.03, 0.92), Color(0.4, 0.05, 0.05, 0.94)][level]
	p.add_theme_stylebox_override("panel", _sb(c, 8, [Color(1, 1, 1, 0.1), ACC, Color(1, 0.3, 0.3)][level], 1, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_meta("txt", text)
	var l := _label(("" if level == 0 else "! ") + text, 14)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 410
	p.add_child(l)
	notif_box.add_child(p)
	notif_box.move_child(p, 0)
	while notif_box.get_child_count() > 6:
		var last := notif_box.get_child(notif_box.get_child_count() - 1)
		notif_box.remove_child(last)
		last.queue_free()
	var tw := p.create_tween()
	tw.tween_interval(9.0 if level == 0 else 16.0)
	tw.tween_property(p, "modulate:a", 0.0, 1.0)
	tw.tween_callback(p.queue_free)

func _col(v: float, good: float, bad: float) -> Color:
	var t := clampf((v - bad) / (good - bad), 0.0, 1.0)
	return Color(1.0, 0.35, 0.3).lerp(Color(0.45, 1.0, 0.55), t)

func refresh() -> void:
	if game == null or not hud_root.visible:
		return
	lbl.nom.text = game.fest_name
	lbl.jour.text = "Jour %d/%d" % [game.day, game.days_total]
	lbl.heure.text = game.clock_text() + ("  (préparation)" if game.phase == "prep" else "")
	lbl.argent.text = Catalog.euros(game.money)
	lbl.argent.add_theme_color_override("font_color", Color(1, 0.4, 0.35) if game.money < 0 else Color(0.92, 0.93, 0.95))
	if game.phase == "open":
		lbl.public.text = "Public %d/%d" % [game.present, game.expected] + ((" · file %d (%d min)" % [game.entry_queue, game.access.wait_min()]) if game.entry_queue >= 50 else "")
	else:
		lbl.public.text = "Prévision %d" % game.forecast()
	lbl.satisf.text = "Satisfaction %d%%" % game.sat
	lbl.satisf.add_theme_color_override("font_color", _col(game.sat, 75, 40))
	lbl.secu.text = "Sécu %d%%" % int(clampf(game.sec_ratio, 0, 2) * 50) if game.phase == "open" else "Agents %d" % (8 + 25 * game.count("securite"))
	lbl.rep.text = "Rép. %d" % game.reputation
	for i in speed_btns.size():
		speed_btns[i].button_pressed = game.speed == i
		speed_btns[i].disabled = game.phase != "open"
	cat_box.get_parent().visible = game.phase == "prep"
	if game.phase != "prep":
		catalog_panel.visible = false
	phase_btn.visible = game.phase == "prep"
	phase_btn.text = "OUVRIR LES PORTES  (jour %d)" % game.day
	var S: Node = game.safety
	safety_btn.add_theme_color_override("font_color", Color(1, 0.35, 0.3) if S.active() or not S.fire.is_empty() else Color(0.92, 0.93, 0.95))
	if S.general():
		hint.text = "CODE ROUGE — %s" % _evac_line()
		hint.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
	elif game.placing != "":
		hint.remove_theme_color_override("font_color")
		var it: Dictionary = Catalog.item(game.placing)
		hint.text = "%s — %s   ·   clic gauche : poser · R : tourner · Maj : poser plusieurs · Échap : annuler" % [it.nom, Catalog.euros(it.cout)]
	elif game.phase == "prep":
		hint.remove_theme_color_override("font_color")
		hint.text = "Cliquez une installation pour la gérer · Choisissez une catégorie en bas pour construire"
	else:
		hint.remove_theme_color_override("font_color")
		hint.text = ""
	if game.phase == "open" and Engine.get_frames_drawn() % 2 == 0:
		refresh_info()

func _toggle_catalog(cat: String) -> void:
	if catalog_panel.visible and cur_cat == cat:
		catalog_panel.visible = false
		return
	cur_cat = cat
	for c in catalog_list.get_children():
		c.queue_free()
	for id in Catalog.ids_in(cat):
		var it: Dictionary = Catalog.item(id)
		var b := _button("%s\n%s" % [it.nom, Catalog.euros(it.cout)], func():
			game.start_placing(id)
			catalog_panel.visible = false, 14, 150)
		b.tooltip_text = it.desc
		b.custom_minimum_size.y = 58
		catalog_list.add_child(b)
	catalog_panel.visible = true
	_corner(catalog_panel, false, true, 14, 76)
	catalog_panel.reset_size()

func refresh_info() -> void:
	if info_box == null:
		return
	for c in info_box.get_children():
		c.queue_free()
	var b = game.selected
	if b == null:
		_site_overview()
		return
	var it: Dictionary = Catalog.item(b.id)
	info_box.add_child(_label(it.nom, 19, ACC))
	var d := _label(it.desc, 13, Color(0.75, 0.77, 0.82))
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 300
	info_box.add_child(d)
	if Catalog.is_entry(b.id):
		_entry_info(b)
	elif b.id == "busHub":
		_hub_info(b)
	elif b.id.begins_with("parking"):
		_lot_info(b)
	elif Catalog.is_exit(b.id):
		_exit_info(b)
	elif b.id == "assembly":
		_assembly_info(b)
	elif Catalog.is_stage(b.id):
		info_box.add_child(_label("Capacité de la fosse : %d personnes" % b.cap))
		info_box.add_child(_label("Public actuel : %d (%d %%)" % [b.aud, b.aud * 100.0 / maxf(1.0, b.cap)]))
		_stage_safety(b)
		if b.cut > 0:
			info_box.add_child(_label("COUPURE DE COURANT", 15, Color(1, 0.4, 0.3)))
		info_box.add_child(_label("Programmation du jour", 15, ACC))
		var ob := OptionButton.new()
		for i in Catalog.PROG.size():
			var pr: Dictionary = Catalog.PROG[i]
			ob.add_item("%s — %s (attrait x%.1f)" % [pr.nom, Catalog.euros(pr.cout[b.id]), pr.mult])
		ob.select(b.prog)
		ob.disabled = game.phase != "prep"
		ob.item_selected.connect(func(i):
			b.prog = i
			game.emit_signal("changed"))
		info_box.add_child(ob)
	elif it.has("service"):
		var cat: String = it.service
		info_box.add_child(_label("Débit : %d / heure" % it.debit))
		if game.phase == "open":
			info_box.add_child(_label("Attente moyenne : %d min" % game.waits[cat], 15, _col(-game.waits[cat], -3, -20)))
	if it.has("prod"):
		info_box.add_child(_label("Production : %d kVA" % it.prod))
	if it.get("kva", 0) > 0:
		info_box.add_child(_label("Consommation : %d kVA" % it.kva, 13, Color(0.7, 0.72, 0.78)))
	if game.phase == "prep":
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.add_child(_button("Déplacer", func(): game.move_building(b)))
		h.add_child(_button("Démonter (%s)" % Catalog.euros(it.cout * (0.7 if game.day == 1 else 0.4)), func(): game.sell(b)))
		info_box.add_child(h)
	info_box.add_child(_button("Fermer", func(): game.select(null)))

func _site_overview() -> void:
	info_box.add_child(_label("Tableau de bord", 19, ACC))
	var SF: Node = game.safety
	if SF.active() or not SF.fire.is_empty():
		_evac_panel(info_box)
	var need: float = game.power_need(); var prod: float = game.power_prod()
	info_box.add_child(_label("Électricité : %d / %d kVA" % [need, prod], 15, _col(prod - need, 50, -1)))
	if game.phase == "open":
		var names := {"boire": "Bars", "manger": "Restauration", "toilettes": "Toilettes", "eau": "Points d'eau"}
		for k in names:
			var w: float = game.waits[k]
			info_box.add_child(_label("%s : %s" % [names[k], ("%d min d'attente" % w) if w < 90 else "aucun !"], 15, _col(-w, -3, -20)))
		info_box.add_child(_label("Débordement des fosses : %d%%" % (game.overflow_ratio * 100), 15, _col(-game.overflow_ratio, 0, -0.3)))
		for b in game.buildings:
			if Catalog.is_stage(b.id):
				var pr: float = b.get("press", 0.0)
				info_box.add_child(_label("%s : %d / %d%s" % [Catalog.item(b.id).nom, b.aud, b.cap, ("  · pression %d" % pr) if pr >= 10 else ""], 14, _col(-pr, -10, -70)))
		var T: Node = game.transport
		var cars := 0.0
		for lb in T.lots_list():
			cars += lb.lot.cars
		info_box.add_child(_label("Parkings : %d / %d voitures" % [cars, T.park_capacity()], 14, _col(T.park_capacity() - cars, 100, 1)))
		if T.road.in_q > 20 or T.road.out_q > 20:
			info_box.add_child(_label("Route : %d voitures en attente (entrée) · %d (sortie)" % [T.road.in_q, T.road.out_q], 14, Color(1, 0.5, 0.35)))
		for k in T.active_lines(true):
			var S: Dictionary = T.ln[k]
			info_box.add_child(_label("Navette %s : %d au départ · %d sur le quai" % [Catalog.LINES[k].n, S.qO, S.qS], 14, _col(-maxf(S.wait, S.waitS), -10, -30)))
	else:
		info_box.add_child(_label("Capacité du site : %d" % game.site_capacity()))
		info_box.add_child(_label("Prévision billets : %d à %d €" % [game.forecast(), game.price]))
		info_box.add_child(_label("Programmation : %s" % Catalog.euros(game.prog_cost())))
		info_box.add_child(_label("Personnel : %s" % Catalog.euros(game.staff_cost())))
		info_box.add_child(_label("Régie automatique", 15, ACC))
		var ha := HFlowContainer.new()
		ha.add_theme_constant_override("h_separation", 6)
		ha.add_theme_constant_override("v_separation", 6)
		var b1 := _button("Compléter le site", func(): game.planner.complete_site(), 13)
		b1.tooltip_text = "Ajoute ce qui manque (scènes, entrées, bars, toilettes, restauration, secours, électricité, éclairage, parkings) au bon endroit, puis prépare l'évacuation. Rien n'est démonté."
		ha.add_child(b1)
		var b2 := _button("Plan d'évacuation", func(): game.planner.auto_safety(), 13)
		b2.tooltip_text = "Issues de secours (1 UP / 100 pers. + 15 %), points de rassemblement, options du plan."
		ha.add_child(b2)
		var b3 := _button("Effectifs conseillés", func(): game.planner.apply_staff(), 13)
		b3.tooltip_text = "Règle chaque poste selon le public prévu, les couloirs, les passages, les parkings et les fosses."
		ha.add_child(b3)
		info_box.add_child(ha)
		var w: Array = game.checklist()
		if w.size() > 0:
			info_box.add_child(_label("À vérifier", 15, ACC))
			for t in w:
				var l := _label("• " + t, 13, Color(1, 0.75, 0.55))
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = 300
				info_box.add_child(l)

func _on_phase() -> void:
	var w: Array = game.checklist()
	var v := _modal("Ouvrir les portes — jour %d" % game.day, 520)
	v.add_child(_label("Billets prévus : %d × %d € = %s" % [game.forecast(), game.price, Catalog.euros(game.forecast() * game.price)]))
	v.add_child(_label("Programmation : -%s   ·   Personnel : -%s" % [Catalog.euros(game.prog_cost()), Catalog.euros(game.staff_cost())]))
	if w.size() > 0:
		v.add_child(_label("Points faibles (le festival ouvrira quand même, mais des problèmes vont survenir) :", 14, ACC))
		for t in w:
			var l := _label("• " + t, 14, Color(1, 0.75, 0.55))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 470
			v.add_child(l)
	else:
		v.add_child(_label("Tout semble prêt. Bon festival !", 15, Color(0.5, 1, 0.6)))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_theme_constant_override("separation", 10)
	h.add_child(_button("Pas encore", close_modals))
	h.add_child(_button("Ouvrir !", func():
		close_modals()
		game.open_doors(), 17))
	v.add_child(h)

func _ticket_dialog() -> void:
	var v := _modal("Billetterie", 480)
	var info := _label("")
	var sl := HSlider.new()
	sl.min_value = 15; sl.max_value = 120; sl.step = 1
	sl.value = game.price
	sl.editable = game.phase == "prep"
	var upd := func():
		info.text = "Prix du billet : %d €\nPrévision : %d billets  →  %s\nCapacité du site : %d" % [sl.value, game.forecast(), Catalog.euros(game.forecast() * sl.value), game.site_capacity()]
	sl.value_changed.connect(func(x):
		game.price = int(x)
		upd.call()
		game.emit_signal("changed"))
	upd.call()
	v.add_child(info)
	v.add_child(sl)
	if game.phase != "prep":
		v.add_child(_label("Les prix sont figés pendant l'ouverture.", 13, ACC))
	v.add_child(_label("Plus c'est cher, moins de monde vient. La réputation et la programmation font monter la demande.", 13, Color(0.7, 0.72, 0.78)))
	v.add_child(_button("Fermer", close_modals))

func pause_menu() -> void:
	if has_modal():
		close_modals()
		return
	var prev: int = game.speed
	game.speed = 0
	refresh()
	var v := _modal("Pause", 360)
	v.add_child(_button("Reprendre", func():
		close_modals()
		game.speed = prev
		refresh(), 18))
	v.add_child(_button("Sauvegarder", func(): game.save_game(), 18))
	v.add_child(_button("Options", _options_dialog, 18))
	v.add_child(_button("Menu principal", func():
		close_modals()
		emit_signal("to_menu"), 18))
	v.add_child(_button("Quitter le jeu", func(): get_tree().quit(), 18))

func _report_dialog(r: Dictionary) -> void:
	var v := _modal("Bilan du jour %d" % r.day, 560)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	v.add_child(g)
	var rows := [["Billets vendus", "%d" % r.expected], ["Pic de fréquentation", "%d" % r.max_present],
		["Recettes billetterie", Catalog.euros(r.billets)], ["Recettes bars", Catalog.euros(r.bars)], ["Commissions restauration", Catalog.euros(r.resto)], ["Parkings", Catalog.euros(r.get("parking", 0.0))],
		["Programmation", "-" + Catalog.euros(r.prog)], ["Personnel", "-" + Catalog.euros(r.staff)], ["Nettoyage", "-" + Catalog.euros(r.nettoyage)], ["Navettes", "-" + Catalog.euros(r.get("transport", 0.0))],
		["Résultat du jour", Catalog.euros(r.recettes - r.depenses)], ["Trésorerie", Catalog.euros(r.money)],
		["Satisfaction moyenne", "%d %%" % r.avg_sat], ["Réputation", "%+.1f" % r.drep],
		["Malaises / bagarres", "%d / %d" % [r.malaises, r.bagarres]], ["Abandons de file", "%d" % r.abandons],
		["Voyageurs en navette", "%d" % r.get("carried", 0.0)], ["Bloqués sans navette", "%d" % r.get("stranded", 0.0)],
		["Pire bouchon (voitures)", "%d" % r.get("jam_max", 0.0)], ["Garés dans le quartier", "%d" % r.get("outside", 0.0)],
		["Blessés / mouvements de foule", "%d / %d" % [r.get("blesses", 0), r.get("crush", 0)]],
		["Évacuations", ("%d (sortie en %d min)" % [r.get("evacs", 0), r.get("evac_min", 0)]) if r.get("evacs", 0) > 0 else "aucune"]]
	if r.get("rembourse", 0.0) > 0.0:
		rows.append(["Billets remboursés", "-" + Catalog.euros(r.rembourse)])
	for row in rows:
		g.add_child(_label(row[0], 15, Color(0.75, 0.77, 0.82)))
		g.add_child(_label(row[1], 15))
	if r.incidents.size() > 0:
		v.add_child(_label("Incidents marquants", 15, ACC))
		for t in r.incidents.slice(0, 6):
			v.add_child(_label("• " + t, 13, Color(1, 0.7, 0.6)))
	if r.last:
		var score: int = int(r.money / 1000.0 + r.avg_sat * 5.0 + game.reputation * 4.0)
		v.add_child(_label("Fin du festival ! Score : %d" % score, 22, ACC))
		v.add_child(_button("Retour au menu", func():
			close_modals()
			emit_signal("to_menu"), 18))
	else:
		v.add_child(_button("Préparer le jour %d" % (r.day + 1), func():
			close_modals()
			game.next_day(), 18))

# ---------------------------------------------------------------- entrée
func _entry_info(b: Dictionary) -> void:
	var A: Node = game.access
	var ks: Array = A.kinds(b)
	var nstd := ks.count("std")
	info_box.add_child(_label("%d couloirs dont %d de contrôle standard" % [ks.size(), nstd]))
	if game.phase == "open":
		var w: float = A.entry_wait(b)
		info_box.add_child(_label("File d'attente : %d personnes" % int(b.ent.Q), 15))
		info_box.add_child(_label("Attente estimée : %d min" % int(w), 15, _col(-w, -10, -40)))
		info_box.add_child(_label("Débit actuel : %d entrées / min" % int(b.ent.rate), 15))
		if int(b.box) > 0:
			info_box.add_child(_label("Billetterie sur place : %d en file" % int(b.ent.boxQ), 14))
		var cb := _button("ROUVRIR L'ENTRÉE" if b.ent.closed else "Fermer l'entrée", func():
			b.ent.closed = not b.ent.closed
			game.notify.emit("Entrée %s." % ("fermée : le public est redirigé" if b.ent.closed else "rouverte"), 1 if b.ent.closed else 0)
			refresh_info())
		info_box.add_child(cb)
	else:
		info_box.add_child(_label("Débit théorique : %d entrées / min" % int(A.lane_rate(b)), 15))
	info_box.add_child(_label("Couloirs dédiés", 15, ACC))
	var names := {"vip": "VIP / invités", "pmr": "PMR (accessibilité)", "press": "Presse / artistes", "exit": "Sortie séparée"}
	for k in names:
		var c := CheckBox.new()
		c.text = names[k]
		c.button_pressed = b.sep.get(k, false)
		c.disabled = game.phase != "prep"
		c.toggled.connect(func(on: bool):
			b.sep[k] = on
			A.build_entry(b)
			A.rebuild_static()
			game.emit_signal("changed")
			refresh_info())
		info_box.add_child(c)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(_label("Guichets billetterie : %d" % int(b.box)))
	for dv in [-1, 1]:
		var bt := _button("−" if dv < 0 else "+", func():
			b.box = clampi(int(b.box) + dv, 0, 3)
			A.build_entry(b)
			A.rebuild_static()
			game.emit_signal("changed")
			refresh_info(), 15, 34)
		bt.disabled = game.phase != "prep"
		h.add_child(bt)
	info_box.add_child(h)

# ---------------------------------------------------------------- personnel
func _staff_dialog() -> void:
	var v := _modal("Personnel", 640)
	var info := _label("", 14, Color(0.75, 0.77, 0.82))
	v.add_child(info)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	v.add_child(grid)
	var counts := {}
	var recs := {}
	var upd := func():
		var rec: Dictionary = game.planner.recommended_staff()
		for r in Catalog.ROLES:
			counts[r.k].text = str(game.staff.get(r.k, 0))
			var d: int = game.staff.get(r.k, 0) - rec[r.k]
			recs[r.k].text = "conseillé %d" % rec[r.k]
			recs[r.k].add_theme_color_override("font_color", Color(0.6, 0.9, 0.65) if d >= 0 else Color(1, 0.6, 0.4))
		info.text = "Coût du personnel pour la journée : %s   ·   Public prévu : %d" % [Catalog.euros(game.staff_cost()), game.forecast() if game.phase == "prep" else game.expected]
		game.emit_signal("changed")
	for r in Catalog.ROLES:
		var n := _label(r.n, 15)
		n.tooltip_text = r.d
		n.mouse_filter = Control.MOUSE_FILTER_PASS
		n.custom_minimum_size.x = 260
		grid.add_child(n)
		grid.add_child(_label("%d €/h" % r.cost, 13, Color(0.7, 0.72, 0.78)))
		var step: int = 2 if r.k in ["crossAg", "polTraffic", "polRoad", "secuPatrol", "medics"] else (1 if r.max < 100 else 4)
		grid.add_child(_button("−", func():
			game.staff[r.k] = maxi(0, game.staff.get(r.k, 0) - step)
			upd.call(), 15, 34))
		var c := _label("0", 16, ACC)
		c.custom_minimum_size.x = 40
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		counts[r.k] = c
		grid.add_child(c)
		grid.add_child(_button("+", func():
			game.staff[r.k] = mini(r.max, game.staff.get(r.k, 0) + step)
			upd.call(), 15, 34))
		var rc := _label("", 13, Color(0.6, 0.9, 0.65))
		rc.custom_minimum_size.x = 90
		recs[r.k] = rc
		grid.add_child(rc)
	var hint2 := _label("Survolez un poste pour sa description. Les effectifs peuvent être modifiés pendant le festival (renforts).", 12, Color(0.65, 0.67, 0.72))
	hint2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint2)
	upd.call()
	var hs := HBoxContainer.new()
	hs.add_theme_constant_override("separation", 10)
	hs.add_child(_button("Appliquer les effectifs conseillés", func():
		game.planner.apply_staff()
		upd.call(), 15))
	hs.add_child(_button("Fermer", close_modals))
	v.add_child(hs)

# ---------------------------------------------------------------- accès & route
func _access_dialog() -> void:
	var A: Node = game.access
	var prep: bool = game.phase == "prep"
	close_modals()
	var v := _modal("Accès & route", 620)
	v.add_child(_label("Route départementale devant le site", 15, ACC))
	var road := OptionButton.new()
	var rk: Array = Catalog.ROAD_MODES.keys()
	for k in rk:
		road.add_item(Catalog.ROAD_MODES[k])
	road.select(rk.find(A.road_mode))
	road.disabled = not prep
	road.item_selected.connect(func(i):
		A.road_mode = rk[i]
		A.rebuild_static()
		game.emit_signal("changed")
		_access_dialog())
	v.add_child(road)
	var rd := {"open": "Circulation normale : les traversées coupent le trafic.", "lane": "Une voie fermée par des cônes, circulation alternée : traversées plus sûres.",
		"oneway": "Sens unique : moitié moins de voitures aux passages.", "filter": "Route fermée par barrages filtrants (+3 600 €, 2 policiers par barrage) : traversée libre."}
	var l1 := _label(rd[A.road_mode], 13, Color(0.75, 0.77, 0.82))
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l1)
	v.add_child(_label("Fouille aux entrées", 15, ACC))
	var se := OptionButton.new()
	var sk: Array = Catalog.SEARCH.keys()
	for k in sk:
		var S: Dictionary = Catalog.SEARCH[k]
		se.add_item("%s — vitesse x%.2f, détection %d%%%s" % [S.n, S.speed, int(S.catch * 100), ("  (+%s)" % Catalog.euros(S.cost)) if S.cost > 0 else ""])
	se.select(sk.find(A.search))
	se.item_selected.connect(func(i):
		A.search = sk[i]
		game.emit_signal("changed"))
	v.add_child(se)
	var rf := CheckBox.new()
	rf.text = "Billets RFID (bracelets) : contrôle +35 % plus rapide (~0,40 € / billet)"
	rf.button_pressed = A.rfid
	rf.disabled = not prep
	rf.toggled.connect(func(on: bool):
		A.rfid = on
		game.emit_signal("changed"))
	v.add_child(rf)
	v.add_child(_label("Passages piétons", 15, ACC))
	var cs: Array = A.crossings()
	var need: int = cs.size() * 2
	var have: int = game.staff.crossAg + game.staff.polTraffic
	var l2 := _label("%d passage(s) · %d signaleurs/policiers affectés (2 = palettes, 4 = barrières, 6 = chaîne humaine)" % [cs.size(), have], 13, _col(have - need, 2, -1))
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l2)
	var cm: Array = Catalog.CROSS_MODES.keys()
	for c in cs:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var st: Dictionary = A.cross.get(c.id, {})
		var where := "x = %d m%s" % [int(c.x), "" if c.user else " (face à une entrée)"]
		var l := _label(where, 14)
		l.custom_minimum_size.x = 210
		h.add_child(l)
		var ob := OptionButton.new()
		for k in cm:
			ob.add_item(Catalog.CROSS_MODES[k])
		ob.select(cm.find(A.cross_mode.get(c.id, "bal")))
		ob.item_selected.connect(func(i):
			A.cross_mode[c.id] = cm[i]
			game.emit_signal("changed"))
		h.add_child(ob)
		if game.phase == "open" and st.size() > 0:
			h.add_child(_label("%d agents · attente %.1f min" % [int(st.get("ag", 0)), float(st.get("wait", 0))], 13, Color(0.75, 0.77, 0.82)))
		if c.user and prep:
			h.add_child(_button("Retirer", func():
				A.user_cross.erase(int(c.x))
				A.user_cross.erase(float(c.x))
				A.rebuild_static()
				game.emit_signal("changed")
				_access_dialog(), 13))
		v.add_child(h)
	if prep:
		var h2 := HBoxContainer.new()
		h2.add_theme_constant_override("separation", 8)
		var sl := HSlider.new()
		sl.min_value = -110; sl.max_value = 110; sl.step = 2; sl.value = 40
		sl.custom_minimum_size.x = 260
		var lx := _label("x = 40 m", 14)
		sl.value_changed.connect(func(x): lx.text = "x = %d m" % int(x))
		h2.add_child(_label("Nouveau passage :", 14))
		h2.add_child(sl)
		h2.add_child(lx)
		h2.add_child(_button("Ajouter", func():
			A.user_cross.append(int(sl.value))
			A.rebuild_static()
			game.emit_signal("changed")
			_access_dialog(), 14))
		v.add_child(h2)
	v.add_child(_button("Fermer", close_modals))

# ---------------------------------------------------------------- transports
func _hub_info(b: Dictionary) -> void:
	var T: Node = game.transport
	info_box.add_child(_label("Quais de dépose : %d" % T.drop_bays))
	for k in Catalog.LINEK:
		var L: Dictionary = T.lines[k]
		if not L.on:
			continue
		var S: Dictionary = T.ln[k]
		var sts := {}
		for bus in S.buses:
			sts[bus.st] = sts.get(bus.st, 0) + 1
		info_box.add_child(_label("Ligne %s" % Catalog.LINES[k].n, 15, Catalog.LINES[k].col.lightened(0.3)))
		info_box.add_child(_label("%d × %s · un bus toutes les %d min" % [L.fleet, Catalog.BUS[L.bus].n, int(T.headway(k))], 13, Color(0.75, 0.77, 0.82)))
		if game.phase == "open":
			info_box.add_child(_label("Au départ : %d (attente %d min) · Quai retour : %d" % [S.qO, S.wait, S.qS], 14, _col(-maxf(S.wait, S.waitS), -10, -30)))
			info_box.add_child(_label("Transportés : %d · à quai %d, sur la route %d" % [S.carried, sts.get("drop", 0) + sts.get("board", 0), sts.get("toSite", 0) + sts.get("toOrigin", 0) + sts.get("queue", 0)], 13))
	info_box.add_child(_button("Configurer les navettes", _transport_dialog))

func _lot_info(b: Dictionary) -> void:
	var T: Node = game.transport
	var cap: float = T.lot_cap(b)
	info_box.add_child(_label("Occupation : %d / %d voitures" % [b.lot.cars, cap], 15, _col(cap - b.lot.cars, 40, 1)))
	if b.lot.out > 1:
		info_box.add_child(_label("File de sortie : %d voitures" % b.lot.out, 14, Color(1, 0.6, 0.4)))
	info_box.add_child(_label("Débit d'entrée : %.0f voitures/min (agents de parking)" % T.lot_rate(), 13, Color(0.75, 0.77, 0.82)))

func _transport_dialog() -> void:
	var T: Node = game.transport
	var prep: bool = game.phase == "prep"
	close_modals()
	var v := _modal("Navettes & parkings", 700)
	if T.hub().is_empty():
		var w := _label("Pas de gare routière : posez-en une (Construire › Accès) pour faire circuler des navettes.", 14, Color(1, 0.6, 0.4))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(w)
	var M: Dictionary = T.modal()
	v.add_child(_label("Part modale prévue : voiture %d %% · navettes %d %% · relais %d %% · autres (pied, vélo, taxi) %d %%" % [M.car * 100, M.bus * 100, M.relais * 100, M.other * 100], 13, Color(0.75, 0.77, 0.82)))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for k in Catalog.LINEK:
		var L: Dictionary = T.lines[k]
		var cb := CheckBox.new()
		cb.text = Catalog.LINES[k].n
		cb.button_pressed = L.on
		cb.tooltip_text = Catalog.LINES[k].d
		cb.disabled = not prep
		cb.toggled.connect(func(on: bool):
			L.on = on
			game.emit_signal("changed")
			_transport_dialog())
		grid.add_child(cb)
		var ob := OptionButton.new()
		var bk: Array = Catalog.BUS.keys()
		for bt in bk:
			ob.add_item("%s (%d pl.)" % [Catalog.BUS[bt].n, Catalog.BUS[bt].cap])
		ob.select(bk.find(L.bus))
		ob.disabled = not prep
		ob.item_selected.connect(func(i):
			L.bus = bk[i]
			_transport_dialog())
		grid.add_child(ob)
		grid.add_child(_button("−", func():
			L.fleet = maxi(1, int(L.fleet) - 1)
			_transport_dialog(), 15, 34))
		var fl := _label("%d bus" % L.fleet, 15, ACC)
		fl.custom_minimum_size.x = 56
		grid.add_child(fl)
		grid.add_child(_button("+", func():
			L.fleet = mini(40, int(L.fleet) + 1)
			_transport_dialog(), 15, 34))
		grid.add_child(_label("1 bus / %d min · %s/h" % [int(T.headway(k)), Catalog.euros(L.fleet * Catalog.BUS[L.bus].costH)], 13, Color(0.75, 0.77, 0.82)))
	v.add_child(_label("Coût des navettes : %s / heure de service (payé en direct)" % Catalog.euros(T.bus_cost_h()), 14))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(_label("Dernier départ du site : %02d:%02d" % [int(T.last_h) % 24, int(fmod(T.last_h, 1.0) * 60)]))
	for dv in [-0.5, 0.5]:
		h.add_child(_button("−" if dv < 0 else "+", func():
			T.last_h = clampf(T.last_h + dv, 24.0, 28.0)
			_transport_dialog(), 15, 34))
	h.add_child(_label("   Quais de dépose : %d" % T.drop_bays))
	for dv2 in [-1, 1]:
		var bt2 := _button("−" if dv2 < 0 else "+", func():
			var nv := clampi(T.drop_bays + dv2, 2, 4)
			if nv > T.drop_bays:
				game.money -= 4000
			T.drop_bays = nv
			var hb: Dictionary = T.hub()
			if not hb.is_empty():
				for c in hb.node.get_children():
					c.queue_free()
				T.build_out("busHub", hb.node)
			_transport_dialog(), 15, 34)
		bt2.disabled = not prep
		bt2.tooltip_text = "Un quai de plus : 4 000 €"
		h.add_child(bt2)
	v.add_child(h)
	v.add_child(_label("Parkings", 16, ACC))
	var cars_need: float = game.forecast() * M.car / 2.4
	v.add_child(_label("%d parking(s), %d places · ~%d voitures attendues" % [T.lots_list().size(), T.park_capacity(), cars_need], 14, _col(T.park_capacity() - cars_need, 50, -1)))
	var h2 := HBoxContainer.new()
	h2.add_theme_constant_override("separation", 8)
	h2.add_child(_label("Prix du parking : %d € / voiture" % T.park_price))
	for dv3 in [-1, 1]:
		var bt3 := _button("−" if dv3 < 0 else "+", func():
			T.park_price = clampi(T.park_price + dv3, 0, 20)
			_transport_dialog(), 15, 34)
		bt3.disabled = not prep
		h2.add_child(bt3)
	v.add_child(h2)
	var hint := _label("Plus cher : moins de voitures, plus de covoiturage et de navettes (et de relais si la ligne est ouverte). Les agents de parking (Personnel) font entrer et sortir les voitures plus vite.", 12, Color(0.65, 0.67, 0.72))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 640
	v.add_child(hint)
	v.add_child(_button("Fermer", close_modals))

# ---------------------------------------------------------------- sécurité du public
func _evac_line() -> String:
	var S: Node = game.safety
	var E: Dictionary = S.E
	if E.is_empty():
		return ""
	if E.kind == "zone":
		return "Évacuation de la zone %s : %s" % [Catalog.item(E.stage.id).nom, "zone vidée et tenue" if E.phase == "clear" else "en cours (%d personnes)" % E.stage.aud]
	var dq := 0.0
	for k in E.doors:
		dq += E.doors[k].q
	var el := int(game.minute - E.t0)
	match E.phase:
		"alert":
			return "Alerte : message diffusé, le public réagit (%d min)…" % el
		"move":
			return "%d min · %d sur le site · %d aux portes · %d dehors · panique %d %%" % [el, game.present - dq, dq, E.out, E.panic * 100.0]
	return "Sortie terminée · %d dehors · %d comptés · zones balayées %d/%d" % [E.out, E.counted, E.swept.size(), S.sweep_zones().size()]

func _evac_panel(box: VBoxContainer) -> void:
	var S: Node = game.safety
	var E: Dictionary = S.E
	if not S.fire.is_empty():
		var ph := {"small": "attaqué à l'extincteur", "big": "il se propage, pompiers en route", "pomp": "pompiers sur place"}
		box.add_child(_label("FEU : %s — %s" % [S.fire.where, ph[S.fire.phase]], 15, Color(1, 0.45, 0.3)))
	if E.is_empty():
		box.add_child(_button("Mesures d'urgence…", _safety_dialog, 15))
		return
	var l := _label(_evac_line(), 14, Color(1, 0.6, 0.5))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 300
	box.add_child(l)
	if E.kind == "general":
		var ndoors := 0
		for k in E.doors:
			if E.doors[k].get("open", false):
				ndoors += 1
		box.add_child(_label("Portes ouvertes : %d · blessés : %d · rassemblés : %d" % [ndoors, E.injured, E.assembled], 13))
	box.add_child(_button("Fin d'alerte…" if S.can_end() else "Mesures d'urgence…", _safety_dialog, 15))

func _stage_safety(b: Dictionary) -> void:
	var S: Node = game.safety
	var p: float = b.get("press", 0.0)
	if game.phase == "open":
		var pl := _label("Pression contre la barrière : %d / 100" % p, 15, _col(-p, -10, -70))
		info_box.add_child(pl)
		var bar := ProgressBar.new()
		bar.max_value = 100.0
		bar.value = p
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(300, 10)
		var fill := _sb(Color(1, 0.35, 0.25) if p > 60 else (ACC if p > 25 else Color(0.35, 0.85, 0.45)), 4, Color(0, 0, 0, 0), 0, 0)
		bar.add_theme_stylebox_override("fill", fill)
		info_box.add_child(bar)
		if b.get("hold", 0.0) > game.minute:
			info_box.add_child(_label("Son coupé (mouvement de foule) : reprise dans %d min" % (b.hold - game.minute), 14, Color(1, 0.4, 0.3)))
	var c := CheckBox.new()
	c.text = "Filtrer l'accès à la fosse (ligne de stadiers)"
	c.button_pressed = b.get("guard", false)
	c.tooltip_text = "Les stadiers bloquent l'entrée dans la fosse quand elle est pleine : moins de pression, mais du public reste à l'arrière. Il faut au moins 4 stadiers."
	c.toggled.connect(func(on: bool):
		b["guard"] = on
		game.emit_signal("notify", "Fosse de %s : %s." % [Catalog.item(b.id).nom, "accès filtré par les stadiers" if on else "accès libre"], 0)
		refresh_info())
	info_box.add_child(c)
	if game.phase == "open" and not S.active():
		info_box.add_child(_button("Évacuer cette zone", func():
			S.start_zone(b)
			refresh_info()))
	elif game.phase == "open" and not S.E.is_empty() and S.E.kind == "zone" and S.E.stage == b:
		info_box.add_child(_button("Rouvrir la zone", func():
			S.resume()
			refresh_info()))

func _exit_info(b: Dictionary) -> void:
	var S: Node = game.safety
	var it: Dictionary = Catalog.item(b.id)
	info_box.add_child(_label("Largeur : %.1f m · %d unités de passage" % [S.exit_w(b.id), it.up]))
	info_box.add_child(_label("Débit d'évacuation : ~%d pers./min" % (it.up * S.UP_RATE), 14))
	info_box.add_child(_label("Ouverte" if b.get("open", false) else "Fermée (ouverte par les stadiers en cas d'évacuation)", 14, Color(0.45, 1, 0.55) if b.get("open", false) else Color(0.75, 0.77, 0.82)))
	if S.general() and S.E.doors.has(S._did(b)):
		var dq: Dictionary = S.E.doors[S._did(b)]
		info_box.add_child(_label("Devant la porte : %d · sortis : %d" % [dq.q, dq.out], 14, _col(-dq.q / maxf(1.0, dq.rate), -2, -8)))
	info_box.add_child(_label("Total du site : %d UP pour %d exigées" % [S.exit_up(), S.need_up()], 14, _col(S.exit_up() - S.need_up(), 10, -1)))

func _assembly_info(b: Dictionary) -> void:
	var S: Node = game.safety
	info_box.add_child(_label("Capacité : %d personnes" % S.ASM_CAP))
	info_box.add_child(_label("Total : %d places pour %d personnes attendues" % [S.assemblies().size() * S.ASM_CAP, game.expected if game.phase == "open" else game.forecast()], 14))
	if S.general():
		info_box.add_child(_label("Rassemblés : %d" % (S.E.assembled / maxf(1, S.assemblies().size())), 14))

func _safety_dialog() -> void:
	var S: Node = game.safety
	var prep: bool = game.phase == "prep"
	close_modals()
	var v := _modal("Sécurité du public & évacuation", 680)
	var up: int = S.exit_up(); var nup: int = S.need_up()
	v.add_child(_label("Unités de passage : %d / %d exigées (issues de secours %d UP + entrées %d UP)" % [up, nup, up - _entries_up(), _entries_up()], 15, _col(up - nup, 10, -1)))
	v.add_child(_label("Points de rassemblement : %d (%d places)" % [S.assemblies().size(), S.assemblies().size() * S.ASM_CAP], 15, _col(S.assemblies().size() * S.ASM_CAP - (game.expected if not prep else game.forecast()) * 0.6, 500, -1)))
	v.add_child(_label("Stadiers : %d · Sécurité scènes : %d (Personnel)" % [game.staff.get("stewards", 0), game.staff.get("secuStage", 0)], 14, Color(0.75, 0.77, 0.82)))
	if not S.fire.is_empty():
		v.add_child(_label("FEU EN COURS : %s" % S.fire.where, 16, Color(1, 0.45, 0.3)))
	var E: Dictionary = S.E
	if game.phase == "open" and not E.is_empty():
		v.add_child(_label("Mesure en cours", 16, ACC))
		var l := _label(_evac_line(), 14, Color(1, 0.6, 0.5))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 640
		v.add_child(l)
		if E.kind == "general":
			v.add_child(_label("Avis avant la fin d'alerte", 15, ACC))
			for a in S.advice():
				var al := _label(("✓ " if a.ok else "⚠ ") + a.who + " : " + a.txt, 14, Color(0.55, 1, 0.6) if a.ok else Color(1, 0.7, 0.4))
				al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				al.custom_minimum_size.x = 640
				v.add_child(al)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var rb := _button("Rouvrir la zone" if E.kind == "zone" else "Reprendre l'événement", func():
			S.resume()
			close_modals(), 15)
		rb.disabled = not S.can_end()
		rb.tooltip_text = "Le public revient par les entrées avec un nouveau contrôle." if E.kind == "general" else ""
		h.add_child(rb)
		if E.kind == "general":
			var cb := _button("Arrêter la journée", func():
				close_modals()
				S.cancel_day(), 15)
			cb.disabled = not S.can_end()
			cb.tooltip_text = "Remboursement partiel des billets, tout le monde rentre."
			h.add_child(cb)
		h.add_child(_button("Attendre", close_modals, 15))
		v.add_child(h)
		if not S.can_end():
			v.add_child(_label("La fin d'alerte sera possible quand tout le public sera sorti.", 13, Color(0.65, 0.67, 0.72)))
		return
	if game.phase == "open":
		v.add_child(_label("Codes d'urgence", 16, ACC))
		var gb := _button("CODE ROUGE : évacuation générale", func():
			S.start_general("incendie" if not S.fire.is_empty() else "décision de la régie")
			close_modals(), 16)
		gb.add_theme_color_override("font_color", Color(1, 0.45, 0.4))
		gb.tooltip_text = "Son coupé, message, entrées fermées, issues ouvertes par les stadiers. Sans danger avéré, le public ne comprend pas (satisfaction -25)."
		v.add_child(gb)
		var hz := HFlowContainer.new()
		hz.add_theme_constant_override("h_separation", 8)
		for b in game.buildings:
			if Catalog.is_stage(b.id):
				hz.add_child(_button("Évacuer la zone %s" % Catalog.item(b.id).nom, func():
					S.start_zone(b)
					close_modals(), 14))
		v.add_child(hz)
	v.add_child(_label("Plan d'évacuation (préparé avant l'ouverture) — score %d / 100" % S.plan_score(), 16, ACC))
	var hp := HBoxContainer.new()
	hp.add_theme_constant_override("separation", 10)
	var ab := _button("Préparer le plan automatiquement", func():
		game.planner.auto_safety()
		_safety_dialog(), 14)
	ab.disabled = not prep
	hp.add_child(ab)
	var sc := CheckBox.new()
	sc.text = "Afficher le plan sur le terrain"
	sc.button_pressed = S.plan_on
	sc.toggled.connect(func(on: bool): S.show_plan(on))
	hp.add_child(sc)
	v.add_child(hp)
	var zl := []
	var zi := 0
	for b in game.buildings:
		if Catalog.is_stage(b.id):
			zi += 1
			var e: Dictionary = S.zone_exit(b)
			zl.append("Zone %d (%s) → %s" % [zi, Catalog.item(b.id).nom, ("issue %d" % (S.exits().find(e) + 1)) if not e.is_empty() else "aucune issue !"])
	if not zl.is_empty():
		v.add_child(_label("  ·  ".join(zl), 13, Color(0.6, 1.0, 0.7)))
	for k in S.PLAN_TXT:
		var c := CheckBox.new()
		var cost: int = S.PLAN_COST.get(k, 0)
		c.text = "%s%s" % [S.PLAN_TXT[k][0], ("  (%s / jour)" % Catalog.euros(cost)) if cost > 0 else ""]
		c.tooltip_text = S.PLAN_TXT[k][1]
		c.button_pressed = S.plan[k]
		c.disabled = not prep
		c.toggled.connect(func(on: bool):
			S.plan[k] = on
			game.emit_signal("changed")
			_safety_dialog())
		v.add_child(c)
		var dl := _label("      " + S.PLAN_TXT[k][1], 12, Color(0.65, 0.67, 0.72))
		v.add_child(dl)
	var hint2 := _label("Règle : 1 unité de passage (0,6 m) pour 100 personnes. Les entrées comptent, mais à contre-sens et encombrées. Construire › Sécurité & secours : issues de secours (sur la clôture) et points de rassemblement (parvis, parkings).", 12, Color(0.65, 0.67, 0.72))
	hint2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint2.custom_minimum_size.x = 640
	v.add_child(hint2)
	v.add_child(_button("Fermer", close_modals))

func _entries_up() -> int:
	var n := 0
	for b in game.access.entries():
		n += game.safety.entry_up(b)
	return n
