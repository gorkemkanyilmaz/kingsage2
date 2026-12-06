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
const TexDiamondIcon := preload("res://assets/sprites/ui/nano_banana/sharp_icon_diamond.png")
const TexMarketIcon := preload("res://assets/sprites/ui/nano_banana/sharp_icon_market.png")
const TexChapterThumb := preload("res://assets/sprites/village/village_landscape_clean.jpg")
const TexPointerHand := preload("res://assets/sprites/ui/tutorial/pointer_hand.png")
const TexCampaignMap := preload("res://assets/sprites/hunt/hunt_campaign_map.png")
const TexSkillFrame := preload("res://assets/sprites/hunt/ui_skill_card_frame.png")
const TexRibbonGold := preload("res://assets/sprites/hunt/ui_ribbon_crimson_gold.png")
const TexHeroPortrait := preload("res://assets/sprites/hunt/ui_hero_portrait.png")
const TexDashOrb := preload("res://assets/sprites/hunt/ui_btn_dash_orb.png")
const TexVolleyOrb := preload("res://assets/sprites/hunt/ui_btn_volley_orb.png")
const TexJoyRing := preload("res://assets/sprites/hunt/ui_joystick_ring.png")
const TexJoyKnob := preload("res://assets/sprites/hunt/ui_joystick_knob.png")
const TexHeroChamberWide := preload("res://assets/sprites/hunt/lobby_v2/hero_chamber_wide.png")
const TexValleyDark := preload("res://assets/sprites/hunt/lobby_v2/campaign_valley_dark.png")
const TexSlotGoldFrame := preload("res://assets/sprites/hunt/lobby_v2/ui_slot_gold_frame.png")
const TexBtnEnterOrange := preload("res://assets/sprites/hunt/lobby_v2/ui_btn_enter_orange.png")
const TexBtnBlueInv := preload("res://assets/sprites/hunt/lobby_v2/ui_btn_blue_inv.png")
const TexBtnPurpleTeal := preload("res://assets/sprites/hunt/lobby_v2/ui_btn_purple_teal_forge.png")
const TexNodeCleared := preload("res://assets/sprites/hunt/lobby_v2/ui_node_cleared.png")
const TexNodeActive := preload("res://assets/sprites/hunt/lobby_v2/ui_node_active.png")
const TexNodeChest := preload("res://assets/sprites/hunt/lobby_v2/ui_node_chest.png")
const TexNodeLock := preload("res://assets/sprites/hunt/lobby_v2/ui_node_lock.png")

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

var _title_lbl: Label
var _diamonds_hdr_lbl: Label
var _diamonds_val_lbl: Label
var _market_btn: Button
var _energy_title_lbl: Label
var _energy_badge_num_lbl: Label
var _energy_val_lbl: Label
var _energy_regen_lbl: Label
var _energy_bar: ProgressBar
var _refill_energy_btn: Button
var _gems_hdr_lbl: Label
var _gems_val_lbl: Label
var _gear_left_box: VBoxContainer
var _gear_right_box: VBoxContainer
var _acc_badge_lbl: Label
var _stats_grid: HBoxContainer
var _enter_btn: Button
var _enter_content_hb: HBoxContainer
var _enter_cta_lbl: Label
var _enter_cost_lbl: Label
var _inventory_btn: Button
var _inventory_btn_lbl: Label
var _craft_open_btn: Button
var _craft_open_btn_lbl: Label
var _lobby_toast_lbl: Label
var _regen_ui_accum: float = 0.0
var _selected_map: int = 1
var _unlocked_map: int = 1
var _active_map_index: int = 1
var _force_replay_tutorial: bool = false
var _lobby_main_vb: VBoxContainer
var _lobby_bottom_dock: Control = null
var _ember_accum: float = 0.0
var _campaign_panel: Control
var _campaign_scroll: ScrollContainer
var _campaign_canvas: Control
var _campaign_path_draw: Control
var _campaign_stage_btns: Array[Button] = []
var _campaign_stage_coords: Array[Vector2] = []
var _campaign_active_callout: PanelContainer
var _campaign_callout_title: Label
var _campaign_callout_sub: Label
var _showing_campaign: bool = false
var _map_touch_idx: int = -1
var _map_touch_start_y: float = 0.0
var _map_touch_scroll_start: int = 0
var _map_touch_dragged: bool = false
var _map_drag_release_msec: int = 0

var _tut_overlay: Control
var _tut_card: PanelContainer
var _tut_step_lbl: Label
var _tut_title_lbl: Label
var _tut_desc_lbl: Label
var _tut_skip_btn: Button
var _tut_hand_rect: TextureRect
var _tut_fx_draw: Control
var _tut_progress_bar: ProgressBar
var _tut_active: bool = false
var _tut_step: int = 0
var _tut_move_accum: float = 0.0
var _tut_shots_base: int = 0
var _tut_time: float = 0.0

var _arena_panel: Control
var _arena_vp_container: SubViewportContainer
var _arena_vp: SubViewport
var _arena_ctrl: Node3D
var _arena_hud_bg: ColorRect
var _arena_hud_panel: Control
var _popups_overlay: Control
var _popups_cache: Array[Dictionary] = []
var _hp_anchors_cache: Array[Dictionary] = []
var _had_popups_prev: bool = false

var _hud_room_lbl: Label
var _hud_wave_lbl: Label
var _hud_lvl_lbl: Label
var _hud_rem_lbl: Label
var _hud_wave_bar: ProgressBar
var _hud_diamonds_lbl: Label
var _hud_dash_btn: Button
var _hud_dash_cd_lbl: Label
var _hud_volley_btn: Button
var _hud_volley_cd_lbl: Label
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
var _pause_title_lbl: Label
var _pause_skills_lbl: Label
var _pause_resume_btn: Button
var _pause_exit_btn: Button
var _confirm_exit_overlay: Control
var _confirm_title_lbl: Label
var _confirm_desc_lbl: Label
var _confirm_stay_btn: Button
var _confirm_exit_btn: Button
var _room_clear_overlay: Control
var _clear_title_lbl: Label
var _clear_room_gems_lbl: Label
var _clear_total_gems_lbl: Label
var _clear_warn_lbl: Label
var _clear_continue_btn: Button
var _clear_take_all_btn: Button
var _pending_clear_room_idx: int = 1
var _pending_skill_choices: Array = []

var _skill_overlay: Control
var _skill_hdr_lbl: Label
var _skill_sub_lbl: Label
var _skill_cards_box: HBoxContainer
var _skill_confirm_btn: Button
var _skill_card_btns: Array[Button] = []
var _skill_card_ids: Array[String] = []
var _selected_skill_idx: int = 0
var _result_overlay: Control
var _result_title_lbl: Label
var _result_sub_lbl: Label
var _result_award_lbl: Label
var _result_total_lbl: Label
var _result_ok_btn: Button
var _revive_overlay: Control
var _revive_title_lbl: Label
var _revive_desc_lbl: Label
var _revive_diamonds_lbl: Label
var _revive_status_lbl: Label
var _revive_yes_btn: Button
var _revive_no_btn: Button
var _revive_declined: bool = false
var _pending_death_rc: int = 0
var _pending_death_pg: int = 0
var _craft_overlay: Control
var _forge_title_lbl: Label
var _forge_desc_lbl: Label
var _craft_gems_lbl: Label
var _craft_status_lbl: Label
var _craft_result_card: PanelContainer
var _craft_btn: Button
var _craft_animating: bool = false
var _refill_overlay: Control
var _refill_title_lbl: Label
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
var _last_hud_rem: int = -1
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
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var sm := (loop as SceneTree).root.get_node_or_null("StoreManager")
		if sm != null and sm.has_signal("diamonds_changed") and not sm.is_connected("diamonds_changed", _on_store_diamonds_changed):
			sm.connect("diamonds_changed", _on_store_diamonds_changed)
		var loc := (loop as SceneTree).root.get_node_or_null("LocalizationManager")
		if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
			loc.connect("locale_changed", _on_locale_changed)
	if not _opened_explicitly:
		hide()


func _exit_tree() -> void:
	_set_realtime_fps(false)


func _lord_mgr() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("LordManager") if loop is SceneTree else null


func _store_mgr() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("StoreManager") if loop is SceneTree else null


func _on_store_diamonds_changed(_amt: int = 0) -> void:
	_refresh_header_diamonds()
	_refresh_revive_diamonds_ui()


func _on_locale_changed(_loc: String = "") -> void:
	if _ui_built:
		_apply_locale()
		_refresh_lobby()


func _refresh_header_diamonds() -> void:
	var sm := _store_mgr()
	var cur_d := int(sm.call("get_diamonds")) if sm != null and sm.has_method("get_diamonds") else 0
	if _diamonds_val_lbl != null:
		_diamonds_val_lbl.text = str(cur_d)
	if _hud_diamonds_lbl != null:
		_hud_diamonds_lbl.text = str(cur_d)


func _on_open_market_pressed() -> void:
	if open_diamonds_market_requested.get_connections().size() > 0:
		open_diamonds_market_requested.emit()
		return
	var sm := _store_mgr()
	if sm != null and sm.has_method("open_market"):
		sm.call("open_market", self, "diamonds")


func _set_realtime_fps(active: bool) -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var gc := (loop as SceneTree).root.get_node_or_null("GameClock")
		if gc != null and gc.has_method("set_realtime_action_active"):
			gc.call("set_realtime_action_active", active)


func _is_mobile_platform() -> bool:
	return OS.get_name() == "iOS" or OS.get_name() == "Android"


func _get_safe_top_px() -> float:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var gc := (loop as SceneTree).root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_ios_safe_top"):
			return maxf(0.0, float(gc.call("get_ios_safe_top")))
	return 0.0


func _get_safe_bottom_px() -> float:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var gc := (loop as SceneTree).root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_ios_safe_bottom"):
			return maxf(0.0, float(gc.call("get_ios_safe_bottom")))
	return 0.0


func _apply_safe_area_insets() -> void:
	var safe_top := _get_safe_top_px()
	var safe_bot := _get_safe_bottom_px()
	var lobby_top := maxf(42.0, safe_top + 14.0)
	if _lobby_main_vb != null:
		_lobby_main_vb.offset_top = lobby_top
		_lobby_main_vb.offset_bottom = 0.0
	if _lobby_bottom_dock != null:
		_lobby_bottom_dock.offset_bottom = -(14.0 + safe_bot)
		_lobby_bottom_dock.offset_top = -(214.0 + safe_bot)
	var arena_top := maxf(38.0, safe_top + 12.0)
	if _arena_hud_panel != null:
		_arena_hud_panel.offset_top = arena_top
		_arena_hud_panel.offset_bottom = arena_top + 144.0
	if _arena_hud_bg != null:
		_arena_hud_bg.offset_bottom = arena_top + 138.0
	if _boss_bar_box != null:
		_boss_bar_box.offset_top = arena_top + 150.0
		_boss_bar_box.offset_bottom = arena_top + 240.0
	if _tut_card != null and _arena_hud_panel != null:
		var tt_top := _arena_hud_panel.offset_bottom + 14.0
		_tut_card.offset_top = tt_top
		_tut_card.offset_bottom = tt_top + 186.0


func open_modal() -> void:
	_opened_explicitly = true
	_build_ui()
	_apply_safe_area_insets()
	# Mobilde lobide 60 FPS GPU/CPU yukunu gereksiz yere acma (yalnizca arenada 60 FPS)
	_set_realtime_fps(not _is_mobile_platform())
	_apply_locale()
	_selected_map = -1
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
		_set_skill_camera(false)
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
		var is_mob := _is_mobile_platform()
		if not is_mob and _hero_stage_rect != null and _hero_stage_rect.size.x > 0.0:
			_hero_stage_rect.pivot_offset = _hero_stage_rect.size * 0.5
			var s := 1.0 + 0.011 * sin(_lobby_fx_time * 1.75)
			_hero_stage_rect.scale = Vector2(s, s)
		if _lobby_fx_overlay != null:
			_ember_accum += dt
			var redraw_interval := 0.066 if is_mob else 0.025
			if _ember_accum >= redraw_interval:
				var e_dt := _ember_accum
				_ember_accum = 0.0
				for em in _embers:
					em["y"] = float(em["y"]) - float(em["vy"]) * e_dt
					em["x"] = float(em["x"]) + sin(_lobby_fx_time * 2.0 + float(em["phase"])) * 14.0 * e_dt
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
		if _arena_ctrl.has_method("get_hp_bar_anchors"):
			_hp_anchors_cache = _arena_ctrl.call("get_hp_bar_anchors") as Array[Dictionary]
		else:
			_hp_anchors_cache = []
		var has_now := (not _popups_cache.is_empty()) or (not _hp_anchors_cache.is_empty())
		if has_now or _had_popups_prev:
			_popups_overlay.queue_redraw()
		_had_popups_prev = has_now
		_advance_tutorial(dt)


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_sb_exit_safe = _make_glass_panel_sb(Color(0.11, 0.44, 0.25, 0.98), Color(0.46, 0.94, 0.60), 2, 14)
	_sb_exit_retreat = _make_glass_panel_sb(Color(0.52, 0.13, 0.18, 0.98), Color(0.96, 0.50, 0.44), 2, 14)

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
	_build_revive_overlay()
	_build_result_overlay()
	_build_craft_overlay()
	_build_refill_overlay()
	_apply_safe_area_insets()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_area_insets):
		vp.size_changed.connect(_apply_safe_area_insets)


func _make_card_sb(bg: Color, border: Color, bw: int = 2, radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(12)
	return sb


func _make_glass_panel_sb(bg: Color = Color(0.06, 0.08, 0.13, 0.90), border: Color = Color(0.86, 0.68, 0.30, 0.72), bw: int = 2, radius: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	sb.set_content_margin_all(14)
	return sb


func _make_medieval_panel_sb(bg: Color = Color(0.07, 0.08, 0.13, 0.92), border: Color = Color(0.86, 0.68, 0.28, 0.82), bw: int = 2, radius: int = 16) -> StyleBoxFlat:
	return _make_glass_panel_sb(bg, border, bw, radius)


func _make_game_btn(btn: Button, bg: Color, border: Color, fnt: Font, fsize: int, fcol: Color = Color.WHITE, radius: int = 18, pad_v: int = 12) -> void:
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = bg
	n_sb.border_color = border
	n_sb.border_width_left = 2
	n_sb.border_width_right = 2
	n_sb.border_width_top = 2
	n_sb.border_width_bottom = 6
	n_sb.set_corner_radius_all(radius)
	n_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	n_sb.shadow_size = 5
	n_sb.shadow_offset = Vector2(0, 4)
	n_sb.set_content_margin_all(14)
	n_sb.content_margin_top = float(pad_v)
	n_sb.content_margin_bottom = float(pad_v + 4)

	var h_sb := n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = bg.lightened(0.09)
	h_sb.border_color = border.lightened(0.14)

	var p_sb := n_sb.duplicate() as StyleBoxFlat
	p_sb.bg_color = bg.darkened(0.14)
	p_sb.border_width_bottom = 3
	p_sb.shadow_offset = Vector2(0, 1)

	var d_sb := n_sb.duplicate() as StyleBoxFlat
	d_sb.bg_color = Color(0.20, 0.22, 0.26, 0.90)
	d_sb.border_color = Color(0.38, 0.40, 0.46, 0.72)
	d_sb.border_width_bottom = 3

	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)
	btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", fsize)
	btn.add_theme_color_override("font_color", fcol)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.94, 0.94, 0.96))
	btn.add_theme_color_override("font_disabled_color", Color(0.64, 0.66, 0.70))
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.05, 0.92))
	btn.add_theme_constant_override("outline_size", 2)


func _chamfer_poly(w: float, h: float, c: float) -> PackedVector2Array:
	var ch := minf(c, minf(w * 0.42, h * 0.42))
	return PackedVector2Array([
		Vector2(ch, 0.0),
		Vector2(w - ch, 0.0),
		Vector2(w, ch),
		Vector2(w, h - ch),
		Vector2(w - ch, h),
		Vector2(ch, h),
		Vector2(0.0, h - ch),
		Vector2(0.0, ch),
	])


func _attach_chamfer_bg(ctrl: Control, fill_top: Color, fill_bot: Color, border_col: Color, hi_col: Color, chamfer: float = 12.0, wings: bool = false, crown: bool = false) -> Control:
	if ctrl is PanelContainer:
		var emp := StyleBoxEmpty.new()
		emp.content_margin_left = 14.0
		emp.content_margin_right = 14.0
		emp.content_margin_top = 10.0
		emp.content_margin_bottom = 10.0
		ctrl.add_theme_stylebox_override("panel", emp)
	var bg := Control.new()
	bg.name = "ChamferBg"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.show_behind_parent = true
	ctrl.add_child(bg)
	bg.draw.connect(func():
		var w := bg.size.x
		var h := bg.size.y
		if w <= 8.0 or h <= 8.0:
			return
		var ft := fill_top
		var fb := fill_bot
		var bc := border_col
		var pressed_dy := 0.0
		if ctrl is BaseButton:
			var bb := ctrl as BaseButton
			if bb.disabled:
				ft = Color(0.16, 0.18, 0.22, 0.92)
				fb = Color(0.11, 0.13, 0.17, 0.94)
				bc = Color(0.38, 0.40, 0.46, 0.72)
			elif bb.button_pressed:
				ft = ft.darkened(0.16)
				fb = fb.darkened(0.14)
				pressed_dy = 2.0
			elif bb.is_hovered():
				ft = ft.lightened(0.10)
				fb = fb.lightened(0.08)
				bc = bc.lightened(0.14)

		# Alt gölge derinliği
		var sh_pts := _chamfer_poly(w, h, chamfer)
		var sh_off := PackedVector2Array()
		for p in sh_pts:
			sh_off.append(p + Vector2(0.0, 4.0))
		bg.draw_colored_polygon(sh_off, Color(0.0, 0.0, 0.0, 0.46))

		# Yan altın kanat süslemesi (başlık ve ana oyna butonu)
		if wings:
			var my := h * 0.5 + pressed_dy
			var lw := PackedVector2Array([
				Vector2(-14.0, my),
				Vector2(4.0, my - 13.0),
				Vector2(10.0, my),
				Vector2(4.0, my + 13.0),
			])
			var rw := PackedVector2Array([
				Vector2(w + 14.0, my),
				Vector2(w - 4.0, my - 13.0),
				Vector2(w - 10.0, my),
				Vector2(w - 4.0, my + 13.0),
			])
			bg.draw_colored_polygon(lw, bc)
			bg.draw_colored_polygon(rw, bc)
			bg.draw_polyline(PackedVector2Array([lw[0], lw[1], lw[2], lw[3], lw[0]]), hi_col, 1.5, true)
			bg.draw_polyline(PackedVector2Array([rw[0], rw[1], rw[2], rw[3], rw[0]]), hi_col, 1.5, true)

		# Ana pahlı gövde + dikey parlaklık gradyanı
		var pts := _chamfer_poly(w, h, chamfer)
		var shifted := PackedVector2Array()
		for p in pts:
			shifted.append(p + Vector2(0.0, pressed_dy))
		bg.draw_polygon(shifted, PackedColorArray([ft, ft, ft, fb, fb, fb, fb, ft]))

		# Üst iç parlama şeridi
		var ch := minf(chamfer, minf(w * 0.42, h * 0.42))
		var hi_bot := minf(h - 4.0, maxf(ch + 4.0, h * 0.36))
		if hi_bot > ch + 2.0:
			var top_hi := PackedVector2Array([
				Vector2(ch + 2.0, 2.0 + pressed_dy),
				Vector2(w - ch - 2.0, 2.0 + pressed_dy),
				Vector2(w - 3.0, ch + 1.0 + pressed_dy),
				Vector2(w - 3.0, hi_bot + pressed_dy),
				Vector2(3.0, hi_bot + pressed_dy),
				Vector2(3.0, ch + 1.0 + pressed_dy),
			])
			bg.draw_colored_polygon(top_hi, Color(hi_col.r, hi_col.g, hi_col.b, 0.14))

		# Çift katmanlı dış metal çerçeve
		var ring := PackedVector2Array()
		for p in shifted:
			ring.append(p)
		ring.append(shifted[0])
		bg.draw_polyline(ring, bc, 2.6, true)

		# Üst kraliyet tacı süsü (başlık için)
		if crown:
			var cx := w * 0.5
			var cr_pts := PackedVector2Array([
				Vector2(cx - 26.0, -2.0),
				Vector2(cx - 32.0, -18.0),
				Vector2(cx - 12.0, -9.0),
				Vector2(cx, -24.0),
				Vector2(cx + 12.0, -9.0),
				Vector2(cx + 32.0, -18.0),
				Vector2(cx + 26.0, -2.0),
			])
			bg.draw_colored_polygon(cr_pts, Color(0.96, 0.76, 0.26))
			var cr_line := cr_pts.duplicate()
			cr_line.append(cr_pts[0])
			bg.draw_polyline(cr_line, Color(1.0, 0.94, 0.68), 2.0, true)
			bg.draw_circle(Vector2(cx, -10.0), 4.2, Color(0.96, 0.24, 0.28))
	)
	if ctrl is BaseButton:
		ctrl.mouse_entered.connect(func(): bg.queue_redraw())
		ctrl.mouse_exited.connect(func(): bg.queue_redraw())
		ctrl.button_down.connect(func(): bg.queue_redraw())
		ctrl.button_up.connect(func(): bg.queue_redraw())
	return bg


func _make_chamfer_btn(btn: Button, fill_top: Color, fill_bot: Color, border_col: Color, hi_col: Color, fnt: Font, fsize: int, fcol: Color = Color.WHITE, chamfer: float = 14.0, pad_v: int = 10, wings: bool = false) -> void:
	var emp := StyleBoxEmpty.new()
	emp.content_margin_left = 14.0
	emp.content_margin_right = 14.0
	emp.content_margin_top = float(pad_v)
	emp.content_margin_bottom = float(pad_v + 2)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, emp)
	_attach_chamfer_bg(btn, fill_top, fill_bot, border_col, hi_col, chamfer, wings, false)
	btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", fsize)
	btn.add_theme_color_override("font_color", fcol)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.94, 0.94, 0.96))
	btn.add_theme_color_override("font_disabled_color", Color(0.68, 0.70, 0.75))
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.03, 0.92))
	btn.add_theme_constant_override("outline_size", 2)


func _style_label_outline(lbl: Label, col: Color, sz: int, fnt: Font = FontNunitoBold) -> void:
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.92))
	lbl.add_theme_constant_override("outline_size", 1 if sz <= 24 else 2)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.88))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2 if sz <= 24 else 3)
	lbl.add_theme_constant_override("shadow_outline_size", 2 if sz <= 24 else 3)


func _apply_tex_btn_style(btn: Button, tex: Texture2D, pad_v: int = 8, pad_h: int = 16) -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	var hsb := sb.duplicate() as StyleBoxTexture
	hsb.modulate_color = Color(1.10, 1.10, 1.10, 1.0)
	var psb := sb.duplicate() as StyleBoxTexture
	psb.modulate_color = Color(0.88, 0.88, 0.88, 1.0)
	var dsb := sb.duplicate() as StyleBoxTexture
	dsb.modulate_color = Color(0.55, 0.55, 0.60, 0.85)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hsb)
	btn.add_theme_stylebox_override("pressed", psb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_stylebox_override("disabled", dsb)


func _build_lobby_ui() -> void:
	_lobby_panel = Control.new()
	_lobby_panel.name = "LobbyPanel"
	_lobby_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_panel.clip_contents = true
	_root_ctrl.add_child(_lobby_panel)

	var base_bg := ColorRect.new()
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_bg.color = Color(0.05, 0.07, 0.12, 1.0)
	base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_panel.add_child(base_bg)

	var outer_vb := VBoxContainer.new()
	_lobby_main_vb = outer_vb
	outer_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_vb.offset_left = 0
	outer_vb.offset_top = 42
	outer_vb.offset_right = 0
	outer_vb.offset_bottom = 0
	outer_vb.add_theme_constant_override("separation", 0)
	_lobby_panel.add_child(outer_vb)

	# 1) ÜST KAYNAK ŞERİDİ: ⚡ 80/100 [+]  ·  Av Taşı  ·  Elmas & Pazar (Tam Genişlik)
	var diam_hdr_pc := PanelContainer.new()
	diam_hdr_pc.name = "HeaderDiamondsBar"
	var hdr_sb := StyleBoxFlat.new()
	hdr_sb.bg_color = Color(0.05, 0.07, 0.12, 0.98)
	hdr_sb.content_margin_left = 18; hdr_sb.content_margin_right = 18
	hdr_sb.content_margin_top = 6; hdr_sb.content_margin_bottom = 4
	diam_hdr_pc.add_theme_stylebox_override("panel", hdr_sb)
	outer_vb.add_child(diam_hdr_pc)

	var top_res_vb := VBoxContainer.new()
	top_res_vb.add_theme_constant_override("separation", 3)
	diam_hdr_pc.add_child(top_res_vb)

	var dhb := HBoxContainer.new()
	dhb.add_theme_constant_override("separation", 8)
	top_res_vb.add_child(dhb)

	var energy_box := HBoxContainer.new()
	energy_box.name = "HeaderEnergyBox"
	energy_box.add_theme_constant_override("separation", 8)
	dhb.add_child(energy_box)

	var e_bolt := Label.new()
	e_bolt.text = "⚡"
	_style_label_outline(e_bolt, Color(1.0, 0.84, 0.20), 23, FontNunitoBold)
	energy_box.add_child(e_bolt)

	_energy_title_lbl = Label.new()
	_energy_title_lbl.visible = false
	_energy_title_lbl.text = tr("hunt.energy_label")
	energy_box.add_child(_energy_title_lbl)

	_energy_badge_num_lbl = Label.new()
	_energy_badge_num_lbl.visible = false
	_energy_badge_num_lbl.text = "1/10"
	energy_box.add_child(_energy_badge_num_lbl)

	_energy_val_lbl = Label.new()
	_energy_val_lbl.text = "100/100"
	_style_label_outline(_energy_val_lbl, Color.WHITE, 23, FontNunitoBold)
	energy_box.add_child(_energy_val_lbl)

	_refill_energy_btn = Button.new()
	_refill_energy_btn.name = "BtnRefillEnergy"
	_refill_energy_btn.custom_minimum_size = Vector2(36, 36)
	_refill_energy_btn.text = "+"
	_refill_energy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_make_chamfer_btn(_refill_energy_btn, Color(0.18, 0.64, 0.34), Color(0.10, 0.40, 0.20), Color(0.58, 0.96, 0.66), Color(0.86, 1.0, 0.92), FontNunitoBold, 22, Color.WHITE, 7.0, 4)
	_refill_energy_btn.pressed.connect(_open_refill_overlay)
	energy_box.add_child(_refill_energy_btn)

	_energy_regen_lbl = Label.new()
	_energy_regen_lbl.clip_text = true
	_energy_regen_lbl.custom_minimum_size = Vector2(58, 0)
	_energy_regen_lbl.text = ""
	_style_label_outline(_energy_regen_lbl, Color(0.68, 0.84, 0.96), 14, FontNunitoBold)
	energy_box.add_child(_energy_regen_lbl)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dhb.add_child(top_sp)

	var g_ico := TextureRect.new()
	g_ico.custom_minimum_size = Vector2(28, 28)
	g_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g_ico.texture = TexGemIcon
	g_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dhb.add_child(g_ico)

	_gems_hdr_lbl = Label.new()
	_gems_hdr_lbl.visible = false
	_gems_hdr_lbl.text = tr("hunt.gems_label")
	dhb.add_child(_gems_hdr_lbl)

	_gems_val_lbl = Label.new()
	_gems_val_lbl.text = "0"
	_style_label_outline(_gems_val_lbl, Color(1.0, 0.90, 0.64), 21, FontNunitoBold)
	dhb.add_child(_gems_val_lbl)

	var res_sep2 := Control.new()
	res_sep2.custom_minimum_size = Vector2(10, 0)
	dhb.add_child(res_sep2)

	var d_ico := TextureRect.new()
	d_ico.custom_minimum_size = Vector2(30, 30)
	d_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d_ico.texture = TexDiamondIcon
	d_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dhb.add_child(d_ico)

	_diamonds_hdr_lbl = Label.new()
	_diamonds_hdr_lbl.visible = false
	_diamonds_hdr_lbl.text = tr("hunt.lobby.diamonds_label")
	dhb.add_child(_diamonds_hdr_lbl)

	_diamonds_val_lbl = Label.new()
	_diamonds_val_lbl.name = "LblHeaderDiamonds"
	_diamonds_val_lbl.text = "0"
	_style_label_outline(_diamonds_val_lbl, Color.WHITE, 23, FontNunitoBold)
	dhb.add_child(_diamonds_val_lbl)

	_market_btn = Button.new()
	_market_btn.name = "BtnHuntMarket"
	_market_btn.custom_minimum_size = Vector2(138, 38)
	_market_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_market_btn.text = tr("hunt.lobby.market_btn")
	_market_btn.icon = TexMarketIcon
	_market_btn.expand_icon = true
	_make_chamfer_btn(_market_btn, Color(0.18, 0.24, 0.36), Color(0.10, 0.14, 0.22), Color(0.88, 0.70, 0.32), Color(1.0, 0.94, 0.70), FontNunitoBold, 17, Color(1.0, 0.96, 0.84), 8.0, 4)
	_market_btn.pressed.connect(_on_open_market_pressed)
	dhb.add_child(_market_btn)

	_energy_bar = ProgressBar.new()
	_energy_bar.custom_minimum_size = Vector2(0, 4)
	_energy_bar.max_value = 100.0
	_energy_bar.value = 100.0
	_energy_bar.show_percentage = false
	var eb_bg := StyleBoxFlat.new(); eb_bg.bg_color = Color(0.03, 0.04, 0.08, 1.0); eb_bg.set_corner_radius_all(2)
	var eb_fill := StyleBoxFlat.new(); eb_fill.bg_color = Color(0.24, 0.78, 1.0, 1.0); eb_fill.set_corner_radius_all(2)
	_energy_bar.add_theme_stylebox_override("background", eb_bg)
	_energy_bar.add_theme_stylebox_override("fill", eb_fill)
	top_res_vb.add_child(_energy_bar)

	# 2) OYMA TAŞ BAŞLIK ÇUBUĞU: Geri (←) · Altın Çerçeveli (LORD'UN AVI) · Yardım (?) · Kapat (✕)
	var header_bar_pc := PanelContainer.new()
	var hbar_sb := StyleBoxFlat.new()
	hbar_sb.bg_color = Color(0.10, 0.14, 0.21, 0.98)
	hbar_sb.border_color = Color(0.32, 0.40, 0.54, 0.85)
	hbar_sb.border_width_top = 1
	hbar_sb.border_width_bottom = 2
	hbar_sb.content_margin_left = 18; hbar_sb.content_margin_right = 18
	hbar_sb.content_margin_top = 7; hbar_sb.content_margin_bottom = 7
	header_bar_pc.add_theme_stylebox_override("panel", hbar_sb)
	outer_vb.add_child(header_bar_pc)

	var top_bar_hb := HBoxContainer.new()
	top_bar_hb.name = "MedievalHuntHeader"
	top_bar_hb.add_theme_constant_override("separation", 10)
	top_bar_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	header_bar_pc.add_child(top_bar_hb)

	var back_btn := Button.new()
	back_btn.name = "BtnBackLobby"
	back_btn.text = "◀"
	back_btn.custom_minimum_size = Vector2(54, 52)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_make_chamfer_btn(back_btn, Color(0.24, 0.21, 0.16), Color(0.14, 0.12, 0.10), Color(0.84, 0.68, 0.34), Color(1.0, 0.92, 0.64), FontNunitoBold, 22, Color(0.96, 0.86, 0.54), 9.0, 4)
	back_btn.pressed.connect(close_modal)
	top_bar_hb.add_child(back_btn)

	var spacer_l := Control.new()
	spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar_hb.add_child(spacer_l)

	var ribbon_pc := PanelContainer.new()
	ribbon_pc.custom_minimum_size = Vector2(460, 56)
	ribbon_pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_attach_chamfer_bg(ribbon_pc, Color(0.15, 0.20, 0.30, 0.98), Color(0.08, 0.12, 0.18, 0.98), Color(0.86, 0.68, 0.30), Color(1.0, 0.92, 0.62), 18.0, true, false)
	top_bar_hb.add_child(ribbon_pc)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.text = tr("hunt.title")
	_style_label_outline(_title_lbl, Color.WHITE, 29, FontCinzelBold)
	ribbon_pc.add_child(_title_lbl)

	var spacer_r := Control.new()
	spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar_hb.add_child(spacer_r)

	var help_btn := Button.new()
	help_btn.name = "BtnHuntTutorialReplay"
	help_btn.text = "?"
	help_btn.custom_minimum_size = Vector2(54, 52)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_make_chamfer_btn(help_btn, Color(0.18, 0.22, 0.32), Color(0.10, 0.13, 0.20), Color(0.76, 0.64, 0.38), Color(1.0, 0.92, 0.66), FontNunitoBold, 24, Color(0.98, 0.90, 0.64), 9.0, 4)
	help_btn.pressed.connect(func():
		_force_replay_tutorial = true
		_lobby_toast_lbl.visible = true
		_lobby_toast_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.44))
		_lobby_toast_lbl.text = tr("hunt.tut.step1_title")
	)
	top_bar_hb.add_child(help_btn)

	var close_btn := Button.new()
	close_btn.name = "BtnCloseLobby"
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(54, 52)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_make_chamfer_btn(close_btn, Color(0.74, 0.20, 0.22), Color(0.48, 0.12, 0.14), Color(0.96, 0.54, 0.48), Color(1.0, 0.84, 0.82), FontNunitoBold, 23, Color.WHITE, 9.0, 4)
	close_btn.pressed.connect(close_modal)
	top_bar_hb.add_child(close_btn)

	# 3) TAM GENİŞLİK KAHRAMAN ZİNDAN VİTRİNİ (Kenardan Kenara, Çerçevesiz, 4+4 Altın Slot)
	var hero_stage_card := Control.new()
	hero_stage_card.name = "HeroStageCard"
	hero_stage_card.custom_minimum_size = Vector2(0, 610)
	hero_stage_card.clip_contents = true
	outer_vb.add_child(hero_stage_card)

	_hero_stage_rect = TextureRect.new()
	_hero_stage_rect.name = "HeroStageBg"
	_hero_stage_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hero_stage_rect.offset_top = -34
	_hero_stage_rect.offset_bottom = 0
	_hero_stage_rect.texture = TexHeroChamberWide
	_hero_stage_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_stage_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hero_stage_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_stage_card.add_child(_hero_stage_rect)

	_lobby_fx_overlay = Control.new()
	_lobby_fx_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_fx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_fx_overlay.draw.connect(_draw_lobby_fx)
	hero_stage_card.add_child(_lobby_fx_overlay)

	var hero_row := HBoxContainer.new()
	hero_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	hero_row.offset_left = 40; hero_row.offset_top = 18; hero_row.offset_right = -40; hero_row.offset_bottom = -28
	hero_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_stage_card.add_child(hero_row)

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
	_acc_badge_lbl.visible = false
	outer_vb.add_child(_acc_badge_lbl)

	# 4) KOYU ARDUVAZ 5 SÜTUNLU SAVAŞ İSTATİSTİK PLAKASI (Görseldeki ATK/DEF/CRIT/CRIT DMG/HP Barı)
	var stats_wrap := PanelContainer.new()
	var sw_sb := StyleBoxFlat.new()
	sw_sb.bg_color = Color(0.08, 0.11, 0.17, 1.0)
	sw_sb.border_color = Color(0.28, 0.36, 0.48, 0.95)
	sw_sb.border_width_top = 2
	sw_sb.border_width_bottom = 2
	sw_sb.content_margin_left = 20; sw_sb.content_margin_right = 20
	sw_sb.content_margin_top = 7; sw_sb.content_margin_bottom = 7
	stats_wrap.add_theme_stylebox_override("panel", sw_sb)
	outer_vb.add_child(stats_wrap)

	var stats_card := PanelContainer.new()
	_attach_chamfer_bg(stats_card, Color(0.11, 0.15, 0.24, 0.98), Color(0.07, 0.10, 0.16, 0.99), Color(0.36, 0.45, 0.58, 0.92), Color(0.76, 0.84, 0.96, 0.55), 14.0)
	stats_wrap.add_child(stats_card)
	_stats_grid = HBoxContainer.new()
	_stats_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	_stats_grid.add_theme_constant_override("separation", 0)
	stats_card.add_child(_stats_grid)

	# 5) TAM GENİŞLİK SİSLİ GOTİK SEFER VADİSİ HARİTASI (Kenardan Kenara, Dış Kutusuz)
	_build_campaign_map_panel(outer_vb)

	# 6) HARİTA ÜZERİNDE YÜZEN ALT AKSİYON BUTONLARI (Görseldeki ODAYA GİR / ENVANTER / TAŞ BİRLEŞTİR)
	var dock := Control.new()
	dock.name = "BottomActionDock"
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -214
	dock.offset_bottom = -14
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_panel.add_child(dock)
	_lobby_bottom_dock = dock

	# Alt yumuşak karanlık gölge geçişi (özel çizim ile siyah şerit kontrolü uyumlu)
	var dock_fade := Control.new()
	dock_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	dock_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_fade.draw.connect(func():
		var w := dock_fade.size.x
		var h := dock_fade.size.y
		for k in range(12):
			var t := float(k) / 11.0
			dock_fade.draw_rect(Rect2(0.0, t * h, w, h / 11.0 + 1.0), Color(0.02, 0.03, 0.06, t * 0.78))
	)
	dock.add_child(dock_fade)

	var act_vb := VBoxContainer.new()
	act_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	act_vb.offset_left = 72; act_vb.offset_right = -72; act_vb.offset_top = 0; act_vb.offset_bottom = 0
	act_vb.alignment = BoxContainer.ALIGNMENT_END
	act_vb.add_theme_constant_override("separation", 8)
	act_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(act_vb)

	_lobby_toast_lbl = Label.new()
	_lobby_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby_toast_lbl.text = ""
	_lobby_toast_lbl.visible = false
	_style_label_outline(_lobby_toast_lbl, Color(1.0, 0.48, 0.42), 18, FontNunitoBold)
	act_vb.add_child(_lobby_toast_lbl)

	_enter_btn = Button.new()
	_enter_btn.name = "BtnEnterHunt"
	_enter_btn.custom_minimum_size = Vector2(0, 96)
	_enter_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_enter_btn.text = ""
	_apply_tex_btn_style(_enter_btn, TexBtnEnterOrange, 8, 22)
	_enter_btn.pressed.connect(_on_enter_hunt_pressed)
	act_vb.add_child(_enter_btn)

	_enter_content_hb = HBoxContainer.new()
	_enter_content_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_enter_content_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_enter_content_hb.add_theme_constant_override("separation", 12)
	_enter_content_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enter_btn.add_child(_enter_content_hb)

	_enter_cta_lbl = Label.new()
	_enter_cta_lbl.text = tr("hunt.lobby.enter_cta")
	_enter_cta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(_enter_cta_lbl, Color.WHITE, 29, FontNunitoBold)
	_enter_content_hb.add_child(_enter_cta_lbl)

	var dot_lbl := Label.new()
	dot_lbl.text = "·"
	dot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(dot_lbl, Color(1.0, 0.96, 0.80), 28, FontNunitoBold)
	_enter_content_hb.add_child(dot_lbl)

	_enter_cost_lbl = Label.new()
	_enter_cost_lbl.text = "⚡ " + (tr("hunt.lobby.energy_cost_fmt") % LordHuntModelScript.ENTRY_COST)
	_enter_cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(_enter_cost_lbl, Color(1.0, 0.96, 0.62), 25, FontNunitoBold)
	_enter_content_hb.add_child(_enter_cost_lbl)

	var sub_act_hb := HBoxContainer.new()
	sub_act_hb.add_theme_constant_override("separation", 16)
	act_vb.add_child(sub_act_hb)

	_inventory_btn = Button.new()
	_inventory_btn.name = "BtnHuntInventory"
	_inventory_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inventory_btn.custom_minimum_size = Vector2(0, 82)
	_inventory_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_inventory_btn.text = ""
	_apply_tex_btn_style(_inventory_btn, TexBtnBlueInv, 8, 14)
	_inventory_btn.pressed.connect(_on_open_inventory_pressed)
	sub_act_hb.add_child(_inventory_btn)

	var inv_hb := CenterContainer.new()
	inv_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	inv_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory_btn.add_child(inv_hb)
	_inventory_btn_lbl = Label.new()
	_inventory_btn_lbl.text = tr("hunt.lobby.inventory_btn")
	_inventory_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(_inventory_btn_lbl, Color.WHITE, 25, FontNunitoBold)
	inv_hb.add_child(_inventory_btn_lbl)

	_craft_open_btn = Button.new()
	_craft_open_btn.name = "BtnOpenForge"
	_craft_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_open_btn.custom_minimum_size = Vector2(0, 82)
	_craft_open_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_craft_open_btn.text = ""
	_apply_tex_btn_style(_craft_open_btn, TexBtnPurpleTeal, 6, 12)
	_craft_open_btn.pressed.connect(_open_craft_overlay)
	sub_act_hb.add_child(_craft_open_btn)

	var cr_hb := CenterContainer.new()
	cr_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_open_btn.add_child(cr_hb)
	_craft_open_btn_lbl = Label.new()
	_craft_open_btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_craft_open_btn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_craft_open_btn_lbl.custom_minimum_size = Vector2(360, 0)
	_craft_open_btn_lbl.text = tr("hunt.lobby.forge_short_btn").replace(" (", "\n(")
	_craft_open_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_craft_open_btn_lbl.add_theme_constant_override("line_spacing", -3)
	_style_label_outline(_craft_open_btn_lbl, Color.WHITE, 21, FontNunitoBold)
	cr_hb.add_child(_craft_open_btn_lbl)


func _build_campaign_map_panel(parent_vb: VBoxContainer) -> void:
	var map_card := Control.new()
	map_card.name = "CampaignMapPanel"
	map_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_card.custom_minimum_size = Vector2(0, 500)
	map_card.clip_contents = true
	parent_vb.add_child(map_card)
	_campaign_panel = map_card

	_campaign_scroll = ScrollContainer.new()
	_campaign_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_campaign_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_campaign_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	map_card.add_child(_campaign_scroll)

	_campaign_canvas = Control.new()
	_campaign_canvas.name = "CampaignPathCanvas"
	_campaign_canvas.custom_minimum_size = Vector2(1080, 1740)
	_campaign_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_campaign_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_campaign_scroll.add_child(_campaign_canvas)

	var bg_rect := TextureRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.texture = TexValleyDark
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_canvas.add_child(bg_rect)

	_campaign_path_draw = Control.new()
	_campaign_path_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_campaign_path_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_path_draw.draw.connect(_draw_campaign_path)
	_campaign_canvas.add_child(_campaign_path_draw)

	# Alttan üste doğru kıvrılan 10 aşamalı karanlık vadi yolu koordinatları (alt buton alanı için 250px boşluk)
	_campaign_stage_coords = [
		Vector2(225, 1380),
		Vector2(455, 1255),
		Vector2(770, 1110),
		Vector2(500, 965),
		Vector2(760, 845),
		Vector2(500, 710),
		Vector2(250, 580),
		Vector2(560, 445),
		Vector2(775, 305),
		Vector2(520, 165),
	]
	_campaign_stage_btns.clear()
	for i in range(LordHuntModelScript.TOTAL_MAPS):
		var stage_idx: int = i + 1
		var coord: Vector2 = _campaign_stage_coords[i]
		var sbtn := Button.new()
		sbtn.name = "CampaignStageBtn_%d" % stage_idx
		sbtn.position = coord - Vector2(58, 58)
		sbtn.size = Vector2(116, 126)
		sbtn.custom_minimum_size = Vector2(116, 126)
		sbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sbtn.mouse_filter = Control.MOUSE_FILTER_PASS
		sbtn.text = ""
		var emp_sb := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			sbtn.add_theme_stylebox_override(st, emp_sb)
		var idx_cap := stage_idx
		sbtn.pressed.connect(func():
			if _map_touch_dragged or (Time.get_ticks_msec() - _map_drag_release_msec) < 350:
				return
			if idx_cap == _unlocked_map:
				_selected_map = idx_cap
				_lobby_toast_lbl.visible = false
				_lobby_toast_lbl.text = ""
				_update_map_selector_ui()
			elif idx_cap < _unlocked_map:
				_lobby_toast_lbl.visible = true
				_lobby_toast_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.42))
				_lobby_toast_lbl.text = tr("hunt.err.map_already_cleared") % [idx_cap, _unlocked_map]
			else:
				_lobby_toast_lbl.visible = true
				_lobby_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42))
				_lobby_toast_lbl.text = tr("hunt.err.map_locked") % (idx_cap - 1)
		)
		_campaign_canvas.add_child(sbtn)

		var n_tex := TextureRect.new()
		n_tex.name = "NodeSpriteTex"
		n_tex.set_anchors_preset(Control.PRESET_TOP_WIDE)
		n_tex.offset_bottom = 104
		n_tex.texture = TexNodeLock
		n_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		n_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		n_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sbtn.add_child(n_tex)

		var slbl := Label.new()
		slbl.name = "StageNumLbl"
		slbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		slbl.offset_top = -30
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slbl.text = "%d" % stage_idx
		slbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label_outline(slbl, Color(0.96, 0.94, 0.88), 22, FontNunitoBold)
		sbtn.add_child(slbl)

		var star_l := Label.new()
		star_l.name = "StageStarLbl"
		star_l.visible = false
		star_l.text = ""
		sbtn.add_child(star_l)

		_campaign_stage_btns.append(sbtn)

	# Sıcak Parşömen Aktif Bölüm Şeridi (Görseldeki: Bölüm 2: Kemik Mahzeni · Boss: Kemik Lordu)
	_campaign_active_callout = PanelContainer.new()
	_campaign_active_callout.name = "CampaignActiveCallout"
	_campaign_active_callout.custom_minimum_size = Vector2(360, 74)
	_campaign_active_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.84, 0.72, 0.48, 0.96)
	p_sb.border_color = Color(0.38, 0.26, 0.12, 1.0)
	p_sb.set_border_width_all(2)
	p_sb.set_corner_radius_all(6)
	p_sb.content_margin_left = 14; p_sb.content_margin_right = 14
	p_sb.content_margin_top = 6; p_sb.content_margin_bottom = 6
	p_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	p_sb.shadow_size = 6
	_campaign_active_callout.add_theme_stylebox_override("panel", p_sb)
	_campaign_canvas.add_child(_campaign_active_callout)

	var c_vb := VBoxContainer.new()
	c_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	c_vb.add_theme_constant_override("separation", 1)
	c_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_active_callout.add_child(c_vb)

	_campaign_callout_title = Label.new()
	_campaign_callout_title.clip_text = true
	_campaign_callout_title.text = ""
	_campaign_callout_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_callout_title.add_theme_font_override("font", FontNunitoBold)
	_campaign_callout_title.add_theme_font_size_override("font_size", 19)
	_campaign_callout_title.add_theme_color_override("font_color", Color(0.14, 0.09, 0.04))
	c_vb.add_child(_campaign_callout_title)

	_campaign_callout_sub = Label.new()
	_campaign_callout_sub.clip_text = true
	_campaign_callout_sub.text = ""
	_campaign_callout_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_campaign_callout_sub.add_theme_font_override("font", FontNunitoBold)
	_campaign_callout_sub.add_theme_font_size_override("font_size", 17)
	_campaign_callout_sub.add_theme_color_override("font_color", Color(0.22, 0.15, 0.07))
	c_vb.add_child(_campaign_callout_sub)


func _draw_campaign_path() -> void:
	if _campaign_path_draw == null or _campaign_stage_coords.size() < 2:
		return
	for i in range(_campaign_stage_coords.size() - 1):
		var a := _campaign_stage_coords[i]
		var b := _campaign_stage_coords[i + 1]
		var is_cleared_seg := (i + 1) < _unlocked_map
		var dash_col := Color(1.0, 0.90, 0.42, 0.94) if is_cleared_seg else Color(0.92, 0.80, 0.44, 0.68)
		var dist_ab := a.distance_to(b)
		var steps := maxi(6, int(dist_ab / 22.0))
		for s in range(steps):
			if s % 2 == 1:
				continue
			var t0 := float(s) / float(steps)
			var t1 := minf(1.0, float(s + 1) / float(steps))
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			_campaign_path_draw.draw_line(p0, p1, Color(1.0, 0.78, 0.24, 0.22), 14.0, true)
			_campaign_path_draw.draw_line(p0, p1, dash_col, 6.0, true)


func _set_lobby_tab(_show_campaign: bool) -> void:
	_showing_campaign = false
	if _lobby_main_vb != null:
		_lobby_main_vb.visible = true
	if _campaign_panel != null:
		_campaign_panel.visible = true
	_refresh_campaign_map()
	# Yalnızca sekme açılışında aktif aşamaya kaydır. Büyüme/satın alma gibi
	# arka plan yenilemeleri oyuncunun elle kaydırdığı konumu bozmamalı.
	call_deferred("_scroll_campaign_to_active")


func _scroll_campaign_to_active() -> void:
	if _campaign_scroll == null or not is_instance_valid(_campaign_scroll) or _campaign_stage_coords.is_empty():
		return
	var idx := clampi(_unlocked_map - 1, 0, _campaign_stage_coords.size() - 1)
	var node_y := _campaign_stage_coords[idx].y
	var vp_h := _campaign_scroll.size.y
	if vp_h <= 10.0:
		vp_h = 840.0
	var desired := int(round(clampf(node_y - vp_h * 0.50, 0.0, maxf(0.0, _campaign_canvas.custom_minimum_size.y - vp_h))))
	_campaign_scroll.scroll_vertical = desired


func _refresh_campaign_map() -> void:
	if _campaign_stage_btns.is_empty():
		return
	if _campaign_path_draw != null:
		_campaign_path_draw.queue_redraw()
	for i in range(_campaign_stage_btns.size()):
		var stage_idx := i + 1
		var btn := _campaign_stage_btns[i]
		var coord := _campaign_stage_coords[i]
		var cleared := stage_idx < _unlocked_map
		var is_active := stage_idx == _unlocked_map
		var sz := 132.0 if is_active else 108.0
		var tex_h := 112.0 if is_active else 90.0
		btn.position = coord - Vector2(sz * 0.5, tex_h * 0.5)
		btn.size = Vector2(sz, sz + 10.0)
		btn.custom_minimum_size = Vector2(sz, sz + 10.0)
		var n_tex := btn.find_child("NodeSpriteTex", true, false) as TextureRect
		if n_tex != null:
			n_tex.offset_bottom = tex_h
			if cleared:
				n_tex.texture = TexNodeCleared
			elif is_active:
				n_tex.texture = TexNodeActive
			elif stage_idx in [4, 7, 10]:
				n_tex.texture = TexNodeChest
			else:
				n_tex.texture = TexNodeLock
		var star_l := btn.find_child("StageStarLbl", true, false) as Label
		if star_l != null:
			if cleared:
				star_l.text = "★★★"
			elif is_active:
				star_l.text = "⚔"
			else:
				star_l.text = "🔒"

	if _campaign_active_callout != null and not _campaign_stage_coords.is_empty():
		var act_i := clampi(_unlocked_map - 1, 0, _campaign_stage_coords.size() - 1)
		var acoord := _campaign_stage_coords[act_i]
		var cx := acoord.x + 62.0 if acoord.x < 560.0 else acoord.x - 422.0
		_campaign_active_callout.position = Vector2(clampf(cx, 16.0, 690.0), clampf(acoord.y - 36.0, 16.0, 1520.0))
		var mdef: Dictionary = LordHuntModelScript.get_map_def(_unlocked_map)
		var bdef: Dictionary = LordHuntModelScript.ENEMY_DEFS.get(str(mdef.get("boss_type", "dark_knight")), {}) as Dictionary
		var bname := tr(str(bdef.get("name_key", "hunt.enemy.dark_knight")))
		var mname := tr(str(mdef.get("name_key", "hunt.map.1.name")))
		if _campaign_callout_title != null:
			_campaign_callout_title.text = "%s: %s" % [tr("hunt.campaign.stage_fmt") % _unlocked_map, mname]
		if _campaign_callout_sub != null:
			_campaign_callout_sub.text = "· Boss: %s" % bname


func _draw_lobby_fx() -> void:
	if _lobby_fx_overlay == null:
		return
	var h := maxf(240.0, _lobby_fx_overlay.size.y)
	for em in _embers:
		var pos := Vector2(fposmod(float(em["x"]), maxf(300.0, _lobby_fx_overlay.size.x)), fposmod(float(em["y"]), h))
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
	var is_mob := _is_mobile_platform()
	_arena_vp_container.stretch_shrink = 2 if is_mob else 1
	_arena_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_panel.add_child(_arena_vp_container)

	_arena_vp = SubViewport.new()
	_arena_vp.name = "ArenaSubViewport"
	_arena_vp.own_world_3d = true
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

	# ÜST ARCHERO HEADER (Portre + Oda/Dalga Çubuğu + Elmas/Taş + Duraklat/Çık)
	var hud_top_bg := ColorRect.new()
	_arena_hud_bg = hud_top_bg
	hud_top_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_top_bg.offset_bottom = 176
	hud_top_bg.color = Color(0.03, 0.04, 0.08, 0.44)
	hud_top_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_panel.add_child(hud_top_bg)

	var hud_panel := Control.new()
	_arena_hud_panel = hud_panel
	hud_panel.name = "HuntTopHeader"
	hud_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_panel.offset_left = 14
	hud_panel.offset_top = 38
	hud_panel.offset_right = -14
	hud_panel.offset_bottom = 204
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arena_panel.add_child(hud_panel)

	var hvb := VBoxContainer.new()
	hvb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hvb.add_theme_constant_override("separation", 6)
	hvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_child(hvb)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	r1.alignment = BoxContainer.ALIGNMENT_BEGIN
	hvb.add_child(r1)

	# Sol: Kahraman Portresi + Lv. + Yeşil HP Barı
	var hero_hud_hb := HBoxContainer.new()
	hero_hud_hb.add_theme_constant_override("separation", 8)
	hero_hud_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(hero_hud_hb)

	var port_frame := PanelContainer.new()
	port_frame.custom_minimum_size = Vector2(76, 76)
	port_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	port_frame.add_theme_stylebox_override("panel", _make_card_sb(Color(0.09, 0.08, 0.12, 0.98), Color(0.95, 0.78, 0.30, 0.98), 3, 14))
	hero_hud_hb.add_child(port_frame)

	var port_tex := TextureRect.new()
	port_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	port_tex.texture = TexHeroPortrait
	port_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port_frame.add_child(port_tex)

	var hp_col_vb := VBoxContainer.new()
	hp_col_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_col_vb.add_theme_constant_override("separation", 3)
	hero_hud_hb.add_child(hp_col_vb)

	var lvl_sh_hb := HBoxContainer.new()
	lvl_sh_hb.add_theme_constant_override("separation", 8)
	hp_col_vb.add_child(lvl_sh_hb)

	_hud_lvl_lbl = Label.new()
	_hud_lvl_lbl.text = tr("hunt.hud.lvl_fmt") % 1
	_style_label_outline(_hud_lvl_lbl, Color.WHITE, 21, FontNunitoBold)
	lvl_sh_hb.add_child(_hud_lvl_lbl)

	_hud_shield_lbl = Label.new()
	_hud_shield_lbl.text = ""
	_style_label_outline(_hud_shield_lbl, Color(0.52, 0.90, 1.0), 18, FontNunitoBold)
	lvl_sh_hb.add_child(_hud_shield_lbl)

	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(180, 26)
	hp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_col_vb.add_child(hp_wrap)

	_hud_hp_bar = ProgressBar.new()
	_hud_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_hp_bar.show_percentage = false
	var hbg := StyleBoxFlat.new(); hbg.bg_color = Color(0.10, 0.08, 0.09, 0.94); hbg.border_color = Color(0.28, 0.24, 0.20, 0.9); hbg.set_border_width_all(2); hbg.set_corner_radius_all(12)
	var hfl := StyleBoxFlat.new(); hfl.bg_color = Color(0.28, 0.86, 0.24, 1.0); hfl.set_corner_radius_all(10)
	_hud_hp_bar.add_theme_stylebox_override("background", hbg)
	_hud_hp_bar.add_theme_stylebox_override("fill", hfl)
	hp_wrap.add_child(_hud_hp_bar)

	_hud_hp_lbl = Label.new()
	_hud_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_hp_lbl.text = "360 / 360"
	_style_label_outline(_hud_hp_lbl, Color.WHITE, 16, FontNunitoBold)
	hp_wrap.add_child(_hud_hp_lbl)

	# Orta: Oda X / 10 Rozeti + 3-Dalga İlerleme Çubuğu + Kalan Düşman
	var mid_title_vb := VBoxContainer.new()
	mid_title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_title_vb.add_theme_constant_override("separation", 3)
	r1.add_child(mid_title_vb)

	var room_pc := PanelContainer.new()
	room_pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_attach_chamfer_bg(room_pc, Color(0.18, 0.14, 0.18, 0.95), Color(0.08, 0.07, 0.12, 0.96), Color(0.88, 0.72, 0.34), Color(1.0, 0.94, 0.68), 10.0, false, false)
	mid_title_vb.add_child(room_pc)

	_hud_room_lbl = Label.new()
	_hud_room_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_room_lbl.text = tr("hunt.hud.room_short_fmt") % [1, LordHuntModelScript.TOTAL_ROOMS]
	_style_label_outline(_hud_room_lbl, Color(1.0, 0.94, 0.78), 21, FontNunitoBold)
	room_pc.add_child(_hud_room_lbl)

	var wave_bar_wrap := Control.new()
	wave_bar_wrap.custom_minimum_size = Vector2(260, 22)
	wave_bar_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid_title_vb.add_child(wave_bar_wrap)

	_hud_wave_bar = ProgressBar.new()
	_hud_wave_bar.anchor_left = 0.0; _hud_wave_bar.anchor_right = 0.88
	_hud_wave_bar.anchor_top = 0.20; _hud_wave_bar.anchor_bottom = 0.80
	_hud_wave_bar.max_value = 1.0
	_hud_wave_bar.value = 0.18
	_hud_wave_bar.show_percentage = false
	var wbg := StyleBoxFlat.new(); wbg.bg_color = Color(0.14, 0.12, 0.16, 0.94); wbg.border_color = Color(0.44, 0.38, 0.28); wbg.set_border_width_all(1); wbg.set_corner_radius_all(6)
	var wfl := StyleBoxFlat.new(); wfl.bg_color = Color(0.98, 0.76, 0.18, 1.0); wfl.set_corner_radius_all(5)
	_hud_wave_bar.add_theme_stylebox_override("background", wbg)
	_hud_wave_bar.add_theme_stylebox_override("fill", wfl)
	wave_bar_wrap.add_child(_hud_wave_bar)

	for m_frac in [0.28, 0.56, 0.82]:
		var sw_l := Label.new()
		sw_l.anchor_left = float(m_frac); sw_l.anchor_right = float(m_frac)
		sw_l.anchor_top = 0.5; sw_l.anchor_bottom = 0.5
		sw_l.offset_left = -10; sw_l.offset_top = -12; sw_l.offset_right = 10; sw_l.offset_bottom = 12
		sw_l.text = "⚔"
		_style_label_outline(sw_l, Color(0.96, 0.94, 0.88), 15, FontNunitoBold)
		wave_bar_wrap.add_child(sw_l)

	var chest_ico := TextureRect.new()
	chest_ico.anchor_left = 0.88; chest_ico.anchor_right = 1.0
	chest_ico.anchor_top = 0.0; chest_ico.anchor_bottom = 1.0
	chest_ico.texture = TexChestReward
	chest_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chest_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	wave_bar_wrap.add_child(chest_ico)

	_hud_rem_lbl = Label.new()
	_hud_rem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_rem_lbl.text = "☠ " + (tr("hunt.hud.remaining_fmt") % 0)
	_style_label_outline(_hud_rem_lbl, Color(0.96, 0.96, 1.0), 17, FontNunitoBold)
	mid_title_vb.add_child(_hud_rem_lbl)

	_hud_wave_lbl = Label.new()
	_hud_wave_lbl.visible = false
	_hud_wave_lbl.text = tr("hunt.hud.wave") % [1, 3]
	mid_title_vb.add_child(_hud_wave_lbl)

	# Sağ: Değerli Taş + Elmas + Duraklat / Çık
	var right_hud_vb := VBoxContainer.new()
	right_hud_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	right_hud_vb.add_theme_constant_override("separation", 4)
	r1.add_child(right_hud_vb)

	var res_hb := HBoxContainer.new()
	res_hb.alignment = BoxContainer.ALIGNMENT_END
	res_hb.add_theme_constant_override("separation", 6)
	right_hud_vb.add_child(res_hb)

	var pgem_ico := TextureRect.new()
	pgem_ico.custom_minimum_size = Vector2(28, 28)
	pgem_ico.texture = TexGemIcon
	pgem_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pgem_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	res_hb.add_child(pgem_ico)

	_hud_pending_lbl = Label.new()
	_hud_pending_lbl.text = "0"
	_style_label_outline(_hud_pending_lbl, Color(1.0, 0.88, 0.46), 21, FontNunitoBold)
	res_hb.add_child(_hud_pending_lbl)

	var d_ico := TextureRect.new()
	d_ico.custom_minimum_size = Vector2(26, 26)
	d_ico.texture = TexDiamondIcon
	d_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	res_hb.add_child(d_ico)

	_hud_diamonds_lbl = Label.new()
	_hud_diamonds_lbl.text = "0"
	_style_label_outline(_hud_diamonds_lbl, Color(0.62, 0.90, 1.0), 21, FontNunitoBold)
	res_hb.add_child(_hud_diamonds_lbl)

	var ctrl_hb := HBoxContainer.new()
	ctrl_hb.alignment = BoxContainer.ALIGNMENT_END
	ctrl_hb.add_theme_constant_override("separation", 6)
	right_hud_vb.add_child(ctrl_hb)

	_hud_pause_btn = Button.new()
	_hud_pause_btn.name = "BtnPauseHunt"
	_hud_pause_btn.custom_minimum_size = Vector2(58, 46)
	_hud_pause_btn.text = "⏸"
	_make_game_btn(_hud_pause_btn, Color(0.14, 0.22, 0.38), Color(0.68, 0.78, 0.94), FontNunitoBold, 20, Color.WHITE, 12, 4)
	_hud_pause_btn.pressed.connect(_on_hud_pause_pressed)
	ctrl_hb.add_child(_hud_pause_btn)

	_hud_exit_btn = Button.new()
	_hud_exit_btn.name = "BtnExitHunt"
	_hud_exit_btn.custom_minimum_size = Vector2(118, 46)
	_hud_exit_btn.text = "✕ " + tr("hunt.hud.exit_mini")
	_make_game_btn(_hud_exit_btn, Color(0.54, 0.13, 0.18), Color(0.96, 0.50, 0.44), FontNunitoBold, 17, Color.WHITE, 12, 4)
	_hud_exit_btn.pressed.connect(_on_hud_exit_pressed)
	ctrl_hb.add_child(_hud_exit_btn)

	_hud_skills_box = HBoxContainer.new()
	_hud_skills_box.add_theme_constant_override("separation", 10)
	hvb.add_child(_hud_skills_box)

	# Boss Can Çubuğu (Oda 5)
	_boss_bar_box = PanelContainer.new()
	_boss_bar_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_bar_box.offset_left = 42
	_boss_bar_box.offset_top = 186
	_boss_bar_box.offset_right = -42
	_boss_bar_box.offset_bottom = 276
	_boss_bar_box.add_theme_stylebox_override("panel", _make_glass_panel_sb(Color(0.16, 0.05, 0.09, 0.92), Color(0.96, 0.36, 0.30), 2, 16))
	_boss_bar_box.hide()
	_arena_panel.add_child(_boss_bar_box)
	var bvb := VBoxContainer.new()
	_boss_bar_box.add_child(bvb)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_lbl.text = tr("hunt.enemy.dark_knight")
	_style_label_outline(_boss_name_lbl, Color(1.0, 0.72, 0.64), 23, FontNunitoBold)
	bvb.add_child(_boss_name_lbl)
	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 22)
	_boss_hp_bar.show_percentage = false
	var bfl := StyleBoxFlat.new(); bfl.bg_color = Color(0.92, 0.20, 0.24, 1.0); bfl.set_corner_radius_all(8)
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
	_joy_base_draw.resized.connect(_joy_base_draw.queue_redraw)
	_joystick_zone.add_child(_joy_base_draw)

	# Alt Aktif Yetenek Küreleri (Atıl & Yaylım) - parmakla rahat basılacak konum ve boyut
	_hud_dash_btn = Button.new()
	_hud_dash_btn.name = "BtnHuntDash"
	_hud_dash_btn.anchor_left = 0.0; _hud_dash_btn.anchor_top = 1.0
	_hud_dash_btn.anchor_right = 0.0; _hud_dash_btn.anchor_bottom = 1.0
	_hud_dash_btn.offset_left = 32; _hud_dash_btn.offset_top = -254
	_hud_dash_btn.offset_right = 192; _hud_dash_btn.offset_bottom = -94
	_hud_dash_btn.text = ""
	_hud_dash_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var d_sb := StyleBoxTexture.new(); d_sb.texture = TexDashOrb
	var d_hb := d_sb.duplicate() as StyleBoxTexture; d_hb.modulate_color = Color(1.12, 1.12, 1.18)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		_hud_dash_btn.add_theme_stylebox_override(st, d_hb if st == "hover" or st == "pressed" else d_sb)
	_hud_dash_btn.pressed.connect(func():
		if _arena_ctrl != null and _arena_ctrl.has_method("trigger_dash"):
			_arena_ctrl.call("trigger_dash")
	)
	_arena_panel.add_child(_hud_dash_btn)

	_hud_dash_cd_lbl = Label.new()
	_hud_dash_cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_dash_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_dash_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_dash_cd_lbl.text = ""
	_hud_dash_cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(_hud_dash_cd_lbl, Color.WHITE, 34, FontNunitoBold)
	_hud_dash_btn.add_child(_hud_dash_cd_lbl)

	_hud_volley_btn = Button.new()
	_hud_volley_btn.name = "BtnHuntVolley"
	_hud_volley_btn.anchor_left = 1.0; _hud_volley_btn.anchor_top = 1.0
	_hud_volley_btn.anchor_right = 1.0; _hud_volley_btn.anchor_bottom = 1.0
	_hud_volley_btn.offset_left = -196; _hud_volley_btn.offset_top = -258
	_hud_volley_btn.offset_right = -32; _hud_volley_btn.offset_bottom = -94
	_hud_volley_btn.text = ""
	_hud_volley_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v_sb := StyleBoxTexture.new(); v_sb.texture = TexVolleyOrb
	var v_hb := v_sb.duplicate() as StyleBoxTexture; v_hb.modulate_color = Color(1.14, 1.10, 1.04)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		_hud_volley_btn.add_theme_stylebox_override(st, v_hb if st == "hover" or st == "pressed" else v_sb)
	_hud_volley_btn.pressed.connect(func():
		if _arena_ctrl != null and _arena_ctrl.has_method("trigger_volley"):
			_arena_ctrl.call("trigger_volley")
	)
	_arena_panel.add_child(_hud_volley_btn)

	_hud_volley_cd_lbl = Label.new()
	_hud_volley_cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_volley_cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_volley_cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud_volley_cd_lbl.text = ""
	_hud_volley_cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(_hud_volley_cd_lbl, Color.WHITE, 34, FontNunitoBold)
	_hud_volley_btn.add_child(_hud_volley_cd_lbl)

	_build_tutorial_overlay()


func _build_tutorial_overlay() -> void:
	_tut_overlay = Control.new()
	_tut_overlay.name = "HuntTutorialOverlay"
	_tut_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tut_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_overlay.hide()
	_arena_panel.add_child(_tut_overlay)

	_tut_fx_draw = Control.new()
	_tut_fx_draw.name = "HuntTutFX"
	_tut_fx_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tut_fx_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_fx_draw.draw.connect(_draw_hunt_tutorial_fx)
	_tut_overlay.add_child(_tut_fx_draw)

	_tut_card = PanelContainer.new()
	_tut_card.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_tut_card.offset_left = 44
	_tut_card.offset_right = -44
	_tut_card.offset_top = 196
	_tut_card.offset_bottom = 412
	_tut_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_card.add_theme_stylebox_override("panel", _make_glass_panel_sb(Color(0.06, 0.08, 0.14, 0.94), Color(0.96, 0.76, 0.30, 0.96), 2, 20))
	_tut_overlay.add_child(_tut_card)

	var tvb := VBoxContainer.new()
	tvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_theme_constant_override("separation", 8)
	_tut_card.add_child(tvb)

	var top_r := HBoxContainer.new()
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tvb.add_child(top_r)

	_tut_step_lbl = Label.new()
	_tut_step_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tut_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_step_lbl.text = tr("hunt.tut.step_fmt") % 1
	_style_label_outline(_tut_step_lbl, Color(0.98, 0.84, 0.44), 19, FontNunitoBold)
	top_r.add_child(_tut_step_lbl)

	_tut_skip_btn = Button.new()
	_tut_skip_btn.name = "BtnSkipHuntTutorial"
	_tut_skip_btn.custom_minimum_size = Vector2(110, 42)
	_tut_skip_btn.text = tr("hunt.tut.skip")
	_tut_skip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_make_game_btn(_tut_skip_btn, Color(0.22, 0.16, 0.14, 0.96), Color(0.84, 0.64, 0.32), FontNunitoBold, 19, Color(0.98, 0.94, 0.84), 12, 4)
	_tut_skip_btn.pressed.connect(func(): _finish_tutorial(true))
	top_r.add_child(_tut_skip_btn)

	_tut_title_lbl = Label.new()
	_tut_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_title_lbl.text = tr("hunt.tut.step1_title")
	_style_label_outline(_tut_title_lbl, Color(1.0, 0.92, 0.52), 27, FontNunitoBold)
	tvb.add_child(_tut_title_lbl)

	_tut_desc_lbl = Label.new()
	_tut_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tut_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_desc_lbl.text = tr("hunt.tut.step1_desc")
	_style_label_outline(_tut_desc_lbl, Color(0.96, 0.97, 1.0), 21, FontNunitoBold)
	tvb.add_child(_tut_desc_lbl)

	_tut_progress_bar = ProgressBar.new()
	_tut_progress_bar.custom_minimum_size = Vector2(0, 10)
	_tut_progress_bar.max_value = 100.0
	_tut_progress_bar.value = 0.0
	_tut_progress_bar.show_percentage = false
	_tut_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tpb_bg := StyleBoxFlat.new(); tpb_bg.bg_color = Color(0.14, 0.16, 0.24, 0.95); tpb_bg.set_corner_radius_all(5)
	var tpb_fl := StyleBoxFlat.new(); tpb_fl.bg_color = Color(0.98, 0.78, 0.24, 1.0); tpb_fl.set_corner_radius_all(5)
	_tut_progress_bar.add_theme_stylebox_override("background", tpb_bg)
	_tut_progress_bar.add_theme_stylebox_override("fill", tpb_fl)
	tvb.add_child(_tut_progress_bar)

	_tut_hand_rect = TextureRect.new()
	_tut_hand_rect.texture = TexPointerHand
	_tut_hand_rect.custom_minimum_size = Vector2(92, 92)
	_tut_hand_rect.size = Vector2(92, 92)
	_tut_hand_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tut_hand_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tut_hand_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tut_overlay.add_child(_tut_hand_rect)


func _draw_popups_overlay() -> void:
	if _popups_overlay == null:
		return
	var vp_scale := Vector2.ONE
	if _arena_vp != null and _arena_vp_container != null and _arena_vp.size.x > 0 and _arena_vp.size.y > 0:
		vp_scale = _arena_vp_container.size / Vector2(_arena_vp.size)
	var fnt: Font = FontNunitoBold if FontNunitoBold != null else ThemeDB.fallback_font
	# 1) Ekran üzeri eğimli can çubukları (Kahraman + Düşmanlar)
	for hb in _hp_anchors_cache:
		var sp_hp: Vector2 = (hb.get("screen_pos", Vector2.ZERO) as Vector2) * vp_scale
		var hp_val: float = float(hb.get("hp", 0.0))
		var max_hp: float = maxf(1.0, float(hb.get("max_hp", 1.0)))
		var ratio: float = clampf(hp_val / max_hp, 0.0, 1.0)
		var is_lord: bool = bool(hb.get("is_lord", false))
		var is_boss: bool = bool(hb.get("is_boss", false))
		var bar_w: float = 96.0 if is_lord else (120.0 if is_boss else 70.0)
		var bar_h: float = 11.0 if is_lord else (11.0 if is_boss else 8.0)
		var rect_bg := Rect2(sp_hp - Vector2(bar_w * 0.5, 0.0), Vector2(bar_w, bar_h))
		_popups_overlay.draw_rect(rect_bg.grow(2.0), Color(0.05, 0.04, 0.06, 0.92), true)
		_popups_overlay.draw_rect(rect_bg, Color(0.16, 0.10, 0.12, 0.94), true)
		var fill_col := Color(0.28, 0.90, 0.24) if is_lord else (Color(0.96, 0.56, 0.16) if is_boss else Color(0.92, 0.20, 0.22))
		if ratio > 0.01:
			_popups_overlay.draw_rect(Rect2(rect_bg.position, Vector2(bar_w * ratio, bar_h)), fill_col, true)
		if is_lord:
			var sh_v: float = float(hb.get("shield", 0.0))
			if sh_v > 1.0:
				var sh_r: float = clampf(sh_v / max_hp, 0.0, 1.0)
				_popups_overlay.draw_rect(Rect2(rect_bg.position + Vector2(0.0, bar_h - 3.0), Vector2(bar_w * sh_r, 3.0)), Color(0.45, 0.90, 1.0), true)
			if fnt != null:
				var hp_txt := str(int(round(hp_val)))
				var tpos := Vector2(sp_hp.x - 40.0, sp_hp.y - 5.0)
				for off in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 2)]:
					_popups_overlay.draw_string(fnt, tpos + (off as Vector2), hp_txt, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 19, Color(0.02, 0.02, 0.04, 0.95))
				_popups_overlay.draw_string(fnt, tpos, hp_txt, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 19, Color.WHITE)

	# 2) Kalın konturlu hasar sayıları (-782, -426 vb.)
	if fnt == null or _popups_cache.is_empty():
		return
	for p in _popups_cache:
		var sp: Vector2 = (p["screen_pos"] as Vector2) * vp_scale
		var txt: String = str(p["text"])
		var col: Color = p["color"]
		var sz := int(round(32.0 * float(p.get("scale", 1.0))))
		var ol := Color(0.03, 0.02, 0.02, col.a * 0.96)
		for off in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 3), Vector2(-2, -2), Vector2(2, 2)]:
			_popups_overlay.draw_string(fnt, sp + (off as Vector2), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, ol)
		_popups_overlay.draw_string(fnt, sp, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, sz, col)


func _draw_joystick() -> void:
	if _joy_base_draw == null:
		return
	var idle_center := Vector2(_joy_base_draw.size.x * 0.5, _joy_base_draw.size.y - 138.0)
	var c := _joy_center if _joy_active else idle_center
	var k := _joy_knob if _joy_active else c
	var base_a := 0.92 if _joy_active else 0.56
	_joy_base_draw.draw_texture_rect(TexJoyRing, Rect2(c - Vector2(88.0, 88.0), Vector2(176.0, 176.0)), false, Color(1.0, 1.0, 1.0, base_a))
	_joy_base_draw.draw_texture_rect(TexJoyKnob, Rect2(k - Vector2(40.0, 40.0), Vector2(80.0, 80.0)), false, Color(1.0, 1.0, 1.0, minf(1.0, base_a + 0.10)))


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

	_pause_title_lbl = Label.new()
	_pause_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title_lbl.text = tr("hunt.pause.title")
	_style_label_outline(_pause_title_lbl, Color(1.0, 0.90, 0.48), 36, FontCinzelBold)
	vb.add_child(_pause_title_lbl)

	_pause_skills_lbl = Label.new()
	_pause_skills_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_skills_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label_outline(_pause_skills_lbl, Color(0.90, 0.94, 1.0), 22, FontNunitoBold)
	vb.add_child(_pause_skills_lbl)

	_pause_resume_btn = Button.new()
	_pause_resume_btn.name = "BtnResumeHunt"
	_pause_resume_btn.custom_minimum_size = Vector2(440, 88)
	_pause_resume_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_resume_btn.text = tr("hunt.pause.resume")
	_make_game_btn(_pause_resume_btn, Color(0.11, 0.46, 0.28), Color(0.46, 0.92, 0.62), FontNunitoBold, 26, Color.WHITE, 18, 10)
	_pause_resume_btn.pressed.connect(_on_resume_hunt_pressed)
	vb.add_child(_pause_resume_btn)

	_pause_exit_btn = Button.new()
	_pause_exit_btn.name = "BtnPauseExitHunt"
	_pause_exit_btn.custom_minimum_size = Vector2(440, 82)
	_pause_exit_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pause_exit_btn.text = tr("hunt.pause.exit_btn")
	_make_game_btn(_pause_exit_btn, Color(0.54, 0.14, 0.18), Color(0.96, 0.50, 0.44), FontNunitoBold, 24, Color.WHITE, 18, 10)
	_pause_exit_btn.pressed.connect(func():
		_pause_overlay.hide()
		_confirm_exit_run()
	)
	vb.add_child(_pause_exit_btn)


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

	_confirm_title_lbl = Label.new()
	_confirm_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title_lbl.text = tr("hunt.confirm_exit.title")
	_style_label_outline(_confirm_title_lbl, Color(1.0, 0.88, 0.46), 34, FontCinzelBold)
	vb.add_child(_confirm_title_lbl)

	_confirm_desc_lbl = Label.new()
	_confirm_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_desc_lbl.text = tr("hunt.confirm_exit.desc")
	_style_label_outline(_confirm_desc_lbl, Color(0.94, 0.95, 1.0), 22, FontNunitoBold)
	vb.add_child(_confirm_desc_lbl)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)

	_confirm_stay_btn = Button.new()
	_confirm_stay_btn.custom_minimum_size = Vector2(310, 82)
	_confirm_stay_btn.text = tr("hunt.pause.resume")
	_make_game_btn(_confirm_stay_btn, Color(0.11, 0.46, 0.28), Color(0.46, 0.92, 0.62), FontNunitoBold, 24, Color.WHITE, 18, 8)
	_confirm_stay_btn.pressed.connect(func():
		_confirm_exit_overlay.hide()
		if _arena_ctrl != null:
			_arena_ctrl.set_paused(false)
	)
	hb.add_child(_confirm_stay_btn)

	_confirm_exit_btn = Button.new()
	_confirm_exit_btn.custom_minimum_size = Vector2(310, 82)
	_confirm_exit_btn.text = tr("hunt.pause.exit_btn")
	_make_game_btn(_confirm_exit_btn, Color(0.54, 0.14, 0.18), Color(0.96, 0.50, 0.44), FontNunitoBold, 23, Color.WHITE, 18, 8)
	_confirm_exit_btn.pressed.connect(func():
		_confirm_exit_overlay.hide()
		_confirm_exit_run()
	)
	hb.add_child(_confirm_exit_btn)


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
	_style_label_outline(_clear_title_lbl, Color(1.0, 0.90, 0.44), 36, FontCinzelBold)
	vb.add_child(_clear_title_lbl)

	var loot_card := PanelContainer.new()
	loot_card.add_theme_stylebox_override("panel", _make_glass_panel_sb(Color(0.08, 0.09, 0.16, 0.94), Color(0.96, 0.64, 0.30, 0.85), 2, 18))
	vb.add_child(loot_card)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 8)
	loot_card.add_child(lvb)

	var lr1 := HBoxContainer.new()
	lr1.alignment = BoxContainer.ALIGNMENT_CENTER
	lr1.add_theme_constant_override("separation", 12)
	lvb.add_child(lr1)
	var gi1 := TextureRect.new()
	gi1.custom_minimum_size = Vector2(46, 46)
	gi1.texture = TexGemIcon
	gi1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gi1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lr1.add_child(gi1)
	_clear_room_gems_lbl = Label.new()
	_style_label_outline(_clear_room_gems_lbl, Color(0.54, 0.98, 0.62), 27, FontNunitoBold)
	lr1.add_child(_clear_room_gems_lbl)

	_clear_total_gems_lbl = Label.new()
	_clear_total_gems_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_outline(_clear_total_gems_lbl, Color(1.0, 0.92, 0.56), 28, FontNunitoBold)
	lvb.add_child(_clear_total_gems_lbl)

	var warn_card := PanelContainer.new()
	warn_card.add_theme_stylebox_override("panel", _make_glass_panel_sb(Color(0.24, 0.07, 0.09, 0.92), Color(0.98, 0.44, 0.38, 0.88), 2, 16))
	vb.add_child(warn_card)
	_clear_warn_lbl = Label.new()
	_clear_warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear_warn_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clear_warn_lbl.text = "⚠ " + tr("hunt.clear.risk_warning")
	_style_label_outline(_clear_warn_lbl, Color(1.0, 0.86, 0.82), 21, FontNunitoBold)
	warn_card.add_child(_clear_warn_lbl)

	_clear_continue_btn = Button.new()
	_clear_continue_btn.name = "BtnContinueHunt"
	_clear_continue_btn.custom_minimum_size = Vector2(0, 96)
	_make_game_btn(_clear_continue_btn, Color(0.11, 0.48, 0.29), Color(0.46, 0.94, 0.62), FontNunitoBold, 27, Color.WHITE, 20, 12)
	_clear_continue_btn.pressed.connect(_on_clear_continue_pressed)
	vb.add_child(_clear_continue_btn)

	_clear_take_all_btn = Button.new()
	_clear_take_all_btn.name = "BtnTakeAllExit"
	_clear_take_all_btn.custom_minimum_size = Vector2(0, 86)
	_clear_take_all_btn.text = tr("hunt.clear.take_all_btn")
	_make_game_btn(_clear_take_all_btn, Color(0.16, 0.25, 0.46), Color(0.52, 0.78, 0.98), FontNunitoBold, 24, Color.WHITE, 18, 10)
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
	dim.color = Color(0.02, 0.02, 0.05, 0.24)
	_skill_overlay.add_child(dim)

	var center_vb := VBoxContainer.new()
	center_vb.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center_vb.offset_left = 24; center_vb.offset_top = 188; center_vb.offset_right = -24; center_vb.offset_bottom = 980
	center_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	center_vb.add_theme_constant_override("separation", 12)
	_skill_overlay.add_child(center_vb)

	# Kırmızı-Altın Taçlı Kurdele Başlığı
	var hdr_wrap := Control.new()
	hdr_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hdr_wrap.custom_minimum_size = Vector2(720, 144)
	center_vb.add_child(hdr_wrap)

	var rib_tex := TextureRect.new()
	rib_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	rib_tex.texture = TexRibbonGold
	rib_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rib_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rib_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_wrap.add_child(rib_tex)

	_skill_hdr_lbl = Label.new()
	_skill_hdr_lbl.anchor_left = 0.08; _skill_hdr_lbl.anchor_right = 0.92
	_skill_hdr_lbl.anchor_top = 0.22; _skill_hdr_lbl.anchor_bottom = 0.72
	_skill_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_hdr_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skill_hdr_lbl.text = tr("hunt.skill.choose_title")
	_style_label_outline(_skill_hdr_lbl, Color(1.0, 0.95, 0.74), 34, FontCinzelBold)
	hdr_wrap.add_child(_skill_hdr_lbl)

	_skill_sub_lbl = Label.new()
	_skill_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_sub_lbl.text = tr("hunt.skill.subtitle")
	_style_label_outline(_skill_sub_lbl, Color(0.95, 0.96, 1.0), 22, FontNunitoBold)
	center_vb.add_child(_skill_sub_lbl)

	_skill_cards_box = HBoxContainer.new()
	_skill_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_skill_cards_box.add_theme_constant_override("separation", 14)
	center_vb.add_child(_skill_cards_box)

	_skill_confirm_btn = Button.new()
	_skill_confirm_btn.name = "BtnConfirmSkill"
	_skill_confirm_btn.anchor_left = 0.5; _skill_confirm_btn.anchor_right = 0.5
	_skill_confirm_btn.anchor_top = 1.0; _skill_confirm_btn.anchor_bottom = 1.0
	_skill_confirm_btn.offset_left = -150; _skill_confirm_btn.offset_top = -126
	_skill_confirm_btn.offset_right = 150; _skill_confirm_btn.offset_bottom = -42
	_skill_confirm_btn.text = tr("hunt.skill.select_btn")
	_skill_confirm_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_make_chamfer_btn(_skill_confirm_btn, Color(0.18, 0.62, 0.24), Color(0.09, 0.38, 0.14), Color(0.68, 0.96, 0.52), Color(0.88, 1.0, 0.78), FontNunitoBold, 32, Color.WHITE, 16.0, 10, true)
	_skill_confirm_btn.pressed.connect(_confirm_selected_skill)
	_skill_overlay.add_child(_skill_confirm_btn)


func _build_revive_overlay() -> void:
	_revive_overlay = Control.new()
	_revive_overlay.name = "ReviveOverlay"
	_revive_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_revive_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_revive_overlay.hide()
	_root_ctrl.add_child(_revive_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.05, 0.84)
	_revive_overlay.add_child(dim)

	var pc := PanelContainer.new()
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -430; pc.offset_top = -340; pc.offset_right = 430; pc.offset_bottom = 340
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.09, 0.07, 0.14, 0.98), Color(0.96, 0.78, 0.34, 0.96), 3, 24))
	_revive_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	pc.add_child(vb)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(96, 96)
	ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ico.texture = TexDiamondIcon
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vb.add_child(ico)

	_revive_title_lbl = Label.new()
	_revive_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_revive_title_lbl.text = tr("hunt.revive.title")
	_style_label_outline(_revive_title_lbl, Color(1.0, 0.86, 0.38), 32, FontCinzelBold)
	vb.add_child(_revive_title_lbl)

	_revive_desc_lbl = Label.new()
	_revive_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_revive_desc_lbl.text = tr("hunt.revive.desc")
	_style_label_outline(_revive_desc_lbl, Color(0.92, 0.94, 0.98), 22, FontNunitoSemiBold)
	vb.add_child(_revive_desc_lbl)

	var d_badge := PanelContainer.new()
	d_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	d_badge.add_theme_stylebox_override("panel", _make_card_sb(Color(0.08, 0.14, 0.24, 0.95), Color(0.42, 0.76, 0.98, 0.85), 2, 14))
	vb.add_child(d_badge)
	var d_hb := HBoxContainer.new()
	d_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	d_hb.add_theme_constant_override("separation", 10)
	d_badge.add_child(d_hb)
	var d_sm := TextureRect.new()
	d_sm.custom_minimum_size = Vector2(36, 36)
	d_sm.texture = TexDiamondIcon
	d_sm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_sm.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d_hb.add_child(d_sm)
	_revive_diamonds_lbl = Label.new()
	_revive_diamonds_lbl.name = "LblReviveDiamonds"
	_revive_diamonds_lbl.text = tr("hunt.revive.cur_diamonds") % 0
	_style_label_outline(_revive_diamonds_lbl, Color(0.62, 0.92, 1.0), 24, FontNunitoBold)
	d_hb.add_child(_revive_diamonds_lbl)

	_revive_status_lbl = Label.new()
	_revive_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_revive_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_revive_status_lbl.text = ""
	_revive_status_lbl.visible = false
	_style_label_outline(_revive_status_lbl, Color(1.0, 0.46, 0.38), 20, FontNunitoBold)
	vb.add_child(_revive_status_lbl)

	var btn_hb := HBoxContainer.new()
	btn_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hb.add_theme_constant_override("separation", 22)
	vb.add_child(btn_hb)

	_revive_no_btn = Button.new()
	_revive_no_btn.name = "BtnReviveNo"
	_revive_no_btn.custom_minimum_size = Vector2(280, 92)
	_revive_no_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_revive_no_btn.text = tr("hunt.revive.no_btn")
	_make_game_btn(_revive_no_btn, Color(0.46, 0.14, 0.16), Color(0.88, 0.40, 0.38), FontNunitoBold, 26, Color.WHITE, 20, 10)
	_revive_no_btn.pressed.connect(_on_revive_no_pressed)
	btn_hb.add_child(_revive_no_btn)

	_revive_yes_btn = Button.new()
	_revive_yes_btn.name = "BtnReviveYes"
	_revive_yes_btn.custom_minimum_size = Vector2(360, 92)
	_revive_yes_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_revive_yes_btn.text = tr("hunt.revive.yes_btn")
	_make_game_btn(_revive_yes_btn, Color(0.11, 0.50, 0.30), Color(0.46, 0.94, 0.62), FontNunitoBold, 26, Color.WHITE, 20, 10)
	_revive_yes_btn.pressed.connect(_on_revive_yes_pressed)
	btn_hb.add_child(_revive_yes_btn)


func _current_player_diamonds() -> int:
	var sm := _store_mgr()
	if sm != null and sm.has_method("get_diamonds"):
		return maxi(0, int(sm.call("get_diamonds")))
	var loop := Engine.get_main_loop()
	var gs: Node = (loop as SceneTree).root.get_node_or_null("GameState") if loop is SceneTree else null
	if gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		return maxi(0, int((gs.get("player") as Dictionary).get("diamonds", 0)))
	return 0


func _refresh_revive_diamonds_ui() -> void:
	if _revive_overlay == null or not _revive_overlay.visible:
		return
	var cur_d := _current_player_diamonds()
	if _revive_diamonds_lbl != null:
		_revive_diamonds_lbl.text = tr("hunt.revive.cur_diamonds") % cur_d
	if _revive_status_lbl != null and cur_d >= LordHuntModelScript.REVIVE_DIAMOND_COST:
		_revive_status_lbl.text = ""
		_revive_status_lbl.visible = false


func _on_revive_yes_pressed() -> void:
	var cur_d := _current_player_diamonds()
	if cur_d < LordHuntModelScript.REVIVE_DIAMOND_COST:
		if _revive_status_lbl != null:
			_revive_status_lbl.text = tr("hunt.revive.need_diamonds") % [LordHuntModelScript.REVIVE_DIAMOND_COST, cur_d]
			_revive_status_lbl.visible = true
		_on_open_market_pressed()
		return
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("revive_hunt_lord"):
		return
	var res: Dictionary = lm.call("revive_hunt_lord") as Dictionary
	if not bool(res.get("ok", false)):
		if _revive_status_lbl != null:
			_revive_status_lbl.text = str(res.get("error", ""))
			_revive_status_lbl.visible = not _revive_status_lbl.text.is_empty()
		if bool(res.get("need_diamonds", false)):
			_on_open_market_pressed()
		return
	_revive_overlay.hide()
	_refresh_header_diamonds()
	_in_arena = true
	if _is_mobile_platform():
		_set_realtime_fps(true)
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _arena_ctrl != null and _arena_ctrl.has_method("revive_lord"):
		_arena_ctrl.call("revive_lord")


func _on_revive_no_pressed() -> void:
	if _revive_overlay != null:
		_revive_overlay.hide()
	_revive_declined = true
	_finalize_run("death", _pending_death_rc, _pending_death_pg, true)


func _input(event: InputEvent) -> void:
	if not visible or _in_arena or _lobby_panel == null or not _lobby_panel.visible:
		return
	if _campaign_scroll == null or _campaign_canvas == null:
		return
	if (_craft_overlay != null and _craft_overlay.visible) or (_refill_overlay != null and _refill_overlay.visible) or (_revive_overlay != null and _revive_overlay.visible):
		return
	if _standalone_lord_modal != null and is_instance_valid(_standalone_lord_modal) and _standalone_lord_modal.visible:
		return
	var map_rect := _campaign_scroll.get_global_rect()
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and map_rect.has_point(st.position):
			_map_touch_idx = st.index
			_map_touch_start_y = st.position.y
			_map_touch_scroll_start = _campaign_scroll.scroll_vertical
			_map_touch_dragged = false
		elif not st.pressed and st.index == _map_touch_idx:
			_map_touch_idx = -1
			if _map_touch_dragged:
				_map_drag_release_msec = Time.get_ticks_msec()
				call_deferred("set", "_map_touch_dragged", false)
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _map_touch_idx:
			var dy := sd.position.y - _map_touch_start_y
			if absf(dy) > 8.0:
				_map_touch_dragged = true
			if _map_touch_dragged:
				var max_sc := maxi(0, int(_campaign_canvas.size.y - _campaign_scroll.size.y))
				_campaign_scroll.scroll_vertical = clampi(_map_touch_scroll_start - int(round(dy)), 0, max_sc)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and map_rect.has_point(mb.position):
				_map_touch_idx = 999
				_map_touch_start_y = mb.position.y
				_map_touch_scroll_start = _campaign_scroll.scroll_vertical
				_map_touch_dragged = false
			elif not mb.pressed and _map_touch_idx == 999:
				_map_touch_idx = -1
				if _map_touch_dragged:
					_map_drag_release_msec = Time.get_ticks_msec()
					call_deferred("set", "_map_touch_dragged", false)
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _map_touch_idx == 999 and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var dy_m := mm.position.y - _map_touch_start_y
			if absf(dy_m) > 8.0:
				_map_touch_dragged = true
			if _map_touch_dragged:
				var max_sc_m := maxi(0, int(_campaign_canvas.size.y - _campaign_scroll.size.y))
				_campaign_scroll.scroll_vertical = clampi(_map_touch_scroll_start - int(round(dy_m)), 0, max_sc_m)
				get_viewport().set_input_as_handled()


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

	_result_ok_btn = Button.new()
	_result_ok_btn.name = "BtnResultReturn"
	_result_ok_btn.custom_minimum_size = Vector2(420, 90)
	_result_ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_ok_btn.text = tr("hunt.result.return_lobby")
	_make_game_btn(_result_ok_btn, Color(0.11, 0.48, 0.29), Color(0.46, 0.94, 0.62), FontNunitoBold, 27, Color.WHITE, 20, 10)
	_result_ok_btn.pressed.connect(func():
		_result_overlay.hide()
		_show_lobby_view()
		_refresh_lobby()
	)
	vb.add_child(_result_ok_btn)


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

	var safe_top := _get_safe_top_px()
	var safe_bot := _get_safe_bottom_px()
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	mc.add_theme_constant_override("margin_left", 40)
	mc.add_theme_constant_override("margin_right", 40)
	mc.add_theme_constant_override("margin_top", int(round(maxf(84.0, safe_top + 20.0))))
	mc.add_theme_constant_override("margin_bottom", int(round(maxf(64.0, safe_bot + 20.0))))
	_craft_overlay.add_child(mc)

	var pc := PanelContainer.new()
	pc.clip_contents = true
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.custom_minimum_size = Vector2(0, 640)
	pc.add_theme_stylebox_override("panel", _make_card_sb(Color(0.10, 0.08, 0.17, 0.98), Color(0.80, 0.54, 0.98, 0.95), 3, 24))
	mc.add_child(pc)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	pc.add_child(vb)

	var thb := HBoxContainer.new()
	vb.add_child(thb)
	_forge_title_lbl = Label.new()
	_forge_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_forge_title_lbl.clip_text = true
	_forge_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_forge_title_lbl.text = tr("hunt.forge.title")
	_style_label_outline(_forge_title_lbl, Color(0.92, 0.80, 1.0), 28, FontCinzelBold)
	thb.add_child(_forge_title_lbl)
	var xbtn := Button.new()
	xbtn.name = "BtnCloseForge"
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

	_forge_desc_lbl = Label.new()
	_forge_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_forge_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_forge_desc_lbl.text = tr("hunt.forge.desc")
	_forge_desc_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	_forge_desc_lbl.add_theme_font_size_override("font_size", 21)
	_forge_desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.86, 0.94))
	vb.add_child(_forge_desc_lbl)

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
	_make_game_btn(_craft_btn, Color(0.11, 0.48, 0.29), Color(0.46, 0.94, 0.62), FontNunitoBold, 26, Color.WHITE, 20, 12)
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
	_refill_title_lbl = Label.new()
	_refill_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refill_title_lbl.text = "⚡ " + tr("hunt.refill.title")
	_style_label_outline(_refill_title_lbl, Color(0.54, 0.98, 0.72), 30, FontCinzelBold)
	thb.add_child(_refill_title_lbl)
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
	_make_game_btn(_refill_confirm_btn, Color(0.11, 0.48, 0.29), Color(0.46, 0.94, 0.62), FontNunitoBold, 25, Color.WHITE, 20, 12)
	_refill_confirm_btn.pressed.connect(_on_confirm_refill_pressed)
	vb.add_child(_refill_confirm_btn)

	_refill_market_btn = Button.new()
	_refill_market_btn.name = "BtnBuyDiamondsRefill"
	_refill_market_btn.custom_minimum_size = Vector2(0, 80)
	_refill_market_btn.text = tr("lord.btn.buy_diamonds")
	_make_game_btn(_refill_market_btn, Color(0.14, 0.25, 0.46), Color(0.50, 0.76, 0.98), FontNunitoBold, 23, Color.WHITE, 18, 10)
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
			parts.append("%s %s %d" % [tr(str(sdef.get("name_key", sid))), tr("hunt.skill.level"), int(sks[sid])])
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
	if _is_mobile_platform():
		_set_realtime_fps(false)
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lobby_panel.show()
	_arena_panel.hide()
	_pause_overlay.hide()
	_confirm_exit_overlay.hide()
	_room_clear_overlay.hide()
	_skill_overlay.hide()
	if _revive_overlay != null:
		_revive_overlay.hide()
	_result_overlay.hide()
	_craft_overlay.hide()
	if _refill_overlay != null:
		_refill_overlay.hide()
	_show_lobby_base_reset_cam()


func _show_lobby_base_reset_cam() -> void:
	_set_skill_camera(false)
	_set_lobby_tab(false)


func _apply_locale() -> void:
	if not _ui_built:
		return
	if _title_lbl != null:
		_title_lbl.text = tr("hunt.title")
	if _diamonds_hdr_lbl != null:
		_diamonds_hdr_lbl.text = tr("hunt.lobby.diamonds_label")
	if _market_btn != null:
		_market_btn.text = tr("hunt.lobby.market_btn")
	if _energy_title_lbl != null:
		_energy_title_lbl.text = tr("hunt.energy_label")
	if _refill_energy_btn != null:
		_refill_energy_btn.text = tr("hunt.refill_btn_short")
	if _gems_hdr_lbl != null:
		_gems_hdr_lbl.text = tr("hunt.gems_label")
	if _enter_cta_lbl != null:
		_enter_cta_lbl.text = tr("hunt.lobby.enter_cta")
	if _enter_cost_lbl != null:
		_enter_cost_lbl.text = "⚡ " + (tr("hunt.lobby.energy_cost_fmt") % LordHuntModelScript.ENTRY_COST)
	if _inventory_btn_lbl != null:
		_inventory_btn_lbl.text = tr("hunt.lobby.inventory_btn")
	if _craft_open_btn_lbl != null:
		_craft_open_btn_lbl.text = tr("hunt.lobby.forge_short_btn").replace(" (", "\n(")
	if _hud_pause_btn != null:
		_hud_pause_btn.text = "⏸ " + tr("hunt.hud.pause")
	if _pause_title_lbl != null:
		_pause_title_lbl.text = tr("hunt.pause.title")
	if _pause_resume_btn != null:
		_pause_resume_btn.text = tr("hunt.pause.resume")
	if _pause_exit_btn != null:
		_pause_exit_btn.text = tr("hunt.pause.exit_btn")
	if _confirm_title_lbl != null:
		_confirm_title_lbl.text = tr("hunt.confirm_exit.title")
	if _confirm_desc_lbl != null:
		_confirm_desc_lbl.text = tr("hunt.confirm_exit.desc")
	if _confirm_stay_btn != null:
		_confirm_stay_btn.text = tr("hunt.pause.resume")
	if _confirm_exit_btn != null:
		_confirm_exit_btn.text = tr("hunt.pause.exit_btn")
	if _clear_warn_lbl != null:
		_clear_warn_lbl.text = "⚠ " + tr("hunt.clear.risk_warning")
	if _clear_take_all_btn != null:
		_clear_take_all_btn.text = tr("hunt.clear.take_all_btn")
	if _skill_hdr_lbl != null:
		_skill_hdr_lbl.text = tr("hunt.skill.choose_title")
	if _skill_sub_lbl != null:
		_skill_sub_lbl.text = tr("hunt.skill.subtitle")
	if _skill_confirm_btn != null:
		_skill_confirm_btn.text = tr("hunt.skill.select_btn")
	_refresh_campaign_map()
	if _result_ok_btn != null:
		_result_ok_btn.text = tr("hunt.result.return_lobby")
	if _revive_title_lbl != null:
		_revive_title_lbl.text = tr("hunt.revive.title")
	if _revive_desc_lbl != null:
		_revive_desc_lbl.text = tr("hunt.revive.desc")
	if _revive_yes_btn != null:
		_revive_yes_btn.text = tr("hunt.revive.yes_btn")
	if _revive_no_btn != null:
		_revive_no_btn.text = tr("hunt.revive.no_btn")
	_refresh_revive_diamonds_ui()
	if _forge_title_lbl != null:
		_forge_title_lbl.text = tr("hunt.forge.title")
	if _forge_desc_lbl != null:
		_forge_desc_lbl.text = tr("hunt.forge.desc")
	if _craft_btn != null:
		_craft_btn.text = tr("hunt.forge.craft_btn")
	if _refill_title_lbl != null:
		_refill_title_lbl.text = "⚡ " + tr("hunt.refill.title")
	if _refill_confirm_btn != null:
		_refill_confirm_btn.text = tr("hunt.refill.confirm_btn")
	if _refill_market_btn != null:
		_refill_market_btn.text = tr("lord.btn.buy_diamonds")
	if _tut_skip_btn != null:
		_tut_skip_btn.text = tr("hunt.tut.skip")
	if _tut_active and _tut_step > 0:
		_tut_step_lbl.text = tr("hunt.tut.step_fmt") % _tut_step
		_tut_title_lbl.text = tr("hunt.tut.step%d_title" % _tut_step)
		_tut_desc_lbl.text = tr("hunt.tut.step%d_desc" % _tut_step)


func _build_gear_badge_overlay(parent_btn: Control, badge_text: String, badge_col: Color, is_empty_plus: bool) -> void:
	var b_pnl := PanelContainer.new()
	b_pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b_pnl.anchor_left = 1.0
	b_pnl.anchor_top = 1.0
	b_pnl.anchor_right = 1.0
	b_pnl.anchor_bottom = 1.0
	b_pnl.offset_left = -36.0 if not is_empty_plus else -30.0
	b_pnl.offset_top = -30.0
	b_pnl.offset_right = 2.0
	b_pnl.offset_bottom = 2.0
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.08, 0.10, 0.16, 0.98)
	bsb.border_color = badge_col
	bsb.set_border_width_all(2)
	bsb.set_corner_radius_all(14)
	bsb.set_content_margin_all(2)
	bsb.content_margin_left = 5
	bsb.content_margin_right = 5
	b_pnl.add_theme_stylebox_override("panel", bsb)
	parent_btn.add_child(b_pnl)

	var blbl := Label.new()
	blbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	blbl.text = badge_text
	blbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_label_outline(blbl, badge_col if not is_empty_plus else Color(1.0, 0.92, 0.56), 17 if not is_empty_plus else 19, FontNunitoBold)
	b_pnl.add_child(blbl)


func _make_gear_slot_card(slot_key: String, gear: Dictionary) -> Control:
	var ginf: Dictionary = gear.get(slot_key, {}) as Dictionary
	var eq := bool(ginf.get("equipped", false))
	var rar := str(ginf.get("rarity", "common"))
	var b_col := Color(0.94, 0.76, 0.34) if not eq else LordModelScript.rarity_color(rar)

	var btn := Button.new()
	btn.name = "GearSlot_" + slot_key
	btn.custom_minimum_size = Vector2(102, 102)
	btn.text = ""
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_tex_btn_style(btn, TexSlotGoldFrame, 8, 8)
	btn.pressed.connect(_on_open_inventory_pressed)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)

	var tex_r := TextureRect.new()
	tex_r.custom_minimum_size = Vector2(62, 62)
	tex_r.texture = load(LordModelScript.icon_path_for(slot_key))
	tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_r.modulate = Color.WHITE if eq else Color(0.96, 0.86, 0.62, 0.72)
	tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(tex_r)

	if eq:
		_build_gear_badge_overlay(btn, "+%d" % int(ginf.get("plus", 0)), b_col, false)
	return btn


func _make_accessories_slot_card(acc_cnt: int) -> Control:
	var has_acc := acc_cnt > 0
	var b_col := Color(0.78, 0.54, 1.0) if has_acc else Color(0.94, 0.76, 0.34)

	var btn := Button.new()
	btn.name = "GearSlot_accessories"
	btn.custom_minimum_size = Vector2(102, 102)
	btn.text = ""
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_tex_btn_style(btn, TexSlotGoldFrame, 8, 8)
	btn.pressed.connect(_on_open_inventory_pressed)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(cc)

	var tex_r := TextureRect.new()
	tex_r.custom_minimum_size = Vector2(62, 62)
	tex_r.texture = load(LordModelScript.icon_path_for("ring"))
	tex_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_r.modulate = Color.WHITE if has_acc else Color(0.96, 0.86, 0.62, 0.72)
	tex_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(tex_r)

	if has_acc:
		_build_gear_badge_overlay(btn, "x%d" % acc_cnt, b_col, false)
	return btn


func _change_selected_map(delta_m: int) -> void:
	_selected_map = clampi(_selected_map + delta_m, _unlocked_map, LordHuntModelScript.TOTAL_MAPS)
	if _selected_map == _unlocked_map:
		var lm := _lord_mgr()
		if lm != null and lm.has_method("set_selected_hunt_map"):
			lm.call("set_selected_hunt_map", _selected_map)
	_update_map_selector_ui()


func _diff_key_for_map(m_idx: int) -> String:
	if m_idx <= 2:
		return "hunt.diff.easy"
	if m_idx <= 5:
		return "hunt.diff.normal"
	if m_idx <= 8:
		return "hunt.diff.hard"
	return "hunt.diff.extreme"


func _update_map_selector_ui() -> void:
	_selected_map = clampi(_selected_map, _unlocked_map, LordHuntModelScript.TOTAL_MAPS)
	if _energy_badge_num_lbl != null:
		_energy_badge_num_lbl.text = "%d/%d" % [_selected_map, LordHuntModelScript.TOTAL_MAPS]
	if _enter_btn != null:
		_enter_btn.text = ""
	if _enter_content_hb != null:
		_enter_content_hb.show()
		_enter_cta_lbl.text = tr("hunt.lobby.enter_cta")
		_enter_cost_lbl.text = "⚡ " + (tr("hunt.lobby.energy_cost_fmt") % LordHuntModelScript.ENTRY_COST)
	_refresh_campaign_map()


func _refresh_lobby() -> void:
	if not _ui_built:
		return
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("get_hunt_status"):
		return
	_current_status = lm.call("get_hunt_status") as Dictionary
	_unlocked_map = clampi(int(_current_status.get("unlocked_map", 1)), 1, LordHuntModelScript.TOTAL_MAPS)
	if _selected_map < _unlocked_map or _selected_map > LordHuntModelScript.TOTAL_MAPS:
		_selected_map = _unlocked_map
	var combat: Dictionary = _current_status.get("combat", {}) as Dictionary
	var gear: Dictionary = combat.get("visual_gear", {}) as Dictionary

	_refresh_header_diamonds()
	_update_energy_labels_tick()
	_gems_val_lbl.text = str(int(_current_status.get("gems", 0)))

	for ch in _gear_left_box.get_children():
		ch.queue_free()
	for ch in _gear_right_box.get_children():
		ch.queue_free()
	for sk_l in ["helmet", "chest", "pants", "boots"]:
		_gear_left_box.add_child(_make_gear_slot_card(sk_l, gear))
	var acc_cnt := int(gear.get("accessories_count", 0))
	for sk_r in ["sword", "shield", "gloves"]:
		_gear_right_box.add_child(_make_gear_slot_card(sk_r, gear))
	_gear_right_box.add_child(_make_accessories_slot_card(acc_cnt))

	_acc_badge_lbl.text = ""
	_acc_badge_lbl.visible = false

	for ch in _stats_grid.get_children():
		ch.queue_free()
	var stat_items := [
		["⚔", tr("hunt.stat.dmg"), str(int(round(float(combat.get("damage", 38.0))))), Color(0.84, 0.90, 0.98)],
		["🛡", tr("hunt.stat.def"), str(int(round(float(combat.get("armor", 4.0)) + float(combat.get("damage_reduction", 0.0)) * 100.0))), Color(0.42, 0.72, 1.0)],
		["💥", tr("hunt.stat.crit"), "%d%%" % int(round(float(combat.get("crit_chance", 0.08)) * 100.0)), Color(0.98, 0.34, 0.36)],
		["✦", tr("hunt.stat.crit_dmg"), "%.2fx" % float(combat.get("crit_mult", 1.65)), Color(1.0, 0.78, 0.32)],
		["♥", tr("hunt.stat.hp"), str(int(combat.get("max_hp", 360))), Color(1.0, 0.30, 0.36)],
	]
	for si_i in range(stat_items.size()):
		if si_i > 0:
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(1, 38)
			sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sep.color = Color(0.45, 0.56, 0.72, 0.35)
			_stats_grid.add_child(sep)
		var si: Array = stat_items[si_i] as Array
		var cell_hb := HBoxContainer.new()
		cell_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		cell_hb.add_theme_constant_override("separation", 7)
		var ic_l := Label.new()
		ic_l.text = str(si[0])
		ic_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_style_label_outline(ic_l, si[3] as Color, 23, FontNunitoBold)
		cell_hb.add_child(ic_l)
		var txt_vb := VBoxContainer.new()
		txt_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		txt_vb.add_theme_constant_override("separation", 0)
		var k_l := Label.new()
		k_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		k_l.text = str(si[1])
		_style_label_outline(k_l, Color(0.74, 0.84, 0.96), 14, FontNunitoBold)
		txt_vb.add_child(k_l)
		var v_l := Label.new()
		v_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v_l.text = str(si[2])
		_style_label_outline(v_l, Color.WHITE, 25, FontNunitoBold)
		txt_vb.add_child(v_l)
		cell_hb.add_child(txt_vb)
		_stats_grid.add_child(cell_hb)

	_enter_btn.disabled = false
	_update_map_selector_ui()
	var low_e := int(_current_status.get("energy", 0)) < LordHuntModelScript.ENTRY_COST
	_lobby_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.54, 0.42))
	_lobby_toast_lbl.text = tr("hunt.err.insufficient_energy") if low_e else ""
	_lobby_toast_lbl.visible = not _lobby_toast_lbl.text.is_empty()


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
		_energy_regen_lbl.text = ""
		_energy_regen_lbl.visible = false
	else:
		var mins := int(rem / 60)
		var secs := rem % 60
		_energy_regen_lbl.text = "%02d:%02d" % [mins, secs]
		_energy_regen_lbl.visible = true


func _on_enter_hunt_pressed() -> void:
	var lm := _lord_mgr()
	if lm == null or not lm.has_method("start_hunt_run"):
		return
	var res: Dictionary = lm.call("start_hunt_run", 0, "", _selected_map) as Dictionary
	if not bool(res.get("ok", false)):
		_lobby_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38))
		_lobby_toast_lbl.text = str(res.get("error", tr("hunt.err.insufficient_energy")))
		_lobby_toast_lbl.visible = true
		_refresh_lobby()
		if not bool(res.get("locked_map", false)):
			_open_refill_overlay()
		return
	_active_map_index = int(res.get("map_index", _selected_map))
	_current_run_id = str(res.get("run_id", ""))
	_run_claimed = false
	_revive_declined = false
	_pending_death_rc = 0
	_pending_death_pg = 0
	_room_cleared_ready_exit = false
	_in_arena = true
	_last_hud_room = -1
	_last_hud_wave = -1
	_last_hud_total_waves = -1
	_last_hud_hp = -1
	_last_hud_shield = -1
	_last_hud_gems = -1
	_last_hud_rem = -1
	_last_hud_gate = -1
	_last_hud_skills_sig = "__init__"
	_had_popups_prev = false
	_popups_cache.clear()
	_hp_anchors_cache.clear()
	if _hud_lvl_lbl != null:
		_hud_lvl_lbl.text = tr("hunt.hud.lvl_fmt") % maxi(1, int(_current_status.get("level", 1)))
	if _hud_diamonds_lbl != null:
		var sm_d := _store_mgr()
		var d_amt := int(sm_d.call("get_diamonds")) if sm_d != null and sm_d.has_method("get_diamonds") else 0
		_hud_diamonds_lbl.text = str(d_amt)
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_set_realtime_fps(true)
	_lobby_panel.hide()
	_arena_panel.show()
	_pause_overlay.hide()
	_confirm_exit_overlay.hide()
	_room_clear_overlay.hide()
	_skill_overlay.hide()
	if _revive_overlay != null:
		_revive_overlay.hide()
	_result_overlay.hide()
	_reset_joystick()
	if _room_clear_overlay != null:
		_room_clear_overlay.hide()
	if _joystick_zone != null:
		_joystick_zone.show()
	if _hud_dash_btn != null:
		_hud_dash_btn.show()
	if _hud_volley_btn != null:
		_hud_volley_btn.show()
	if _popups_overlay != null:
		_popups_overlay.show()
	if _joy_base_draw != null:
		_joy_base_draw.call_deferred("queue_redraw")
	_arena_ctrl.start_run(_current_run_id, res.get("combat", {}) as Dictionary, 0, _active_map_index)
	_start_tutorial_if_needed()


func _joy_tutorial_center() -> Vector2:
	if _joy_base_draw != null and _tut_overlay != null and _joy_base_draw.size.x > 10.0 and _joy_base_draw.size.y > 10.0:
		var jr := _joy_base_draw.get_global_rect()
		return jr.position - _tut_overlay.global_position + Vector2(jr.size.x * 0.5, jr.size.y - 138.0)
	return Vector2(540.0, 1782.0)


func _draw_hunt_tutorial_fx() -> void:
	if _tut_fx_draw == null or not _tut_active:
		return
	var joy_c := _joy_tutorial_center()
	var pulse := 0.62 + 0.38 * sin(_tut_time * 4.5)
	var fnt: Font = FontNunitoBold if FontNunitoBold != null else ThemeDB.fallback_font
	if _tut_step == 1:
		var ring_r := 92.0 + 10.0 * sin(_tut_time * 4.0)
		_tut_fx_draw.draw_arc(joy_c, ring_r, 0.0, TAU, 48, Color(1.0, 0.86, 0.28, 0.88 * pulse), 4.0, true)
		_tut_fx_draw.draw_arc(joy_c, ring_r + 12.0, 0.0, TAU, 48, Color(0.42, 0.88, 1.0, 0.42 * pulse), 2.5, true)
		var cue := tr("hunt.tut.step1_cue")
		var pill_w := clampf(float(cue.length()) * 11.5 + 36.0, 260.0, 480.0)
		var pill_r := Rect2(Vector2(joy_c.x - pill_w * 0.5, joy_c.y - 146.0), Vector2(pill_w, 38.0))
		_tut_fx_draw.draw_rect(pill_r, Color(0.06, 0.08, 0.14, 0.88), true)
		_tut_fx_draw.draw_rect(pill_r, Color(1.0, 0.84, 0.34, 0.90), false, 2.0)
		_tut_fx_draw.draw_string(fnt, Vector2(pill_r.position.x, pill_r.position.y + 26.0), cue, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 19, Color(1.0, 0.94, 0.64))
	elif _tut_step == 2:
		var rip := fmod(_tut_time * 1.15, 1.0)
		var r_rad := 56.0 + rip * 78.0
		_tut_fx_draw.draw_arc(joy_c, r_rad, 0.0, TAU, 48, Color(0.42, 0.98, 0.62, (1.0 - rip) * 0.90), 4.0, true)
		var cue2 := tr("hunt.tut.step2_cue")
		var pill_w2 := clampf(float(cue2.length()) * 11.5 + 36.0, 280.0, 520.0)
		var pill_r2 := Rect2(Vector2(joy_c.x - pill_w2 * 0.5, joy_c.y - 146.0), Vector2(pill_w2, 38.0))
		_tut_fx_draw.draw_rect(pill_r2, Color(0.06, 0.12, 0.10, 0.90), true)
		_tut_fx_draw.draw_rect(pill_r2, Color(0.46, 0.96, 0.64, 0.92), false, 2.0)
		_tut_fx_draw.draw_string(fnt, Vector2(pill_r2.position.x, pill_r2.position.y + 26.0), cue2, HORIZONTAL_ALIGNMENT_CENTER, pill_w2, 19, Color(0.68, 1.0, 0.78))
		# Kahramanın ekran konumu etrafında hedef halkası
		if _arena_vp != null and _arena_vp_container != null and _arena_vp.size.x > 0 and _arena_vp.size.y > 0:
			var vp_scale := _arena_vp_container.size / Vector2(_arena_vp.size)
			for hb in _hp_anchors_cache:
				if bool(hb.get("is_lord", false)):
					var lsp: Vector2 = (hb.get("screen_pos", Vector2.ZERO) as Vector2) * vp_scale + _arena_vp_container.global_position - _tut_overlay.global_position + Vector2(0, 42.0)
					_tut_fx_draw.draw_arc(lsp, 52.0 + 6.0 * sin(_tut_time * 5.0), 0.0, TAU, 36, Color(0.46, 0.96, 0.64, 0.75 * pulse), 3.0, true)
					break


func _start_tutorial_if_needed() -> void:
	if _tut_overlay == null:
		return
	var already_done := bool(_current_status.get("tutorial_done", false))
	if already_done and not _force_replay_tutorial:
		_tut_active = false
		_tut_step = 0
		_tut_overlay.hide()
		return
	_force_replay_tutorial = false
	_tut_active = true
	_tut_step = 1
	_tut_move_accum = 0.0
	_tut_shots_base = int(_arena_ctrl.lord_shots_fired) if _arena_ctrl != null else 0
	_tut_time = 0.0
	_tut_step_lbl.text = tr("hunt.tut.step_fmt") % 1
	_tut_title_lbl.text = tr("hunt.tut.step1_title")
	_tut_desc_lbl.text = tr("hunt.tut.step1_desc")
	if _tut_progress_bar != null:
		_tut_progress_bar.value = 0.0
	_tut_overlay.modulate.a = 1.0
	_tut_overlay.show()
	_advance_tutorial(0.0)


func _advance_tutorial(dt: float) -> void:
	if not _tut_active or _tut_overlay == null or _arena_ctrl == null:
		return
	if bool(_arena_ctrl.get("combat_paused")):
		return
	_tut_time += dt
	var mv: Vector2 = _arena_ctrl.input_move_vec if _arena_ctrl.input_move_vec.length() > 0.05 else (_arena_ctrl.call("_read_keyboard_vector") as Vector2)
	var is_moving := mv.length() > 0.10
	var joy_c := _joy_tutorial_center()
	var hand_tip_offset := Vector2(9.0, 10.0)

	if _tut_step == 1:
		if _tut_hand_rect != null:
			_tut_hand_rect.show()
			var tip_pos := joy_c + Vector2(cos(_tut_time * 2.8) * 72.0, sin(_tut_time * 2.8) * 44.0)
			_tut_hand_rect.position = tip_pos - hand_tip_offset
			_tut_hand_rect.modulate = Color(1.0, 1.0, 1.0, 0.96)
		if is_moving:
			_tut_move_accum += dt
			if _tut_move_accum >= 0.40:
				_tut_step = 2
				_tut_shots_base = int(_arena_ctrl.lord_shots_fired)
				_tut_step_lbl.text = tr("hunt.tut.step_fmt") % 2
				_tut_title_lbl.text = tr("hunt.tut.step2_title")
				_tut_desc_lbl.text = tr("hunt.tut.step2_desc")
		if _tut_progress_bar != null:
			_tut_progress_bar.value = clampf(_tut_move_accum / 0.40, 0.0, 1.0) * 100.0 if _tut_step == 1 else 0.0
	elif _tut_step == 2:
		if _tut_hand_rect != null:
			_tut_hand_rect.show()
			var lift := fmod(_tut_time * 1.15, 1.0)
			var tip_lift := joy_c - Vector2(0.0, 12.0 + lift * 95.0)
			_tut_hand_rect.position = tip_lift - hand_tip_offset
			_tut_hand_rect.modulate = Color(1.0, 1.0, 1.0, clampf(1.25 - lift * 1.25, 0.25, 1.0))
		var shots_done := maxi(0, int(_arena_ctrl.lord_shots_fired) - _tut_shots_base)
		if _tut_progress_bar != null:
			_tut_progress_bar.value = clampf(float(shots_done) / 2.0, 0.0, 1.0) * 100.0
		if not is_moving and shots_done >= 2:
			_finish_tutorial(false)
			return
	if _tut_fx_draw != null:
		_tut_fx_draw.queue_redraw()


func _finish_tutorial(skipped: bool) -> void:
	if not _tut_active:
		return
	_tut_active = false
	_tut_step = 0
	var lm := _lord_mgr()
	if lm != null and lm.has_method("set_hunt_tutorial_done"):
		lm.call("set_hunt_tutorial_done", true)
	if not _current_status.is_empty():
		_current_status["tutorial_done"] = true
	if _tut_hand_rect != null:
		_tut_hand_rect.hide()
	if not skipped and _tut_overlay != null and _arena_ctrl != null and _arena_ctrl.vfx != null:
		_arena_ctrl.vfx.add_floating_text(_arena_ctrl.lord_pos + Vector2(0, -64), tr("hunt.tut.done_toast"), Color(1.0, 0.88, 0.36), 1.25)
	if _tut_overlay != null:
		_tut_overlay.hide()


func _on_arena_hud_updated(snap: Dictionary) -> void:
	var r_idx := int(snap.get("room_index", 1))
	var w_idx := int(snap.get("wave_index", 1))
	var w_tot := int(snap.get("total_waves", 3))
	var g_open := bool(snap.get("gate_open", false))
	if r_idx != _last_hud_room:
		_last_hud_room = r_idx
		_hud_room_lbl.text = tr("hunt.hud.room_short_fmt") % [r_idx, LordHuntModelScript.TOTAL_ROOMS]
	if w_idx != _last_hud_wave or w_tot != _last_hud_total_waves or (1 if g_open else 0) != _last_hud_gate:
		_last_hud_wave = w_idx
		_last_hud_total_waves = w_tot
		_hud_wave_lbl.text = tr("hunt.hud.wave") % [w_idx, w_tot]
		if _hud_wave_bar != null:
			_hud_wave_bar.value = 1.0 if g_open else clampf((float(w_idx - 1) + 0.42) / maxf(1.0, float(w_tot)), 0.08, 0.94)

	var rem_tot := int(snap.get("enemies_remaining", snap.get("enemies_left", 0)))
	if rem_tot != _last_hud_rem and _hud_rem_lbl != null:
		_last_hud_rem = rem_tot
		_hud_rem_lbl.text = "☠ " + (tr("hunt.hud.remaining_fmt") % rem_tot)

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

	if _hud_dash_btn != null and _hud_dash_cd_lbl != null:
		var dcd := float(snap.get("dash_cd", 0.0))
		_hud_dash_cd_lbl.text = ("%.1f" % dcd) if dcd > 0.08 else ""
		_hud_dash_btn.modulate = Color(0.55, 0.58, 0.68, 0.88) if dcd > 0.08 else Color.WHITE
	if _hud_volley_btn != null and _hud_volley_cd_lbl != null:
		var vcd := float(snap.get("volley_cd", 0.0))
		_hud_volley_cd_lbl.text = ("%.1f" % vcd) if vcd > 0.08 else ""
		_hud_volley_btn.modulate = Color(0.55, 0.58, 0.68, 0.88) if vcd > 0.08 else Color.WHITE

	if int(snap.get("boss_max_hp", 0)) > 0:
		_boss_bar_box.show()
		_boss_hp_bar.max_value = float(snap.get("boss_max_hp", 100))
		_boss_hp_bar.value = float(snap.get("boss_hp", 0))
		var ph := int(snap.get("boss_phase", 1))
		var b_key := str(snap.get("boss_name_key", "hunt.enemy.dark_knight"))
		_boss_name_lbl.text = "%s (%s %d)" % [tr(b_key), tr("hunt.hud.phase"), ph]
	else:
		_boss_bar_box.hide()

	var g_open_i := 1 if g_open else 0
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
			pill.text = "%s %s %d" % [tr(str(sdef.get("name_key", sid))), tr("hunt.skill.level"), int(sks[sid])]
			_style_label_outline(pill, sdef.get("color", Color.WHITE) as Color, 18, FontNunitoBold)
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


func _set_skill_camera(active: bool) -> void:
	if _arena_ctrl == null:
		return
	var ren: Node = _arena_ctrl.get("arena_renderer") as Node
	if ren != null and ren.has_method("set_skill_camera_mode"):
		var hero_pos := Vector3.ZERO
		if _arena_ctrl.get("lord_rig") != null:
			hero_pos = (_arena_ctrl.get("lord_rig") as Node3D).position
		ren.call("set_skill_camera_mode", active, hero_pos)


func _select_skill_card(idx: int) -> void:
	_selected_skill_idx = clampi(idx, 0, maxi(0, _skill_card_btns.size() - 1))
	for i in range(_skill_card_btns.size()):
		var b := _skill_card_btns[i]
		var sel := i == _selected_skill_idx
		var glow := b.get_node_or_null("SelectGlow") as Panel
		if glow != null:
			glow.visible = sel
		b.modulate = Color(1.08, 1.06, 1.0) if sel else Color(0.86, 0.88, 0.94)
		b.scale = Vector2(1.03, 1.03) if sel else Vector2.ONE


func _confirm_selected_skill() -> void:
	if _selected_skill_idx < 0 or _selected_skill_idx >= _skill_card_ids.size():
		return
	var sid := _skill_card_ids[_selected_skill_idx]
	_set_skill_camera(false)
	_skill_overlay.hide()
	if _room_clear_overlay != null:
		_room_clear_overlay.hide()
	if _joystick_zone != null:
		_joystick_zone.show()
	if _hud_dash_btn != null:
		_hud_dash_btn.show()
	if _hud_volley_btn != null:
		_hud_volley_btn.show()
	if _popups_overlay != null:
		_popups_overlay.show()
	if _arena_ctrl != null:
		_arena_ctrl.apply_skill_choice(sid)


func _open_skill_selection(choices: Array) -> void:
	for ch in _skill_cards_box.get_children():
		ch.queue_free()
	_skill_card_btns.clear()
	_skill_card_ids.clear()
	_selected_skill_idx = 0
	if _room_clear_overlay != null:
		_room_clear_overlay.hide()
	if _joystick_zone != null:
		_joystick_zone.hide()
	if _hud_dash_btn != null:
		_hud_dash_btn.hide()
	if _hud_volley_btn != null:
		_hud_volley_btn.hide()
	if _popups_overlay != null:
		_popups_overlay.hide()
	_set_skill_camera(true)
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
		btn.custom_minimum_size = Vector2(304, 468)
		btn.pivot_offset = Vector2(152, 234)
		btn.text = ""
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var c_sb := StyleBoxTexture.new()
		c_sb.texture = TexSkillFrame
		var c_h := c_sb.duplicate() as StyleBoxTexture
		c_h.modulate_color = Color(1.10, 1.08, 1.02)
		btn.add_theme_stylebox_override("normal", c_sb)
		btn.add_theme_stylebox_override("hover", c_h)
		btn.add_theme_stylebox_override("pressed", c_h)
		var card_idx := delay_idx
		btn.pressed.connect(func():
			if _selected_skill_idx == card_idx:
				_confirm_selected_skill()
			else:
				_select_skill_card(card_idx)
		)

		var sel_glow := Panel.new()
		sel_glow.name = "SelectGlow"
		sel_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		sel_glow.offset_left = -4; sel_glow.offset_top = -4; sel_glow.offset_right = 4; sel_glow.offset_bottom = 4
		sel_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gsb := StyleBoxFlat.new()
		gsb.draw_center = false
		gsb.border_color = Color(1.0, 0.88, 0.28, 1.0)
		gsb.set_border_width_all(6)
		gsb.set_corner_radius_all(18)
		sel_glow.add_theme_stylebox_override("panel", gsb)
		sel_glow.visible = (card_idx == 0)
		btn.add_child(sel_glow)

		var ivb := VBoxContainer.new()
		ivb.set_anchors_preset(Control.PRESET_FULL_RECT)
		ivb.offset_left = 24; ivb.offset_right = -24; ivb.offset_top = 74; ivb.offset_bottom = -30
		ivb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_theme_constant_override("separation", 6)
		btn.add_child(ivb)

		var n_l := Label.new()
		n_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n_l.text = tr(str(c.get("name_key", sid)))
		n_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label_outline(n_l, col.lightened(0.32), 21, FontNunitoBold)
		ivb.add_child(n_l)

		var ico_wrap := CenterContainer.new()
		ico_wrap.custom_minimum_size = Vector2(0, 166)
		ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(ico_wrap)

		var sk_ico := TextureRect.new()
		sk_ico.custom_minimum_size = Vector2(138, 138)
		sk_ico.texture = load(icon_path)
		sk_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sk_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sk_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico_wrap.add_child(sk_ico)

		var d_l := Label.new()
		d_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		d_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		d_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_l.text = tr(str(c.get("desc_key", "")))
		_style_label_outline(d_l, Color(0.95, 0.96, 1.0), 19, FontNunitoBold)
		d_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ivb.add_child(d_l)

		var lv_l := Label.new()
		lv_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var is_single_unlock := int(c.get("max_level", 1)) == 1
		lv_l.text = tr("hunt.skill.new_badge") if is_single_unlock else ("%s %d" % [tr("hunt.skill.level"), int(c.get("next_level", 1))])
		lv_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_label_outline(lv_l, Color(0.52, 1.0, 0.72) if is_single_unlock else Color(1.0, 0.88, 0.44), 16, FontNunitoBold)
		ivb.add_child(lv_l)

		_skill_cards_box.add_child(btn)
		_skill_card_btns.append(btn)
		_skill_card_ids.append(sid)
		if DisplayServer.get_name() != "headless" and is_inside_tree():
			btn.scale = Vector2(0.72, 0.72)
			btn.modulate.a = 0.0
			var tw := btn.create_tween().set_parallel(true)
			tw.tween_interval(float(delay_idx) * 0.07)
			tw.tween_property(btn, "scale", Vector2(1.03, 1.03) if card_idx == 0 else Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "modulate:a", 1.0, 0.22)
		delay_idx += 1

	if not _skill_card_btns.is_empty():
		_select_skill_card(0)
	_skill_overlay.show()


func _on_arena_gate_opened(_r_idx: int) -> void:
	_room_cleared_ready_exit = true


func _on_arena_run_finished(outcome: String, rc: int, pg: int) -> void:
	if outcome == "death" and not _revive_declined and _revive_overlay != null:
		_pending_death_rc = rc
		_pending_death_pg = pg
		_in_arena = false
		if _is_mobile_platform():
			_set_realtime_fps(false)
		_set_skill_camera(false)
		if _arena_vp != null:
			_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_reset_joystick()
		if _revive_status_lbl != null:
			_revive_status_lbl.text = ""
			_revive_status_lbl.visible = false
		_revive_overlay.show()
		_refresh_revive_diamonds_ui()
		return
	_finalize_run(outcome, rc, pg, true)


func _finalize_run(outcome: String, rc: int, pg: int, show_overlay: bool) -> void:
	if _run_claimed:
		return
	_run_claimed = true
	_in_arena = false
	if _is_mobile_platform():
		_set_realtime_fps(false)
	_set_skill_camera(false)
	if _arena_vp != null:
		_arena_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_reset_joystick()

	var lm := _lord_mgr()
	var res: Dictionary = {"awarded_gems": 0, "total_gems": 0}
	if lm != null and lm.has_method("claim_hunt_run"):
		res = lm.call("claim_hunt_run", _current_run_id, outcome, rc, pg, _active_map_index) as Dictionary

	var un_new := int(res.get("unlocked_new_map", 0))
	if un_new > 0:
		_unlocked_map = maxi(_unlocked_map, un_new)
		_selected_map = un_new
	else:
		_unlocked_map = maxi(_unlocked_map, clampi(int(res.get("unlocked_map", _unlocked_map)), 1, LordHuntModelScript.TOTAL_MAPS))
		_selected_map = _unlocked_map

	if not show_overlay:
		return
	var awarded := int(res.get("awarded_gems", 0))
	var total := int(res.get("total_gems", 0))
	if _result_ok_btn != null:
		_result_ok_btn.text = (tr("hunt.result.next_chapter_btn") % un_new) if un_new > 0 else tr("hunt.result.return_lobby")
	if outcome == "victory":
		_result_title_lbl.text = tr("hunt.result.victory_title")
		_result_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
		var v_txt := tr("hunt.result.victory_desc")
		if un_new > 0:
			v_txt += "\n" + (tr("hunt.map.unlocked_banner") % un_new)
		_result_sub_lbl.text = v_txt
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
	var first_done := false
	if lm != null and lm.has_method("get_lord_state"):
		first_done = bool((lm.call("get_lord_state") as Dictionary).get("hunt_first_craft_done", false))
	if _forge_desc_lbl != null:
		_forge_desc_lbl.text = tr("hunt.forge.desc_first_guaranteed") if not first_done else tr("hunt.forge.desc")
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
