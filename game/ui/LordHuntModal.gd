extends CanvasLayer
## LordHuntModal — "Lord'un Avı" AAA Archero tarzı aksiyon mini oyunu tam ekran arayüzü:
## - Lobi: Archero kahraman sahnesi, sol/sağ ekipman vitrini, 3D metalik/parlak butonlar ve sıfır kasma
## - Tam Ekran 3D Arena: PRESET_FULL_RECT 3D zindan, dalga/oda göstergesi, Duraklat & Çık header'ı
## - Oda Bitişi Ganimet & Risk Ekranı: Odadan & toplamdan kazanılan taşlar + %50 ölüm riski uyarısı
## - 3 Sütunlu AAA 3D Yetenek Kartları: Altın rün madalyonlu dikey kartlar + animasyonlu açılış.

signal closed()
signal open_inventory_requested()
signal open_diamonds_market_requested()

const LordModelScript := preload("res://scripts/model/LordModel.gd")
const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")
const ArenaCtrlScript := preload("res://scripts/hunt/HuntArenaController.gd")

const FontCinzelBold := preload("res://assets/fonts/Cinzel-Bold.ttf")
const FontNunitoBold := preload("res://assets/fonts/Nunito-Bold.ttf")
const FontNunitoSemiBold := preload("res://assets/fonts/Nunito-SemiBold.ttf")

const TexHeroStage := preload("res://assets/sprites/hunt/hunt_hero_stage.png")
const TexGemIcon := preload("res://assets/sprites/hunt/hunt_gem_icon.png")
const TexBtnIcon := preload("res://assets/sprites/hunt/hunt_btn_icon.png")
const TexBtnPlay := preload("res://assets/sprites/hunt/hunt_btn_play.png")
const TexBtnEmerald := preload("res://assets/sprites/hunt/hunt_btn_emerald.png")
const TexBtnRoyal := preload("res://assets/sprites/hunt/hunt_btn_royal.png")
const TexSkillCardBg := preload("res://assets/sprites/hunt/hunt_skill_card_bg.png")
const TexChestReward := preload("res://assets/sprites/hunt/hunt_chest_reward.png")

var _ui_built: bool = false
var _opened_explicitly: bool = false
var _in_arena: bool = false
var _run_claimed: bool = false
var _room_cleared_ready_exit: bool = false
var _current_run_id: String = ""
var _current_status: Dictionary = {}

var _root_ctrl: Control
var _lobby_panel: Control
var _hero_stage_rect: TextureRect
var _lobby_fx_overlay: Control
var _lobby_fx_time: float = 0.0
var _embers: Array[Dictionary] = []

var _energy_val_lbl: Label
var _energy_regen_lbl: Label
var _energy_bar: ProgressBar
var _refill_energy_btn: Button
var _gems_val_lbl: Label
var _gear_left_box: VBoxContainer
var _gear_right_box: VBoxContainer
var _acc_badge_lbl: Label
var _stats_grid: HBoxContainer
var _enter_btn: Button
var _inventory_btn: Button
var _craft_open_btn: Button
var _lobby_toast_lbl: Label
var _regen_ui_accum: float = 0.0

var _arena_panel: Control
var _arena_vp_container: SubViewportContainer
var _arena_vp: SubViewport
var _arena_ctrl: Node3D
var _popups_overlay: Control
var _popups_cache: Array[Dictionary] = []
var _had_popups_prev: bool = false

var _hud_room_lbl: Label
var _hud_wave_lbl: Label
var _hud_hp_bar: ProgressBar
var _hud_hp_lbl: Label
var _hud_shield_lbl: Label
var _hud_pending_lbl: Label
var _hud_skills_box: HBoxContainer
var _hud_pause_btn: Button
var _hud_exit_btn: Button
var _boss_bar_box: PanelContainer
var _boss_hp_bar: ProgressBar
var _boss_name_lbl: Label

var _joystick_zone: Control
var _joy_base_draw: Control
var _joy_active: bool = false
var _joy_touch_idx: int = -1
var _joy_center: Vector2 = Vector2(180, 260)
var _joy_knob: Vector2 = Vector2(180, 260)

var _pause_overlay: Control
var _pause_skills_lbl: Label
var _confirm_exit_overlay: Control
var _room_clear_overlay: Control
var _clear_title_lbl: Label
var _clear_room_gems_lbl: Label
var _clear_total_gems_lbl: Label
var _clear_continue_btn: Button
var _clear_take_all_btn: Button
var _pending_clear_room_idx: int = 1
var _pending_skill_choices: Array = []

var _skill_overlay: Control
var _skill_cards_box: HBoxContainer
var _result_overlay: Control
var _result_title_lbl: Label
var _result_sub_lbl: Label
var _result_award_lbl: Label
var _result_total_lbl: Label
var _craft_overlay: Control
var _craft_gems_lbl: Label
var _craft_status_lbl: Label
var _craft_result_card: PanelContainer
var _craft_btn: Button
var _craft_animating: bool = false
var _refill_overlay: Control
var _refill_desc_lbl: Label
var _refill_status_lbl: Label
var _refill_confirm_btn: Button
var _refill_market_btn: Button
var _standalone_lord_modal: CanvasLayer = null

# HUD güncelleme önbelleği
var _last_hud_room: int = -1
var _last_hud_wave: int = -1
var _last_hud_total_waves: int = -1
var _last_hud_hp: int = -1
var _last_hud_max_hp: int = -1
var _last_hud_shield: int = -1
var _last_hud_gems: int = -1
var _last_hud_gate: int = -1
var _last_hud_skills_sig: String = "__init__"
var _sb_exit_safe: StyleBoxFlat
var _sb_exit_retreat: StyleBoxFlat


func _ready() -> void:
	layer = 125
	_build_ui()
	var lm := _lord_mgr()
	if lm != null and lm.has_signal("lord_changed") and not lm.lord_changed.is_connected(_refresh_lobby):
		lm.lord_changed.connect(_refresh_lobby)
	if not _opened_explicitly:
		hide()


func _exit_tree() -> void:
	_set_realtime_fps(false)


func _lord_mgr() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("LordManager") if loop is SceneTree else null


func _set_realtime_fps(active: bool) -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var gc := (loop as SceneTree).root.get_node_or_null("GameClock")
		if gc != null and gc.has_method("set_realtime_action_active"):
			gc.call("set_realtime_action_active", active)


func open_modal() -> void:
	_opened_explicitly = true
	_build_ui()
	_set_realtime_fps(true)
	_show_lobby_view()
	_refresh_lobby()
	show()


func close_modal() -> void:
	_opened_explicitly = false
	_set_realtime_fps(false)
	if _in_arena and not _run_claimed:
		if _arena_ctrl != null:
			_finalize_run("early_exit", int(_arena_ctrl.rooms_cleared), int(_arena_ctrl.pending_gems), false)
	if _arena_ctrl != null:
		_arena_ctrl.stop_run()
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_in_arena = false
	_joy_active = false
	_joy_touch_idx = -1
	hide()
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	var dt := minf(delta, 0.05)
	if not _in_arena:
		_lobby_fx_time += dt
		if _hero_stage_rect != null and _hero_stage_rect.size.x > 0.0:
			_hero_stage_rect.pivot_offset = _hero_stage_rect.size * 0.5
			var s := 1.0 + 0.011 * sin(_lobby_fx_time * 1.75)
			_hero_stage_rect.scale = Vector2(s, s)
		if _lobby_fx_overlay != null:
			for em in _embers:
				em["y"] = float(em["y"]) - float(em["vy"]) * dt
				em["x"] = float(em["x"]) + sin(_lobby_fx_time * 2.0 + float(em["phase"])) * 14.0 * dt
				if float(em["y"]) < -20.0:
					em["y"] = 1880.0
					em["x"] = randf_range(60.0, 1020.0)
			_lobby_fx_overlay.queue_redraw()
		_regen_ui_accum += delta
		if _regen_ui_accum >= 1.0:
			_regen_ui_accum = 0.0
			_update_energy_labels_tick()
	elif _arena_ctrl != null and _popups_overlay != null:
		_popups_cache = _arena_ctrl.get_floating_popups_2d()
		var has_now := not _popups_cache.is_empty()
		if has_now or _had_popups_prev:
			_popups_overlay.queue_redraw()
		_had_popups_prev = has_now


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_sb_exit_safe = _make_card_sb(Color(0.14, 0.44, 0.22, 0.98), Color(0.56, 0.96, 0.48), 2, 12)
	_sb_exit_retreat = _make_card_sb(Color(0.48, 0.12, 0.16, 0.98), Color(0.95, 0.56, 0.46), 2, 12)

	_root_ctrl = Control.new()
	_root_ctrl.name = "LordHuntRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	for i in range(18):
		_embers.append({
			"x": randf_range(70.0, 1010.0),
			"y": randf_range(260.0, 1820.0),
			"vy": randf_range(28.0, 62.0),
			"r": randf_range(2.5, 5.5),
			"phase": randf_range(0.0, TAU),
		})

	_build_lobby_ui()
	_build_arena_ui()
	_build_pause_overlay()
	_build_confirm_exit_overlay()
	_build_room_clear_overlay()
	_build_skill_overlay()
	_build_result_overlay()
	_build_craft_overlay()
	_build_refill_overlay()


func _make_card_sb(bg: Color, border: Color, bw: int = 2, radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(12)
	return sb


func _make_tex_btn(btn: Button, tex: Texture2D, fnt: Font, fsize: int, fcol: Color = Color(1.0, 0.97, 0.88), pad_v: int = 10) -> void:
	var n_sb := StyleBoxTexture.new()
	n_sb.texture = tex
	n_sb.set_content_margin_all(12)
	n_sb.content_margin_top = float(pad_v)
	n_sb.content_margin_bottom = float(pad_v + 6)
	var h_sb := n_sb.duplicate() as StyleBoxTexture
	h_sb.modulate_color = Color(1.12, 1.08, 1.04)
	var p_sb := n_sb.duplicate() as StyleBoxTexture
	p_sb.modulate_color = Color(0.84, 0.80, 0.78)
	var d_sb := n_sb.duplicate() as StyleBoxTexture
	d_sb.modulate_color = Color(0.45, 0.45, 0.48, 0.85)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", fsize)
	btn.add_theme_color_override("font_color", fcol)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.90, 0.76))
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.75, 0.78))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.03, 0.02, 0.96))
	btn.add_theme_constant_override("outline_size", 5)


func _style_label_outline(lbl: Label, col: Color, sz: int, fnt: Font = FontCinzelBold) -> void:
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06, 0.94))
	lbl.add_theme_constant_override("outline_size", 4)


func _build_lobby_ui() -> void:
	_lobby_panel = Control.new()
	_lobby_panel.name = "LobbyPanel"
	_lobby_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_panel.clip_contents = true
	_root_ctrl.add_child(_lobby_panel)

	# 1) AAA 3D Kahraman Sahne Arka Planı (sıfır 3D SubViewport yükü, 60 FPS akıcı)
	_hero_stage_rect = TextureRect.new()
	_hero_stage_rect.name = "HeroStageBg"
	_hero_stage_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_stage_rect.texture = TexHeroStage
	_hero_stage_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_stage_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hero_stage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_panel.add_child(_hero_stage_rect)

	# Hafif altın köz parçacıkları
	_lobby_fx_overlay = Control.new()
	_lobby_fx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_fx_overlay.draw.connect(_draw_lobby_fx)
	_lobby_panel.add_child(_lobby_fx_overlay)

	var outer_vb := VBoxContainer.new()
	outer_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_vb.offset_left = 22
	outer_vb.offset_top = 56
	outer_vb.offset_right = -22
	outer_vb.offset_bottom = -28
	outer_vb.add_theme_constant_override("separation", 10)
	_lobby_panel.add_child(outer_vb)

	# Üst Archero Başlık Barı
	var hdr_card := PanelContainer.new()
	hdr_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.07, 0.05, 0.10, 0.88), Color(0.92, 0.72, 0.28, 0.90), 2, 18))
	outer_vb.add_child(hdr_card)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	hdr_card.add_child(top_hb)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(58, 58)
	ico.texture = TexBtnIcon
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_hb.add_child(ico)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_child(title_vb)

	var title_lbl := Label.new()
	title_lbl.text = tr("hunt.title")
	_style_label_outline(title_lbl, Color(1.0, 0.86, 0.40), 32, FontCinzelBold)
	title_vb.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = tr("hunt.subtitle")
	sub_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	sub_lbl.add_theme_font_size_override("font_size", 17)
	sub_lbl.add_theme_color_override("font_color", Color(0.84, 0.85, 0.94))
	title_vb.add_child(sub_lbl)

	var close_btn := Button.new()
	close_btn.name = "BtnCloseLobby"
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(56, 56)
	close_btn.add_theme_font_override("font", FontNunitoBold)
	close_btn.add_theme_font_size_override("font_size", 26)
	close_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.90))
	close_btn.add_theme_color_override("font_hover_color", Color.WHITE)
	close_btn.add_theme_stylebox_override("normal", _make_card_sb(Color(0.44, 0.11, 0.14, 0.96), Color(0.96, 0.62, 0.34), 2, 14))
	close_btn.pressed.connect(close_modal)
	top_hb.add_child(close_btn)

	# Enerji & Değerli Taş Kapsülleri
	var res_hb := HBoxContainer.new()
	res_hb.add_theme_constant_override("separation", 12)
	outer_vb.add_child(res_hb)

	var e_card := PanelContainer.new()
	e_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.06, 0.09, 0.15, 0.90), Color(0.32, 0.74, 0.98, 0.88), 2, 16))
	res_hb.add_child(e_card)
	var e_vb := VBoxContainer.new()
	e_vb.add_theme_constant_override("separation", 5)
	e_card.add_child(e_vb)

	var e_top := HBoxContainer.new()
	e_vb.add_child(e_top)
	var e_hdr := Label.new()
	e_hdr.text = "⚡ " + tr("hunt.energy_label")
	e_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label_outline(e_hdr, Color(0.68, 0.92, 1.0), 18, FontNunitoBold)
	e_top.add_child(e_hdr)

	_energy_val_lbl = Label.new()
	_energy_val_lbl.text = "100 / 100"
	_style_label_outline(_energy_val_lbl, Color(1.0, 0.98, 0.92), 21, FontNunitoBold)
	e_top.add_child(_energy_val_lbl)

	_energy_bar = ProgressBar.new()
	_energy_bar.custom_minimum_size = Vector2(0, 14)
	_energy_bar.max_value = 100.0
	_energy_bar.value = 100.0
	_energy_bar.show_percentage = false
	var eb_bg := StyleBoxFlat.new(); eb_bg.bg_color = Color(0.04, 0.05, 0.09, 1.0); eb_bg.set_corner_radius_all(7)
	var eb_fill := StyleBoxFlat.new(); eb_fill.bg_color = Color(0.22, 0.78, 1.0, 1.0); eb_fill.set_corner_radius_all(7)
	_energy_bar.add_theme_stylebox_override("background", eb_bg)
	_energy_bar.add_theme_stylebox_override("fill", eb_fill)
	e_vb.add_child(_energy_bar)

	var e_bot := HBoxContainer.new()
	e_bot.add_theme_constant_override("separation", 8)
	e_vb.add_child(e_bot)

	_energy_regen_lbl = Label.new()
	_energy_regen_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_energy_regen_lbl.text = tr("hunt.energy_full")
	_energy_regen_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	_energy_regen_lbl.add_theme_font_size_override("font_size", 15)
	_energy_regen_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.98))
	e_bot.add_child(_energy_regen_lbl)

	_refill_energy_btn = Button.new()
	_refill_energy_btn.name = "BtnRefillEnergy"
	_refill_energy_btn.custom_minimum_size = Vector2(182, 34)
	_refill_energy_btn.text = tr("hunt.refill_btn_short")
	_refill_energy_btn.add_theme_font_override("font", FontNunitoBold)
	_refill_energy_btn.add_theme_font_size_override("font_size", 15)
	_refill_energy_btn.add_theme_color_override("font_color", Color(0.98, 1.0, 0.94))
	_refill_energy_btn.add_theme_stylebox_override("normal", _make_card_sb(Color(0.14, 0.44, 0.24, 0.98), Color(0.56, 0.96, 0.50), 2, 10))
	_refill_energy_btn.pressed.connect(_open_refill_overlay)
	e_bot.add_child(_refill_energy_btn)

	var g_card := PanelContainer.new()
	g_card.custom_minimum_size = Vector2(276, 0)
	g_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.14, 0.07, 0.10, 0.90), Color(0.98, 0.56, 0.30, 0.92), 2, 16))
	res_hb.add_child(g_card)
	var g_hb := HBoxContainer.new()
	g_hb.add_theme_constant_override("separation", 10)
	g_card.add_child(g_hb)

	var g_ico := TextureRect.new()
	g_ico.custom_minimum_size = Vector2(56, 56)
	g_ico.texture = TexGemIcon
	g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g_hb.add_child(g_ico)

	var g_vb := VBoxContainer.new()
	g_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	g_hb.add_child(g_vb)
	var g_hdr := Label.new()
	g_hdr.text = tr("hunt.gems_label")
	_style_label_outline(g_hdr, Color(1.0, 0.78, 0.54), 17, FontNunitoBold)
	g_vb.add_child(g_hdr)
	_gems_val_lbl = Label.new()
	_gems_val_lbl.text = "0"
	_style_label_outline(_gems_val_lbl, Color(1.0, 0.94, 0.68), 30, FontCinzelBold)
	g_vb.add_child(_gems_val_lbl)

	# ORTA ALAN: Kahraman Vitrinini Çevreleyen Sol & Sağ Ekipman Yuvaları (Archero Stili!)
	var hero_row := HBoxContainer.new()
	hero_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vb.add_child(hero_row)

	_gear_left_box = VBoxContainer.new()
	_gear_left_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_gear_left_box.add_theme_constant_override("separation", 14)
	_gear_left_box.custom_minimum_size = Vector2(106, 0)
	hero_row.add_child(_gear_left_box)

	var hero_spacer := Control.new()
	hero_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_row.add_child(hero_spacer)

	_gear_right_box = VBoxContainer.new()
	_gear_right_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_gear_right_box.add_theme_constant_override("separation", 14)
	_gear_right_box.custom_minimum_size = Vector2(106, 0)
	hero_row.add_child(_gear_right_box)

	_acc_badge_lbl = Label.new()
	_acc_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_outline(_acc_badge_lbl, Color(0.84, 0.72, 1.0), 17, FontNunitoBold)
	outer_vb.add_child(_acc_badge_lbl)

	# Alt Savaş İstatistik Şeridi (Ekipmandan hesaplanan gerçek güç değerleri)
	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.06, 0.05, 0.10, 0.92), Color(0.92, 0.72, 0.28, 0.85), 2, 16))
	outer_vb.add_child(stats_card)
	_stats_grid = HBoxContainer.new()
	_stats_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	_stats_grid.add_theme_constant_override("separation", 20)
	stats_card.add_child(_stats_grid)

	var rules_lbl := Label.new()
	rules_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules_lbl.text = tr("hunt.lobby_rules")
	_style_label_outline(rules_lbl, Color(0.92, 0.90, 0.82), 16, FontNunitoSemiBold)
	outer_vb.add_child(rules_lbl)

	_lobby_toast_lbl = Label.new()
	_lobby_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_toast_lbl.text = ""
	_style_label_outline(_lobby_toast_lbl, Color(1.0, 0.44, 0.38), 19, FontNunitoBold)
	outer_vb.add_child(_lobby_toast_lbl)

	# Alt Butonlar: Odaya Gir (Tam genişlik) + Envanter & Taş Birleştir (Yan yana)
	var act_vb := VBoxContainer.new()
	act_vb.add_theme_constant_override("separation", 10)
	outer_vb.add_child(act_vb)

	_enter_btn = Button.new()
	_enter_btn.name = "BtnEnterHunt"
	_enter_btn.custom_minimum_size = Vector2(0, 104)
	_enter_btn.text = tr("hunt.enter_room_btn")
	_make_tex_btn(_enter_btn, TexBtnPlay, FontCinzelBold, 28, Color(1.0, 0.96, 0.86), 14)
	_enter_btn.pressed.connect(_on_enter_hunt_pressed)
	act_vb.add_child(_enter_btn)

	var sub_act_hb := HBoxContainer.new()
	sub_act_hb.add_theme_constant_override("separation", 12)
	act_vb.add_child(sub_act_hb)

	_inventory_btn = Button.new()
	_inventory_btn.name = "BtnHuntInventory"
	_inventory_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inventory_btn.custom_minimum_size = Vector2(0, 86)
	_inventory_btn.text = tr("hunt.lobby.inventory_btn")
	_make_tex_btn(_inventory_btn, TexBtnEmerald, FontCinzelBold, 22, Color(0.98, 1.0, 0.94), 10)
	_inventory_btn.pressed.connect(_on_open_inventory_pressed)
	sub_act_hb.add_child(_inventory_btn)

	_craft_open_btn = Button.new()
	_craft_open_btn.name = "BtnOpenForge"
	_craft_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_open_btn.custom_minimum_size = Vector2(0, 86)
	_craft_open_btn.text = tr("hunt.forge_open_btn")
	_make_tex_btn(_craft_open_btn, TexBtnRoyal, FontNunitoBold, 19, Color(0.96, 0.92, 1.0), 10)
	_craft_open_btn.pressed.connect(_open_craft_overlay)
	sub_act_hb.add_child(_craft_open_btn)


func _draw_lobby_fx() -> void:
	if _lobby_fx_overlay == null:
		return
	for em in _embers:
		var pos := Vector2(float(em["x"]), float(em["y"]))
		var r := float(em["r"])
		var pulse := 0.45 + 0.40 * sin(_lobby_fx_time * 3.0 + float(em["phase"]))
		_lobby_fx_overlay.draw_circle(pos, r * 1.9, Color(1.0, 0.56, 0.16, 0.18 * pulse))
		_lobby_fx_overlay.draw_circle(pos, r, Color(1.0, 0.84, 0.36, 0.72 * pulse))


func _build_arena_ui() -> void:
	_arena_panel = Control.new()
	_arena_panel.name = "ArenaPanel"
	_arena_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arena_panel.hide()
	_root_ctrl.add_child(_arena_panel)

	_arena_vp_container = SubViewportContainer.new()
	_arena_vp_container.name = "ArenaViewportContainer"
	_arena_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_arena_vp_container.stretch = true
	_arena_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_panel.add_child(_arena_vp_container)

	_arena_vp = SubViewport.new()
	_arena_vp.name = "ArenaSubViewport"
	_arena_vp.own_world_3d = true
	var is_mob := OS.get_name() == "iOS" or OS.get_name() == "Android"
	_arena_vp.msaa_3d = Viewport.MSAA_DISABLED if is_mob else Viewport.MSAA_2X
	_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_arena_vp_container.add_child(_arena_vp)

	_arena_ctrl = ArenaCtrlScript.new()
	_arena_ctrl.name = "ArenaController"
	_arena_vp.add_child(_arena_ctrl)
	_arena_ctrl.hud_updated.connect(_on_arena_hud_updated)
	_arena_ctrl.room_cleared.connect(_on_arena_room_cleared)
	_arena_ctrl.gate_opened.connect(_on_arena_gate_opened)
	_arena_ctrl.run_finished.connect(_on_arena_run_finished)

	_popups_overlay = Control.new()
	_popups_overlay.name = "PopupsOverlay"
	_popups_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popups_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups_overlay.draw.connect(_draw_popups_overlay)
	_arena_panel.add_child(_popups_overlay)

	# ÜST ARCHERO HEADER
	var hud_panel := PanelContainer.new()
	hud_panel.name = "HuntTopHeader"
	hud_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_panel.offset_left = 12
	hud_panel.offset_top = 46
	hud_panel.offset_right = -12
	hud_panel.offset_bottom = 204
	hud_panel.add_theme_stylebox_override("panel", _make_card_sb(Color(0.06, 0.05, 0.10, 0.90), Color(0.92, 0.72, 0.28, 0.90), 2, 16))
	_arena_panel.add_child(hud_panel)

	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 6)
	hud_panel.add_child(hvb)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	hvb.add_child(r1)

	_hud_pause_btn = Button.new()
	_hud_pause_btn.name = "BtnPauseHunt"
	_hud_pause_btn.custom_minimum_size = Vector2(148, 48)
	_hud_pause_btn.text = "⏸ " + tr("hunt.hud.pause")
	_hud_pause_btn.add_theme_font_override("font", FontNunitoBold)
	_hud_pause_btn.add_theme_font_size_override("font_size", 18)
	_hud_pause_btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_hud_pause_btn.add_theme_stylebox_override("normal", _make_card_sb(Color(0.14, 0.22, 0.38, 0.96), Color(0.56, 0.78, 0.98), 2, 12))
	_hud_pause_btn.pressed.connect(_on_hud_pause_pressed)
	r1.add_child(_hud_pause_btn)

	var mid_title_vb := VBoxContainer.new()
	mid_title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_title_vb.add_theme_constant_override("separation", 0)
	r1.add_child(mid_title_vb)

	_hud_room_lbl = Label.new()
	_hud_room_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_room_lbl.text = tr("hunt.hud.room") % [1, 5]
	_style_label_outline(_hud_room_lbl, Color(1.0, 0.86, 0.40), 21, FontCinzelBold)
	mid_title_vb.add_child(_hud_room_lbl)

	_hud_wave_lbl = Label.new()
	_hud_wave_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_wave_lbl.text = tr("hunt.hud.wave") % [1, 3]
	_style_label_outline(_hud_wave_lbl, Color(0.84, 0.92, 1.0), 16, FontNunitoBold)
	mid_title_vb.add_child(_hud_wave_lbl)

	var pgem_ico := TextureRect.new()
	pgem_ico.custom_minimum_size = Vector2(32, 32)
	pgem_ico.texture = TexGemIcon
	pgem_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pgem_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r1.add_child(pgem_ico)

	_hud_pending_lbl = Label.new()
	_hud_pending_lbl.text = "0"
	_style_label_outline(_hud_pending_lbl, Color(1.0, 0.84, 0.44), 23, FontCinzelBold)
	r1.add_child(_hud_pending_lbl)

	_hud_exit_btn = Button.new()
	_hud_exit_btn.name = "BtnExitHunt"
	_hud_exit_btn.custom_minimum_size = Vector2(158, 48)
	_hud_exit_btn.text = "✕ " + tr("hunt.hud.exit_mini")
	_hud_exit_btn.add_theme_font_override("font", FontNunitoBold)
	_hud_exit_btn.add_theme_font_size_override("font_size", 18)
	_hud_exit_btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.94))
	_hud_exit_btn.add_theme_stylebox_override("normal", _sb_exit_retreat)
	_hud_exit_btn.pressed.connect(_on_hud_exit_pressed)
	r1.add_child(_hud_exit_btn)

	# Lord Can Barı
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	hvb.add_child(r2)

	_hud_hp_bar = ProgressBar.new()
	_hud_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_hp_bar.custom_minimum_size = Vector2(0, 22)
	_hud_hp_bar.show_percentage = false
	var hbg := StyleBoxFlat.new(); hbg.bg_color = Color(0.16, 0.06, 0.08, 1.0); hbg.set_corner_radius_all(8)
	var hfl := StyleBoxFlat.new(); hfl.bg_color = Color(0.24, 0.84, 0.44, 1.0); hfl.set_corner_radius_all(8)
	_hud_hp_bar.add_theme_stylebox_override("background", hbg)
	_hud_hp_bar.add_theme_stylebox_override("fill", hfl)
	r2.add_child(_hud_hp_bar)

	_hud_hp_lbl = Label.new()
	_hud_hp_lbl.text = "360 / 360"
	_style_label_outline(_hud_hp_lbl, Color(0.94, 0.99, 0.94), 18, FontNunitoBold)
	r2.add_child(_hud_hp_lbl)

	_hud_shield_lbl = Label.new()
	_hud_shield_lbl.text = ""
	_style_label_outline(_hud_shield_lbl, Color(0.48, 0.88, 1.0), 18, FontNunitoBold)
	r2.add_child(_hud_shield_lbl)

	_hud_skills_box = HBoxContainer.new()
	_hud_skills_box.add_theme_constant_override("separation", 8)
	hvb.add_child(_hud_skills_box)

	# Boss Can Çubuğu (Oda 5)
	_boss_bar_box = PanelContainer.new()
	_boss_bar_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_bar_box.offset_left = 42
	_boss_bar_box.offset_top = 214
	_boss_bar_box.offset_right = -42
	_boss_bar_box.offset_bottom = 282
	_boss_bar_box.add_theme_stylebox_override("panel", _make_card_sb(Color(0.18, 0.06, 0.10, 0.92), Color(0.95, 0.34, 0.28), 2, 12))
	_boss_bar_box.hide()
	_arena_panel.add_child(_boss_bar_box)
	var bvb := VBoxContainer.new()
	_boss_bar_box.add_child(bvb)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.text = tr("hunt.enemy.dark_knight")
	_style_label_outline(_boss_name_lbl, Color(1.0, 0.65, 0.58), 20, FontCinzelBold)
	bvb.add_child(_boss_name_lbl)
	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 18)
	_boss_hp_bar.show_percentage = false
	var bfl := StyleBoxFlat.new(); bfl.bg_color = Color(0.90, 0.20, 0.22, 1.0); bfl.set_corner_radius_all(6)
	_boss_hp_bar.add_theme_stylebox_override("background", hbg)
	_boss_hp_bar.add_theme_stylebox_override("fill", bfl)
	bvb.add_child(_boss_hp_bar)

	# Sanal Joystick
	_joystick_zone = Control.new()
	_joystick_zone.name = "VirtualJoystick"
	_joystick_zone.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_joystick_zone.anchor_top = 0.56
	_joystick_zone.offset_left = 0; _joystick_zone.offset_right = 0; _joystick_zone.offset_top = 0; _joystick_zone.offset_bottom = 0
	_joystick_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	_joystick_zone.gui_input.connect(_on_joystick_gui_input)
	_arena_panel.add_child(_joystick_zone)

	_joy_base_draw = Control.new()
	_joy_base_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_joy_base_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base_draw.draw.connect(_draw_joystick)
	_joystick_zone.add_child(_joy_base_draw)


func _draw_popups_overlay() -> void:
	if _popups_overlay == null or _popups_cache.is_empty():
		return
	var fnt: Font = FontNunitoBold if FontNunitoBold != null else ThemeDB.fallback_font
	if fnt == null:
		return
	for p in _popups_cache:
		var sp: Vector2 = p["screen_pos"]
		var txt: String = str(p["text"])
		var col: Color = p["color"]
		var sz := int(round(22.0 * float(p.get("scale", 1.0))))
		_popups_overlay.draw_string(fnt, sp + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, Color(0, 0, 0, col.a * 0.85))
		_popups_overlay.draw_string(fnt, sp, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, col)


func _draw_joystick() -> void:
	if _joy_base_draw == null:
		return
	var c := _joy_center if _joy_active else Vector2(180.0, _joy_base_draw.size.y - 165.0)
	var k := _joy_knob if _joy_active else c
	var base_a := 0.88 if _joy_active else 0.42
	_joy_base_draw.draw_circle(c, 82.0, Color(0.08, 0.07, 0.12, 0.46 * base_a))
	_joy_base_draw.draw_arc(c, 82.0, 0.0, TAU, 36, Color(0.95, 0.78, 0.34, 0.82 * base_a), 3.0)
	_joy_base_draw.draw_circle(k, 36.0, Color(0.95, 0.78, 0.36, 0.88 * base_a))
	_joy_base_draw.draw_arc(k, 36.0, 0.0, TAU, 24, Color(1.0, 0.96, 0.84, 0.96 * base_a), 2.5)


func _on_joystick_gui_input(event: InputEvent) -> void:
	if not _in_arena or _arena_ctrl == null:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _joy_touch_idx == -1:
			_joy_touch_idx = st.index
			_joy_active = true
			_joy_center = st.position
			_joy_knob = st.position
			_update_joystick_vec(st.position)
		elif not st.pressed and st.index == _joy_touch_idx:
			_reset_joystick()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _joy_active and sd.index == _joy_touch_idx:
			_update_joystick_vec(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_joy_active = true
				_joy_touch_idx = 0
				_joy_center = mb.position
				_joy_knob = mb.position
				_update_joystick_vec(mb.position)
			else:
				_reset_joystick()
	elif event is InputEventMouseMotion and _joy_active and _joy_touch_idx == 0:
		_update_joystick_vec((event as InputEventMouseMotion).position)


func _update_joystick_vec(local_pos: Vector2) -> void:
	var max_r := 76.0
	var diff := local_pos - _joy_center
	if diff.length() > max_r:
		diff = diff.normalized() * max_r
	_joy_knob = _joy_center + diff
	var norm := diff / max_r
	if norm.length() < 0.08:
		norm = Vector2.ZERO
	_arena_ctrl.set_input_vector(norm)
	_joy_base_draw.queue_redraw()


func _reset_joystick() -> void:
	_joy_active = false
	_joy_touch_idx = -1
	if _arena_ctrl != null:
		_arena_ctrl.set_input_vector(Vector2.ZERO)
	if _joy_base_draw != null:
		_joy_base_draw.queue_redraw()


func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.hide()
	_root_ctrl.add_child(_pause_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.06, 0.82)
	_pause_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -400; pc.offset_top = -340; pc.offset_right = 400; pc.offset_bottom = 340
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.08, 0.07, 0.13, 0.98), Color(0.95, 0.78, 0.34, 0.96), 3, 24))
	_pause_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	pc.add_child(vb)

	var ttl := Label.new()
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.text = tr("hunt.pause.title")
	_style_label_outline(ttl, Color(1.0, 0.86, 0.42), 34, FontCinzelBold)
	vb.add_child(ttl)

	_pause_skills_lbl = Label.new()
	_pause_skills_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_skills_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_skills_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	_pause_skills_lbl.add_theme_font_size_override("font_size", 20)
	_pause_skills_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.96))
	vb.add_child(_pause_skills_lbl)

	var res_btn := Button.new()
	res_btn.name = "BtnResumeHunt"
	res_btn.custom_minimum_size = Vector2(420, 88)
	res_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	res_btn.text = tr("hunt.pause.resume")
	_make_tex_btn(res_btn, TexBtnEmerald, FontCinzelBold, 26, Color(0.98, 1.0, 0.94), 10)
	res_btn.pressed.connect(_on_resume_hunt_pressed)
	vb.add_child(res_btn)

	var ext_btn := Button.new()
	ext_btn.name = "BtnPauseExitHunt"
	ext_btn.custom_minimum_size = Vector2(420, 82)
	ext_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ext_btn.text = tr("hunt.pause.exit_btn")
	_make_tex_btn(ext_btn, TexBtnPlay, FontNunitoBold, 23, Color(1.0, 0.96, 0.92), 10)
	ext_btn.pressed.connect(func():
		_pause_overlay.hide()
		_confirm_exit_run()
	)
	vb.add_child(ext_btn)


func _build_confirm_exit_overlay() -> void:
	_confirm_exit_overlay = Control.new()
	_confirm_exit_overlay.name = "ConfirmExitOverlay"
	_confirm_exit_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_exit_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_exit_overlay.hide()
	_root_ctrl.add_child(_confirm_exit_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.06, 0.84)
	_confirm_exit_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -410; pc.offset_top = -240; pc.offset_right = 410; pc.offset_bottom = 240
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.11, 0.08, 0.14, 0.98), Color(0.95, 0.56, 0.42, 0.96), 3, 24))
	_confirm_exit_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	pc.add_child(vb)

	var ttl := Label.new()
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.text = tr("hunt.confirm_exit.title")
	_style_label_outline(ttl, Color(1.0, 0.84, 0.44), 30, FontCinzelBold)
	vb.add_child(ttl)

	var d_l := Label.new()
	d_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_l.text = tr("hunt.confirm_exit.desc")
	d_l.add_theme_font_override("font", FontNunitoSemiBold)
	d_l.add_theme_font_size_override("font_size", 20)
	d_l.add_theme_color_override("font_color", Color(0.90, 0.90, 0.96))
	vb.add_child(d_l)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)

	var stay_btn := Button.new()
	stay_btn.custom_minimum_size = Vector2(300, 78)
	stay_btn.text = tr("hunt.pause.resume")
	_make_tex_btn(stay_btn, TexBtnEmerald, FontNunitoBold, 22, Color(0.98, 1.0, 0.94), 8)
	stay_btn.pressed.connect(func():
		_confirm_exit_overlay.hide()
		if _arena_ctrl != null:
			_arena_ctrl.set_paused(false)
	)
	hb.add_child(stay_btn)

	var go_btn := Button.new()
	go_btn.custom_minimum_size = Vector2(300, 78)
	go_btn.text = tr("hunt.pause.exit_btn")
	_make_tex_btn(go_btn, TexBtnPlay, FontNunitoBold, 21, Color(1.0, 0.96, 0.92), 8)
	go_btn.pressed.connect(func():
		_confirm_exit_overlay.hide()
		_confirm_exit_run()
	)
	hb.add_child(go_btn)


func _build_room_clear_overlay() -> void:
	_room_clear_overlay = Control.new()
	_room_clear_overlay.name = "RoomClearOverlay"
	_room_clear_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_room_clear_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_room_clear_overlay.hide()
	_root_ctrl.add_child(_room_clear_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.06, 0.86)
	_room_clear_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -450; pc.offset_top = -470; pc.offset_right = 450; pc.offset_bottom = 470
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.09, 0.07, 0.14, 0.98), Color(0.98, 0.78, 0.30, 0.98), 3, 26))
	_room_clear_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	pc.add_child(vb)

	var chest_ico := TextureRect.new()
	chest_ico.custom_minimum_size = Vector2(180, 180)
	chest_ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chest_ico.texture = TexChestReward
	chest_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chest_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(chest_ico)

	_clear_title_lbl = Label.new()
	_clear_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_outline(_clear_title_lbl, Color(1.0, 0.88, 0.38), 34, FontCinzelBold)
	vb.add_child(_clear_title_lbl)

	var loot_card := PanelContainer.new()
	loot_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.14, 0.08, 0.12, 0.94), Color(0.96, 0.56, 0.30, 0.92), 2, 16))
	vb.add_child(loot_card)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 8)
	loot_card.add_child(lvb)

	var lr1 := HBoxContainer.new()
	lr1.alignment = BoxContainer.ALIGNMENT_CENTER
	lr1.add_theme_constant_override("separation", 10)
	lvb.add_child(lr1)
	var gi1 := TextureRect.new()
	gi1.custom_minimum_size = Vector2(40, 40)
	gi1.texture = TexGemIcon
	gi1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gi1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lr1.add_child(gi1)
	_clear_room_gems_lbl = Label.new()
	_style_label_outline(_clear_room_gems_lbl, Color(0.54, 0.98, 0.62), 24, FontNunitoBold)
	lr1.add_child(_clear_room_gems_lbl)

	_clear_total_gems_lbl = Label.new()
	_clear_total_gems_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_outline(_clear_total_gems_lbl, Color(1.0, 0.90, 0.52), 26, FontCinzelBold)
	lvb.add_child(_clear_total_gems_lbl)

	var warn_card := PanelContainer.new()
	warn_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.24, 0.07, 0.09, 0.92), Color(0.98, 0.42, 0.36, 0.90), 2, 14))
	vb.add_child(warn_card)
	var warn_lbl := Label.new()
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warn_lbl.text = "⚠ " + tr("hunt.clear.risk_warning")
	warn_lbl.add_theme_font_override("font", FontNunitoBold)
	warn_lbl.add_theme_font_size_override("font_size", 19)
	warn_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.78))
	warn_card.add_child(warn_lbl)

	_clear_continue_btn = Button.new()
	_clear_continue_btn.name = "BtnContinueHunt"
	_clear_continue_btn.custom_minimum_size = Vector2(0, 96)
	_make_tex_btn(_clear_continue_btn, TexBtnEmerald, FontCinzelBold, 25, Color(0.98, 1.0, 0.94), 12)
	_clear_continue_btn.pressed.connect(_on_clear_continue_pressed)
	vb.add_child(_clear_continue_btn)

	_clear_take_all_btn = Button.new()
	_clear_take_all_btn.name = "BtnTakeAllExit"
	_clear_take_all_btn.custom_minimum_size = Vector2(0, 88)
	_clear_take_all_btn.text = tr("hunt.clear.take_all_btn")
	_make_tex_btn(_clear_take_all_btn, TexBtnRoyal, FontNunitoBold, 22, Color(0.98, 0.94, 1.0), 10)
	_clear_take_all_btn.pressed.connect(_on_clear_take_all_pressed)
	vb.add_child(_clear_take_all_btn)


func _on_clear_continue_pressed() -> void:
	_room_clear_overlay.hide()
	_open_skill_selection(_pending_skill_choices)


func _on_clear_take_all_pressed() -> void:
	_room_clear_overlay.hide()
	_confirm_exit_run()


func _build_skill_overlay() -> void:
	_skill_overlay = Control.new()
	_skill_overlay.name = "SkillOverlay"
	_skill_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_skill_overlay.hide()
	_root_ctrl.add_child(_skill_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.05, 0.88)
	_skill_overlay.add_child(dim)

	var center_vb := VBoxContainer.new()
	center_vb.set_anchors_preset(Control.PRESET_CENTER)
	center_vb.offset_left = -500; center_vb.offset_top = -420; center_vb.offset_right = 500; center_vb.offset_bottom = 420
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.add_theme_constant_override("separation", 18)
	_skill_overlay.add_child(center_vb)

	var hdr_card := PanelContainer.new()
	hdr_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hdr_card.custom_minimum_size = Vector2(680, 0)
	hdr_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.10, 0.08, 0.16, 0.96), Color(0.98, 0.78, 0.30, 0.96), 3, 20))
	center_vb.add_child(hdr_card)

	var hvb := VBoxContainer.new()
	hvb.alignment = BoxContainer.ALIGNMENT_CENTER
	hvb.add_theme_constant_override("separation", 4)
	hdr_card.add_child(hvb)

	var hdr := Label.new()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.text = tr("hunt.skill.choose_title")
	_style_label_outline(hdr, Color(1.0, 0.88, 0.40), 34, FontCinzelBold)
	hvb.add_child(hdr)

	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = tr("hunt.skill.subtitle")
	sub.add_theme_font_override("font", FontNunitoSemiBold)
	sub.add_theme_font_size_override("font_size", 19)
	sub.add_theme_color_override("font_color", Color(0.86, 0.88, 0.96))
	hvb.add_child(sub)

	_skill_cards_box = HBoxContainer.new()
	_skill_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_skill_cards_box.add_theme_constant_override("separation", 18)
	center_vb.add_child(_skill_cards_box)


func _build_result_overlay() -> void:
	_result_overlay = Control.new()
	_result_overlay.name = "ResultOverlay"
	_result_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_overlay.hide()
	_root_ctrl.add_child(_result_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.05, 0.86)
	_result_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -430; pc.offset_top = -410; pc.offset_right = 430; pc.offset_bottom = 410
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.09, 0.07, 0.14, 0.98), Color(0.96, 0.78, 0.34, 0.96), 3, 24))
	_result_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	pc.add_child(vb)

	var ch_r := TextureRect.new()
	ch_r.custom_minimum_size = Vector2(150, 150)
	ch_r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ch_r.texture = TexChestReward
	ch_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ch_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(ch_r)

	_result_title_lbl = Label.new()
	_result_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title_lbl.add_theme_font_override("font", FontCinzelBold)
	_result_title_lbl.add_theme_font_size_override("font_size", 34)
	vb.add_child(_result_title_lbl)

	_result_sub_lbl = Label.new()
	_result_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_sub_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	_result_sub_lbl.add_theme_font_size_override("font_size", 21)
	_result_sub_lbl.add_theme_color_override("font_color", Color(0.90, 0.90, 0.96))
	vb.add_child(_result_sub_lbl)

	var g_row := HBoxContainer.new()
	g_row.alignment = BoxContainer.ALIGNMENT_CENTER
	g_row.add_theme_constant_override("separation", 14)
	vb.add_child(g_row)

	var r_gem := TextureRect.new()
	r_gem.custom_minimum_size = Vector2(64, 64)
	r_gem.texture = TexGemIcon
	r_gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r_gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	g_row.add_child(r_gem)

	_result_award_lbl = Label.new()
	_style_label_outline(_result_award_lbl, Color(1.0, 0.86, 0.42), 34, FontCinzelBold)
	g_row.add_child(_result_award_lbl)

	_result_total_lbl = Label.new()
	_result_total_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_total_lbl.add_theme_font_override("font", FontNunitoBold)
	_result_total_lbl.add_theme_font_size_override("font_size", 22)
	_result_total_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96))
	vb.add_child(_result_total_lbl)

	var ok_btn := Button.new()
	ok_btn.name = "BtnResultReturn"
	ok_btn.custom_minimum_size = Vector2(400, 88)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_btn.text = tr("hunt.result.return_lobby")
	_make_tex_btn(ok_btn, TexBtnEmerald, FontCinzelBold, 25, Color(0.98, 1.0, 0.94), 10)
	ok_btn.pressed.connect(func():
		_result_overlay.hide()
		_show_lobby_view()
		_refresh_lobby()
	)
	vb.add_child(ok_btn)


func _build_craft_overlay() -> void:
	_craft_overlay = Control.new()
	_craft_overlay.name = "ForgeOverlay"
	_craft_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_craft_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_craft_overlay.hide()
	_root_ctrl.add_child(_craft_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.06, 0.86)
	_craft_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -430; pc.offset_top = -450; pc.offset_right = 430; pc.offset_bottom = 450
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.10, 0.08, 0.17, 0.98), Color(0.80, 0.54, 0.98, 0.95), 3, 24))
	_craft_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	pc.add_child(vb)

	var thb := HBoxContainer.new()
	vb.add_child(thb)
	var ttl := Label.new()
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.text = tr("hunt.forge.title")
	_style_label_outline(ttl, Color(0.92, 0.80, 1.0), 30, FontCinzelBold)
	thb.add_child(ttl)
	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.custom_minimum_size = Vector2(54, 54)
	xbtn.add_theme_font_override("font", FontNunitoBold)
	xbtn.add_theme_font_size_override("font_size", 24)
	xbtn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.96))
	xbtn.add_theme_stylebox_override("normal", _make_card_sb(Color(0.32, 0.14, 0.22, 0.95), Color(0.84, 0.56, 0.96), 2, 12))
	xbtn.pressed.connect(func():
		if not _craft_animating:
			_craft_overlay.hide()
			_refresh_lobby()
	)
	thb.add_child(xbtn)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.text = tr("hunt.forge.desc")
	desc.add_theme_font_override("font", FontNunitoSemiBold)
	desc.add_theme_font_size_override("font_size", 21)
	desc.add_theme_color_override("font_color", Color(0.88, 0.86, 0.94))
	vb.add_child(desc)

	var gem_row := HBoxContainer.new()
	gem_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gem_row.add_theme_constant_override("separation", 12)
	vb.add_child(gem_row)
	var gi := TextureRect.new()
	gi.custom_minimum_size = Vector2(72, 72)
	gi.texture = TexGemIcon
	gi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem_row.add_child(gi)
	_craft_gems_lbl = Label.new()
	_style_label_outline(_craft_gems_lbl, Color(1.0, 0.86, 0.44), 32, FontCinzelBold)
	gem_row.add_child(_craft_gems_lbl)

	_craft_status_lbl = Label.new()
	_craft_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_craft_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_craft_status_lbl.text = ""
	_craft_status_lbl.add_theme_font_override("font", FontNunitoBold)
	_craft_status_lbl.add_theme_font_size_override("font_size", 22)
	vb.add_child(_craft_status_lbl)

	_craft_result_card = PanelContainer.new()
	_craft_result_card.add_theme_stylebox_override("panel", _make_card_sb(Color(0.08, 0.06, 0.12, 0.95), Color(0.55, 0.45, 0.72), 2, 16))
	_craft_result_card.custom_minimum_size = Vector2(0, 150)
	vb.add_child(_craft_result_card)

	_craft_btn = Button.new()
	_craft_btn.name = "BtnForgeCraft"
	_craft_btn.custom_minimum_size = Vector2(0, 92)
	_craft_btn.text = tr("hunt.forge.craft_btn")
	_make_tex_btn(_craft_btn, TexBtnRoyal, FontCinzelBold, 26, Color(0.98, 0.95, 1.0), 12)
	_craft_btn.pressed.connect(_on_craft_pressed)
	vb.add_child(_craft_btn)


func _build_refill_overlay() -> void:
	_refill_overlay = Control.new()
	_refill_overlay.name = "RefillOverlay"
	_refill_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_refill_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_refill_overlay.hide()
	_root_ctrl.add_child(_refill_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.06, 0.86)
	_refill_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -430; pc.offset_top = -230; pc.offset_right = 430; pc.offset_bottom = 230
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.08, 0.09, 0.16, 0.98), Color(0.38, 0.86, 0.64, 0.96), 3, 24))
	_refill_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 16)
	pc.add_child(vb)

	var thb := HBoxContainer.new()
	vb.add_child(thb)
	var ttl := Label.new()
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.text = "⚡ " + tr("hunt.refill.title")
	_style_label_outline(ttl, Color(0.54, 0.98, 0.72), 30, FontCinzelBold)
	thb.add_child(ttl)
	var xbtn := Button.new()
	xbtn.name = "BtnCloseRefill"
	xbtn.text = "✕"
	xbtn.custom_minimum_size = Vector2(54, 54)
	xbtn.add_theme_font_override("font", FontNunitoBold)
	xbtn.add_theme_font_size_override("font_size", 24)
	xbtn.add_theme_color_override("font_color", Color(0.98, 0.96, 0.96))
	xbtn.add_theme_stylebox_override("normal", _make_card_sb(Color(0.36, 0.12, 0.18, 0.96), Color(0.92, 0.56, 0.46), 2, 12))
	xbtn.pressed.connect(func(): _refill_overlay.hide())
	thb.add_child(xbtn)

	_refill_desc_lbl = Label.new()
	_refill_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refill_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refill_desc_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	_refill_desc_lbl.add_theme_font_size_override("font_size", 21)
	_refill_desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	vb.add_child(_refill_desc_lbl)

	_refill_status_lbl = Label.new()
	_refill_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_refill_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_refill_status_lbl.text = ""
	_refill_status_lbl.add_theme_font_override("font", FontNunitoBold)
	_refill_status_lbl.add_theme_font_size_override("font_size", 20)
	_refill_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.44))
	vb.add_child(_refill_status_lbl)

	_refill_confirm_btn = Button.new()
	_refill_confirm_btn.name = "BtnConfirmRefill"
	_refill_confirm_btn.custom_minimum_size = Vector2(0, 96)
	_refill_confirm_btn.text = tr("hunt.refill.confirm_btn")
	_make_tex_btn(_refill_confirm_btn, TexBtnEmerald, FontCinzelBold, 24, Color(0.98, 1.0, 0.94), 12)
	_refill_confirm_btn.pressed.connect(_on_confirm_refill_pressed)
	vb.add_child(_refill_confirm_btn)

	_refill_market_btn = Button.new()
	_refill_market_btn.name = "BtnBuyDiamondsRefill"
	_refill_market_btn.custom_minimum_size = Vector2(0, 80)
	_refill_market_btn.text = tr("lord.btn.buy_diamonds")
	_make_tex_btn(_refill_market_btn, TexBtnRoyal, FontNunitoBold, 21, Color(0.98, 0.94, 1.0), 10)
	_refill_market_btn.hide()
	_refill_market_btn.pressed.connect(func():
		_refill_overlay.hide()
		open_diamonds_market_requested.emit()
	)
	vb.add_child(_refill_market_btn)


func _open_refill_overlay() -> void:
	var gs: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("GameState") if Engine.get_main_loop() is SceneTree else null
	var cur_d := 0
	if gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		cur_d = maxi(0, int((gs.get("player") as Dictionary).get("diamonds", 0)))
	_refill_desc_lbl.text = tr("hunt.refill.desc") % cur_d
	_refill_status_lbl.text = ""
	var has_enough := cur_d >= LordHuntModelScript.ENERGY_REFILL_DIAMOND_COST
	_refill_confirm_btn.disabled = not has_enough
	_refill_market_btn.visible = not has_enough
	if not has_enough:
		_refill_status_lbl.text = tr("hunt.err.insufficient_diamonds") % [LordHuntModelScript.ENERGY_REFILL_DIAMOND_COST, cur_d]
	_refill_overlay.show()


func _on_confirm_refill_pressed() -> void:
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("refill_hunt_energy"):
		return
	var res: Dictionary = lm.call("refill_hunt_energy") as Dictionary
	if bool(res.get("ok", false)):
		_refill_overlay.hide()
		_refresh_lobby()
		_lobby_toast_lbl.add_theme_color_override("font_color", Color(0.46, 0.98, 0.58))
		_lobby_toast_lbl.text = tr("hunt.refill.success")
		return
	_refill_status_lbl.text = str(res.get("error", ""))
	if bool(res.get("need_diamonds", false)):
		_refill_confirm_btn.disabled = true
		_refill_market_btn.show()


func _on_open_inventory_pressed() -> void:
	if open_inventory_requested.get_connections().size() > 0:
		open_inventory_requested.emit()
		return
	if _standalone_lord_modal == null or not is_instance_valid(_standalone_lord_modal):
		var lm_script: GDScript = load("res://ui/LordModal.gd")
		_standalone_lord_modal = lm_script.new()
		_standalone_lord_modal.name = "HuntStandaloneLordModal"
		if _standalone_lord_modal.has_signal("closed"):
			_standalone_lord_modal.connect("closed", _refresh_lobby)
		var host := get_parent() if get_parent() != null else self
		host.add_child(_standalone_lord_modal)
	_standalone_lord_modal.layer = 130
	_standalone_lord_modal.call("open_modal")


func _on_hud_pause_pressed() -> void:
	if not _in_arena or _arena_ctrl == null:
		return
	_reset_joystick()
	_arena_ctrl.set_paused(true)
	var sks: Dictionary = _arena_ctrl.skills
	if sks.is_empty():
		_pause_skills_lbl.text = tr("hunt.pause.no_skills")
	else:
		var parts: Array[String] = []
		for sid in sks.keys():
			var sdef: Dictionary = LordHuntModelScript.SKILL_DEFS.get(sid, {})
			parts.append("%s Lv.%d" % [tr(str(sdef.get("name_key", sid))), int(sks[sid])])
		_pause_skills_lbl.text = tr("hunt.pause.active_skills") + "\n" + " · ".join(parts)
	_pause_overlay.show()


func _on_resume_hunt_pressed() -> void:
	_pause_overlay.hide()
	if _arena_ctrl != null:
		_arena_ctrl.set_paused(false)


func _on_hud_exit_pressed() -> void:
	if not _in_arena or _arena_ctrl == null:
		return
	_reset_joystick()
	if _room_cleared_ready_exit:
		_confirm_exit_run()
	else:
		_arena_ctrl.set_paused(true)
		_confirm_exit_overlay.show()


func _confirm_exit_run() -> void:
	if _arena_ctrl == null:
		return
	var rc := int(_arena_ctrl.rooms_cleared)
	var pg := int(_arena_ctrl.pending_gems)
	_arena_ctrl.stop_run()
	_finalize_run("early_exit", rc, pg, true)


func _show_lobby_view() -> void:
	_in_arena = false
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lobby_panel.show()
	_arena_panel.hide()
	_pause_overlay.hide()
	_confirm_exit_overlay.hide()
	_room_clear_overlay.hide()
	_skill_overlay.hide()
	_result_overlay.hide()
	_craft_overlay.hide()
	if _refill_overlay != null:
		_refill_overlay.hide()


func _make_gear_slot_card(slot_key: String, gear: Dictionary) -> Control:
	var ginf: Dictionary = gear.get(slot_key, {}) as Dictionary
	var eq := bool(ginf.get("equipped", false))
	var rar := str(ginf.get("rarity", "common"))
	var b_col := Color(0.40, 0.36, 0.44) if not eq else LordModelScript.rarity_color(rar)
	var bg_col := Color(0.07, 0.06, 0.11, 0.88) if not eq else Color(0.11, 0.09, 0.17, 0.94)

	var btn := Button.new()
	btn.name = "GearSlot_" + slot_key
	btn.custom_minimum_size = Vector2(98, 98)
	btn.text = ""
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb_n := _make_card_sb(bg_col, b_col, 3 if eq else 2, 16)
	var sb_h := _make_card_sb(bg_col.lightened(0.08), b_col.lightened(0.22), 3, 16)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.pressed.connect(_on_open_inventory_pressed)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 4; vb.offset_right = -4; vb.offset_top = 4; vb.offset_bottom = -4
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	btn.add_child(vb)

	var tex_r := TextureRect.new()
	tex_r.custom_minimum_size = Vector2(54, 54)
	tex_r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tex_r.texture = load(LordModelScript.icon_path_for(slot_key))
	tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_r.modulate = Color.WHITE if eq else Color(0.45, 0.45, 0.52, 0.45)
	tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tex_r)

	var pl_lbl := Label.new()
	pl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl_lbl.text = ("+%d" % int(ginf.get("plus", 0))) if eq else "—"
	pl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(pl_lbl, b_col if eq else Color(0.55, 0.56, 0.64), 16, FontNunitoBold)
	vb.add_child(pl_lbl)
	return btn


func _refresh_lobby() -> void:
	if not _ui_built:
		return
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("get_hunt_status"):
		return
	_current_status = lm.call("get_hunt_status") as Dictionary
	var combat: Dictionary = _current_status.get("combat", {}) as Dictionary
	var gear: Dictionary = combat.get("visual_gear", {}) as Dictionary

	_update_energy_labels_tick()
	_gems_val_lbl.text = str(int(_current_status.get("gems", 0)))

	for ch in _gear_left_box.get_children():
		ch.queue_free()
	for ch in _gear_right_box.get_children():
		ch.queue_free()
	for sk_l in ["sword", "helmet", "gloves"]:
		_gear_left_box.add_child(_make_gear_slot_card(sk_l, gear))
	for sk_r in ["shield", "chest", "boots"]:
		_gear_right_box.add_child(_make_gear_slot_card(sk_r, gear))

	var acc_cnt := int(gear.get("accessories_count", 0))
	_acc_badge_lbl.text = ("+%d" % acc_cnt) if acc_cnt > 0 else ""
	_acc_badge_lbl.visible = false

	for ch in _stats_grid.get_children():
		ch.queue_free()
	var stat_items := [
		[tr("hunt.stat.hp"), str(int(combat.get("max_hp", 360)))],
		[tr("hunt.stat.dmg"), str(int(round(float(combat.get("damage", 38.0)))))],
		[tr("hunt.stat.def"), "%d%%" % int(round(float(combat.get("damage_reduction", 0.0)) * 100.0 + float(combat.get("armor", 4.0)) * 0.4))],
		[tr("hunt.stat.atk_spd"), "%.2fx" % float(combat.get("attack_speed", 1.45))],
		[tr("hunt.stat.move_spd"), str(int(round(float(combat.get("move_speed", 295.0)))))],
	]
	for si in stat_items:
		var svb := VBoxContainer.new()
		svb.alignment = BoxContainer.ALIGNMENT_CENTER
		var k_l := Label.new()
		k_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_l.text = si[0]
		k_l.add_theme_font_override("font", FontNunitoSemiBold)
		k_l.add_theme_font_size_override("font_size", 15)
		k_l.add_theme_color_override("font_color", Color(0.76, 0.80, 0.90))
		svb.add_child(k_l)
		var v_l := Label.new()
		v_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v_l.text = si[1]
		_style_label_outline(v_l, Color(1.0, 0.90, 0.48), 22, FontNunitoBold)
		svb.add_child(v_l)
		_stats_grid.add_child(svb)

	_enter_btn.text = tr("hunt.enter_room_btn")
	_enter_btn.disabled = false
	var low_e := int(_current_status.get("energy", 0)) < LordHuntModelScript.ENTRY_COST
	_lobby_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.54, 0.42))
	_lobby_toast_lbl.text = tr("hunt.err.insufficient_energy") if low_e else ""


func _update_energy_labels_tick() -> void:
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("get_hunt_status"):
		return
	var st: Dictionary = lm.call("get_hunt_status") as Dictionary
	var e := int(st.get("energy", 0))
	var mx := int(st.get("max_energy", 100))
	var rem := int(st.get("next_regen_secs", 0))
	_energy_val_lbl.text = "%d / %d" % [e, mx]
	_energy_bar.value = float(e)
	if _refill_energy_btn != null:
		_refill_energy_btn.visible = e < mx
	if e >= mx or rem <= 0:
		_energy_regen_lbl.text = tr("hunt.energy_full")
	else:
		var mins := int(rem / 60)
		var secs := rem % 60
		_energy_regen_lbl.text = tr("hunt.energy_regen_fmt") % [mins, secs]


func _on_enter_hunt_pressed() -> void:
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("start_hunt_run"):
		return
	var res: Dictionary = lm.call("start_hunt_run") as Dictionary
	if not bool(res.get("ok", false)):
		_lobby_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38))
		_lobby_toast_lbl.text = str(res.get("error", tr("hunt.err.insufficient_energy")))
		_refresh_lobby()
		_open_refill_overlay()
		return
	_current_run_id = str(res.get("run_id", ""))
	_run_claimed = false
	_room_cleared_ready_exit = false
	_in_arena = true
	_last_hud_room = -1
	_last_hud_wave = -1
	_last_hud_total_waves = -1
	_last_hud_hp = -1
	_last_hud_gems = -1
	_last_hud_gate = -1
	_last_hud_skills_sig = "__init__"
	_had_popups_prev = false
	_popups_cache.clear()
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_lobby_panel.hide()
	_arena_panel.show()
	_pause_overlay.hide()
	_confirm_exit_overlay.hide()
	_room_clear_overlay.hide()
	_skill_overlay.hide()
	_result_overlay.hide()
	_reset_joystick()
	_arena_ctrl.start_run(_current_run_id, res.get("combat", {}) as Dictionary)


func _on_arena_hud_updated(snap: Dictionary) -> void:
	var r_idx := int(snap.get("room_index", 1))
	var w_idx := int(snap.get("wave_index", 1))
	var w_tot := int(snap.get("total_waves", 3))
	if r_idx != _last_hud_room:
		_last_hud_room = r_idx
		_hud_room_lbl.text = (tr("hunt.hud.room") % [r_idx, LordHuntModelScript.TOTAL_ROOMS]) + " · " + tr("hunt.room.%d.name" % r_idx)
	if w_idx != _last_hud_wave or w_tot != _last_hud_total_waves:
		_last_hud_wave = w_idx
		_last_hud_total_waves = w_tot
		_hud_wave_lbl.text = tr("hunt.hud.wave") % [w_idx, w_tot]

	var hp := int(snap.get("hp", 0))
	var mhp := int(snap.get("max_hp", 360))
	if hp != _last_hud_hp or mhp != _last_hud_max_hp:
		_last_hud_hp = hp
		_last_hud_max_hp = mhp
		_hud_hp_bar.max_value = maxf(1.0, float(mhp))
		_hud_hp_bar.value = float(hp)
		_hud_hp_lbl.text = "%d / %d" % [hp, mhp]

	var sh := int(snap.get("shield", 0))
	if sh != _last_hud_shield:
		_last_hud_shield = sh
		_hud_shield_lbl.text = ("🛡 %d" % sh) if sh > 0 else ""

	var pg := int(snap.get("pending_gems", 0))
	if pg != _last_hud_gems:
		_last_hud_gems = pg
		_hud_pending_lbl.text = str(pg)

	if int(snap.get("boss_max_hp", 0)) > 0:
		_boss_bar_box.show()
		_boss_hp_bar.max_value = float(snap.get("boss_max_hp", 100))
		_boss_hp_bar.value = float(snap.get("boss_hp", 0))
		var ph := int(snap.get("boss_phase", 1))
		_boss_name_lbl.text = "%s (%s %d)" % [tr("hunt.enemy.dark_knight"), tr("hunt.hud.phase"), ph]
	else:
		_boss_bar_box.hide()

	var g_open_i := 1 if bool(snap.get("gate_open", false)) else 0
	if g_open_i != _last_hud_gate:
		_last_hud_gate = g_open_i
		_room_cleared_ready_exit = (g_open_i == 1)
		if _room_cleared_ready_exit:
			_hud_exit_btn.text = tr("hunt.hud.early_exit_safe")
			_hud_exit_btn.add_theme_stylebox_override("normal", _sb_exit_safe)
		else:
			_hud_exit_btn.text = "✕ " + tr("hunt.hud.exit_mini")
			_hud_exit_btn.add_theme_stylebox_override("normal", _sb_exit_retreat)

	var sks: Dictionary = snap.get("skills", {}) as Dictionary
	var sig := str(sks)
	if sig != _last_hud_skills_sig:
		_last_hud_skills_sig = sig
		for ch in _hud_skills_box.get_children():
			ch.queue_free()
		for sid in sks.keys():
			var sdef: Dictionary = LordHuntModelScript.SKILL_DEFS.get(sid, {})
			var pill := Label.new()
			pill.text = "%s Lv.%d" % [tr(str(sdef.get("name_key", sid))), int(sks[sid])]
			pill.add_theme_font_override("font", FontNunitoBold)
			pill.add_theme_font_size_override("font_size", 14)
			pill.add_theme_color_override("font_color", sdef.get("color", Color.WHITE) as Color)
			_hud_skills_box.add_child(pill)


func _on_arena_room_cleared(room_idx: int, room_gems: int, choices: Array) -> void:
	_reset_joystick()
	_pending_clear_room_idx = room_idx
	_pending_skill_choices = choices.duplicate(true)
	var tot_pg := int(_arena_ctrl.pending_gems) if _arena_ctrl != null else room_gems
	_clear_title_lbl.text = tr("hunt.clear.title") % room_idx
	_clear_room_gems_lbl.text = tr("hunt.clear.room_earned") % room_gems
	_clear_total_gems_lbl.text = tr("hunt.clear.total_pending") % tot_pg
	_clear_continue_btn.text = tr("hunt.clear.continue_btn") % (room_idx + 1)
	_room_clear_overlay.show()


func _open_skill_selection(choices: Array) -> void:
	for ch in _skill_cards_box.get_children():
		ch.queue_free()
	var delay_idx := 0
	for c_raw in choices:
		var c: Dictionary = c_raw as Dictionary
		var sid := str(c.get("id", ""))
		var col: Color = c.get("color", Color(0.95, 0.78, 0.34))
		var sdef_m: Dictionary = LordHuntModelScript.SKILL_DEFS.get(sid, {}) as Dictionary
		var icon_name := str(c.get("icon", sdef_m.get("icon", "sk_multishot")))
		var icon_path := "res://assets/sprites/hunt/skills/%s.png" % icon_name

		var btn := Button.new()
		btn.name = "SkillBtn_" + sid
		btn.custom_minimum_size = Vector2(296, 480)
		btn.text = ""
		var c_sb := StyleBoxTexture.new()
		c_sb.texture = TexSkillCardBg
		var c_h := c_sb.duplicate() as StyleBoxTexture
		c_h.modulate_color = Color(1.12, 1.08, 1.04)
		btn.add_theme_stylebox_override("normal", c_sb)
		btn.add_theme_stylebox_override("hover", c_h)
		btn.add_theme_stylebox_override("pressed", c_h)
		btn.pressed.connect(func():
			_skill_overlay.hide()
			_arena_ctrl.apply_skill_choice(sid)
		)

		var ivb := VBoxContainer.new()
		ivb.set_anchors_preset(Control.PRESET_FULL_RECT)
		ivb.offset_left = 26; ivb.offset_right = -26; ivb.offset_top = 42; ivb.offset_bottom = -36
		ivb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_theme_constant_override("separation", 10)
		btn.add_child(ivb)

		var lv_pill := PanelContainer.new()
		lv_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lv_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_pill.add_theme_stylebox_override("panel", _make_card_sb(Color(0.10, 0.08, 0.16, 0.94), col, 2, 12))
		ivb.add_child(lv_pill)
		var lv_l := Label.new()
		lv_l.text = "%s %d" % [tr("hunt.skill.level"), int(c.get("next_level", 1))]
		lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label_outline(lv_l, Color(1.0, 0.92, 0.56), 16, FontNunitoBold)
		lv_pill.add_child(lv_l)

		# 3D Altın Rün Soketinin içine oturan 3D Yetenek İkonu
		var ico_wrap := CenterContainer.new()
		ico_wrap.custom_minimum_size = Vector2(0, 152)
		ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(ico_wrap)

		var sk_ico := TextureRect.new()
		sk_ico.custom_minimum_size = Vector2(126, 126)
		sk_ico.texture = load(icon_path)
		sk_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sk_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sk_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico_wrap.add_child(sk_ico)

		var ring_sp := Control.new()
		ring_sp.custom_minimum_size = Vector2(0, 22)
		ring_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(ring_sp)

		var n_l := Label.new()
		n_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n_l.text = tr(str(c.get("name_key", sid)))
		n_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label_outline(n_l, col.lightened(0.25), 22, FontCinzelBold)
		ivb.add_child(n_l)

		var d_l := Label.new()
		d_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_l.text = tr(str(c.get("desc_key", "")))
		d_l.add_theme_font_override("font", FontNunitoSemiBold)
		d_l.add_theme_font_size_override("font_size", 17)
		d_l.add_theme_color_override("font_color", Color(0.90, 0.92, 0.98))
		d_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(d_l)

		_skill_cards_box.add_child(btn)
		if DisplayServer.get_name() != "headless" and is_inside_tree():
			btn.pivot_offset = Vector2(148, 240)
			btn.scale = Vector2(0.62, 0.62)
			btn.modulate.a = 0.0
			var tw := btn.create_tween().set_parallel(true)
			tw.tween_interval(float(delay_idx) * 0.08)
			tw.tween_property(btn, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "modulate:a", 1.0, 0.24)
		delay_idx += 1

	_skill_overlay.show()


func _on_arena_gate_opened(_r_idx: int) -> void:
	_room_cleared_ready_exit = true


func _on_arena_run_finished(outcome: String, rc: int, pg: int) -> void:
	_finalize_run(outcome, rc, pg, true)


func _finalize_run(outcome: String, rc: int, pg: int, show_overlay: bool) -> void:
	if _run_claimed:
		return
	_run_claimed = true
	_in_arena = false
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_reset_joystick()

	var lm := _lord_mgr()
	var res: Dictionary = {"awarded_gems": 0, "total_gems": 0}
	if lm != null and lm.has_method("claim_hunt_run"):
		res = lm.call("claim_hunt_run", _current_run_id, outcome, rc, pg) as Dictionary

	if not show_overlay:
		return
	var awarded := int(res.get("awarded_gems", 0))
	var total := int(res.get("total_gems", 0))
	if outcome == "victory":
		_result_title_lbl.text = tr("hunt.result.victory_title")
		_result_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
		_result_sub_lbl.text = tr("hunt.result.victory_desc")
	elif outcome == "early_exit":
		_result_title_lbl.text = tr("hunt.result.early_exit_title")
		_result_title_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.52))
		_result_sub_lbl.text = tr("hunt.result.early_exit_desc") % rc
	else:
		_result_title_lbl.text = tr("hunt.result.death_title")
		_result_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
		_result_sub_lbl.text = tr("hunt.result.death_desc") % pg
	_result_award_lbl.text = "+%d %s" % [awarded, tr("hunt.gems_label")]
	_result_total_lbl.text = tr("hunt.result.total_gems") % total
	_result_overlay.show()


func _open_craft_overlay() -> void:
	_craft_overlay.show()
	_refresh_craft_overlay()


func _refresh_craft_overlay(last_res: Dictionary = {}) -> void:
	var lm := _lord_mgr()
	var gems := int(lm.call("get_hunt_gems")) if lm != null and lm.has_method("get_hunt_gems") else 0
	_craft_gems_lbl.text = "%d" % gems
	_craft_btn.disabled = gems < LordHuntModelScript.CRAFT_GEM_COST

	for ch in _craft_result_card.get_children():
		ch.queue_free()

	if last_res.is_empty():
		_craft_status_lbl.text = tr("hunt.forge.ready")
		_craft_status_lbl.add_theme_color_override("font_color", Color(0.86, 0.84, 0.94))
	elif bool(last_res.get("success", false)):
		var item: Dictionary = last_res.get("item", {}) as Dictionary
		var rar := str(item.get("rarity", "uncommon"))
		var rcol := LordModelScript.rarity_color(rar)
		_craft_status_lbl.text = tr("hunt.forge.success")
		_craft_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.56))
		var hb := HBoxContainer.new()
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_theme_constant_override("separation", 16)
		_craft_result_card.add_child(hb)
		var it_ico := TextureRect.new()
		it_ico.custom_minimum_size = Vector2(96, 96)
		it_ico.texture = load(LordModelScript.icon_path_for(str(item.get("slot_type", "ring"))))
		it_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		it_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(it_ico)
		var tvb := VBoxContainer.new()
		tvb.alignment = BoxContainer.ALIGNMENT_CENTER
		hb.add_child(tvb)
		var nm_l := Label.new()
		nm_l.text = "[%s] %s" % [tr(LordModelScript.rarity_label(rar)), tr(str(item.get("name", "")))]
		_style_label_outline(nm_l, rcol, 24, FontCinzelBold)
		tvb.add_child(nm_l)
		var st_l := Label.new()
		st_l.text = LordModelScript.format_item_short_bonus(item)
		st_l.add_theme_font_override("font", FontNunitoSemiBold)
		st_l.add_theme_font_size_override("font_size", 19)
		st_l.add_theme_color_override("font_color", Color(0.92, 0.92, 0.98))
		tvb.add_child(st_l)
	else:
		_craft_status_lbl.text = tr("hunt.forge.failed")
		_craft_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.40))
		var fl := Label.new()
		fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fl.text = tr("hunt.forge.failed_detail")
		fl.add_theme_font_override("font", FontNunitoSemiBold)
		fl.add_theme_font_size_override("font_size", 20)
		fl.add_theme_color_override("font_color", Color(0.90, 0.70, 0.72))
		_craft_result_card.add_child(fl)


func _on_craft_pressed() -> void:
	if _craft_animating:
		return
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("craft_hunt_accessory"):
		return
	_craft_animating = true
	_craft_btn.disabled = true
	_craft_status_lbl.text = tr("hunt.forge.forging")
	_craft_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))

	if DisplayServer.get_name() != "headless" and is_inside_tree():
		await get_tree().create_timer(0.38).timeout
	var res: Dictionary = lm.call("craft_hunt_accessory") as Dictionary
	_craft_animating = false
	_refresh_craft_overlay(res)
	_refresh_lobby()
