class_name HudUi
extends CanvasLayer

# ==============================================================================
# Native Android Multi-Touch LAC HUD, Minimap Radar, Smartphone, Tuning Garage
# & Port 7000 Wi-Fi Subnet Scanner UI (Crisp Persian RTL with Vazirmatn Font)
# ==============================================================================

var main_ref: Node
var player: PlayerController

# Screen containers
var menu_root: Control
var hud_root: Control
var phone_modal: Control
var tuning_modal: Control
var lan_modal: Control

# HUD Labels & Bars
var lbl_district: Label
var lbl_cash: Label
var lbl_weapon: Label
var lbl_mode: Label
var lbl_lan: Label
var lbl_speed: Label
var lbl_toast: Label
var toast_timer := 0.0
var bar_hp: ProgressBar
var bar_armor: ProgressBar
var bar_nitro: ProgressBar
var veh_panel: PanelContainer
var sniper_overlay: ColorRect
var damage_overlay: ColorRect
var minimap: Control

# Context Touch Controls
var btn_fire: Button
var btn_jump: Button
var btn_boost: Button
var btn_enter: Button
var btn_alt_up: Button
var btn_alt_down: Button
var btn_zoom: Button
var btn_context: Button

# Virtual Multi-Touch Joystick + Right Screen Camera Orbit
var joy_bg: Panel
var joy_knob: Panel
var _joy_touch_id := -1
var _look_touch_id := -1
var _joy_center := Vector2.ZERO
const JOY_RADIUS := 62.0

# Menu & Modal State
var sel_spawn := "azadi"
var sel_char := "arash"
var sel_mode := "freeroam"
var name_edit: LineEdit
var spawn_box: HBoxContainer
var char_grid: GridContainer
var mode_box: HBoxContainer
var phone_content: VBoxContainer
var phone_tab := "vehicles"
var tuning_content: VBoxContainer
var lan_info_lbl: Label
var lan_scan_bar: ProgressBar
var lan_scan_lbl: Label
var lan_servers_box: VBoxContainer
var lan_room_edit: LineEdit
var lan_ip_edit: LineEdit
var chat_log: RichTextLabel
var chat_edit: LineEdit
var chat_panel: PanelContainer

class MinimapDrawer extends Control:
	var main_node: Node
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.06, 0.14, 0.88))
		if main_node == null or main_node.get("player") == null:
			return
		var p: Node3D = main_node.get("player")
		var c := size * 0.5
		var sc := 0.065
		var to_m := func(wx: float, wz: float) -> Vector2:
			return c + Vector2((wx - p.global_position.x) * sc, (wz - p.global_position.z) * sc)
		for rx in GameData.ROAD_X:
			var mx := c.x + (rx - p.global_position.x) * sc
			draw_line(Vector2(mx, 0), Vector2(mx, size.y), Color(0.26, 0.30, 0.38), 3.0)
		for rz in GameData.ROAD_Z:
			var my := c.y + (rz - p.global_position.z) * sc
			draw_line(Vector2(0, my), Vector2(size.x, my), Color(0.26, 0.30, 0.38), 3.0)
		# Landmarks: Azadi (cyan), Milad (pink), Airport (green), Stadium (lime), Garages (gold)
		draw_circle(to_m.call(0.0, 0.0), 5.0, Color("#00e5ff"))
		draw_circle(to_m.call(GameData.MILAD_POS.x, GameData.MILAD_POS.z), 5.5, Color("#ff2e93"))
		draw_circle(to_m.call(GameData.AIRPORT_POS.x, GameData.AIRPORT_POS.z), 4.5, Color("#38f289"))
		draw_circle(to_m.call(GameData.STADIUM_POS.x, GameData.STADIUM_POS.z), 4.5, Color("#22c55e"))
		for g in GameData.GARAGES:
			draw_circle(to_m.call(g["pos"].x, g["pos"].z), 4.0, Color("#facc15"))
		# Player indicator at center
		draw_circle(c, 4.5, Color.WHITE)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#00f5d4"), false, 2.0)

func setup(main_node: Node, p: PlayerController) -> void:
	main_ref = main_node
	player = p
	sel_spawn = str(GameData.save_data["spawn_id"])
	sel_char = str(GameData.save_data["character_id"])

	_build_fx_overlays()
	_build_hud()
	_build_main_menu()
	_build_phone_modal()
	_build_tuning_modal()
	_build_lan_modal()

	LanManager.scan_progress.connect(_on_scan_progress)
	LanManager.server_found.connect(_on_server_found)
	LanManager.scan_finished.connect(_on_scan_finished)
	LanManager.host_started.connect(func(_i): _refresh_lan_status())
	LanManager.connected_to_host.connect(func(_i): _refresh_lan_status())
	LanManager.disconnected_from_lan.connect(func(_r): _refresh_lan_status())

func _style_box(bg: Color, border := Color(0, 0.9, 0.85, 0.45), radius := 12, bw := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 7; sb.content_margin_bottom = 7
	return sb

func _make_btn(text: String, bg := Color(0.08, 0.12, 0.24, 0.86), border := Color(0.25, 0.35, 0.55, 0.65), min_sz := Vector2(0, 38)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_sz
	b.text_direction = Control.TEXT_DIRECTION_RTL
	b.add_theme_stylebox_override("normal", _style_box(bg, border, 10, 1))
	b.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.14), Color("#00f5d4"), 10, 2))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.0, 0.65, 0.60, 0.85), Color("#00f5d4"), 10, 2))
	return b

func _build_fx_overlays() -> void:
	damage_overlay = ColorRect.new()
	damage_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_overlay.color = Color(0.95, 0.08, 0.18, 0.0)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_overlay)

	sniper_overlay = ColorRect.new()
	sniper_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	sniper_overlay.color = Color(0, 0, 0, 0.42)
	sniper_overlay.visible = false
	sniper_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sniper_overlay)

	lbl_toast = Label.new()
	lbl_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_toast.offset_top = 62; lbl_toast.offset_left = -260; lbl_toast.offset_right = 260
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_toast.add_theme_font_size_override("font_size", 17)
	lbl_toast.visible = false
	add_child(lbl_toast)

func show_toast(msg: String, col := Color("#00f5d4")) -> void:
	lbl_toast.text = msg
	lbl_toast.add_theme_color_override("font_color", col)
	lbl_toast.visible = true
	toast_timer = 3.2

func flash_damage() -> void:
	damage_overlay.color.a = 0.48

func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.visible = false
	add_child(hud_root)

	# Crosshair Dot
	var ch := ColorRect.new()
	ch.set_anchors_preset(Control.PRESET_CENTER)
	ch.offset_left = -3; ch.offset_top = -3; ch.offset_right = 3; ch.offset_bottom = 3
	ch.color = Color("#00f5d4")
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(ch)

	# Top-Left: Live Tehran Minimap + District/LAN/Mode Pills
	var tl := HBoxContainer.new()
	tl.position = Vector2(14, 14)
	tl.add_theme_constant_override("separation", 10)
	hud_root.add_child(tl)

	minimap = MinimapDrawer.new()
	minimap.main_node = main_ref
	minimap.custom_minimum_size = Vector2(124, 124)
	tl.add_child(minimap)

	var info_col := VBoxContainer.new()
	tl.add_child(info_col)
	lbl_district = Label.new(); lbl_district.text = "📍 میدان آزادی"; lbl_district.add_theme_color_override("font_color", Color("#00f5d4"))
	lbl_weapon = Label.new(); lbl_weapon.text = "👊 مشت و لگد (∞)"
	lbl_lan = Label.new(); lbl_lan.text = "📶 آفلاین"
	lbl_mode = Label.new(); lbl_mode.add_theme_color_override("font_color", Color("#facc15"))
	for l in [lbl_district, lbl_weapon, lbl_lan, lbl_mode]:
		l.add_theme_font_size_override("font_size", 14)
		info_col.add_child(l)

	# Top-Right: LAC Quick Toolbar + Stats Card
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.offset_left = -540; tr.offset_right = -14; tr.offset_top = 12
	tr.alignment = BoxContainer.ALIGNMENT_END
	hud_root.add_child(tr)

	var bar_btns := HBoxContainer.new()
	bar_btns.alignment = BoxContainer.ALIGNMENT_END
	bar_btns.add_theme_constant_override("separation", 5)
	tr.add_child(bar_btns)

	var b_phone := _make_btn("📱 گوشی", Color(0.06, 0.14, 0.28, 0.88), Color("#00f5d4"), Vector2(74, 34))
	b_phone.pressed.connect(func(): open_phone())
	var b_tune := _make_btn("🔧 تیونینگ", Color(0.18, 0.12, 0.05, 0.88), Color("#facc15"), Vector2(76, 34))
	b_tune.pressed.connect(func(): open_tuning())
	var b_cam := _make_btn("🎥 دوربین", Color(0.08, 0.12, 0.24, 0.85), Color("#38bdf8"), Vector2(72, 34))
	b_cam.pressed.connect(func(): player.toggle_camera_mode())
	var b_slow := _make_btn("⏱️ اسلو", Color(0.16, 0.08, 0.28, 0.85), Color("#a855f7"), Vector2(64, 34))
	b_slow.pressed.connect(func(): player.toggle_slow_mo())
	var b_rag := _make_btn("🤸 راگدول", Color(0.24, 0.08, 0.18, 0.85), Color("#ff2e93"), Vector2(70, 34))
	b_rag.pressed.connect(func(): player.trigger_ragdoll())
	var b_lan := _make_btn("📡 شبکه", Color(0.08, 0.16, 0.26, 0.85), Color("#00e5ff"), Vector2(66, 34))
	b_lan.pressed.connect(func(): open_lan())
	var b_menu := _make_btn("🏠", Color(0.14, 0.12, 0.18, 0.85), Color("#94a3b8"), Vector2(38, 34))
	b_menu.pressed.connect(func(): menu_root.visible = true)
	for bt in [b_phone, b_tune, b_cam, b_slow, b_rag, b_lan, b_menu]:
		bt.add_theme_font_size_override("font_size", 12)
		bar_btns.add_child(bt)

	var stats := PanelContainer.new()
	stats.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.07, 0.16, 0.82), Color(1, 1, 1, 0.15), 10, 1))
	stats.size_flags_horizontal = Control.SIZE_SHRINK_END
	stats.custom_minimum_size = Vector2(215, 0)
	tr.add_child(stats)
	var sv := VBoxContainer.new()
	stats.add_child(sv)
	lbl_cash = Label.new(); lbl_cash.text = "300,000 تومان"; lbl_cash.add_theme_color_override("font_color", Color("#4ade80"))
	lbl_cash.add_theme_font_size_override("font_size", 14)
	sv.add_child(lbl_cash)
	bar_hp = _make_bar(Color("#22c55e")); sv.add_child(bar_hp)
	bar_armor = _make_bar(Color("#38bdf8")); sv.add_child(bar_armor)
	bar_nitro = _make_bar(Color("#a855f7")); sv.add_child(bar_nitro)

	# Vehicle Speedometer & Altimeter
	veh_panel = PanelContainer.new()
	veh_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	veh_panel.offset_left = -140; veh_panel.offset_right = 140; veh_panel.offset_top = -124; veh_panel.offset_bottom = -78
	veh_panel.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.07, 0.16, 0.86), Color("#00f5d4"), 12, 2))
	veh_panel.visible = false
	hud_root.add_child(veh_panel)
	lbl_speed = Label.new()
	lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_speed.add_theme_font_size_override("font_size", 16)
	lbl_speed.add_theme_color_override("font_color", Color("#00f5d4"))
	veh_panel.add_child(lbl_speed)

	# Context Prompt Button (Enter Vehicle / Enter Garage)
	btn_context = _make_btn("🚗 سوار شدن", Color(0.88, 0.24, 0.45, 0.92), Color("#facc15"), Vector2(210, 38))
	btn_context.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btn_context.offset_left = -115; btn_context.offset_right = 115; btn_context.offset_top = -172; btn_context.offset_bottom = -132
	btn_context.visible = false
	hud_root.add_child(btn_context)

	# Bottom Center 9-Weapon Quick Selector
	var w_scroll := ScrollContainer.new()
	w_scroll.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	w_scroll.offset_left = -280; w_scroll.offset_right = 280; w_scroll.offset_top = -54; w_scroll.offset_bottom = -8
	hud_root.add_child(w_scroll)
	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 4)
	w_scroll.add_child(w_row)
	for i in range(GameData.WEAPONS.size()):
		var w: Dictionary = GameData.WEAPONS[i]
		var wb := _make_btn(w["icon"] + " " + w["name"], Color(0.07, 0.11, 0.22, 0.82), Color(1, 1, 1, 0.2), Vector2(0, 36))
		wb.add_theme_font_size_override("font_size", 12)
		var idx := i
		wb.pressed.connect(func(): player.select_weapon(idx))
		w_row.add_child(wb)

	# Left Virtual Multi-Touch Thumbstick Visual
	joy_bg = Panel.new()
	joy_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_bg.offset_left = 26; joy_bg.offset_top = -174; joy_bg.offset_right = 166; joy_bg.offset_bottom = -34
	joy_bg.add_theme_stylebox_override("panel", _style_box(Color(1, 1, 1, 0.08), Color(0, 0.96, 0.84, 0.48), 70, 2))
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(joy_bg)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(56, 56)
	joy_knob.position = Vector2(42, 42)
	joy_knob.add_theme_stylebox_override("panel", _style_box(Color(0.0, 0.85, 0.92, 0.85), Color.WHITE, 28, 2))
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_bg.add_child(joy_knob)

	# Right Side Authentic LAC Touch Action Cluster
	var rgrid := GridContainer.new()
	rgrid.columns = 3
	rgrid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	rgrid.offset_left = -234; rgrid.offset_right = -18; rgrid.offset_top = -222; rgrid.offset_bottom = -16
	rgrid.add_theme_constant_override("h_separation", 8)
	rgrid.add_theme_constant_override("v_separation", 8)
	hud_root.add_child(rgrid)

	btn_alt_up = _make_btn("⬆\nاوج", Color(0.05, 0.42, 0.62, 0.88), Color("#38bdf8"), Vector2(64, 62))
	btn_zoom = _make_btn("🎯\nزوم", Color(0.14, 0.18, 0.30, 0.88), Color("#00f5d4"), Vector2(64, 62))
	btn_enter = _make_btn("🚗\nسوار", Color(0.08, 0.24, 0.36, 0.90), Color("#00f5d4"), Vector2(64, 62))
	btn_alt_down = _make_btn("⬇\nفرود", Color(0.05, 0.42, 0.62, 0.88), Color("#38bdf8"), Vector2(64, 62))
	btn_boost = _make_btn("🔥\nنیترو", Color(0.45, 0.14, 0.72, 0.90), Color("#67e8f9"), Vector2(64, 62))
	btn_jump = _make_btn("🦘\nپرش", Color(0.10, 0.18, 0.32, 0.88), Color("#94a3b8"), Vector2(64, 62))
	var sp1 := Control.new(); var sp2 := Control.new()
	btn_fire = _make_btn("👊\nمشت", Color(0.84, 0.12, 0.28, 0.94), Color("#fda4af"), Vector2(68, 66))

	for b in [btn_alt_up, btn_zoom, btn_enter, btn_alt_down, btn_boost, btn_jump, sp1, sp2, btn_fire]:
		if b is Button:
			(b as Button).add_theme_font_size_override("font_size", 12)
		rgrid.add_child(b)

	btn_alt_up.visible = false
	btn_alt_down.visible = false
	btn_zoom.visible = false

	btn_fire.button_down.connect(func(): player.btn_fire = true; player.perform_attack(main_ref))
	btn_fire.button_up.connect(func(): player.btn_fire = false)
	btn_jump.button_down.connect(func(): player.btn_jump = true; player.btn_handbrake = true)
	btn_jump.button_up.connect(func(): player.btn_jump = false; player.btn_handbrake = false)
	btn_boost.button_down.connect(func(): player.btn_boost = true)
	btn_boost.button_up.connect(func(): player.btn_boost = false)
	btn_alt_up.button_down.connect(func(): player.btn_alt_up = true)
	btn_alt_up.button_up.connect(func(): player.btn_alt_up = false)
	btn_alt_down.button_down.connect(func(): player.btn_alt_down = true)
	btn_alt_down.button_up.connect(func(): player.btn_alt_down = false)
	btn_enter.pressed.connect(func(): main_ref.call("toggle_enter_exit_vehicle"))
	btn_zoom.pressed.connect(func(): player.toggle_sniper_zoom())

	# LAN Chat Panel (visible when online on Port 7000)
	chat_panel = PanelContainer.new()
	chat_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat_panel.offset_left = 14; chat_panel.offset_top = -310; chat_panel.offset_right = 270; chat_panel.offset_bottom = -190
	chat_panel.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.06, 0.14, 0.78), Color("#00f5d4"), 10, 1))
	chat_panel.visible = false
	hud_root.add_child(chat_panel)
	var cv := VBoxContainer.new(); chat_panel.add_child(cv)
	chat_log = RichTextLabel.new(); chat_log.custom_minimum_size = Vector2(0, 68); chat_log.bbcode_enabled = true; chat_log.scroll_following = true
	cv.add_child(chat_log)
	var ch_row := HBoxContainer.new(); cv.add_child(ch_row)
	chat_edit = LineEdit.new(); chat_edit.placeholder_text = "پیام چت LAN..."; chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ch_send := _make_btn("ارسال", Color(0.0, 0.75, 0.7), Color.WHITE, Vector2(56, 30))
	ch_send.pressed.connect(_send_chat)
	ch_row.add_child(chat_edit); ch_row.add_child(ch_send)

func _make_bar(col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, 10)
	pb.show_percentage = false
	pb.max_value = 100.0; pb.value = 100.0
	pb.add_theme_stylebox_override("background", _style_box(Color(1, 1, 1, 0.12), Color.TRANSPARENT, 5, 0))
	pb.add_theme_stylebox_override("fill", _style_box(col, Color.TRANSPARENT, 5, 0))
	return pb

func _build_main_menu() -> void:
	menu_root = ColorRect.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.color = Color(0.03, 0.05, 0.12, 0.72)
	add_child(menu_root)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(scroll)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(880, 0)
	card.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.08, 0.18, 0.94), Color("#00e5ff"), 18, 2))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var header := HBoxContainer.new()
	v.add_child(header)
	var title := Label.new()
	title.text = "🔥 TEHRAN CRIMES LAC — جرایم تهران آنلاین (موتور سه‌بعدی نیتیو اندروید)"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color("#00f5d4"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	name_edit = LineEdit.new()
	name_edit.text = str(GameData.save_data["player_name"])
	name_edit.placeholder_text = "نام بازیکن"
	name_edit.custom_minimum_size = Vector2(180, 36)
	header.add_child(name_edit)

	var s_lbl := Label.new(); s_lbl.text = "📍 انتخاب محل اسپاون (۲ اسپاون مختلف):"
	s_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	v.add_child(s_lbl)
	spawn_box = HBoxContainer.new(); spawn_box.add_theme_constant_override("separation", 8)
	v.add_child(spawn_box)

	var c_lbl := Label.new(); c_lbl.text = "👤 انتخاب کاراکتر (۶ کاراکتر متنوع):"
	c_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	v.add_child(c_lbl)
	char_grid = GridContainer.new(); char_grid.columns = 3
	char_grid.add_theme_constant_override("h_separation", 8); char_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(char_grid)

	var m_lbl := Label.new(); m_lbl.text = "🎮 انتخاب مود بازی (تمام مودهای Los Angeles Crimes):"
	m_lbl.add_theme_color_override("font_color", Color("#38bdf8"))
	v.add_child(m_lbl)
	mode_box = HBoxContainer.new(); mode_box.add_theme_constant_override("separation", 6)
	v.add_child(mode_box)

	var acts := HBoxContainer.new(); acts.add_theme_constant_override("separation", 12)
	v.add_child(acts)
	var btn_start := _make_btn("▶ شروع بازی در تهران بزرگ", Color(0.0, 0.78, 0.72, 1.0), Color.WHITE, Vector2(0, 50))
	btn_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_start.add_theme_font_size_override("font_size", 17)
	btn_start.add_theme_color_override("font_color", Color("#04101c"))
	btn_start.pressed.connect(_start_game_pressed)

	var btn_wifi := _make_btn("📡 مولتی‌پلیر وای‌فای • اسکن رنج پورت 7000", Color(0.75, 0.14, 0.56, 1.0), Color("#f472b6"), Vector2(0, 50))
	btn_wifi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_wifi.add_theme_font_size_override("font_size", 15)
	btn_wifi.pressed.connect(func(): open_lan(); LanManager.start_wifi_scan())
	acts.add_child(btn_start); acts.add_child(btn_wifi)

	_refresh_menu_choices()

func _refresh_menu_choices() -> void:
	for c in spawn_box.get_children(): c.queue_free()
	for sp in GameData.SPAWN_POINTS:
		if not sp["primary"]: continue
		var act: bool = sp["id"] == sel_spawn
		var b := _make_btn(sp["name"] + "\n" + sp["desc"], Color(0.0, 0.36, 0.36, 0.92) if act else Color(0.08, 0.12, 0.24, 0.85), Color("#00f5d4") if act else Color(1, 1, 1, 0.15), Vector2(0, 54))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sid: String = sp["id"]
		b.pressed.connect(func(): sel_spawn = sid; _refresh_menu_choices())
		spawn_box.add_child(b)

	for c in char_grid.get_children(): c.queue_free()
	for ch in GameData.CHARACTERS:
		var act: bool = ch["id"] == sel_char
		var b := _make_btn("👤 " + ch["name"], Color(0.0, 0.36, 0.36, 0.92) if act else Color(0.08, 0.12, 0.24, 0.85), Color("#00f5d4") if act else Color(1, 1, 1, 0.15), Vector2(0, 40))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cid: String = ch["id"]
		b.pressed.connect(func(): sel_char = cid; player.rebuild_character(cid); _refresh_menu_choices())
		char_grid.add_child(b)

	for c in mode_box.get_children(): c.queue_free()
	for m in GameData.GAME_MODES:
		var act: bool = m["id"] == sel_mode
		var b := _make_btn(m["icon"] + " " + m["name"], Color(0.0, 0.36, 0.36, 0.92) if act else Color(0.08, 0.12, 0.24, 0.85), Color("#00f5d4") if act else Color(1, 1, 1, 0.15), Vector2(0, 42))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mid: String = m["id"]
		b.pressed.connect(func(): sel_mode = mid; _refresh_menu_choices())
		mode_box.add_child(b)

func _start_game_pressed() -> void:
	GameData.save_data["player_name"] = name_edit.text.strip_edges() if name_edit.text.strip_edges() != "" else "بازیکن تهران"
	GameData.save_data["spawn_id"] = sel_spawn
	GameData.save_data["character_id"] = sel_char
	GameData.persist_save()
	menu_root.visible = false
	lan_modal.visible = false
	hud_root.visible = true
	main_ref.call("start_mode", sel_mode, sel_spawn)

# ==============================================================================
# IN-GAME LAC SMARTPHONE MODAL
# ==============================================================================
func _build_phone_modal() -> void:
	phone_modal = _make_modal("📱 گوشی هوشمند تهران کرایمز (LAC)", Vector2(540, 460))
	var v: VBoxContainer = phone_modal.get_meta("body")
	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 4)
	v.add_child(tabs)
	for td in [["vehicles", "🚗 ماشین/هواپیما"], ["spawns", "📍 اسپاون"], ["chars", "👤 کاراکتر"], ["editor", "🏗️ مپ ادیتور"], ["cheats", "⚡ تقلب و دنیا"], ["modes", "🎮 مود"]]:
		var tb := _make_btn(td[1], Color(0.08, 0.14, 0.28, 0.9), Color("#38bdf8"), Vector2(0, 34))
		tb.add_theme_font_size_override("font_size", 12)
		var key: String = td[0]
		tb.pressed.connect(func(): phone_tab = key; _render_phone())
		tabs.add_child(tb)

	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sc)
	phone_content = VBoxContainer.new(); phone_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(phone_content)

func open_phone() -> void:
	close_modals()
	phone_modal.visible = true
	_render_phone()

func _render_phone() -> void:
	for c in phone_content.get_children(): c.queue_free()
	var grid := GridContainer.new(); grid.columns = 2; grid.add_theme_constant_override("h_separation", 8); grid.add_theme_constant_override("v_separation", 6)
	phone_content.add_child(grid)

	if phone_tab == "vehicles":
		for v in GameData.VEHICLES:
			var ic := "🚁" if v["category"] == "helicopter" else ("✈️" if v["category"] == "plane" else ("🏍️" if v["category"] == "bike" else "🚗"))
			var b := _make_btn(ic + " " + v["name"])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var vid: String = v["id"]
			b.pressed.connect(func(): main_ref.call("spawn_vehicle_in_front", vid); close_modals())
			grid.add_child(b)
	elif phone_tab == "spawns":
		for sp in GameData.SPAWN_POINTS:
			var b := _make_btn("📍 " + sp["name"])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var sid: String = sp["id"]
			b.pressed.connect(func(): main_ref.call("teleport_to_spawn", sid); close_modals())
			grid.add_child(b)
	elif phone_tab == "chars":
		for ch in GameData.CHARACTERS:
			var b := _make_btn("👤 " + ch["name"])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cid: String = ch["id"]
			b.pressed.connect(func(): player.rebuild_character(cid); show_toast("کاراکتر: " + ch["name"]); close_modals())
			grid.add_child(b)
	elif phone_tab == "editor":
		for pr in [["ramp", "🚀 قرار دادن رمپ پرش"], ["barrel", "🛢️ بشکه انفجاری"], ["ball", "⚽ آوردن توپ فوتبال"]]:
			var b := _make_btn(pr[1])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var pk: String = pr[0]
			b.pressed.connect(func(): main_ref.call("spawn_sandbox_prop", pk); close_modals())
			grid.add_child(b)
	elif phone_tab == "cheats":
		var acts := [
			["💰 +100,000 تومان رایگان", func(): GameData.save_data["cash"] += 100000; GameData.persist_save(); show_toast("💰 +100,000 تومان!", Color("#facc15"))],
			["❤️ پر کردن جان و تیرها", func(): player.hp = player.max_hp; player.armor = 100.0; player.refill_ammo(); show_toast("❤️ جان و تیرها پر شد!")],
			["🛡️ شکست‌ناپذیری (God)", func(): player.cheats["god"] = not player.cheats["god"]; show_toast("God Mode: " + str(player.cheats["god"]))],
			["♾️ تیر بی‌نهایت", func(): player.cheats["inf_ammo"] = not player.cheats["inf_ammo"]; show_toast("تیر بی‌نهایت: " + str(player.cheats["inf_ammo"]))],
			["🌙 جاذبه ماه", func(): player.cheats["moon"] = not player.cheats["moon"]; show_toast("جاذبه ماه: " + str(player.cheats["moon"]))],
			["🦘 سوپر پرش", func(): player.cheats["super_jump"] = not player.cheats["super_jump"]; show_toast("سوپر پرش: " + str(player.cheats["super_jump"]))],
			["☀️ زمان: روز آفتابی", func(): main_ref.call("set_time_of_day", "day")],
			["🌇 زمان: غروب تهران", func(): main_ref.call("set_time_of_day", "sunset")],
			["🌃 زمان: شب نئونی", func(): main_ref.call("set_time_of_day", "night")],
			["⭐ پاک کردن ستاره پلیس", func(): main_ref.set("wanted_level", 0); show_toast("تحت تعقیب پاک شد!")]
		]
		for a in acts:
			var b := _make_btn(a[0]); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(a[1])
			grid.add_child(b)
	elif phone_tab == "modes":
		for m in GameData.GAME_MODES:
			var b := _make_btn(m["icon"] + " " + m["name"]); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var mid: String = m["id"]
			b.pressed.connect(func(): main_ref.call("start_mode", mid, sel_spawn); close_modals())
			grid.add_child(b)

# ==============================================================================
# VEHICLE PARTS UPGRADE & TUNING GARAGE MODAL
# ==============================================================================
func _build_tuning_modal() -> void:
	tuning_modal = _make_modal("🔧 گاراژ تیونینگ و تقویت قطعات تهران", Vector2(600, 480))
	var v: VBoxContainer = tuning_modal.get_meta("body")
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; v.add_child(sc)
	tuning_content = VBoxContainer.new(); tuning_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(tuning_content)

func open_tuning() -> void:
	close_modals()
	tuning_modal.visible = true
	_render_tuning()

func _render_tuning() -> void:
	for c in tuning_content.get_children(): c.queue_free()
	var veh: Node3D = main_ref.call("get_active_or_nearby_vehicle")
	if veh == null:
		var msg := Label.new(); msg.text = "اول سوار یا کنار یک ماشین، موتور، هلیکوپتر یا هواپیما برو (یا از گوشی یکی اسپاون کن)!"
		tuning_content.add_child(msg)
		return
	var spec: Dictionary = veh.get("spec")
	var tun := GameData.get_tuning(spec["id"])
	var info := Label.new()
	info.text = "🚗 %s  |  💰 موجودی: %d تومان" % [spec["name"], int(GameData.save_data["cash"])]
	info.add_theme_color_override("font_color", Color("#facc15"))
	tuning_content.add_child(info)

	for part in [["engine", "🔥 موتور (سرعت و شتاب)"], ["turbo", "⚡ توربو و نیترو NOS"], ["brakes", "🛞 ترمز و هندلینگ دریفت"], ["armor", "🛡️ زره و استحکام بدنه"], ["suspension", "🔧 ارتفاع و کمک‌فنر"]]:
		var key: String = part[0]
		var lvl: int = int(tun.get(key, 1))
		var cost := lvl * 15000
		var row := HBoxContainer.new()
		var lbl := Label.new(); lbl.text = "%s — لول %d/5" % [part[1], lvl]; lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var up := _make_btn("حداکثر ✓" if lvl >= 5 else "تقویت (%d)" % cost, Color(0.06, 0.45, 0.36, 0.95), Color("#00f5d4"), Vector2(140, 36))
		up.disabled = lvl >= 5
		up.pressed.connect(func(): main_ref.call("upgrade_vehicle_part", veh, key); _render_tuning())
		row.add_child(lbl); row.add_child(up)
		tuning_content.add_child(row)

	var p_lbl := Label.new(); p_lbl.text = "🎨 رنگ بدنه متالیک (Clearcoat):"
	tuning_content.add_child(p_lbl)
	var prow := HBoxContainer.new(); prow.add_theme_constant_override("separation", 6); tuning_content.add_child(prow)
	for hex in GameData.PAINT_COLORS:
		var sw := _make_btn("", Color(hex), Color.WHITE, Vector2(36, 36))
		var ch: String = hex
		sw.pressed.connect(func(): tun["color"] = ch; GameData.persist_save(); veh.call("apply_tuning", tun); _render_tuning())
		prow.add_child(sw)

	var n_lbl := Label.new(); n_lbl.text = "✨ نور نئون زیر ماشین:"
	tuning_content.add_child(n_lbl)
	var nrow := HBoxContainer.new(); nrow.add_theme_constant_override("separation", 6); tuning_content.add_child(nrow)
	for hex in GameData.NEON_COLORS:
		var col := Color("#1e293b") if hex == "none" else Color(hex)
		var sw := _make_btn("✕" if hex == "none" else "", col, Color.WHITE, Vector2(40, 36))
		var nh: String = hex
		sw.pressed.connect(func(): tun["neon"] = nh; GameData.persist_save(); veh.call("apply_tuning", tun); _render_tuning())
		nrow.add_child(sw)

	var extra := HBoxContainer.new(); extra.add_theme_constant_override("separation", 8); tuning_content.add_child(extra)
	var sp_btn := _make_btn("🏎️ برداشتن اسپویلر" if tun.get("spoiler", false) else "🏎️ نصب اسپویلر اسپرت", Color(0.45, 0.14, 0.65, 0.95), Color("#f472b6"), Vector2(0, 42))
	sp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp_btn.pressed.connect(func(): tun["spoiler"] = not bool(tun.get("spoiler", false)); GameData.persist_save(); veh.call("apply_tuning", tun); _render_tuning())
	var rep_btn := _make_btn("🔧 تعمیر کامل رایگان", Color(0.0, 0.68, 0.62, 0.95), Color.WHITE, Vector2(0, 42))
	rep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep_btn.pressed.connect(func(): veh.set("hp", veh.get("max_hp")); show_toast("🔧 تعمیر کامل انجام شد!"); _render_tuning())
	extra.add_child(sp_btn); extra.add_child(rep_btn)

# ==============================================================================
# WI-FI /24 SUBNET SCANNER & PORT 7000 LAN MULTIPLAYER MODAL
# ==============================================================================
func _build_lan_modal() -> void:
	lan_modal = _make_modal("📡 مولتی‌پلیر وای‌فای • اسکن رنج وای‌فای (پورت 7000)", Vector2(640, 480))
	var v: VBoxContainer = lan_modal.get_meta("body")
	lan_info_lbl = Label.new()
	lan_info_lbl.add_theme_color_override("font_color", Color("#00f5d4"))
	v.add_child(lan_info_lbl)

	var b_scan := _make_btn("🔍 اسکن خودکار رنج وای‌فای متصل (پورت 7000)", Color(0.0, 0.72, 0.68, 1.0), Color.WHITE, Vector2(0, 44))
	b_scan.add_theme_color_override("font_color", Color("#04101c"))
	b_scan.pressed.connect(func():
		for c in lan_servers_box.get_children(): c.queue_free()
		lan_scan_bar.value = 5
		LanManager.start_wifi_scan()
	)
	v.add_child(b_scan)

	lan_scan_bar = _make_bar(Color("#00f5d4"))
	lan_scan_bar.value = 0
	v.add_child(lan_scan_bar)
	lan_scan_lbl = Label.new(); lan_scan_lbl.text = "آماده اسکن رنج وای‌فای روی پورت 7000"
	v.add_child(lan_scan_lbl)

	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(0, 130); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	lan_servers_box = VBoxContainer.new(); lan_servers_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(lan_servers_box)

	var hrow := HBoxContainer.new(); hrow.add_theme_constant_override("separation", 8); v.add_child(hrow)
	lan_room_edit = LineEdit.new(); lan_room_edit.text = "سرور تهران آنلاین"; lan_room_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_host := _make_btn("🏠 ساخت سرور روی پورت 7000", Color(0.75, 0.14, 0.56, 1.0), Color("#f472b6"), Vector2(210, 40))
	b_host.pressed.connect(func():
		GameData.save_data["player_name"] = name_edit.text
		var res := LanManager.start_host(lan_room_edit.text, sel_mode, sel_spawn)
		if res.get("ok", false):
			show_toast("📡 سرور پورت 7000 فعال شد! IP: " + str(res["ip"]))
			_start_game_pressed()
		else:
			show_toast(str(res.get("error", "خطا در پورت 7000")), Color("#ff4d6d"))
	)
	hrow.add_child(lan_room_edit); hrow.add_child(b_host)

	var mrow := HBoxContainer.new(); mrow.add_theme_constant_override("separation", 8); v.add_child(mrow)
	lan_ip_edit = LineEdit.new(); lan_ip_edit.placeholder_text = "آی‌پی دستی مثلاً 192.168.1.5"; lan_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b_conn := _make_btn("🔗 اتصال دستی :7000", Color(0.08, 0.45, 0.65, 1.0), Color("#38bdf8"), Vector2(180, 40))
	b_conn.pressed.connect(func():
		if lan_ip_edit.text.strip_edges() != "":
			LanManager.connect_to_host(lan_ip_edit.text.strip_edges(), 7000)
			_start_game_pressed()
	)
	mrow.add_child(lan_ip_edit); mrow.add_child(b_conn)

func open_lan() -> void:
	close_modals()
	lan_modal.visible = true
	_refresh_lan_status()

func _refresh_lan_status() -> void:
	var info := LanManager.get_network_info()
	lan_info_lbl.text = "📶 آی‌پی شما: %s  |  رنج وای‌فای: %s  |  پورت: 7000\n🔗 وضعیت: %s  |  API: %s" % [
		info["ip"], info["subnet"], info["mode"], info["api_url"]
	]
	chat_panel.visible = LanManager.mode != "offline"

func _on_scan_progress(pct: int, sub: String) -> void:
	lan_scan_bar.value = pct
	lan_scan_lbl.text = "در حال اسکن %s روی پورت 7000 ... (%d%%)" % [sub, pct]

func _on_server_found(srv: Dictionary) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "🎮 %s — %s:7000 | %d/%d نفر | %dms" % [srv.get("room", "Tehran"), srv.get("ip", ""), int(srv.get("players", 1)), int(srv.get("maxPlayers", 16)), int(srv.get("pingMs", 5))]
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var jb := _make_btn("اتصال سریع", Color(0.06, 0.58, 0.42, 1.0), Color.WHITE, Vector2(110, 36))
	var ip: String = str(srv.get("ip", ""))
	jb.pressed.connect(func(): LanManager.connect_to_host(ip, 7000); _start_game_pressed())
	row.add_child(l); row.add_child(jb)
	lan_servers_box.add_child(row)

func _on_scan_finished(list: Array) -> void:
	lan_scan_lbl.text = "اسکن کامل شد — %d سرور فعال روی پورت 7000 پیدا شد" % list.size()

func _send_chat() -> void:
	var t := chat_edit.text.strip_edges()
	if t == "":
		return
	chat_edit.text = ""
	append_chat(str(GameData.save_data["player_name"]), t)
	LanManager.send_packet({"type": "CHAT", "name": str(GameData.save_data["player_name"]), "text": t})

func append_chat(sender: String, msg: String) -> void:
	chat_log.append_text("[color=#00f5d4]%s:[/color] %s\n" % [sender, msg])

func _make_modal(title_txt: String, min_sz: Vector2) -> Control:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.04, 0.10, 0.76)
	bg.visible = false
	add_child(bg)
	var cc := CenterContainer.new(); cc.set_anchors_preset(Control.PRESET_FULL_RECT); bg.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_sz
	panel.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.08, 0.18, 0.96), Color("#00e5ff"), 18, 2))
	cc.add_child(panel)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); panel.add_child(v)
	var hdr := HBoxContainer.new(); v.add_child(hdr)
	var tl := Label.new(); tl.text = title_txt; tl.add_theme_font_size_override("font_size", 16); tl.add_theme_color_override("font_color", Color("#00f5d4")); tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cl := _make_btn("بستن ✕", Color(0.62, 0.12, 0.18, 0.95), Color("#f87171"), Vector2(78, 32))
	cl.pressed.connect(close_modals)
	hdr.add_child(tl); hdr.add_child(cl)
	bg.set_meta("body", v)
	return bg

func close_modals() -> void:
	phone_modal.visible = false
	tuning_modal.visible = false
	lan_modal.visible = false

# ==============================================================================
# TRUE ANDROID MULTI-TOUCH JOYSTICK + SIMULTANEOUS CAMERA SWIPE HANDLER
# ==============================================================================
func _input(event: InputEvent) -> void:
	if menu_root.visible or phone_modal.visible or tuning_modal.visible or lan_modal.visible:
		return
	var vp_size := get_viewport().get_visible_rect().size

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		var jr := joy_bg.get_global_rect().grow(36.0)
		if ev.pressed:
			if _joy_touch_id == -1 and jr.has_point(ev.position):
				_joy_touch_id = ev.index
				_joy_center = joy_bg.get_global_rect().get_center()
				_update_joy(ev.position)
			elif _look_touch_id == -1 and ev.position.x > vp_size.x * 0.30 and ev.position.x < vp_size.x * 0.78:
				_look_touch_id = ev.index
		else:
			if ev.index == _joy_touch_id:
				_joy_touch_id = -1
				player.move_vec = Vector2.ZERO
				joy_knob.position = Vector2(42, 42)
			elif ev.index == _look_touch_id:
				_look_touch_id = -1

	elif event is InputEventScreenDrag:
		var dg := event as InputEventScreenDrag
		if dg.index == _joy_touch_id:
			_update_joy(dg.position)
		elif dg.index == _look_touch_id:
			player.cam_yaw -= dg.relative.x * 0.0065
			player.cam_pitch = clampf(player.cam_pitch + dg.relative.y * 0.0055, -0.52, 0.78)

	elif event is InputEventKey and event.pressed:
		var k := (event as InputEventKey).keycode
		if k == KEY_F: main_ref.call("toggle_enter_exit_vehicle")
		elif k == KEY_R: player.trigger_ragdoll()
		elif k == KEY_T: player.toggle_slow_mo()
		elif k == KEY_V: player.toggle_camera_mode()
		elif k == KEY_P: open_phone()
		elif k == KEY_G: open_tuning()
		elif k == KEY_Q: player.toggle_sniper_zoom()
		elif k >= KEY_1 and k <= KEY_9: player.select_weapon(k - KEY_1)

func _update_joy(pos: Vector2) -> void:
	var d := pos - _joy_center
	if d.length() > JOY_RADIUS:
		d = d.normalized() * JOY_RADIUS
	joy_knob.position = Vector2(42, 42) + d
	player.move_vec = Vector2(d.x / JOY_RADIUS, -d.y / JOY_RADIUS)

func tick_ui(dt: float, snap: Dictionary) -> void:
	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0:
			lbl_toast.visible = false
	if damage_overlay.color.a > 0.0:
		damage_overlay.color.a = maxf(0.0, damage_overlay.color.a - dt * 1.8)
	sniper_overlay.visible = player.sniper_zoom
	if not hud_root.visible:
		return

	minimap.queue_redraw()
	lbl_district.text = "📍 " + str(snap["district"])
	lbl_cash.text = "%d تومان  |  ★ %d" % [int(snap["cash"]), int(snap["wanted"])]
	lbl_weapon.text = "%s %s (%s)" % [snap["w_icon"], snap["w_name"], str(snap["ammo"])]
	lbl_lan.text = "📶 آفلاین" if LanManager.mode == "offline" else "📡 LAN :7000 (%d نفر)" % int(snap["net_players"])
	lbl_mode.text = str(snap["mode_info"])
	bar_hp.value = (player.hp / maxf(1.0, player.max_hp)) * 100.0
	bar_armor.value = player.armor
	bar_nitro.value = player.nitro

	var in_v := player.active_vehicle != null
	btn_zoom.visible = (not in_v) and bool(GameData.WEAPONS[player.weapon_idx].get("zoom", false))
	if in_v:
		var cat: String = player.active_vehicle.get("spec")["category"]
		var is_air := cat == "helicopter" or cat == "plane"
		veh_panel.visible = true
		lbl_speed.text = "%s  •  %d KM/H%s" % [
			player.active_vehicle.get("spec")["name"],
			int(snap["speed_kmh"]),
			("  •  ارتفاع %dm" % int(player.global_position.y)) if is_air else ""
		]
		btn_alt_up.visible = is_air
		btn_alt_down.visible = is_air
		btn_fire.text = "🚀\nموشک" if is_air else "📯\nبوق"
		btn_jump.text = "⬆\nاوج" if is_air else "🛑\nدریفت"
		btn_enter.text = "🚪\nپیاده"
	else:
		veh_panel.visible = false
		btn_alt_up.visible = false
		btn_alt_down.visible = false
		btn_fire.text = "👊\nمشت" if GameData.WEAPONS[player.weapon_idx]["melee"] else "🔥\nشلیک"
		btn_jump.text = "🦘\nپرش"
		btn_enter.text = "🚗\nسوار"

	var near_g: String = str(snap["near_garage"])
	var near_v: String = str(snap["near_vehicle"])
	if near_g != "" and in_v:
		btn_context.text = "🔧 تیونینگ در " + near_g
		btn_context.visible = true
		for c in btn_context.pressed.get_connections(): btn_context.pressed.disconnect(c["callable"])
		btn_context.pressed.connect(open_tuning)
	elif near_v != "" and not in_v:
		btn_context.text = "🚗 سوار شدن: " + near_v
		btn_context.visible = true
		for c in btn_context.pressed.get_connections(): btn_context.pressed.disconnect(c["callable"])
		btn_context.pressed.connect(func(): main_ref.call("toggle_enter_exit_vehicle"))
	else:
		btn_context.visible = false
