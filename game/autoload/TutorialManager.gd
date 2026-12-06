extends CanvasLayer
## TutorialManager — Baş Vezir Etkileşimli Başlangıç Rehberi (FTUE).
##
## Oyuna yeni başlayan oyunculara Baş Vezir eşliğinde konuşma balonu, dinamik
## spotlight odaklama ve yanıp sönen parmak işaretiyle:
##   1. Köy Düzeni & Üst Kaynak Çubuğu (Adım 0–3)
##   2. Ekonomi & Önkoşul Zinciri: Oduncu Kampı + Depo Sv.3 + Değirmen Sv.3 (Adım 4–7)
##   3. Dünya Haritası (Adım 8–10)
##   4. İttifak Sistemi (Adım 11–13)
##   5. Kışla İnşası, Silahtar Araştırması ve 10 Silahtar Eğitimi (Adım 14–17)
## süreçlerini adım adım öğretir.

const RulesEngineScript := preload("res://scripts/rules/RulesEngine.gd")
const EconomySimulatorScript := preload("res://scripts/sim/economy/EconomySimulator.gd")
const ArmySimulatorScript := preload("res://scripts/sim/army/ArmySimulator.gd")
const GameLoopScript := preload("res://scripts/core/GameLoop.gd")

const FontCinzelBold := preload("res://assets/fonts/Cinzel-Bold.ttf")
const FontNunitoBold := preload("res://assets/fonts/Nunito-Bold.ttf")
const FontNunitoSemiBold := preload("res://assets/fonts/Nunito-SemiBold.ttf")

const TexVizier := preload("res://assets/sprites/ui/tutorial/vizier_portrait.png")
const TexPointerHand := preload("res://assets/sprites/ui/tutorial/pointer_hand.png")
const TexRoyalSeal := preload("res://assets/sprites/ui/tutorial/royal_decree_seal.png")

enum Step {
	WELCOME_INTRO = 0,
	RESOURCE_BAR_TOUR = 1,
	SELECT_MAIN_CASTLE = 2,
	INSPECT_MAIN_PANEL = 3,
	SELECT_WOOD_CAMP = 4,
	UPGRADE_WOOD_CAMP = 5,
	CHECK_BARRACKS_REQS = 6,
	COMPLETE_BARRACKS_PREREQS = 7,
	OPEN_WORLD_MAP = 8,
	WORLD_MAP_TOUR = 9,
	RETURN_FROM_MAP = 10,
	OPEN_ALLIANCE = 11,
	ALLIANCE_TOUR = 12,
	RETURN_FROM_ALLIANCE = 13,
	BUILD_BARRACKS_LV1 = 14,
	RESEARCH_SPEAR = 15,
	TRAIN_10_SPEAR = 16,
	LORD_EQUIP_TOUR = 17,
	LORD_UPGRADE_SWORD = 18,
	LORD_CLOSE_AND_OPEN_MAP = 19,
	LORD_BANDIT_MAP_TOUR = 20,
	RETURN_FROM_BANDIT_MAP = 21,
	LORD_HUNT_OPEN = 22,
	LORD_HUNT_CAMPAIGN_TOUR = 23,
	LORD_HUNT_ENERGY_TOUR = 24,
	LORD_HUNT_PLAY_FIRST_RUN = 25,
	LORD_HUNT_FORGE_ACCESSORY = 26,
	QUEST_BAR_TOUR = 27,
	GRADUATION_MODAL = 28,
}

const TOTAL_VISIBLE_STEPS := 28
const TRACKED_SCENES := ["Village.tscn", "WorldMap.tscn", "Alliance.tscn"]

## Testler tarafından headless modda öğreticiyi açmak için kullanılır.
var tutorial_enabled_in_headless: bool = false

var _ui_built: bool = false
var _active: bool = false
var _current_step: int = Step.WELCOME_INTRO
var _shown_step: int = -1
var _shown_substate: String = ""
var _last_scene_path: String = ""
var _anim_time: float = 0.0
var _skip_confirm_until: float = 0.0
var _typewriter_tween: Tween = null
var _victory_reward_granted: bool = false

# UI Düğümleri
var _root_ctrl: Control
var _dim_top: ColorRect
var _dim_bottom: ColorRect
var _dim_left: ColorRect
var _dim_right: ColorRect
var _target_fx: Control
var _hand_sprite: TextureRect
var _hand_hint_pill: PanelContainer
var _hand_hint_label: Label

var _vizier_card: PanelContainer
var _vizier_portrait_box: PanelContainer
var _vizier_portrait: TextureRect
var _chapter_label: Label
var _step_label: Label
var _progress_bar: ProgressBar
var _btn_skip: Button
var _title_label: Label
var _dialogue_label: RichTextLabel
var _objective_panel: PanelContainer
var _objective_label: Label
var _action_row: HBoxContainer
var _btn_next: Button
var _btn_speedup: Button

var _victory_backdrop: ColorRect
var _victory_modal: PanelContainer
var _btn_finish: Button

var _current_target_rect: Rect2 = Rect2()
var _current_has_target: bool = false
var _idle_check_accum: float = 0.0
var _fx_redraw_accum: float = 0.0
var _last_valid_target_rect: Rect2 = Rect2()
var _last_valid_target_step: int = -1
var _last_valid_target_ctrl_id: int = 0
var _scrolled_target_tag: String = ""
var _store_signal_connected: bool = false
var _tut_preview_seen: bool = false
var _tut_gift_fx_played: bool = false
var _bandit_tour_focused: bool = false
var _quest_tour_collapsed_once: bool = false
var _hunt_tut_run_started: bool = false
var _hunt_tut_runs_before: int = 0


func is_quest_bar_tour_step() -> bool:
	return _active and _current_step == Step.QUEST_BAR_TOUR


class TargetFXDrawer extends Control:
	var target_rect: Rect2 = Rect2()
	var has_target: bool = false
	var anim_time: float = 0.0

	func _draw() -> void:
		if not has_target or target_rect.size.x <= 2.0 or target_rect.size.y <= 2.0:
			return
		var p0 := target_rect.position.floor()
		var p1 := target_rect.end.ceil()
		var snapped := Rect2(p0, Vector2(maxf(0.0, p1.x - p0.x), maxf(0.0, p1.y - p0.y)))
		if snapped.size.x <= 2.0 or snapped.size.y <= 2.0:
			return

		var alpha_wave: float = 0.78 + 0.22 * sin(anim_time * 3.0)
		var box := snapped.grow(5.0)
		var halo := box.grow(4.0)

		# Yumuşak tıklama vurgusu (fareyle alan seçme görünümü olmadan yalnızca temiz altın çerçeve)
		draw_rect(halo, Color(1.0, 0.84, 0.28, 0.16 * alpha_wave), false, 4.0)
		var border_col := Color(1.0, 0.90, 0.42, 0.92 * alpha_wave)
		draw_rect(box, border_col, false, 3.0)


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_set_overlay_visible(false)
	_ensure_store_signal_connected()
	_connect_state_hook()


func _connect_state_hook() -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var eb := (loop as SceneTree).root.get_node_or_null("EventBus")
		if eb != null and eb.has_signal("state_changed") and not eb.state_changed.is_connected(_on_tut_state_changed):
			eb.state_changed.connect(_on_tut_state_changed)


func _on_tut_state_changed() -> void:
	var gs := _gs()
	if gs == null or typeof(gs.get("player")) != TYPE_DICTIONARY:
		return
	if not bool((gs.get("player") as Dictionary).get("tutorial_completed", false)):
		_idle_check_accum = 0.0
		set_process(true)


# =============================================================================
#  UI OLUŞTURMA
# =============================================================================

func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_root_ctrl = Control.new()
	_root_ctrl.name = "TutorialRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_ctrl)

	# 4-panelli Spotlight Karartma Katmanı (tıklamaları engellemez)
	_dim_top = _make_dim_rect("DimTop")
	_dim_bottom = _make_dim_rect("DimBottom")
	_dim_left = _make_dim_rect("DimLeft")
	_dim_right = _make_dim_rect("DimRight")
	_root_ctrl.add_child(_dim_top)
	_root_ctrl.add_child(_dim_bottom)
	_root_ctrl.add_child(_dim_left)
	_root_ctrl.add_child(_dim_right)

	# Baş Vezir Konuşma Kartı
	_build_vizier_card()

	# Mezuniyet / Zafer Modalı (en üst katmanlardan biri, efektin altında veya tam ortada)
	_build_victory_modal()

	# Hedef Parlama & Nișangah Çizici (Vezir kartının üzerindeki butonları da işaretleyebilsin)
	_target_fx = TargetFXDrawer.new()
	_target_fx.name = "TargetFX"
	_target_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_target_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_target_fx)

	# Yanıp Sönen & İşaret Eden Kraliyet Eldiveni
	_hand_sprite = TextureRect.new()
	_hand_sprite.name = "PointerHand"
	_hand_sprite.texture = TexPointerHand
	_hand_sprite.custom_minimum_size = Vector2(98, 98)
	_hand_sprite.size = Vector2(98, 98)
	_hand_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hand_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_hand_sprite)

	# Parmak İpucu Etiketi
	_hand_hint_pill = PanelContainer.new()
	_hand_hint_pill.name = "HandHintPill"
	_hand_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.11, 0.08, 0.05, 0.96)
	pill_sb.border_color = Color(1.0, 0.84, 0.36, 1.0)
	pill_sb.set_border_width_all(2)
	pill_sb.set_corner_radius_all(12)
	pill_sb.content_margin_left = 14
	pill_sb.content_margin_right = 14
	pill_sb.content_margin_top = 6
	pill_sb.content_margin_bottom = 6
	pill_sb.shadow_color = Color(0, 0, 0, 0.65)
	pill_sb.shadow_size = 0
	_hand_hint_pill.add_theme_stylebox_override("panel", pill_sb)

	_hand_hint_label = Label.new()
	_hand_hint_label.text = tr("tutorialmanager.dokunun")
	_hand_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_hint_label.add_theme_font_override("font", FontNunitoBold)
	_hand_hint_label.add_theme_font_size_override("font_size", 23)
	_hand_hint_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	_hand_hint_label.add_theme_constant_override("outline_size", 0)
	_hand_hint_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_hand_hint_pill.add_child(_hand_hint_label)
	_root_ctrl.add_child(_hand_hint_pill)


func _make_dim_rect(node_name: String) -> ColorRect:
	var r := ColorRect.new()
	r.name = node_name
	r.color = Color(0.015, 0.015, 0.04, 0.54)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_vizier_card() -> void:
	_vizier_card = PanelContainer.new()
	_vizier_card.name = "VizierCard"
	_vizier_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_vizier_card.size = Vector2(1040, 330)
	_vizier_card.position = Vector2(20, 148)

	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.09, 0.08, 0.12, 0.96)
	card_sb.border_color = Color(0.92, 0.76, 0.36, 0.98)
	card_sb.set_border_width_all(3)
	card_sb.set_corner_radius_all(20)
	card_sb.content_margin_left = 20
	card_sb.content_margin_right = 20
	card_sb.content_margin_top = 16
	card_sb.content_margin_bottom = 16
	card_sb.shadow_color = Color(0, 0, 0, 0.72)
	card_sb.shadow_size = 0
	card_sb.shadow_offset = Vector2(0, 6)
	_vizier_card.add_theme_stylebox_override("panel", card_sb)
	_root_ctrl.add_child(_vizier_card)

	var main_hbox := HBoxContainer.new()
	main_hbox.add_theme_constant_override("separation", 18)
	main_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vizier_card.add_child(main_hbox)

	# Sol Sütun: Baş Vezir Portresi + Unvan Şeridi
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	left_col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_hbox.add_child(left_col)

	_vizier_portrait_box = PanelContainer.new()
	_vizier_portrait_box.custom_minimum_size = Vector2(148, 148)
	_vizier_portrait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p_sb := StyleBoxFlat.new()
	p_sb.bg_color = Color(0.14, 0.10, 0.07, 1.0)
	p_sb.border_color = Color(0.96, 0.80, 0.38, 1.0)
	p_sb.set_border_width_all(3)
	p_sb.set_corner_radius_all(16)
	p_sb.content_margin_left = 4
	p_sb.content_margin_right = 4
	p_sb.content_margin_top = 4
	p_sb.content_margin_bottom = 4
	_vizier_portrait_box.add_theme_stylebox_override("panel", p_sb)
	left_col.add_child(_vizier_portrait_box)

	_vizier_portrait = TextureRect.new()
	_vizier_portrait.texture = TexVizier
	_vizier_portrait.custom_minimum_size = Vector2(138, 138)
	_vizier_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vizier_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_vizier_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vizier_portrait_box.add_child(_vizier_portrait)

	var nameplate := PanelContainer.new()
	nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var np_sb := StyleBoxFlat.new()
	np_sb.bg_color = Color(0.45, 0.10, 0.12, 0.98)
	np_sb.border_color = Color(0.92, 0.76, 0.38, 0.95)
	np_sb.set_border_width_all(2)
	np_sb.set_corner_radius_all(10)
	np_sb.content_margin_left = 8
	np_sb.content_margin_right = 8
	np_sb.content_margin_top = 4
	np_sb.content_margin_bottom = 4
	nameplate.add_theme_stylebox_override("panel", np_sb)
	left_col.add_child(nameplate)

	var np_lbl := Label.new()
	np_lbl.text = tr("tutorialmanager.bas_vezir")
	np_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	np_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	np_lbl.add_theme_font_override("font", FontCinzelBold)
	np_lbl.add_theme_font_size_override("font_size", 22)
	np_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	np_lbl.add_theme_constant_override("outline_size", 0)
	np_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	nameplate.add_child(np_lbl)

	# Sağ Sütun: Konuşma Balonu İçeriği
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_hbox.add_child(right_col)

	# Üst Bilgi Satırı: Bölüm + Adım İlerleme + Atla Butonu
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(top_bar)

	var chap_pill := PanelContainer.new()
	chap_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch_sb := StyleBoxFlat.new()
	ch_sb.bg_color = Color(0.22, 0.17, 0.08, 0.95)
	ch_sb.border_color = Color(0.85, 0.70, 0.35, 0.90)
	ch_sb.set_border_width_all(1)
	ch_sb.set_corner_radius_all(8)
	ch_sb.content_margin_left = 10
	ch_sb.content_margin_right = 10
	ch_sb.content_margin_top = 4
	ch_sb.content_margin_bottom = 4
	chap_pill.add_theme_stylebox_override("panel", ch_sb)
	top_bar.add_child(chap_pill)

	_chapter_label = Label.new()
	_chapter_label.text = tr("tutorialmanager.bolum_1_5_koy_duzeni")
	_chapter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_label.add_theme_font_override("font", FontNunitoBold)
	_chapter_label.add_theme_font_size_override("font_size", 22)
	_chapter_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	_chapter_label.add_theme_constant_override("outline_size", 0)
	_chapter_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	chap_pill.add_child(_chapter_label)

	_step_label = Label.new()
	_step_label.text = "1/17"
	_step_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_step_label.add_theme_font_override("font", FontNunitoBold)
	_step_label.add_theme_font_size_override("font_size", 22)
	_step_label.add_theme_color_override("font_color", Color(0.82, 0.80, 0.74))
	_step_label.add_theme_constant_override("outline_size", 0)
	_step_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	top_bar.add_child(_step_label)

	_btn_skip = Button.new()
	_btn_skip.name = "BtnSkipTutorial"
	_btn_skip.text = tr("tutorialmanager.atla")
	_btn_skip.custom_minimum_size = Vector2(96, 36)
	_btn_skip.add_theme_font_override("font", FontNunitoBold)
	_btn_skip.add_theme_font_size_override("font_size", 22)
	_btn_skip.add_theme_constant_override("outline_size", 0)
	_btn_skip.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_btn_skip.add_theme_color_override("font_color", Color(0.86, 0.78, 0.72))
	_btn_skip.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.82))
	var sk_sb := StyleBoxFlat.new()
	sk_sb.bg_color = Color(0.20, 0.16, 0.22, 0.9)
	sk_sb.border_color = Color(0.50, 0.44, 0.52, 0.7)
	sk_sb.set_border_width_all(1)
	sk_sb.set_corner_radius_all(8)
	sk_sb.content_margin_left = 10
	sk_sb.content_margin_right = 10
	_btn_skip.add_theme_stylebox_override("normal", sk_sb)
	_btn_skip.add_theme_stylebox_override("hover", sk_sb)
	_btn_skip.add_theme_stylebox_override("pressed", sk_sb)
	_btn_skip.pressed.connect(_on_skip_pressed)
	top_bar.add_child(_btn_skip)

	# İlerleme Çubuğu
	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 7)
	_progress_bar.max_value = TOTAL_VISIBLE_STEPS
	_progress_bar.value = 1
	_progress_bar.show_percentage = false
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.16, 0.14, 0.20, 1.0)
	pb_bg.set_corner_radius_all(4)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.95, 0.76, 0.28, 1.0)
	pb_fill.set_corner_radius_all(4)
	_progress_bar.add_theme_stylebox_override("background", pb_bg)
	_progress_bar.add_theme_stylebox_override("fill", pb_fill)
	right_col.add_child(_progress_bar)

	# Başlık
	_title_label = Label.new()
	_title_label.text = tr("tutorialmanager.taht_ve_kilic_a_hos_geldiniz")
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.add_theme_font_override("font", FontCinzelBold)
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.58))
	_title_label.add_theme_constant_override("outline_size", 0)
	_title_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	right_col.add_child(_title_label)

	# Vezir Konuşma Metni (net, gölgesiz, vurgulu BBCode)
	_dialogue_label = RichTextLabel.new()
	_dialogue_label.bbcode_enabled = true
	_dialogue_label.fit_content = true
	_dialogue_label.scroll_active = false
	_dialogue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dialogue_label.custom_minimum_size = Vector2(760, 0)
	_dialogue_label.add_theme_font_override("normal_font", FontNunitoSemiBold)
	_dialogue_label.add_theme_font_override("bold_font", FontNunitoBold)
	_dialogue_label.add_theme_font_size_override("normal_font_size", 24)
	_dialogue_label.add_theme_font_size_override("bold_font_size", 24)
	_dialogue_label.add_theme_color_override("default_color", Color(0.96, 0.94, 0.88))
	_dialogue_label.add_theme_constant_override("outline_size", 0)
	right_col.add_child(_dialogue_label)

	# Görev Şeridi
	_objective_panel = PanelContainer.new()
	_objective_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var obj_sb := StyleBoxFlat.new()
	obj_sb.bg_color = Color(0.16, 0.13, 0.09, 0.95)
	obj_sb.border_color = Color(0.95, 0.78, 0.34, 0.95)
	obj_sb.border_width_left = 4
	obj_sb.border_width_top = 1
	obj_sb.border_width_right = 1
	obj_sb.border_width_bottom = 1
	obj_sb.set_corner_radius_all(10)
	obj_sb.content_margin_left = 14
	obj_sb.content_margin_right = 14
	obj_sb.content_margin_top = 8
	obj_sb.content_margin_bottom = 8
	_objective_panel.add_theme_stylebox_override("panel", obj_sb)
	right_col.add_child(_objective_panel)

	_objective_label = Label.new()
	_objective_label.text = tr("tutorialmanager.gorev")
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.custom_minimum_size = Vector2(740, 0)
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_objective_label.add_theme_font_override("font", FontNunitoBold)
	_objective_label.add_theme_font_size_override("font_size", 23)
	_objective_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50))
	_objective_label.add_theme_constant_override("outline_size", 0)
	_objective_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	_objective_panel.add_child(_objective_label)

	# Eylem Butonları Satırı
	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 12)
	_action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_child(_action_row)

	_btn_speedup = Button.new()
	_btn_speedup.name = "BtnRoyalDecree"
	_btn_speedup.text = tr("tutorialmanager.kraliyet_fermani_hemen_tamamla")
	_btn_speedup.icon = TexRoyalSeal
	_btn_speedup.expand_icon = true
	_btn_speedup.custom_minimum_size = Vector2(0, 54)
	_btn_speedup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_action_button(_btn_speedup, Color(0.14, 0.48, 0.28, 1.0), Color(0.58, 0.94, 0.68, 1.0), Color(1, 1, 1))
	_btn_speedup.pressed.connect(_on_speedup_pressed)
	_btn_speedup.hide()
	_action_row.add_child(_btn_speedup)

	_btn_next = Button.new()
	_btn_next.name = "BtnTutorialNext"
	_btn_next.text = tr("tutorialmanager.devam_et")
	_btn_next.custom_minimum_size = Vector2(220, 54)
	_btn_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_action_button(_btn_next, Color(0.74, 0.54, 0.16, 1.0), Color(1.0, 0.88, 0.48, 1.0), Color(1.0, 0.98, 0.92))
	_btn_next.pressed.connect(_on_next_pressed)
	_btn_next.hide()
	_action_row.add_child(_btn_next)


func _style_action_button(btn: Button, bg: Color, border: Color, font_col: Color) -> void:
	btn.add_theme_font_override("font", FontNunitoBold)
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_constant_override("outline_size", 1)
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	btn.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.95, 0.72))

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 0

	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.14)
	var sb_p := sb.duplicate() as StyleBoxFlat
	sb_p.bg_color = bg.darkened(0.15)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)


func _build_victory_modal() -> void:
	_victory_backdrop = ColorRect.new()
	_victory_backdrop.name = "VictoryBackdrop"
	_victory_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_backdrop.color = Color(0.01, 0.01, 0.03, 0.78)
	_victory_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_backdrop.hide()
	_root_ctrl.add_child(_victory_backdrop)

	_victory_modal = PanelContainer.new()
	_victory_modal.name = "VictoryModal"
	_victory_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_modal.custom_minimum_size = Vector2(920, 0)
	var m_sb := StyleBoxFlat.new()
	m_sb.bg_color = Color(0.10, 0.08, 0.13, 0.98)
	m_sb.border_color = Color(0.96, 0.80, 0.36, 1.0)
	m_sb.set_border_width_all(4)
	m_sb.set_corner_radius_all(24)
	m_sb.content_margin_left = 34
	m_sb.content_margin_right = 34
	m_sb.content_margin_top = 30
	m_sb.content_margin_bottom = 30
	m_sb.shadow_color = Color(0, 0, 0, 0.85)
	m_sb.shadow_size = 0
	_victory_modal.add_theme_stylebox_override("panel", m_sb)
	_victory_modal.hide()
	_root_ctrl.add_child(_victory_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	_victory_modal.add_child(vbox)

	# Üst Arma & Portre İkilisi
	var crest_row := HBoxContainer.new()
	crest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	crest_row.add_theme_constant_override("separation", 24)
	vbox.add_child(crest_row)

	var v_pic := TextureRect.new()
	v_pic.texture = TexVizier
	v_pic.custom_minimum_size = Vector2(140, 140)
	v_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_row.add_child(v_pic)

	var seal_pic := TextureRect.new()
	seal_pic.texture = TexRoyalSeal
	seal_pic.custom_minimum_size = Vector2(156, 156)
	seal_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest_row.add_child(seal_pic)

	var h_title := Label.new()
	h_title.text = tr("tutorialmanager.tebrikler_lordum_hazirsiniz")
	h_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_title.add_theme_font_override("font", FontCinzelBold)
	h_title.add_theme_font_size_override("font_size", 34)
	h_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	h_title.add_theme_constant_override("outline_size", 0)
	h_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	vbox.add_child(h_title)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.custom_minimum_size = Vector2(820, 0)
	body.add_theme_font_override("normal_font", FontNunitoSemiBold)
	body.add_theme_font_override("bold_font", FontNunitoBold)
	body.add_theme_font_size_override("normal_font_size", 25)
	body.add_theme_font_size_override("bold_font_size", 25)
	body.add_theme_color_override("default_color", Color(0.95, 0.93, 0.88))
	body.text = tr("tutorialmanager.b_color_ffd86b_lordum_color_b_ilk_birlikleriniz_olan_b_c")
	vbox.add_child(body)

	var checklist := PanelContainer.new()
	var cl_sb := StyleBoxFlat.new()
	cl_sb.bg_color = Color(0.14, 0.12, 0.18, 0.96)
	cl_sb.border_color = Color(0.45, 0.78, 0.52, 0.75)
	cl_sb.set_border_width_all(2)
	cl_sb.set_corner_radius_all(14)
	cl_sb.content_margin_left = 20
	cl_sb.content_margin_right = 20
	cl_sb.content_margin_top = 14
	cl_sb.content_margin_bottom = 14
	checklist.add_theme_stylebox_override("panel", cl_sb)
	vbox.add_child(checklist)

	var cl_lbl := Label.new()
	cl_lbl.text = tr("tutorialmanager.koy_duzeni_15_bina_stratejisi_hammadde_ekonomisi_gereksi")
	cl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl_lbl.custom_minimum_size = Vector2(780, 0)
	cl_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	cl_lbl.add_theme_font_size_override("font_size", 24)
	cl_lbl.add_theme_color_override("font_color", Color(0.84, 0.96, 0.86))
	cl_lbl.add_theme_constant_override("outline_size", 0)
	cl_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	checklist.add_child(cl_lbl)

	var reward_box := PanelContainer.new()
	var rw_sb := StyleBoxFlat.new()
	rw_sb.bg_color = Color(0.22, 0.16, 0.08, 0.95)
	rw_sb.border_color = Color(1.0, 0.84, 0.36, 0.95)
	rw_sb.set_border_width_all(2)
	rw_sb.set_corner_radius_all(14)
	rw_sb.content_margin_left = 18
	rw_sb.content_margin_right = 18
	rw_sb.content_margin_top = 12
	rw_sb.content_margin_bottom = 12
	reward_box.add_theme_stylebox_override("panel", rw_sb)
	vbox.add_child(reward_box)

	var rw_lbl := Label.new()
	rw_lbl.text = tr("tutorialmanager.kraliyet_hazine_odulu_1_000_odun_1_000_tas_1_000_demir")
	rw_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rw_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rw_lbl.custom_minimum_size = Vector2(780, 0)
	rw_lbl.add_theme_font_override("font", FontNunitoBold)
	rw_lbl.add_theme_font_size_override("font_size", 25)
	rw_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	rw_lbl.add_theme_constant_override("outline_size", 0)
	rw_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	reward_box.add_child(rw_lbl)

	_btn_finish = Button.new()
	_btn_finish.name = "BtnTutorialFinish"
	_btn_finish.text = tr("tutorialmanager.hukmetmeye_basla")
	_btn_finish.custom_minimum_size = Vector2(0, 68)
	_style_action_button(_btn_finish, Color(0.18, 0.56, 0.30, 1.0), Color(0.62, 0.95, 0.70, 1.0), Color(1, 1, 1))
	_btn_finish.add_theme_font_size_override("font_size", 28)
	_btn_finish.pressed.connect(_on_graduation_finish_pressed)
	vbox.add_child(_btn_finish)


# =============================================================================
#  YAŞAM DÖNGÜSÜ & DURUM SENKRONİZASYONU
# =============================================================================

func is_tutorial_active() -> bool:
	return _active


func get_current_step() -> int:
	return _current_step


func start_tutorial() -> void:
	if not _ui_built:
		_build_ui()
	var gs := _gs()
	if gs != null:
		gs.player["tutorial_completed"] = false
		gs.player["tutorial_skipped"] = false
		gs.player["tutorial_step"] = Step.WELCOME_INTRO
		gs.player["tutorial_scroll_taught"] = false
	_current_step = Step.WELCOME_INTRO
	_shown_step = -1
	_shown_substate = ""
	_scrolled_target_tag = ""
	_victory_reward_granted = false
	_tut_preview_seen = false
	_tut_gift_fx_played = false
	_hunt_tut_run_started = false
	_hunt_tut_runs_before = 0
	var lm_st := _lord_mgr()
	if lm_st != null and lm_st.has_method("ensure_lord_state"):
		var ld_st: Dictionary = lm_st.call("ensure_lord_state")
		ld_st["hunt_first_craft_done"] = false
		ld_st["hunt_tutorial_done"] = false
	_active = true
	_idle_check_accum = 0.0
	set_process(true)
	_save_game()
	_refresh_tutorial(true)


func restart_tutorial() -> void:
	start_tutorial()


func skip_tutorial() -> void:
	var gs := _gs()
	if gs != null:
		gs.player["tutorial_skipped"] = true
		gs.player["tutorial_completed"] = true
		gs.player["tutorial_step"] = Step.GRADUATION_MODAL
		gs._emit_state_changed()
	_active = false
	_set_overlay_visible(false)
	if DisplayServer.get_name() != "headless" and not tutorial_enabled_in_headless:
		set_process(false)
	_save_game()
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var qm := (loop as SceneTree).root.get_node_or_null("QuestManager")
		if qm != null and qm.has_method("refresh_quests"):
			qm.refresh_quests(true)


func _set_overlay_visible(p_vis: bool) -> void:
	if _root_ctrl != null:
		_root_ctrl.visible = p_vis
	visible = p_vis


func _gs() -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		return (loop as SceneTree).root.get_node_or_null("GameState")
	return null


func _store() -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		return (loop as SceneTree).root.get_node_or_null("StoreManager")
	return null


func _ensure_store_signal_connected() -> void:
	if _store_signal_connected:
		return
	var st := _store()
	if st == null:
		return
	if st.has_signal("scroll_used") and not st.scroll_used.is_connected(_on_store_scroll_used):
		st.scroll_used.connect(_on_store_scroll_used)
	_store_signal_connected = true


func _on_store_scroll_used(category: String, _scroll_id: String, _seconds_reduced: int) -> void:
	var gs := _gs()
	if gs != null and _active and _current_step == Step.UPGRADE_WOOD_CAMP and category == "build":
		gs.player["tutorial_scroll_taught"] = true
		_shown_substate = ""
		_save_game()


func _get_diamonds() -> int:
	var st := _store()
	if st != null and st.has_method("get_diamonds"):
		return int(st.call("get_diamonds"))
	var gs := _gs()
	return int(gs.player.get("diamonds", 0)) if gs != null else 0


func _get_scroll_count(scroll_id: String) -> int:
	var st := _store()
	if st != null and st.has_method("get_scroll_count"):
		return int(st.call("get_scroll_count", scroll_id))
	var gs := _gs()
	if gs != null and gs.player.get("scrolls") is Dictionary:
		return int((gs.player["scrolls"] as Dictionary).get(scroll_id, 0))
	return 0


func _get_market_modal(scene_node: Node = null) -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var m := (loop as SceneTree).root.get_node_or_null("RoyalMarketModal")
		if m != null and is_instance_valid(m) and not m.is_queued_for_deletion() and (not (m is CanvasLayer) or (m as CanvasLayer).visible):
			return m
	if scene_node != null:
		var sm := scene_node.get_node_or_null("RoyalMarketModal")
		if sm != null and is_instance_valid(sm) and not sm.is_queued_for_deletion() and (not (sm is CanvasLayer) or (sm as CanvasLayer).visible):
			return sm
	return null


func _get_speedup_modal(scene_node: Node = null) -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var m := (loop as SceneTree).root.get_node_or_null("SpeedupModal")
		if m != null and is_instance_valid(m) and not m.is_queued_for_deletion() and (not (m is CanvasLayer) or (m as CanvasLayer).visible):
			return m
	if scene_node != null:
		var sm := scene_node.get_node_or_null("SpeedupModal")
		if sm != null and is_instance_valid(sm) and not sm.is_queued_for_deletion() and (not (sm is CanvasLayer) or (sm as CanvasLayer).visible):
			return sm
	return null


func _is_market_build_tab_active(market_modal: Node) -> bool:
	if market_modal == null:
		return false
	var buy_btn := market_modal.find_child("BuyScrollBtn_build_10m", true, false) as Control
	return buy_btn != null and buy_btn.is_visible_in_tree()


func _is_market_scroll_lesson_active(gs: Node) -> bool:
	if gs == null or _current_step != Step.UPGRADE_WOOD_CAMP:
		return false
	if bool(gs.player.get("tutorial_scroll_taught", false)):
		return false
	if _active_queues(gs, "build").is_empty():
		return false
	return _get_scroll_count("build_10m") > 0 or _get_diamonds() >= 5


func _find_market_btn(scene_node: Node) -> Control:
	if scene_node == null:
		return null
	var rbar := scene_node.get_node_or_null("ResourceBar")
	if rbar != null:
		var b := rbar.find_child("BtnMarket", true, false) as Control
		if b != null:
			return b
	return scene_node.find_child("BtnMarket", true, false) as Control


func _find_speedup_btn(scene_node: Node, bp: Node) -> Control:
	if bp != null and (bp is Control) and (bp as Control).visible:
		var bp_spd := bp.find_child("BuildSpeedupButton", true, false) as Control
		if bp_spd != null and bp_spd.is_visible_in_tree():
			return bp_spd
	if scene_node != null:
		var qhud := scene_node.get_node_or_null("QueueHUD")
		if qhud != null and (not (qhud is Control) or (qhud as Control).visible):
			var q_spd := qhud.find_child("SpeedupButton", true, false) as Control
			if q_spd != null and q_spd.is_visible_in_tree():
				return q_spd
	return null


func _get_top_bar_height(scene_node: Node) -> float:
	var safe_top := 0.0
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var gc_node := (loop as SceneTree).root.get_node_or_null("GameConfig")
		if gc_node != null and gc_node.has_method("get_ios_safe_top"):
			safe_top = float(gc_node.get_ios_safe_top())
	if scene_node != null:
		var rbar := scene_node.get_node_or_null("ResourceBar") as Control
		if rbar != null:
			if rbar.has_method("get_bar_height"):
				var bh := float(rbar.call("get_bar_height"))
				if bh > 10.0:
					return rbar.global_position.y + bh
			var gr := rbar.get_global_rect()
			if gr.size.y > 10.0:
				return gr.end.y
	return 138.0 + safe_top


func _snap_rect(r: Rect2) -> Rect2:
	var p0 := r.position.floor()
	var p1 := r.end.ceil()
	return Rect2(p0, Vector2(maxf(0.0, p1.x - p0.x), maxf(0.0, p1.y - p0.y)))


func _save_game() -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var sm := (loop as SceneTree).root.get_node_or_null("SaveManager")
		if sm != null:
			if sm.has_method("request_save_game"):
				sm.call("request_save_game")
			elif sm.has_method("save_game"):
				sm.save_game()


func _current_scene_node() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	if tree.current_scene != null:
		return tree.current_scene
	if tutorial_enabled_in_headless and tree.root != null:
		for c in tree.root.get_children():
			var fname := c.scene_file_path.get_file()
			if fname in TRACKED_SCENES:
				return c
	return null


func _current_scene_name(scene_node: Node) -> String:
	if scene_node == null:
		return ""
	var fname := scene_node.scene_file_path.get_file()
	if not fname.is_empty():
		return fname
	return str(scene_node.name) + ".tscn"


func _process(delta: float) -> void:
	_anim_time += delta
	_ensure_store_signal_connected()

	if not _active and DisplayServer.get_name() != "headless":
		if _idle_check_accum > 0.0:
			_idle_check_accum -= maxf(delta, 0.0)
			if _idle_check_accum > 0.0:
				return
		_idle_check_accum = 0.4

	if _btn_skip != null and _skip_confirm_until > 0.0 and _anim_time > _skip_confirm_until:
		_skip_confirm_until = 0.0
		_btn_skip.text = tr("tutorialmanager.atla")

	if DisplayServer.get_name() == "headless" and not tutorial_enabled_in_headless:
		if visible:
			_set_overlay_visible(false)
		return

	var scene_node := _current_scene_node()
	var scene_name := _current_scene_name(scene_node)
	var gs := _gs()

	if gs == null or not gs.has_active_village() or not (scene_name in TRACKED_SCENES):
		_active = false
		_set_overlay_visible(false)
		return

	var tut_step_val := int(gs.player.get("tutorial_step", 0))
	var tut_skipped_val := bool(gs.player.get("tutorial_skipped", false))
	var tut_claimed_val := bool(gs.player.get("tutorial_reward_claimed", false))
	if (
		bool(gs.player.get("tutorial_completed", false))
		and not tut_skipped_val
		and not tut_claimed_val
		and tut_step_val >= Step.LORD_UPGRADE_SWORD
		and tut_step_val < Step.GRADUATION_MODAL
		and gs.get_player_villages().size() <= 1
	):
		gs.player["tutorial_completed"] = false
		_save_game()

	if bool(gs.player.get("tutorial_completed", false)):
		_active = false
		_set_overlay_visible(false)
		if DisplayServer.get_name() != "headless" and not tutorial_enabled_in_headless:
			set_process(false)
		return

	# Güvenlik: Oyuncu eğitimi daha önce bitirmiş/atlamış veya ileri köye sahipse tekrar başlatma
	var v_chk: Dictionary = gs.get_active_village()
	var vb_chk: Dictionary = v_chk.get("buildings", {}) if typeof(v_chk.get("buildings")) == TYPE_DICTIONARY else {}
	var advanced_no_step := (
		tut_step_val == 0
		and (
			int(vb_chk.get("main", 1)) >= 4
			or int(vb_chk.get("stable", 0)) >= 1
			or int(vb_chk.get("market", 0)) >= 1
			or int(vb_chk.get("garage", 0)) >= 1
			or int(vb_chk.get("snob", 0)) >= 1
		)
	)
	if (
		bool(gs.player.get("tutorial_skipped", false))
		or bool(gs.player.get("tutorial_reward_claimed", false))
		or tut_step_val > Step.GRADUATION_MODAL
		or gs.get_player_villages().size() > 1
		or advanced_no_step
	):
		gs.player["tutorial_completed"] = true
		_active = false
		_set_overlay_visible(false)
		if DisplayServer.get_name() != "headless" and not tutorial_enabled_in_headless:
			set_process(false)
		_save_game()
		return

	if not _active or scene_name != _last_scene_path:
		_last_scene_path = scene_name
		_sync_from_gamestate(gs)
		_active = true
		_shown_step = -1
		_shown_substate = ""
		if scene_name == "Village.tscn" and _current_step == Step.SELECT_MAIN_CASTLE:
			if scene_node.has_method("focus_building_for_tutorial"):
				scene_node.focus_building_for_tutorial("main")

	_evaluate_progression(scene_node, scene_name, gs)

	if not _active:
		_set_overlay_visible(false)
		return

	_set_overlay_visible(true)
	_refresh_tutorial(false, scene_node, scene_name, gs)
	_update_visual_animations(delta, scene_node, scene_name, gs)


func _sync_from_gamestate(gs: Node) -> void:
	_current_step = clampi(int(gs.player.get("tutorial_step", Step.WELCOME_INTRO)), 0, Step.GRADUATION_MODAL)
	_victory_reward_granted = bool(gs.player.get("tutorial_reward_claimed", false))


func _advance_to(next_step: int, gs: Node, scene_node: Node = null) -> void:
	if _current_step == next_step:
		return
	_current_step = clampi(next_step, 0, Step.GRADUATION_MODAL)
	if gs != null:
		gs.player["tutorial_step"] = _current_step
		_save_game()
	_shown_step = -1
	_shown_substate = ""
	_scrolled_target_tag = ""
	if scene_node != null and scene_node.has_method("focus_building_for_tutorial"):
		match _current_step:
			Step.SELECT_MAIN_CASTLE:
				scene_node.focus_building_for_tutorial("main")
			Step.SELECT_WOOD_CAMP:
				scene_node.focus_building_for_tutorial("wood")
			Step.COMPLETE_BARRACKS_PREREQS:
				if gs != null:
					var bld_adv: Dictionary = gs.get_active_village().get("buildings", {})
					var focus_k := "storage" if int(bld_adv.get("storage", 0)) < 3 else "farm"
					scene_node.focus_building_for_tutorial(focus_k)
			Step.CHECK_BARRACKS_REQS, Step.BUILD_BARRACKS_LV1, Step.RESEARCH_SPEAR, Step.TRAIN_10_SPEAR:
				scene_node.focus_building_for_tutorial("barracks")
	if _current_step == Step.OPEN_WORLD_MAP and scene_node != null:
		var bp = scene_node.get("building_panel")
		if bp != null and bp.visible:
			bp.hide()
	if _current_step == Step.LORD_EQUIP_TOUR:
		_tut_gift_fx_played = false
		_tut_preview_seen = false
		if scene_node != null:
			var bp2 = scene_node.get("building_panel")
			if bp2 != null and bp2.visible:
				bp2.hide()
	elif _current_step == Step.LORD_UPGRADE_SWORD:
		_tut_preview_seen = false
		if gs != null and _get_diamonds() < 5:
			var lm_chk := _lord_mgr()
			var sc_chk := int(lm_chk.call("get_scroll_count")) if lm_chk != null else 0
			if sc_chk <= 0:
				gs.player["diamonds"] = 5
	elif _current_step == Step.LORD_CLOSE_AND_OPEN_MAP:
		_bandit_tour_focused = false
	elif _current_step == Step.LORD_BANDIT_MAP_TOUR:
		_bandit_tour_focused = false
		if scene_node != null and scene_node.has_method("focus_nearest_bandit_village_for_tutorial"):
			scene_node.call("focus_nearest_bandit_village_for_tutorial")
			_bandit_tour_focused = true
	elif _current_step == Step.LORD_HUNT_PLAY_FIRST_RUN:
		_hunt_tut_run_started = false
		var lm_hp := _lord_mgr()
		if lm_hp != null and lm_hp.has_method("ensure_lord_state"):
			var ld_hp: Dictionary = lm_hp.call("ensure_lord_state")
			_hunt_tut_runs_before = (ld_hp.get("hunt_claimed_runs", []) as Array).size()
			if int(ld_hp.get("hunt_energy", 0)) < 20:
				ld_hp["hunt_energy"] = 20
	elif _current_step == Step.LORD_HUNT_FORGE_ACCESSORY:
		var lm_hf := _lord_mgr()
		if lm_hf != null and lm_hf.has_method("ensure_lord_state"):
			var ld_hf: Dictionary = lm_hf.call("ensure_lord_state")
			if not bool(ld_hf.get("hunt_first_craft_done", false)) and int(ld_hf.get("hunt_gems", 0)) < 10:
				ld_hf["hunt_gems"] = 10
	elif _current_step == Step.QUEST_BAR_TOUR:
		_quest_tour_collapsed_once = false
		var qm_adv := _qm()
		if qm_adv != null and qm_adv.has_method("set_expanded"):
			qm_adv.call("set_expanded", false)
			_quest_tour_collapsed_once = true
			if qm_adv.has_method("refresh_quests"):
				qm_adv.call("refresh_quests", true)


func _ensure_min_resources(v: Dictionary, need_w: int, need_s: int, need_i: int) -> void:
	if v.is_empty():
		return
	var res: Dictionary = v.get("resources", {})
	var cw := int(res.get("wood", 0))
	var cs := int(res.get("stone", 0))
	var ci := int(res.get("iron", 0))
	if cw < need_w or cs < need_s or ci < need_i:
		res["wood"] = maxi(cw, need_w)
		res["stone"] = maxi(cs, need_s)
		res["iron"] = maxi(ci, need_i)
		v["resources"] = res
		var gs := _gs()
		if gs != null:
			gs._emit_resources_changed(int(v.get("id", -1)))


func _active_queues(gs: Node, q_type_filter: String = "") -> Array:
	var out: Array = []
	if gs == null:
		return out
	var vid: int = int(gs.active_village_id)
	for item in gs.queues:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		if int((item as Dictionary).get("village_id", -1)) != vid:
			continue
		var qt := str((item as Dictionary).get("type", ""))
		if q_type_filter.is_empty() or qt == q_type_filter:
			out.append(item)
	out.sort_custom(func(a, b): return int(a.get("finish_unix", 0)) < int(b.get("finish_unix", 0)))
	return out


func _queued_unit_count(gs: Node, u_key: String) -> int:
	var total := 0
	for item in _active_queues(gs, "train"):
		if str((item as Dictionary).get("key", "")) == u_key:
			total += int((item as Dictionary).get("count", 0))
	return total


func _evaluate_progression(scene_node: Node, scene_name: String, gs: Node) -> void:
	var v: Dictionary = gs.get_active_village()
	if v.is_empty():
		return
	var bld: Dictionary = v.get("buildings", {})
	var bp = scene_node.get("building_panel") if scene_node != null else null
	var bp_visible: bool = (bp != null and bp.visible)
	var bp_key: String = str(bp.get("_current_key")) if bp_visible else ""

	# Yanlış sahnede kalınmışsa yumuşak kurtarma
	if scene_name == "Village.tscn":
		if _current_step == Step.WORLD_MAP_TOUR:
			_advance_to(Step.OPEN_WORLD_MAP, gs, scene_node)
			return
		elif _current_step == Step.RETURN_FROM_MAP:
			_advance_to(Step.OPEN_ALLIANCE, gs, scene_node)
			return
		elif _current_step == Step.ALLIANCE_TOUR:
			_advance_to(Step.OPEN_ALLIANCE, gs, scene_node)
			return
		elif _current_step == Step.RETURN_FROM_ALLIANCE:
			_advance_to(Step.BUILD_BARRACKS_LV1, gs, scene_node)
			return
		elif _current_step == Step.LORD_BANDIT_MAP_TOUR:
			_advance_to(Step.LORD_CLOSE_AND_OPEN_MAP, gs, scene_node)
			return
		elif _current_step == Step.RETURN_FROM_BANDIT_MAP:
			_advance_to(Step.LORD_HUNT_OPEN, gs, scene_node)
			return

	match _current_step:
		Step.SELECT_MAIN_CASTLE:
			if scene_name == "Village.tscn" and bp_visible and bp_key == "main":
				_advance_to(Step.INSPECT_MAIN_PANEL, gs, scene_node)

		Step.INSPECT_MAIN_PANEL:
			if scene_name == "Village.tscn" and not bp_visible:
				_advance_to(Step.SELECT_WOOD_CAMP, gs, scene_node)

		Step.SELECT_WOOD_CAMP:
			if int(bld.get("wood", 0)) >= 2:
				_advance_to(Step.CHECK_BARRACKS_REQS, gs, scene_node)
			elif scene_name == "Village.tscn" and bp_visible and bp_key == "wood":
				_advance_to(Step.UPGRADE_WOOD_CAMP, gs, scene_node)

		Step.UPGRADE_WOOD_CAMP:
			if int(bld.get("wood", 0)) >= 2:
				gs.player["tutorial_scroll_taught"] = true
				var spd_open := _get_speedup_modal(scene_node)
				if spd_open != null and _active_queues(gs, "build").is_empty():
					if spd_open.has_method("close"):
						spd_open.call("close")
					else:
						spd_open.queue_free()
				_advance_to(Step.CHECK_BARRACKS_REQS, gs, scene_node)

		Step.CHECK_BARRACKS_REQS:
			if int(bld.get("storage", 0)) >= 3 and int(bld.get("farm", 0)) >= 3:
				_advance_to(Step.OPEN_WORLD_MAP, gs, scene_node)
			elif scene_name == "Village.tscn" and bp_visible and bp_key == "barracks":
				_advance_to(Step.COMPLETE_BARRACKS_PREREQS, gs, scene_node)

		Step.COMPLETE_BARRACKS_PREREQS:
			if _active_queues(gs, "build").is_empty():
				_ensure_min_resources(v, 300, 350, 300)
			if int(bld.get("storage", 0)) >= 3 and int(bld.get("farm", 0)) >= 3:
				_advance_to(Step.OPEN_WORLD_MAP, gs, scene_node)

		Step.OPEN_WORLD_MAP:
			if scene_name == "WorldMap.tscn":
				_advance_to(Step.WORLD_MAP_TOUR, gs, scene_node)

		Step.RETURN_FROM_MAP:
			if scene_name == "Village.tscn":
				_advance_to(Step.OPEN_ALLIANCE, gs, scene_node)

		Step.OPEN_ALLIANCE:
			if scene_name == "Alliance.tscn":
				_advance_to(Step.ALLIANCE_TOUR, gs, scene_node)

		Step.RETURN_FROM_ALLIANCE:
			if scene_name == "Village.tscn":
				_advance_to(Step.BUILD_BARRACKS_LV1, gs, scene_node)

		Step.BUILD_BARRACKS_LV1:
			if int(bld.get("storage", 0)) < 3 or int(bld.get("farm", 0)) < 3:
				_advance_to(Step.COMPLETE_BARRACKS_PREREQS, gs, scene_node)
				return
			if int(bld.get("barracks", 0)) >= 1:
				_advance_to(Step.RESEARCH_SPEAR, gs, scene_node)
			elif _active_queues(gs, "build").is_empty():
				_ensure_min_resources(v, 250, 250, 200)

		Step.RESEARCH_SPEAR:
			if RulesEngineScript.is_researched(v, "spear"):
				_advance_to(Step.TRAIN_10_SPEAR, gs, scene_node)
			elif _active_queues(gs, "research").is_empty():
				_ensure_min_resources(v, 100, 100, 100)

		Step.TRAIN_10_SPEAR:
			var spear_cnt := int(v.get("units", {}).get("spear", 0))
			if spear_cnt >= 10:
				_advance_to(Step.LORD_EQUIP_TOUR, gs, scene_node)
			elif _active_queues(gs, "train").is_empty():
				_ensure_min_resources(v, 260, 160, 360)

		Step.LORD_EQUIP_TOUR:
			var lm := _lord_mgr()
			var lmod := _get_lord_modal(scene_node)
			if lm != null and lmod != null:
				var ld_chk: Dictionary = lm.call("get_lord_state")
				if not bool(ld_chk.get("tutorial_kit_granted", false)) and lm.has_method("grant_tutorial_starter_kit"):
					var kit_res: Dictionary = lm.call("grant_tutorial_starter_kit")
					var items_arr: Array = kit_res.get("items", []) if typeof(kit_res) == TYPE_DICTIONARY else []
					if not _tut_gift_fx_played and not items_arr.is_empty() and lmod.has_method("play_starter_gift_effect"):
						_tut_gift_fx_played = true
						lmod.call("play_starter_gift_effect", items_arr)
					if lmod.has_method("_refresh_all"):
						lmod.call("_refresh_all")
			if lm != null:
				var ld_now: Dictionary = lm.call("get_lord_state")
				if (
					bool(ld_now.get("tutorial_kit_granted", false))
					and _is_starter_equipped(ld_now, "sword")
					and _is_starter_equipped(ld_now, "boots")
					and _is_starter_equipped(ld_now, "earring")
				):
					_advance_to(Step.LORD_UPGRADE_SWORD, gs, scene_node)

		Step.LORD_UPGRADE_SWORD:
			var upg_eval := _get_lord_upgrade_modal(scene_node)
			if upg_eval != null and bool(upg_eval.get("_preview_active")):
				_tut_preview_seen = true
			var lm2 := _lord_mgr()
			if lm2 != null:
				var ld2: Dictionary = lm2.call("get_lord_state")
				var sw := _get_sword_item(ld2)
				var sw_p_eval := int(sw.get("plus", 0)) if not sw.is_empty() else 0
				var sc_eval := int(lm2.call("get_scroll_count"))
				if sw_p_eval == 0 and sc_eval <= 0 and _get_diamonds() < 5 and gs != null:
					gs.player["diamonds"] = 5
				if not sw.is_empty() and sw_p_eval >= 1 and _is_starter_equipped(ld2, "sword"):
					_advance_to(Step.LORD_CLOSE_AND_OPEN_MAP, gs, scene_node)

		Step.LORD_CLOSE_AND_OPEN_MAP:
			if scene_name == "WorldMap.tscn":
				_advance_to(Step.LORD_BANDIT_MAP_TOUR, gs, scene_node)

		Step.LORD_BANDIT_MAP_TOUR:
			if scene_name == "WorldMap.tscn" and not _bandit_tour_focused and scene_node != null and scene_node.has_method("focus_nearest_bandit_village_for_tutorial"):
				scene_node.call("focus_nearest_bandit_village_for_tutorial")
				_bandit_tour_focused = true

		Step.RETURN_FROM_BANDIT_MAP:
			if scene_name == "Village.tscn":
				_advance_to(Step.LORD_HUNT_OPEN, gs, scene_node)

		Step.LORD_HUNT_OPEN:
			if scene_name == "Village.tscn" and _get_hunt_modal(scene_node) != null:
				_advance_to(Step.LORD_HUNT_CAMPAIGN_TOUR, gs, scene_node)

		Step.LORD_HUNT_PLAY_FIRST_RUN:
			var lm_p := _lord_mgr()
			var hmod_p := _get_hunt_modal(scene_node)
			if hmod_p != null and bool(hmod_p.get("_in_arena")):
				_hunt_tut_run_started = true
			if lm_p != null:
				var ld_p: Dictionary = lm_p.call("ensure_lord_state")
				if (hmod_p == null or not _is_hunt_in_combat_or_popup(hmod_p)) and int(ld_p.get("hunt_energy", 0)) < 20:
					ld_p["hunt_energy"] = 20
					if hmod_p != null and hmod_p.has_method("_refresh_lobby"):
						hmod_p.call("_refresh_lobby")
				var claimed_now := (ld_p.get("hunt_claimed_runs", []) as Array).size()
				if hmod_p != null and not _is_hunt_in_combat_or_popup(hmod_p) and (_hunt_tut_run_started or claimed_now > _hunt_tut_runs_before):
					if int(ld_p.get("hunt_gems", 0)) < 10:
						ld_p["hunt_gems"] = 10
						if lm_p.has_method("_persist_and_notify"):
							lm_p.call("_persist_and_notify", false)
					if hmod_p.has_method("_refresh_lobby"):
						hmod_p.call("_refresh_lobby")
					_advance_to(Step.LORD_HUNT_FORGE_ACCESSORY, gs, scene_node)

		Step.LORD_HUNT_FORGE_ACCESSORY:
			var lm_f := _lord_mgr()
			var hmod_f := _get_hunt_modal(scene_node)
			if lm_f != null:
				var ld_f: Dictionary = lm_f.call("ensure_lord_state")
				if not bool(ld_f.get("hunt_first_craft_done", false)) and int(ld_f.get("hunt_gems", 0)) < 10:
					ld_f["hunt_gems"] = 10
					if hmod_f != null and hmod_f.has_method("_refresh_lobby"):
						hmod_f.call("_refresh_lobby")
				if bool(ld_f.get("hunt_first_craft_done", false)) and hmod_f == null and scene_name == "Village.tscn":
					_advance_to(Step.QUEST_BAR_TOUR, gs, scene_node)

		Step.QUEST_BAR_TOUR:
			if scene_name == "Village.tscn" and not _quest_tour_collapsed_once:
				var qm_e := _qm()
				if qm_e != null and qm_e.has_method("set_expanded"):
					qm_e.call("set_expanded", false)
					_quest_tour_collapsed_once = true
					if qm_e.has_method("refresh_quests"):
						qm_e.call("refresh_quests", true)


# =============================================================================
#  ADIM İÇERİĞİ VE HEDEF ÇÖZÜMLEME
# =============================================================================

func _compute_substate(scene_node: Node, scene_name: String, gs: Node) -> String:
	var v: Dictionary = gs.get_active_village()
	var bld: Dictionary = v.get("buildings", {})
	var bp = scene_node.get("building_panel") if scene_node != null else null
	var bp_vis: bool = (bp != null and bp.visible)
	var bp_key: String = str(bp.get("_current_key")) if bp_vis else ""
	var bp_tab: int = int(bp.get("_current_tab")) if bp_vis else -1
	var spin_val: int = 0
	if bp_vis and _current_step == Step.TRAIN_10_SPEAR:
		var sp := bp.find_child("Spin_spear", true, false) as SpinBox
		if sp != null:
			spin_val = int(sp.value)
	var q_build := _active_queues(gs, "build").size()
	var q_res := _active_queues(gs, "research").size()
	var q_train := _active_queues(gs, "train").size()
	var mkt := _get_market_modal(scene_node)
	var spd := _get_speedup_modal(scene_node)
	var mkt_open := 1 if mkt != null else 0
	var mkt_build := 1 if (mkt != null and _is_market_build_tab_active(mkt)) else 0
	var spd_open := 1 if spd != null else 0
	var scroll_b10 := _get_scroll_count("build_10m")
	var dia := _get_diamonds()
	var scroll_taught := 1 if bool(gs.player.get("tutorial_scroll_taught", false)) else 0
	var spd_btn_vis := 1 if _find_speedup_btn(scene_node, bp) != null else 0
	var lord_sub := ""
	if _current_step == Step.LORD_EQUIP_TOUR or _current_step == Step.LORD_UPGRADE_SWORD or _current_step == Step.LORD_CLOSE_AND_OPEN_MAP:
		var lm_s := _lord_mgr()
		var lmod_s := _get_lord_modal(scene_node)
		var upg_s := _get_lord_upgrade_modal(scene_node)
		var ld_s: Dictionary = lm_s.call("get_lord_state") if lm_s != null else {}
		var sw_s := _get_sword_item(ld_s)
		var l_open := 1 if lmod_s != null else 0
		var u_open := 1 if upg_s != null else 0
		var gift_open := 1 if (lmod_s != null and _is_lord_gift_open(lmod_s)) else 0
		var det_open := 1 if (lmod_s != null and _is_lord_detail_open(lmod_s)) else 0
		var det_id := str(lmod_s.get("_detail_item_id")) if det_open == 1 else ""
		var pk_open := 1 if (lmod_s != null and _is_lord_picker_open(lmod_s)) else 0
		var cf_open := 1 if (upg_s != null and _is_upg_confirm_open(upg_s)) else 0
		var sel_id := str(upg_s.get("_selected_item_id")) if upg_s != null else ""
		var p_slot := int(upg_s.get("_placed_scroll_slot")) if upg_s != null else -1
		var pv_act := 1 if (upg_s != null and bool(upg_s.get("_preview_active"))) else 0
		var pv_seen := 1 if _tut_preview_seen else 0
		var sc_l := int(lm_s.call("get_scroll_count")) if lm_s != null else 0
		var kit_g := 1 if bool(ld_s.get("tutorial_kit_granted", false)) else 0
		var eq_sw := 1 if _is_starter_equipped(ld_s, "sword") else 0
		var eq_bt := 1 if _is_starter_equipped(ld_s, "boots") else 0
		var eq_er := 1 if _is_starter_equipped(ld_s, "earring") else 0
		var sw_p := int(sw_s.get("plus", 0)) if not sw_s.is_empty() else 0
		lord_sub = "|L:%d,%d,%d,%d,%d:%s,%d,%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [
			l_open, u_open, gift_open, det_open, pk_open, det_id, cf_open, kit_g, sel_id, p_slot, pv_act, pv_seen, sc_l, eq_sw, eq_bt, eq_er, sw_p, 1 if bool(gs.player.get("tutorial_scroll_taught", false)) else 0
		]
	elif _current_step >= Step.LORD_HUNT_OPEN and _current_step <= Step.LORD_HUNT_FORGE_ACCESSORY:
		var lm_h := _lord_mgr()
		var hmod_h := _get_hunt_modal(scene_node)
		var ld_h: Dictionary = lm_h.call("ensure_lord_state") if lm_h != null else {}
		var h_open := 1 if hmod_h != null else 0
		var h_cbt := 1 if (hmod_h != null and _is_hunt_in_combat_or_popup(hmod_h)) else 0
		var h_frg := 1 if (hmod_h != null and _is_hunt_forge_open(hmod_h)) else 0
		var fc_d := 1 if bool(ld_h.get("hunt_first_craft_done", false)) else 0
		var g_ok := 1 if int(ld_h.get("hunt_gems", 0)) >= 10 else 0
		lord_sub = "|H:%d,%d,%d,%d,%d" % [h_open, h_cbt, h_frg, fc_d, g_ok]
	elif _current_step == Step.QUEST_BAR_TOUR:
		var qm_sub := _qm()
		var q_exp := 1 if (qm_sub != null and qm_sub.has_method("is_expanded") and bool(qm_sub.call("is_expanded"))) else 0
		lord_sub = "|Q:%d" % q_exp
	return "%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d%s" % [
		scene_name, bp_key, bp_tab,
		int(bld.get("storage", 0)), int(bld.get("farm", 0)),
		int(bld.get("barracks", 0)), q_build, q_res, q_train, spin_val,
		mkt_open, mkt_build, spd_open, scroll_b10, dia, scroll_taught, spd_btn_vis, lord_sub
	]


func _refresh_tutorial(force: bool, scene_node: Node = null, scene_name: String = "", gs: Node = null) -> void:
	if not _ui_built:
		_build_ui()
	if gs == null:
		gs = _gs()
	if gs == null or not gs.has_active_village():
		return
	if scene_node == null:
		scene_node = _current_scene_node()
		scene_name = _current_scene_name(scene_node)

	var sub := _compute_substate(scene_node, scene_name, gs)
	if not force and _shown_step == _current_step and _shown_substate == sub:
		return

	var step_changed := (_shown_step != _current_step)
	_shown_step = _current_step
	_shown_substate = sub

	if _current_step == Step.GRADUATION_MODAL:
		_show_graduation_modal(gs)
		return
	else:
		_victory_backdrop.hide()
		_victory_modal.hide()
		_vizier_card.show()

	var info := _get_step_copy(scene_node, scene_name, gs)
	_chapter_label.text = tr(str(info["chapter"]))
	_step_label.text = tr("tutorialmanager.d_d") % [mini(_current_step + 1, TOTAL_VISIBLE_STEPS), TOTAL_VISIBLE_STEPS]
	_progress_bar.value = float(mini(_current_step + 1, TOTAL_VISIBLE_STEPS))
	_title_label.text = tr(str(info["title"]))
	_objective_label.text = tr("tutorialmanager.gorev_2") + tr(str(info["objective"]))

	var bbcode_txt := tr(str(info["dialogue"]))
	if step_changed:
		_dialogue_label.text = bbcode_txt
		_start_typewriter()
	elif _dialogue_label.text != bbcode_txt:
		_dialogue_label.text = bbcode_txt
		_dialogue_label.visible_ratio = 1.0

	var next_lbl := tr(str(info.get("next_text", "")))
	if next_lbl.is_empty():
		_btn_next.hide()
	else:
		_btn_next.text = next_lbl
		_btn_next.show()

	var q_all := _active_queues(gs)
	var hide_decree_for_market_lesson := (_current_step == Step.UPGRADE_WOOD_CAMP and _is_market_scroll_lesson_active(gs))
	if not q_all.is_empty() and not hide_decree_for_market_lesson:
		var head: Dictionary = q_all[0]
		var qt := str(head.get("type", ""))
		match qt:
			"build":
				_btn_speedup.text = tr("tutorialmanager.kraliyet_fermani_insaati_tamamla")
			"research":
				_btn_speedup.text = tr("tutorialmanager.kraliyet_fermani_arastirmayi_tamamla")
			"train":
				_btn_speedup.text = tr("tutorialmanager.kraliyet_fermani_egitimi_tamamla")
			_:
				_btn_speedup.text = tr("tutorialmanager.kraliyet_fermani_hemen_tamamla")
		_btn_speedup.show()
	else:
		_btn_speedup.hide()

	_hand_hint_label.text = tr(str(info.get("hint", tr("tutorialmanager.dokunun"))))


func _start_typewriter() -> void:
	if _typewriter_tween != null and _typewriter_tween.is_valid():
		_typewriter_tween.kill()
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		_dialogue_label.visible_ratio = 1.0
		return
	_dialogue_label.visible_ratio = 0.0
	_typewriter_tween = create_tween()
	_typewriter_tween.tween_property(_dialogue_label, "visible_ratio", 1.0, 0.42)


func _get_step_copy(scene_node: Node, _scene_name: String, gs: Node) -> Dictionary:
	var v: Dictionary = gs.get_active_village()
	var bld: Dictionary = v.get("buildings", {})
	var bp = scene_node.get("building_panel") if scene_node != null else null
	var bp_vis: bool = (bp != null and bp.visible)
	var bp_key: String = str(bp.get("_current_key")) if bp_vis else ""
	var bp_tab: int = int(bp.get("_current_tab")) if bp_vis else -1

	match _current_step:
		Step.WELCOME_INTRO:
			return {
				"chapter": "BÖLÜM 1/5 • KÖY DÜZENİ",
				"title": "Sancağınız Altında Yeni Bir Başlangıç",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Taht ve Kılıç diyarına hoş geldiniz! Köyümüzü büyütüp [b][color=#78F096]10 Silahtar[/color][/b] yetiştirinceye kadar size bizzat rehberlik edeceğim.",
				"objective": "Başlamak için 'Devam Et' düğmesine dokunun.",
				"next_text": "Devam Et ➔",
				"hint": "Başla"
			}

		Step.RESOURCE_BAR_TOUR:
			return {
				"chapter": "BÖLÜM 1/5 • KÖY DÜZENİ",
				"title": "Hazine, Nüfus ve Elmas Pazarı",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] üst şeritte [b]Odun, Taş, Demir[/b] stokunuz ile [b]Boş Vatandaş[/b] sayınız yer alır. Sağ üstteki [b][color=#78D8FF]Elmas Pazarı[/color][/b] düğmesinden hızlandırma parşömenleri alabilirsiniz; başlangıç hazinenizde [b][color=#78F096]35 Elmas[/color][/b] var!",
				"objective": "Üst kaynak çubuğunu ve Elmas Pazarı düğmesini inceleyip devam edin.",
				"next_text": "Anladım ➔",
				"hint": "Devam Et"
			}

		Step.SELECT_MAIN_CASTLE:
			if bp_vis and bp_key != "main":
				return {
					"chapter": "BÖLÜM 1/5 • KÖY DÜZENİ",
					"title": "Açık Pencereyi Kapatın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] önce açık olan bina penceresini sağ üstteki [b][color=#FFD86B]✕ (Kapat)[/color][/b] butonuna basarak kapatın.",
					"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
					"next_text": "",
					"hint": "Pencereyi Kapat"
				}
			return {
				"chapter": "BÖLÜM 1/5 • KÖY DÜZENİ",
				"title": "Köy Yerleşimi ve Kale",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] dağ yamacında [b]odun, taş ve demir[/b] ocakları; meydanda [b]Depo, Değirmen ve Kışla[/b]; zirvede ise tüm inşaatları hızlandıran [b]Kale[/b] bulunur.",
				"objective": "Köyün kalbi olan Kale'ye dokunun.",
				"next_text": "",
				"hint": "Kale'ye Dokun"
			}

		Step.INSPECT_MAIN_PANEL:
			return {
				"chapter": "BÖLÜM 1/5 • KÖY DÜZENİ",
				"title": "Bina Yönetim Paneli",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] her binaya tıkladığınızda mevcut seviye, inşaat maliyeti ve üretim tabloları açılır. Şimdi paneli kapatıp üretime geçelim.",
				"objective": "Sağ üstteki Kapat (✕) düğmesine dokunun.",
				"next_text": "Kapat ve Devam Et ➔",
				"hint": "Paneli Kapat"
			}

		Step.SELECT_WOOD_CAMP:
			if bp_vis and bp_key != "wood":
				return {
					"chapter": "BÖLÜM 2/5 • EKONOMİ",
					"title": "Açık Pencereyi Kapatın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Oduncu Kampı'na geçmeden önce açık olan bina penceresini sağ üstteki [b][color=#FFD86B]✕ (Kapat)[/color][/b] butonuna tıklayarak kapatın.",
					"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
					"next_text": "",
					"hint": "Pencereyi Kapat"
				}
			return {
				"chapter": "BÖLÜM 2/5 • EKONOMİ",
				"title": "Hammadde Üretimini Artırmak",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] askerlerimizin ve yeni binalarımızın kesintisiz keresteye ihtiyacı var. Sol orman kenarındaki [b][color=#FFD86B]Oduncu Kampı[/color][/b]'nı seçelim.",
				"objective": "Oduncu Kampı binasına dokunun.",
				"next_text": "",
				"hint": "Oduncu Kampı"
			}

		Step.UPGRADE_WOOD_CAMP:
			var wood_q := _active_queues(gs, "build")
			if not wood_q.is_empty():
				if _is_market_scroll_lesson_active(gs):
					var scroll_cnt := _get_scroll_count("build_10m")
					var diamonds := _get_diamonds()
					var mkt := _get_market_modal(scene_node)
					var spd := _get_speedup_modal(scene_node)
					if scroll_cnt == 0:
						if mkt != null:
							if not _is_market_build_tab_active(mkt):
								return {
									"chapter": "BÖLÜM 2/5 • EKONOMİ",
									"title": "İnşaat Parşömenleri Sekmesi",
									"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kraliyet Elmas Pazarı açıldı! İnşaat sürelerini kısaltan parşömenleri görmek için [b]'İnşaat'[/b] sekmesine dokunun.",
									"objective": "Pazarda 'İnşaat' sekmesine dokunun.",
									"next_text": "",
									"hint": "İnşaat Sekmesi"
								}
							return {
								"chapter": "BÖLÜM 2/5 • EKONOMİ",
								"title": "10 Dk İnşaat Parşömeni Alın",
								"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] bu parşömen aktif inşaat süresini [b]10 dakika[/b] kısaltır. Şimdi [b]5 Elmas[/b] karşılığında [b]'10 Dk İnşaat Parşömeni'[/b] satın alın!",
								"objective": "'10 Dk İnşaat' parşömenini (5 Elmas) satın alın.",
								"next_text": "",
								"hint": "Satın Al (5 Elmas)"
							}
						return {
							"chapter": "BÖLÜM 2/5 • EKONOMİ",
							"title": "Elmas Pazarı ile Hızlandırma",
							"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] hazinenizde [b][color=#78D8FF]%d Elmas[/color][/b] var! Sağ üstteki [b][color=#78D8FF]Elmas Pazarı[/color][/b] butonundan [b]5 Elmas[/b] karşılığında [b]'10 Dk İnşaat Parşömeni'[/b] alın ve inşaatı anında hızlandırın!" % diamonds,
							"objective": "Sağ üstteki Elmas Pazarı butonuna dokunun.",
							"next_text": "",
							"hint": "Elmas Pazarı"
						}
					# scroll_cnt > 0
					if mkt != null:
						return {
							"chapter": "BÖLÜM 2/5 • EKONOMİ",
							"title": "Parşömen Hazır — Pazarı Kapatın",
							"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] [b]10 Dk İnşaat Parşömeni[/b] envanterinize eklendi! Şimdi pazarı kapatıp inşaatı hızlandıralım.",
							"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
							"next_text": "",
							"hint": "Pazarı Kapat"
						}
					if spd != null:
						return {
							"chapter": "BÖLÜM 2/5 • EKONOMİ",
							"title": "Parşömeni Uygulayın",
							"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] yeşil [b]'Kullan (10 Dk)'[/b] butonuna dokunun; Oduncu Kampı Sv.2 anında tamamlanacak!",
							"objective": "'Kullan (10 Dk)' butonuna dokunun.",
							"next_text": "",
							"hint": "Parşömeni Kullan"
						}
					return {
						"chapter": "BÖLÜM 2/5 • EKONOMİ",
						"title": "İnşaatı Parşömenle Hızlandırın",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] parşömenimiz hazır! Şimdi aktif inşaat satırındaki [b][color=#78F096]'Hızlandır'[/color][/b] butonuna basarak hızlandırma penceresini açın.",
						"objective": "'Hızlandır' butonuna dokunun.",
						"next_text": "",
						"hint": "Hızlandır"
					}
				return {
					"chapter": "BÖLÜM 2/5 • EKONOMİ",
					"title": "Kraliyet Fermanı ile Hızlandırın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] inşaat sıraya alındı! Rehber süresince Kraliyet Hazinesi'nden [b][color=#78F096]ücretsiz tamamlama[/color][/b] yetkinizi kullanabilirsiniz.",
					"objective": "'Kraliyet Fermanı: İnşaatı Tamamla' butonuna dokunun.",
					"next_text": "",
					"hint": "Hemen Tamamla"
				}
			if bp_vis and bp_key != "wood":
				return {
					"chapter": "BÖLÜM 2/5 • EKONOMİ",
					"title": "Açık Pencereyi Kapatın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Oduncu Kampı'nı yükseltmeden önce açık olan bina penceresini sağ üstteki [b][color=#FFD86B]✕ (Kapat)[/color][/b] butonuna tıklayarak kapatın.",
					"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
					"next_text": "",
					"hint": "Pencereyi Kapat"
				}
			return {
				"chapter": "BÖLÜM 2/5 • EKONOMİ",
				"title": "Oduncu Kampını Seviye 2'ye Yükseltin",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Seviye 2 temel saatlik üretimi [b]120'den 134'e[/b] çıkarır (aktif [b][color=#78F096]2× Başlangıç Hızı Bonusu[/color][/b] sayesinde aşağıdaki tabloda saatlik üretim [b]240'tan 268'e[/b] yükselir). İnşaatı başlatmak için yeşil yükseltme butonuna dokunun.",
				"objective": "Oduncu Kampı'nı Seviye 2'ye yükseltin.",
				"next_text": "",
				"hint": "Yükselt (Sv. 2)"
			}

		Step.CHECK_BARRACKS_REQS:
			if bp_vis and bp_key != "barracks":
				return {
					"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
					"title": "Önce Oduncu Kampını Kapatın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Oduncu Kampı Seviye 2 tamamlandı! Şimdi Kışla alanını görebilmek için sağ üstteki [b][color=#FFD86B]✕ (Kapat)[/color][/b] butonuna basarak bu pencereyi kapatın.",
					"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
					"next_text": "",
					"hint": "Pencereyi Kapat"
				}
			return {
				"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
				"title": "Asker Yetiştirmek İçin Kışla",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] ordumuzun belkemiği Silahtarları yetiştirmek için [b][color=#FFD86B]Kışla[/color][/b] kurmalıyız. Önce Kışla'nın hangi önkoşulları istediğine bakalım.",
				"objective": "Sol alttaki Kışla alanına dokunun.",
				"next_text": "",
				"hint": "Kışla'ya Dokun"
			}

		Step.COMPLETE_BARRACKS_PREREQS:
			var sto_lvl := int(bld.get("storage", 0))
			var frm_lvl := int(bld.get("farm", 0))
			var progress_str := "Depo (%d/3) • Değirmen (%d/3)" % [mini(sto_lvl, 3), mini(frm_lvl, 3)]
			if not _active_queues(gs, "build").is_empty():
				return {
					"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
					"title": "Altyapı İnşaatı Sürüyor",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] ustalarımız gece gündüz çalışıyor. [b]Kraliyet Fermanı[/b] mührüne dokunarak inşaatı anında bitirebilirsiniz.",
					"objective": "%s — Ferman ile inşaatı tamamlayın." % progress_str,
					"next_text": "",
					"hint": "Hemen Tamamla"
				}
			if sto_lvl < 3:
				if bp_vis and bp_key == "barracks":
					return {
						"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
						"title": "Önkoşul Zinciri: Depo Sv. 3",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kışla için [b]Depo Sv. 3[/b] ve [b]Değirmen Sv. 3[/b] şarttır. Aşağıdaki zincirden [b]'Binaya Git'[/b] ile doğrudan Depo'ya geçebilirsiniz!",
						"objective": "%s — Depo için 'Binaya Git ➔' butonuna dokunun." % progress_str,
						"next_text": "",
						"hint": "Binaya Git"
					}
				elif bp_vis and bp_key == "storage":
					return {
						"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
						"title": "Depoyu Güçlendiriyoruz",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Depo büyüdükçe daha çok hammadde saklarız. Şimdi [b]Seviye %d[/b] inşaatını başlatın!" % (sto_lvl + 1),
						"objective": "%s — Depo'yu yükseltin (Hedef: Sv. 3)." % progress_str,
						"next_text": "",
						"hint": "Depo Yükselt"
					}
				elif bp_vis:
					return {
						"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
						"title": "Açık Pencereyi Kapatın",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Depo'ya geçebilmek için önce açık pencereyi sağ üstteki [b][color=#FFD86B]✕ (Kapat)[/color][/b] butonuna dokunarak kapatın.",
						"objective": "%s — Sağ üstteki Kapat (✕) butonuna dokunun." % progress_str,
						"next_text": "",
						"hint": "Pencereyi Kapat"
					}
				return {
					"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
					"title": "Hedef: Depo Seviye 3",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kışla önkoşullarını tamamlamak için köy meydanındaki [b][color=#FFD86B]Depo[/color][/b] binasını açalım.",
					"objective": "%s — Köyde Depo binasına dokunun." % progress_str,
					"next_text": "",
					"hint": "Depo'ya Dokun"
				}
			# sto >= 3, farm < 3
			if bp_vis and bp_key == "barracks":
				return {
					"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
					"title": "İkinci Önkoşul: Değirmen Sv. 3",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Depo hazır! Şimdi vatandaş kapasitesi için zincirden [b]Değirmen[/b] binasına geçelim.",
					"objective": "%s — Değirmen için 'Binaya Git ➔' butonuna dokunun." % progress_str,
					"next_text": "",
					"hint": "Binaya Git"
				}
			elif bp_vis and bp_key == "farm":
				return {
					"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
					"title": "Değirmeni Büyütüyoruz",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Değirmen ne kadar büyükse o kadar çok asker besleriz! [b]Seviye %d[/b] inşaatını başlatın." % (frm_lvl + 1),
					"objective": "%s — Değirmen'i yükseltin (Hedef: Sv. 3)." % progress_str,
					"next_text": "",
					"hint": "Değirmen Yükselt"
				}
			elif bp_vis:
				return {
					"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
					"title": "Depo Penceresini Kapatın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Depo Sv.3 tamamlandı! Şimdi [b]Değirmen[/b] binasını Seviye 3'e çıkarmak için bu pencereyi sağ üstteki [b][color=#FFD86B]✕ (Kapat)[/color][/b] butonundan kapatın.",
					"objective": "%s — Değirmen'e geçmek için Kapat (✕) butonuna dokunun." % progress_str,
					"next_text": "",
					"hint": "Pencereyi Kapat"
				}
			return {
				"chapter": "BÖLÜM 2/5 • GEREKSİNİM ZİNCİRİ",
				"title": "Hedef: Değirmen Seviye 3",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] harika! Şimdi sol üstteki [b][color=#FFD86B]Değirmen[/color][/b]'i seçip Seviye 3'e ulaştıralım.",
				"objective": "%s — Köyde Değirmen binasına dokunun." % progress_str,
				"next_text": "",
				"hint": "Değirmen'e Dokun"
			}

		Step.OPEN_WORLD_MAP:
			return {
				"chapter": "BÖLÜM 3/5 • DÜNYA HARİTASI",
				"title": "Sınırlarımızın Ötesini Keşfedin",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kışla önkoşulları tamamlandı! Asker yetiştirmeden önce komşu köyleri ve yağma fırsatlarını [b][color=#FFD86B]Dünya Haritası[/color][/b]'nda görelim.",
				"objective": "Alt menüden 'Harita' sekmesine dokunun.",
				"next_text": "",
				"hint": "Harita Sekmesi"
			}

		Step.WORLD_MAP_TOUR:
			return {
				"chapter": "BÖLÜM 3/5 • DÜNYA HARİTASI",
				"title": "Köyler, Mesafe ve Sefer Düzeni",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] ortadaki altın çerçeveli yerleşim sizin köyünüzdür. Gri [b]Barbar Köyleri[/b] yağma için idealdir; komşularla aramızda güvenli mesafe vardır. İstediğiniz köye tıklayıp [b]Saldırı, Casus veya Destek[/b] gönderebilirsiniz.",
				"objective": "Haritayı inceledikten sonra devam edin.",
				"next_text": "Anladım ➔",
				"hint": "Devam Et"
			}

		Step.RETURN_FROM_MAP:
			return {
				"chapter": "BÖLÜM 3/5 • DÜNYA HARİTASI",
				"title": "Diplomasi Hazırlığı",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] diyarda tek başımıza değiliz. Şimdi köyümüze dönüp [b]İttifak Sistemi[/b]'ni tanıyalım.",
				"objective": "Alt menüden 'Köy' sekmesine dokunun.",
				"next_text": "",
				"hint": "Köye Dön"
			}

		Step.OPEN_ALLIANCE:
			return {
				"chapter": "BÖLÜM 4/5 • İTTİFAK SİSTEMİ",
				"title": "Birlikten Kuvvet Doğar",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] güçlü ittifaklar savaşlarda omuz omuza çarpışır ve köyleri korur. Sağ üstteki [b][color=#78C8FF]İttifak[/color][/b] kapısını aralayalım.",
				"objective": "Sağ üstteki 'İttifak' butonuna dokunun.",
				"next_text": "",
				"hint": "İttifak Merkezi"
			}

		Step.ALLIANCE_TOUR:
			return {
				"chapter": "BÖLÜM 4/5 • İTTİFAK SİSTEMİ",
				"title": "İttifak Kurma, Katılma ve Sohbet",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] buradan kendi [b]İttifakınızı Kurabilir[/b] (isim ve 6 harfli etiket) veya [b]İttifak Bul & Davetler[/b] sekmesinden güçlü birliklere katılıp ortak sohbetten sefer planlayabilirsiniz!",
				"objective": "İttifak ekranını inceleyin ve devam edin.",
				"next_text": "Devam Et ➔",
				"hint": "Devam Et"
			}

		Step.RETURN_FROM_ALLIANCE:
			return {
				"chapter": "BÖLÜM 4/5 • İTTİFAK SİSTEMİ",
				"title": "Artık Ordu Zamanı!",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] diplomasiyi öğrendiniz! Şimdi köyümüze dönüp [b]Kışla[/b]'yı kuralım ve ilk ordumuzu toplayalım.",
				"objective": "Alt menüden 'Köy' sekmesine dokunun.",
				"next_text": "",
				"hint": "Köye Dön"
			}

		Step.BUILD_BARRACKS_LV1:
			if not _active_queues(gs, "build").is_empty():
				return {
					"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
					"title": "Kışla İnşası Başladı!",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kışla taşları döşeniyor! Kraliyet Fermanı ile inşaatı hemen tamamlayın.",
					"objective": "'Kraliyet Fermanı' ile Kışla Sv. 1'i tamamlayın.",
					"next_text": "",
					"hint": "Hemen Tamamla"
				}
			if bp_vis and bp_key == "barracks":
				return {
					"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
					"title": "Kışlayı İnşa Edin",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] tüm önkoşullar yeşil yandı! Şimdi [b]Seviye 1 Kışla[/b] inşaatını başlatın.",
					"objective": "'Yükselt (Seviye 1)' butonuna dokunun.",
					"next_text": "",
					"hint": "Kışla İnşa Et"
				}
			return {
				"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
				"title": "Kışla İnşaatını Başlatın",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Depo ve Değirmen hazır. Sol alttaki [b][color=#FFD86B]Kışla[/color][/b] alanına tıklayıp binamızı kuralım!",
				"objective": "Köyde Kışla alanına dokunun.",
				"next_text": "",
				"hint": "Kışla'ya Dokun"
			}

		Step.RESEARCH_SPEAR:
			if not _active_queues(gs, "research").is_empty():
				return {
					"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
					"title": "Silahtar Araştırması Sürüyor",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] talim subayları mızrak taktiklerini derliyor. Ferman ile araştırmayı tamamlayın!",
					"objective": "'Kraliyet Fermanı' ile araştırmayı tamamlayın.",
					"next_text": "",
					"hint": "Hemen Tamamla"
				}
			if not bp_vis or bp_key != "barracks":
				return {
					"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
					"title": "Birim Araştırması",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] bir asker türünü eğitebilmek için önce Kışla'da araştırmamız gerekir. [b]Kışla[/b]'yı açalım.",
					"objective": "Köyde Kışla binasına dokunun.",
					"next_text": "",
					"hint": "Kışla'yı Aç"
				}
			if bp_tab != 1: # BuildingPanel.Tab.RESEARCH
				return {
					"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
					"title": "Araştırma Sekmesine Geçin",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kışla'nın üst sekmelerinden [b]'Birim Araştır'[/b] bölümüne dokunarak askeri teknolojileri açın.",
					"objective": "'Birim Araştır' sekmesine dokunun.",
					"next_text": "",
					"hint": "Araştır Sekmesi"
				}
			return {
				"chapter": "BÖLÜM 5/5 • KIŞLA VE ORDU",
				"title": "Silahtar Birliğini Araştırın",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] [b]Silahtar[/b] hızlı, ekonomik ve köyümüzün ilk savunma kalkanıdır. Araştırmayı başlatın!",
				"objective": "Silahtar satırındaki 'Araştır' butonuna dokunun.",
				"next_text": "",
				"hint": "Silahtar Araştır"
			}

		Step.TRAIN_10_SPEAR:
			var have := int(v.get("units", {}).get("spear", 0))
			var queued := _queued_unit_count(gs, "spear")
			var needed := maxi(0, 10 - have)
			if not _active_queues(gs, "train").is_empty():
				return {
					"chapter": "BÖLÜM 5/5 • 10 SİLAHTAR",
					"title": "Silahtarlar Silah Başına!",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] eğitim davulları çalıyor! İlk birliğimizi hemen kışla avlusuna çağırmak için Fermanı kullanın.",
					"objective": "Eğitimi tamamlamak için 'Kraliyet Fermanı'na dokunun (%d/10)." % mini(10, have + queued),
					"next_text": "",
					"hint": "Hemen Tamamla"
				}
			if not bp_vis or bp_key != "barracks":
				return {
					"chapter": "BÖLÜM 5/5 • 10 SİLAHTAR",
					"title": "İlk Ordumuzu Toplayalım",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Silahtar araştırıldı! Şimdi [b]10 adet Silahtar[/b] eğitmek için Kışla'yı açalım.",
					"objective": "Köyde Kışla binasına dokunun (%d/10 Silahtar)." % have,
					"next_text": "",
					"hint": "Kışla'yı Aç"
				}
			if bp_tab != 2: # BuildingPanel.Tab.TRAIN
				return {
					"chapter": "BÖLÜM 5/5 • 10 SİLAHTAR",
					"title": "Eğitim Sekmesine Geçin",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] üst sekmeden [b]'Birim Eğit'[/b] bölümüne geçerek Silahtar yetiştirmeye başlayabilirsiniz.",
					"objective": "'Birim Eğit' sekmesine dokunun (%d/10 Silahtar)." % have,
					"next_text": "",
					"hint": "Eğitim Sekmesi"
				}
			var spin_val := 0
			var sp := bp.find_child("Spin_spear", true, false) as SpinBox
			if sp != null:
				spin_val = int(sp.value)
			if spin_val < needed:
				return {
					"chapter": "BÖLÜM 5/5 • 10 SİLAHTAR",
					"title": "Silahtar Sayısını Belirleyin",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Silahtar kartındaki [b]+10[/b] hızlı seçme butonuna basarak tam [b]10 Silahtar[/b] seçin.",
					"objective": "Silahtar miktarını %d yapın (+10 butonuna dokunun)." % needed,
					"next_text": "",
					"hint": "+10 Seçin"
				}
			return {
				"chapter": "BÖLÜM 5/6 • 10 SİLAHTAR",
				"title": "Eğitimi Başlatın!",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] [b]%d Silahtar[/b] için kılıçlar ve kalkanlar hazır! Yeşil 'Eğit' butonuna basarak emri verin." % spin_val,
				"objective": "Silahtar kartındaki 'Eğit' butonuna dokunun.",
				"next_text": "",
				"hint": "10 Silahtar Eğit"
			}

		Step.LORD_EQUIP_TOUR:
			var lmod := _get_lord_modal(scene_node)
			if lmod == null:
				return {
					"chapter": "BÖLÜM 6/7 • LORD VE EKİPMAN",
					"title": "Lord Kahraman Ekranını Açın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] ordularınıza önderlik edecek kahramanınız [b]Lord[/b] sizi bekliyor! Sağ üstteki [b][color=#FFD86B]Lord[/color][/b] butonuna dokunun.",
					"objective": "Sağ üstteki Lord butonuna dokunun.",
					"next_text": "",
					"hint": "Lord Ekranı"
				}
			if _is_lord_gift_open(lmod):
				return {
					"chapter": "BÖLÜM 6/8 • KRALİYET HEDİYESİ",
					"title": "Başlangıç Ekipmanlarınız Hazır!",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] tebrikler! Lordunuz için envanterinize 3 başlangıç ekipmanı (+0) eklendi: [b]Acemi Lord Kılıcı[/b], [b]Acemi Lord Çizmesi[/b] ve [b]Acemi Lord Küpesi[/b]. Önce [b][color=#78F096]Tamam[/color][/b] butonuna dokunun.",
					"objective": "'Tamam' butonuna dokunun.",
					"next_text": "",
					"hint": "Tamam"
				}
			if _is_lord_detail_open(lmod):
				return {
					"chapter": "BÖLÜM 6/7 • LORD VE EKİPMAN",
					"title": "Ekipmanı Kuşandırın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] eşya istatistiklerini görüyorsunuz. Şimdi yeşil [b][color=#78F096]Kuşan[/color][/b] butonuna basarak ekipmanı Lord'a giydirin!",
					"objective": "'Kuşan' butonuna dokunun.",
					"next_text": "",
					"hint": "Kuşan"
				}
			var lm_c := _lord_mgr()
			var ld_c: Dictionary = lm_c.call("get_lord_state") if lm_c != null else {}
			var nxt_eq := _next_unequipped_starter_info(ld_c)
			var slot_k := str(nxt_eq.get("slot_type", "sword"))
			if slot_k == "sword":
				return {
					"chapter": "BÖLÜM 6/7 • LORD VE EKİPMAN",
					"title": "Kraliyet Hediyesi: +0 Ekipmanlar!",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] tebrikler! Envanterinize [+0] [b]Acemi Lord Kılıcı[/b], [b]Çizmesi[/b] ve [b]Küpesi[/b] eklendi. Önce alttan [b][color=#FFD86B]Kılıca[/color][/b] dokunun.",
					"objective": "Envanterden Acemi Lord Kılıcı (+0) kartına dokunun.",
					"next_text": "",
					"hint": "Kılıcı Seç"
				}
			elif slot_k == "boots":
				return {
					"chapter": "BÖLÜM 6/7 • LORD VE EKİPMAN",
					"title": "Çizmeyi Kuşandırın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kılıç Lord'un saldırı gücünü artırdı! Şimdi envanterden [b][color=#FFD86B]Acemi Lord Çizmesi (+0)[/color][/b] kartına dokunun.",
					"objective": "Envanterden Acemi Lord Çizmesi (+0) kartına dokunun.",
					"next_text": "",
					"hint": "Çizmeyi Seç"
				}
			return {
				"chapter": "BÖLÜM 6/7 • LORD VE EKİPMAN",
				"title": "Küpeyi Kuşandırın",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] sıra son başlangıç aksesuarında! Envanterden [b][color=#FFD86B]Acemi Lord Küpesi (+0)[/color][/b] kartına dokunup Lord'a takın.",
				"objective": "Envanterden Acemi Lord Küpesi (+0) kartına dokunun.",
				"next_text": "",
				"hint": "Küpeyi Seç"
			}

		Step.LORD_UPGRADE_SWORD:
			var lm_u := _lord_mgr()
			var ld_u: Dictionary = lm_u.call("get_lord_state") if lm_u != null else {}
			var sw_u := _get_sword_item(ld_u)
			var sw_id := str(sw_u.get("id", ""))
			var sw_plus := int(sw_u.get("plus", 0)) if not sw_u.is_empty() else 0
			var sw_eq := _is_starter_equipped(ld_u, "sword")
			var lmod2 := _get_lord_modal(scene_node)
			var upg_mod := _get_lord_upgrade_modal(scene_node)

			if sw_plus >= 1:
				if upg_mod != null:
					return {
						"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
						"title": "Harika! Kılıç +1 Oldu",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] kılıcımız başarıyla [b][color=#78F096]+1[/color][/b] seviyesine çıktı! Şimdi sağ üstteki [b]✕[/b] butonuna basıp Lord ekranına dönerek kılıcı tekrar kuşanalım.",
						"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
						"next_text": "",
						"hint": "Örsü Kapat"
					}
				if lmod2 == null:
					return {
						"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
						"title": "Lord Ekranına Dönün",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] +1 seviyesine çıkan kılıcınızı kuşandırmak için [b]Lord[/b] ekranını açın.",
						"objective": "Sağ üstteki Lord butonuna dokunun.",
						"next_text": "",
						"hint": "Lord Ekranı"
					}
				if _is_lord_detail_open(lmod2):
					return {
						"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
						"title": "+1 Kılıcı Tekrar Kuşanın",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] artan saldırı gücünü görüyorsunuz! Yeşil [b][color=#78F096]Kuşan[/color][/b] butonuna dokunun ve +1 kılıcı Lord'un eline verin.",
						"objective": "'Kuşan' butonuna dokunun.",
						"next_text": "",
						"hint": "Kuşan"
					}
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Güçlenmiş Kılıcı Seçin",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] şimdi envanterinizdeki [b][color=#78F096]+1 Acemi Lord Kılıcı[/color][/b] kartına dokunup tekrar Lord'a kuşandırın.",
					"objective": "Envanterdeki +1 Kılıca dokunun.",
					"next_text": "",
					"hint": "+1 Kılıcı Seç"
				}

			if sw_eq:
				if lmod2 == null:
					return {
						"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
						"title": "Lord Ekranını Açın",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] +0 kılıcımızı +1'e geliştirmek için [b]Lord[/b] ekranını açın.",
						"objective": "Sağ üstteki Lord butonuna dokunun.",
						"next_text": "",
						"hint": "Lord Ekranı"
					}
				if _is_lord_picker_open(lmod2):
					return {
						"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
						"title": "Kılıcı Envantere Alın",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Kraliyet Örsü yalnızca takılı olmayan ekipmanları işleyebilir. [b][color=#FF9088]Eşyayı Çıkar[/color][/b] butonuna dokunun.",
						"objective": "'Eşyayı Çıkar (Envantere Geri Al)' butonuna dokunun.",
						"next_text": "",
						"hint": "Eşyayı Çıkar"
					}
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Önce Kılıcı Slottan Çıkarın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] tüm başlangıç eşyalarını kuşandık! Şimdi +0 kılıcı geliştirebilmek için Lord'un elindeki [b][color=#FFD86B]Kılıç slotuna[/color][/b] dokunup çıkarın.",
					"objective": "Sağ alttaki takılı Kılıç slotuna dokunun.",
					"next_text": "",
					"hint": "Kılıç Slotuna Dokun"
				}

			if upg_mod == null:
				if lmod2 == null:
					return {
						"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
						"title": "Lord Ekranını Açın",
						"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] kılıcı geliştirmek için Lord ekranına girin.",
						"objective": "Sağ üstteki Lord butonuna dokunun.",
						"next_text": "",
						"hint": "Lord Ekranı"
					}
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Geliştirme Ekranını Açın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] kılıç artık envanterde! Sağ üstteki [b][color=#FFD86B]⚒️ Ekipman Geliştir[/color][/b] butonuna basarak Kraliyet Örsü'ne girin.",
					"objective": "'⚒️ Ekipman Geliştir' butonuna dokunun.",
					"next_text": "",
					"hint": "Ekipman Geliştir"
				}

			if _is_upg_confirm_open(upg_mod):
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Parşömen Alımını Onaylayın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] 5 Elmas karşılığında 1 Geliştirme Parşömeni envanterinize eklenecek. [b][color=#FFD86B]Evet (5 Elmas)[/color][/b] butonuna dokunun.",
					"objective": "'Evet (5 Elmas)' butonuna dokunun.",
					"next_text": "",
					"hint": "Onayla (5 Elmas)"
				}

			var sel_id := str(upg_mod.get("_selected_item_id"))
			var p_slot := int(upg_mod.get("_placed_scroll_slot"))
			var scroll_cnt := int(lm_u.call("get_scroll_count")) if lm_u != null else 0
			var pv_act := bool(upg_mod.get("_preview_active"))

			if sel_id != sw_id:
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Kılıcı Hedef Slota Koyun",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] hedef slot boş başlıyor. Alttaki [b][color=#FFD86B]Acemi Lord Kılıcı (+0)[/color][/b] kartına dokunarak onu Hedef Eşya yuvasına yerleştirin.",
					"objective": "Envanterden Acemi Lord Kılıcı (+0) kartına dokunun.",
					"next_text": "",
					"hint": "Kılıcı Örse Koy"
				}
			if scroll_cnt <= 0 and p_slot < 0:
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Elmas ile Geliştirme Parşömeni Alın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] eşya basmak için [b]Geliştirme Parşömeni[/b] gerekir. Sağdaki [b][color=#78D8FF]5 Elmas ile Satın Al[/color][/b] butonuna basarak envantere 1 parşömen alın.",
					"objective": "'5 Elmas ile Satın Al' butonuna dokunun.",
					"next_text": "",
					"hint": "5 Elmas ile Al"
				}
			if p_slot < 0:
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Parşömeni Örs Yuvasına Koyun",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Parşömen envanterinize eklendi! Şimdi alttaki [b][color=#78D8FF]Geliştirme Parşömeni[/color][/b] kartına dokunarak onu 3×3 örs yuvasına yerleştirin.",
					"objective": "Envanterdeki Geliştirme Parşömenine dokunun.",
					"next_text": "",
					"hint": "Parşömeni Yerleştir"
				}
			if not _tut_preview_seen and not pv_act:
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Önce Güç Artışını Önizleyin",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] basmadan önce [b][color=#78D8FF]👁️ Önizle[/color][/b] butonuna dokunup kılıcın +1 olduğunda ne kadar güçleneceğini görün.",
					"objective": "'👁️ Önizle' butonuna dokunun.",
					"next_text": "",
					"hint": "Önizle"
				}
			if pv_act:
				return {
					"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
					"title": "Önizleme Açıklaması",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] önizleme kutusu kılıcın [b]+0 → +1[/b] olduğundaki net saldırı ve stat artışını riske girmeden görmenizi sağlar! Şimdi [b]İptal[/b] butonuna basıp önizlemeyi kapatın.",
					"objective": "Önizlemeyi kapatmak için 'İptal' butonuna dokunun.",
					"next_text": "",
					"hint": "İptal Et"
				}
			return {
				"chapter": "BÖLÜM 6/7 • EKİPMAN GELİŞTİRME",
				"title": "Kılıcı +1 Seviyeye Basın!",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] +0 → +1 geliştirmesinde [b][color=#78F096]%100 başarı[/color][/b] vardır, yanma riski yoktur! Şimdi [b][color=#FFD86B]🔥 GELİŞTİR[/color][/b] butonuna dokunun!",
				"objective": "'🔥 GELİŞTİR' butonuna dokunun.",
				"next_text": "",
				"hint": "GELİŞTİR"
			}

		Step.LORD_CLOSE_AND_OPEN_MAP:
			var lm_close := _get_lord_modal(scene_node)
			if lm_close != null:
				return {
					"chapter": "BÖLÜM 7/8 • HAYDUT KÖYLERİ & EKİPMAN",
					"title": "+1 Kılıcı Kuşandınız!",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] güçlenen [b]+1 Kılıcı[/b] Lord'un eline verdiniz! Şimdi sağ üstteki [b]✕[/b] butonuna basıp Lord ekranını kapatalım.",
					"objective": "Sağ üstteki Kapat (✕) butonuna dokunun.",
					"next_text": "",
					"hint": "Lord Ekranını Kapat"
				}
			return {
				"chapter": "BÖLÜM 7/8 • HAYDUT KÖYLERİ & EKİPMAN",
				"title": "Haydut Köylerinden Ekipman Kazanın",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] Lordunuza yeni zırh, kılıç ve aksesuarlar kazandırmanın yolu Dünya Haritası'ndaki [b][color=#FFD86B]Haydut Köylerine[/color][/b] saldırmaktır! Alt çubuktan [b][color=#78D8FF]Harita[/color][/b] butonuna dokunun.",
				"objective": "Alt menüden 'Harita' butonuna dokunun.",
				"next_text": "",
				"hint": "Haritaya Geç"
			}

		Step.LORD_BANDIT_MAP_TOUR:
			return {
				"chapter": "BÖLÜM 7/8 • HAYDUT KÖYLERİ & EKİPMAN",
				"title": "Haydut Köyleri ve Ekipman Düşüşü",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] haritada [b]Sv.1'den Sv.10'a[/b] kadar farklı seviyelerde [b][color=#FFD86B]Haydut Köyleri[/color][/b] bulunur. [b][color=#78F096]Saldırdığınız haydut köyünün seviyesi ne kadar yüksek olursa, savaşı kazandığınızda daha iyi ve nadir ekipman düşürme şansınız o kadar artar![/color][/b]",
				"objective": "Köy'e dönmek için 'Devam Et' butonuna dokunun.",
				"next_text": "Devam Et ➔",
				"hint": "Devam Et"
			}

		Step.RETURN_FROM_BANDIT_MAP:
			return {
				"chapter": "tut.hunt.chapter",
				"title": "auto.tutorialmanager.koyunuze_donun",
				"dialogue": "tut.hunt.return_bandit_dialogue",
				"objective": "Alt menüdeki 'Köy' butonuna dokunun.",
				"next_text": "",
				"hint": "Köye Dön"
			}

		Step.LORD_HUNT_OPEN:
			return {
				"chapter": "tut.hunt.chapter",
				"title": "tut.hunt.open_title",
				"dialogue": "tut.hunt.open_dialogue",
				"objective": "tut.hunt.open_obj",
				"next_text": "",
				"hint": "tut.hunt.open_hint"
			}

		Step.LORD_HUNT_CAMPAIGN_TOUR:
			if _get_hunt_modal(scene_node) == null:
				return {
					"chapter": "tut.hunt.chapter",
					"title": "tut.hunt.open_title",
					"dialogue": "tut.hunt.open_dialogue",
					"objective": "tut.hunt.open_obj",
					"next_text": "",
					"hint": "tut.hunt.open_hint"
				}
			return {
				"chapter": "tut.hunt.chapter",
				"title": "tut.hunt.campaign_title",
				"dialogue": "tut.hunt.campaign_dialogue",
				"objective": "tut.hunt.campaign_obj",
				"next_text": "tutorialmanager.devam_et",
				"hint": "tut.hunt.campaign_hint"
			}

		Step.LORD_HUNT_ENERGY_TOUR:
			if _get_hunt_modal(scene_node) == null:
				return {
					"chapter": "tut.hunt.chapter",
					"title": "tut.hunt.open_title",
					"dialogue": "tut.hunt.open_dialogue",
					"objective": "tut.hunt.open_obj",
					"next_text": "",
					"hint": "tut.hunt.open_hint"
				}
			return {
				"chapter": "tut.hunt.chapter",
				"title": "tut.hunt.energy_title",
				"dialogue": "tut.hunt.energy_dialogue",
				"objective": "tut.hunt.energy_obj",
				"next_text": "tutorialmanager.devam_et",
				"hint": "tut.hunt.energy_hint"
			}

		Step.LORD_HUNT_PLAY_FIRST_RUN:
			if _get_hunt_modal(scene_node) == null:
				return {
					"chapter": "tut.hunt.chapter",
					"title": "tut.hunt.open_title",
					"dialogue": "tut.hunt.open_dialogue",
					"objective": "tut.hunt.open_obj",
					"next_text": "",
					"hint": "tut.hunt.open_hint"
				}
			return {
				"chapter": "tut.hunt.chapter",
				"title": "tut.hunt.play_title",
				"dialogue": "tut.hunt.play_dialogue",
				"objective": "tut.hunt.play_obj",
				"next_text": "",
				"hint": "tut.hunt.play_hint"
			}

		Step.LORD_HUNT_FORGE_ACCESSORY:
			var hmod_copy := _get_hunt_modal(scene_node)
			var lm_copy := _lord_mgr()
			var ld_copy: Dictionary = lm_copy.call("ensure_lord_state") if lm_copy != null else {}
			var fc_done := bool(ld_copy.get("hunt_first_craft_done", false))
			if hmod_copy == null:
				if not fc_done:
					return {
						"chapter": "tut.hunt.chapter",
						"title": "tut.hunt.open_title",
						"dialogue": "tut.hunt.open_dialogue",
						"objective": "tut.hunt.open_obj",
						"next_text": "",
						"hint": "tut.hunt.open_hint"
					}
			elif not fc_done:
				if _is_hunt_forge_open(hmod_copy):
					return {
						"chapter": "tut.hunt.chapter",
						"title": "tut.hunt.forge_craft_title",
						"dialogue": "tut.hunt.forge_craft_dialogue",
						"objective": "tut.hunt.forge_craft_obj",
						"next_text": "",
						"hint": "tut.hunt.forge_craft_hint"
					}
				return {
					"chapter": "tut.hunt.chapter",
					"title": "tut.hunt.forge_open_title",
					"dialogue": "tut.hunt.forge_open_dialogue",
					"objective": "tut.hunt.forge_open_obj",
					"next_text": "",
					"hint": "tut.hunt.forge_open_hint"
				}
			elif _is_hunt_forge_open(hmod_copy):
				return {
					"chapter": "tut.hunt.chapter",
					"title": "tut.hunt.forge_close_title",
					"dialogue": "tut.hunt.forge_close_dialogue",
					"objective": "tut.hunt.forge_close_obj",
					"next_text": "",
					"hint": "tut.hunt.forge_close_hint"
				}
			return {
				"chapter": "tut.hunt.chapter",
				"title": "tut.hunt.lobby_close_title",
				"dialogue": "tut.hunt.lobby_close_dialogue",
				"objective": "tut.hunt.lobby_close_obj",
				"next_text": "",
				"hint": "tut.hunt.lobby_close_hint"
			}

		Step.QUEST_BAR_TOUR:
			var qm_copy := _qm()
			var q_exp_c := qm_copy != null and qm_copy.has_method("is_expanded") and bool(qm_copy.call("is_expanded"))
			if not q_exp_c:
				return {
					"chapter": "BÖLÜM 8/8 • GÖREV SİSTEMİ",
					"title": "Sol Üst Görevler Çubuğunu Açın",
					"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] temel eğitimi tamamlamak üzeresiniz! Bundan sonra sol üstteki [b][color=#FFD86B]GÖREVLER[/color][/b] barına dokunarak aktif görevlerinizi açabilirsiniz.",
					"objective": "Sol üstteki 'GÖREVLER' butonuna dokunun.",
					"next_text": "",
					"hint": "Görevleri Aç"
				}
			return {
				"chapter": "BÖLÜM 8/8 • GÖREV SİSTEMİ",
				"title": "Görevleri Takip Edin",
				"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] harika! Bundan böyle bu [b][color=#78F096]Görevler[/color][/b] çubuğunu takip ederek yeni binalar açacak, asker üretecek, haydut köylerini yağmalayacak ve büyük hammadde ödülleri kazanacaksınız!",
				"objective": "Rehberi tamamlamak için 'Eğitimi Tamamla' butonuna dokunun.",
				"next_text": "Eğitimi Tamamla ➔",
				"hint": "Tamamla"
			}

	return {
		"chapter": "TAHT VE KILIÇ",
		"title": "Rehber",
		"dialogue": "[b][color=#FFD86B]Lordum,[/color][/b] sıradaki göreve geçebilirsiniz.",
		"objective": "Devam edin.",
		"next_text": "Devam Et ➔",
		"hint": "Dokunun"
	}


# =============================================================================
#  CANLI HEDEF BULMA & ANIMASYON DÖNGÜSÜ
# =============================================================================

func _resolve_target_control(scene_node: Node, scene_name: String, gs: Node) -> Control:
	if _current_step == Step.GRADUATION_MODAL:
		return null

	var v: Dictionary = gs.get_active_village() if gs != null else {}
	var bld: Dictionary = v.get("buildings", {})
	var bp = scene_node.get("building_panel") if scene_node != null else null
	var bp_vis: bool = (bp != null and bp.visible)
	var bp_key: String = str(bp.get("_current_key")) if bp_vis else ""
	var bp_tab: int = int(bp.get("_current_tab")) if bp_vis else -1

	if _current_step == Step.UPGRADE_WOOD_CAMP and _is_market_scroll_lesson_active(gs):
		var scroll_cnt := _get_scroll_count("build_10m")
		var mkt := _get_market_modal(scene_node)
		var spd := _get_speedup_modal(scene_node)
		if scroll_cnt == 0:
			if mkt != null:
				if not _is_market_build_tab_active(mkt):
					var tab_btn := mkt.find_child("TabMarket_build", true, false) as Control
					if tab_btn != null:
						return tab_btn
				var buy_btn := mkt.find_child("BuyScrollBtn_build_10m", true, false) as Control
				if buy_btn != null:
					return buy_btn
				var mkt_close := mkt.find_child("MarketCloseBtn", true, false) as Control
				if mkt_close != null:
					return mkt_close
			elif spd != null:
				var open_mkt_btn := spd.find_child("SpeedupOpenMarketBtn", true, false) as Control
				if open_mkt_btn != null and open_mkt_btn.is_visible_in_tree():
					return open_mkt_btn
				var spd_close0 := spd.find_child("SpeedupCloseBtn", true, false) as Control
				if spd_close0 != null:
					return spd_close0
			else:
				var btn_mkt := _find_market_btn(scene_node)
				if btn_mkt != null and btn_mkt.is_visible_in_tree():
					return btn_mkt
		else:
			if mkt != null:
				var mkt_close := mkt.find_child("MarketCloseBtn", true, false) as Control
				if mkt_close != null:
					return mkt_close
			if spd != null:
				var use_btn := spd.find_child("UseScrollBtn_build_10m", true, false) as Control
				if use_btn != null and use_btn.is_visible_in_tree():
					return use_btn
				var spd_close := spd.find_child("SpeedupCloseBtn", true, false) as Control
				if spd_close != null:
					return spd_close
			else:
				var spd_btn := _find_speedup_btn(scene_node, bp)
				if spd_btn != null and spd_btn.is_visible_in_tree():
					return spd_btn
				if scene_node != null and scene_node.has_method("_update_queue_ui"):
					scene_node.call("_update_queue_ui")
					spd_btn = _find_speedup_btn(scene_node, bp)
					if spd_btn != null and spd_btn.is_visible_in_tree():
						return spd_btn
				var btn_mkt_fallback := _find_market_btn(scene_node)
				if btn_mkt_fallback != null and btn_mkt_fallback.is_visible_in_tree():
					return btn_mkt_fallback
		return _find_market_btn(scene_node)

	# Aktif kuyruk varsa ve Royal Decree hızlandırma butonu görünürse doğrudan onu işaret et
	if _btn_speedup != null and _btn_speedup.visible and not (_current_step == Step.UPGRADE_WOOD_CAMP and _is_market_scroll_lesson_active(gs)) and _current_step in [
		Step.UPGRADE_WOOD_CAMP,
		Step.COMPLETE_BARRACKS_PREREQS,
		Step.BUILD_BARRACKS_LV1,
		Step.RESEARCH_SPEAR,
		Step.TRAIN_10_SPEAR,
	]:
		return _btn_speedup

	match _current_step:
		Step.WELCOME_INTRO:
			return _btn_next

		Step.RESOURCE_BAR_TOUR:
			if scene_node != null and scene_node.has_node("ResourceBar"):
				return scene_node.get_node("ResourceBar") as Control
			return _btn_next

		Step.SELECT_MAIN_CASTLE:
			if bp_vis and bp_key != "main":
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _building_view_ctrl(scene_node, "main")

		Step.INSPECT_MAIN_PANEL:
			if bp_vis and bp.has_node("VBox/Header/CloseButton"):
				return bp.get_node("VBox/Header/CloseButton") as Control
			return _btn_next

		Step.SELECT_WOOD_CAMP:
			if bp_vis and bp_key != "wood":
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _building_view_ctrl(scene_node, "wood")

		Step.UPGRADE_WOOD_CAMP:
			if bp_vis and bp_key == "wood":
				return bp.get_node_or_null("VBox/UpgradeButton") as Control
			if bp_vis:
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _building_view_ctrl(scene_node, "wood")

		Step.CHECK_BARRACKS_REQS:
			if bp_vis and bp_key != "barracks":
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _building_view_ctrl(scene_node, "barracks")

		Step.COMPLETE_BARRACKS_PREREQS:
			var sto_lvl := int(bld.get("storage", 0))
			var frm_lvl := int(bld.get("farm", 0))
			if sto_lvl >= 3 and frm_lvl >= 3:
				return _btn_next
			var need_key := "storage" if sto_lvl < 3 else "farm"
			if bp_vis and bp_key == "barracks":
				var gbtn := bp.find_child("GotoBtn_" + need_key, true, false) as Control
				if gbtn != null and gbtn.is_visible_in_tree():
					return gbtn
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			if bp_vis and bp_key == need_key:
				return bp.get_node_or_null("VBox/UpgradeButton") as Control
			if bp_vis:
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _building_view_ctrl(scene_node, need_key)

		Step.OPEN_WORLD_MAP:
			if bp_vis:
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _bottom_nav_btn(scene_node, "BtnMap")

		Step.WORLD_MAP_TOUR:
			if scene_name == "WorldMap.tscn" and scene_node != null and scene_node.has_node("Legend"):
				return scene_node.get_node("Legend") as Control
			return _btn_next

		Step.RETURN_FROM_MAP:
			return _bottom_nav_btn(scene_node, "BtnVillage")

		Step.OPEN_ALLIANCE:
			if bp_vis:
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			if scene_node != null:
				if scene_node.has_method("_sync_top_bar_layout"):
					scene_node.call("_sync_top_bar_layout")
				var btn_ally := (scene_node.get_node("BtnAlliance") if scene_node.has_node("BtnAlliance") else scene_node.find_child("BtnAlliance", true, false)) as Control
				if btn_ally != null:
					return btn_ally

		Step.ALLIANCE_TOUR:
			if scene_name == "Alliance.tscn" and scene_node != null and scene_node.has_node("MainContainer/Header"):
				return scene_node.get_node("MainContainer/Header") as Control
			return _btn_next

		Step.RETURN_FROM_ALLIANCE:
			return _bottom_nav_btn(scene_node, "BtnVillage")

		Step.BUILD_BARRACKS_LV1:
			if int(bld.get("storage", 0)) < 3 or int(bld.get("farm", 0)) < 3:
				var fallback_key := "storage" if int(bld.get("storage", 0)) < 3 else "farm"
				if bp_vis and bp_key != fallback_key:
					return bp.get_node_or_null("VBox/Header/CloseButton") as Control
				if bp_vis and bp_key == fallback_key:
					return bp.get_node_or_null("VBox/UpgradeButton") as Control
				return _building_view_ctrl(scene_node, fallback_key)
			if bp_vis and bp_key == "barracks":
				return bp.get_node_or_null("VBox/UpgradeButton") as Control
			if bp_vis:
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			return _building_view_ctrl(scene_node, "barracks")

		Step.RESEARCH_SPEAR:
			if not bp_vis:
				_scrolled_target_tag = ""
				return _building_view_ctrl(scene_node, "barracks")
			if bp_key != "barracks":
				_scrolled_target_tag = ""
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			if bp_tab != 1:
				_scrolled_target_tag = ""
				return bp.get_node_or_null("VBox/TabBar/TabResearchBtn") as Control
			var res_scroll_tag := "%d:%s:%d" % [_current_step, bp_key, bp_tab]
			if _scrolled_target_tag != res_scroll_tag:
				_scrolled_target_tag = res_scroll_tag
				if bp.has_method("scroll_to_unit_card"):
					bp.scroll_to_unit_card("spear")
			return bp.find_child("ResearchBtn_spear", true, false) as Control

		Step.TRAIN_10_SPEAR:
			if not bp_vis:
				_scrolled_target_tag = ""
				return _building_view_ctrl(scene_node, "barracks")
			if bp_key != "barracks":
				_scrolled_target_tag = ""
				return bp.get_node_or_null("VBox/Header/CloseButton") as Control
			if bp_tab != 2:
				_scrolled_target_tag = ""
				return bp.get_node_or_null("VBox/TabBar/TabTrainBtn") as Control
			var train_scroll_tag := "%d:%s:%d" % [_current_step, bp_key, bp_tab]
			if _scrolled_target_tag != train_scroll_tag:
				_scrolled_target_tag = train_scroll_tag
				if bp.has_method("scroll_to_unit_card"):
					bp.scroll_to_unit_card("spear")
			var have := int(v.get("units", {}).get("spear", 0))
			var needed := maxi(1, 10 - have)
			var sp := bp.find_child("Spin_spear", true, false) as SpinBox
			var cur_val := int(sp.value) if sp != null else 0
			if cur_val < needed:
				if needed <= 4:
					return bp.find_child("BtnPlus1_spear", true, false) as Control
				elif needed <= 9:
					return bp.find_child("BtnPlus5_spear", true, false) as Control
				return bp.find_child("BtnPlus10_spear", true, false) as Control
			return bp.find_child("TrainBtn_spear", true, false) as Control

		Step.LORD_EQUIP_TOUR:
			var lm_cur := _get_lord_modal(scene_node)
			if lm_cur == null:
				return scene_node.find_child("BtnLord", true, false) as Control if scene_node != null else _btn_next
			if _is_lord_gift_open(lm_cur):
				var b_gift := lm_cur.find_child("BtnGiftConfirm", true, false) as Control
				if b_gift != null and b_gift.is_visible_in_tree():
					return b_gift
			if _is_lord_detail_open(lm_cur):
				var b_eq := lm_cur.find_child("BtnDetailEquip", true, false) as Control
				if b_eq != null and b_eq.is_visible_in_tree():
					return b_eq
			var lm_t1 := _lord_mgr()
			var ld_t1: Dictionary = lm_t1.call("get_lord_state") if lm_t1 != null else {}
			var nxt_item := _next_unequipped_starter_info(ld_t1)
			var nxt_id := str(nxt_item.get("id", ""))
			if not nxt_id.is_empty():
				var inv_btn := lm_cur.find_child("LordInvItem_%s" % nxt_id, true, false) as Control
				if inv_btn != null and inv_btn.is_visible_in_tree():
					_scroll_modal_to(lm_cur, inv_btn, "eq:%s" % nxt_id)
					return inv_btn
			return null

		Step.LORD_UPGRADE_SWORD:
			var lm_t2 := _lord_mgr()
			var ld_t2: Dictionary = lm_t2.call("get_lord_state") if lm_t2 != null else {}
			var sw_t2 := _get_sword_item(ld_t2)
			var sw_id2 := str(sw_t2.get("id", ""))
			var sw_plus2 := int(sw_t2.get("plus", 0)) if not sw_t2.is_empty() else 0
			var sw_eq2 := _is_starter_equipped(ld_t2, "sword")
			var lm_cur2 := _get_lord_modal(scene_node)
			var upg_cur := _get_lord_upgrade_modal(scene_node)

			if sw_plus2 >= 1:
				if upg_cur != null:
					return upg_cur.find_child("BtnCloseUpgrade", true, false) as Control
				if lm_cur2 == null:
					return scene_node.find_child("BtnLord", true, false) as Control if scene_node != null else _btn_next
				if _is_lord_detail_open(lm_cur2):
					var b_eq2 := lm_cur2.find_child("BtnDetailEquip", true, false) as Control
					if b_eq2 != null and b_eq2.is_visible_in_tree():
						return b_eq2
				if not sw_id2.is_empty():
					var sw_btn2 := lm_cur2.find_child("LordInvItem_%s" % sw_id2, true, false) as Control
					if sw_btn2 != null and sw_btn2.is_visible_in_tree():
						_scroll_modal_to(lm_cur2, sw_btn2, "reeq:%s" % sw_id2)
						return sw_btn2
				return null

			if sw_eq2:
				if lm_cur2 == null:
					return scene_node.find_child("BtnLord", true, false) as Control if scene_node != null else _btn_next
				if _is_lord_picker_open(lm_cur2):
					var b_un := lm_cur2.find_child("BtnSlotUnequip", true, false) as Control
					if b_un != null and b_un.is_visible_in_tree():
						return b_un
				var sw_slot := lm_cur2.find_child("Slot_sword", true, false) as Control
				if sw_slot != null and sw_slot.is_visible_in_tree():
					_scroll_modal_to(lm_cur2, sw_slot, "slot_sword")
					return sw_slot
				return null

			if upg_cur == null:
				if lm_cur2 == null:
					return scene_node.find_child("BtnLord", true, false) as Control if scene_node != null else _btn_next
				return lm_cur2.find_child("BtnOpenLordUpgrade", true, false) as Control

			if _is_upg_confirm_open(upg_cur):
				var b_yes := upg_cur.find_child("BtnConfirmDialogYes", true, false) as Control
				if b_yes != null and b_yes.is_visible_in_tree():
					return b_yes

			var sel_id2 := str(upg_cur.get("_selected_item_id"))
			var p_slot2 := int(upg_cur.get("_placed_scroll_slot"))
			var sc_t2 := int(lm_t2.call("get_scroll_count")) if lm_t2 != null else 0
			var pv_act2 := bool(upg_cur.get("_preview_active"))

			if sel_id2 != sw_id2 and not sw_id2.is_empty():
				var card_sw := upg_cur.find_child("InvItemCard_%s" % sw_id2, true, false) as Control
				if card_sw != null and card_sw.is_visible_in_tree():
					_scroll_modal_to(upg_cur, card_sw, "upg_sw:%s" % sw_id2)
					return card_sw
				return null
			if sc_t2 <= 0 and p_slot2 < 0:
				var btn_dia := upg_cur.find_child("BtnBuyScrollDiamonds", true, false) as Control
				if btn_dia != null and btn_dia.is_visible_in_tree():
					_scroll_modal_to(upg_cur, btn_dia, "upg_buy_dia")
					return btn_dia
				return null
			if p_slot2 < 0:
				var sc_card := upg_cur.find_child("InvUpgradeScrollCard", true, false) as Control
				if sc_card != null and sc_card.is_visible_in_tree():
					_scroll_modal_to(upg_cur, sc_card, "upg_inv_sc")
					return sc_card
				return null
			if not _tut_preview_seen and not pv_act2:
				var btn_pv := upg_cur.find_child("BtnPreviewUpgrade", true, false) as Control
				if btn_pv != null and btn_pv.is_visible_in_tree():
					_scroll_modal_to(upg_cur, btn_pv, "upg_pv")
					return btn_pv
				return null
			if pv_act2:
				var btn_cancel := upg_cur.find_child("BtnCancelPreview", true, false) as Control
				if btn_cancel != null and btn_cancel.is_visible_in_tree():
					_scroll_modal_to(upg_cur, btn_cancel, "upg_cancel_pv")
					return btn_cancel
				return null
			var btn_do := upg_cur.find_child("BtnDoUpgrade", true, false) as Control
			if btn_do != null and btn_do.is_visible_in_tree():
				_scroll_modal_to(upg_cur, btn_do, "upg_do")
				return btn_do
			return null

		Step.LORD_CLOSE_AND_OPEN_MAP:
			var lm_cls := _get_lord_modal(scene_node)
			if lm_cls != null:
				return lm_cls.find_child("BtnCloseLordModal", true, false) as Control
			return _bottom_nav_btn(scene_node, "BtnMap")

		Step.LORD_BANDIT_MAP_TOUR:
			return _btn_next

		Step.RETURN_FROM_BANDIT_MAP:
			return _bottom_nav_btn(scene_node, "BtnVillage")

		Step.LORD_HUNT_OPEN:
			return scene_node.find_child("BtnLordHunt", true, false) as Control if scene_node != null else null

		Step.LORD_HUNT_CAMPAIGN_TOUR:
			var hm_c := _get_hunt_modal(scene_node)
			if hm_c == null:
				return scene_node.find_child("BtnLordHunt", true, false) as Control if scene_node != null else null
			return hm_c.find_child("CampaignMapPanel", true, false) as Control

		Step.LORD_HUNT_ENERGY_TOUR:
			var hm_e := _get_hunt_modal(scene_node)
			if hm_e == null:
				return scene_node.find_child("BtnLordHunt", true, false) as Control if scene_node != null else null
			var eb_t := hm_e.find_child("HeaderEnergyBox", true, false) as Control
			return eb_t if eb_t != null else hm_e.find_child("HeaderDiamondsBar", true, false) as Control

		Step.LORD_HUNT_PLAY_FIRST_RUN:
			var hm_p := _get_hunt_modal(scene_node)
			if hm_p == null:
				return scene_node.find_child("BtnLordHunt", true, false) as Control if scene_node != null else null
			if _is_hunt_in_combat_or_popup(hm_p):
				return null
			return hm_p.find_child("BtnEnterHunt", true, false) as Control

		Step.LORD_HUNT_FORGE_ACCESSORY:
			var hm_f := _get_hunt_modal(scene_node)
			var lm_rt := _lord_mgr()
			var ld_rt: Dictionary = lm_rt.call("ensure_lord_state") if lm_rt != null else {}
			var fc_rt := bool(ld_rt.get("hunt_first_craft_done", false))
			if hm_f == null:
				return scene_node.find_child("BtnLordHunt", true, false) as Control if (scene_node != null and not fc_rt) else null
			if not fc_rt:
				if _is_hunt_forge_open(hm_f):
					return hm_f.find_child("BtnForgeCraft", true, false) as Control
				return hm_f.find_child("BtnOpenForge", true, false) as Control
			if _is_hunt_forge_open(hm_f):
				return hm_f.find_child("BtnCloseForge", true, false) as Control
			return hm_f.find_child("BtnCloseLobby", true, false) as Control

		Step.QUEST_BAR_TOUR:
			var qm_t := _qm()
			if qm_t != null:
				var q_exp_t := qm_t.has_method("is_expanded") and bool(qm_t.call("is_expanded"))
				if not q_exp_t and qm_t.has_method("get_header_button"):
					var qh = qm_t.call("get_header_button")
					if qh != null and is_instance_valid(qh) and qh is Control:
						return qh as Control
				if q_exp_t and qm_t.has_method("get_tracker_panel"):
					var qp = qm_t.call("get_tracker_panel")
					if qp != null and is_instance_valid(qp) and qp is Control:
						return qp as Control
			return _btn_next

	return _btn_next


func _lord_mgr() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("LordManager") if loop is SceneTree else null


func _scroll_modal_to(modal: Node, ctrl: Control, tag: String) -> void:
	if modal == null or ctrl == null:
		return
	var full_tag := "%d:%s" % [_current_step, tag]
	if _scrolled_target_tag == full_tag:
		return
	_scrolled_target_tag = full_tag
	if modal.has_method("scroll_to_control"):
		modal.call("scroll_to_control", ctrl)


func _qm() -> Node:
	var loop := Engine.get_main_loop()
	return (loop as SceneTree).root.get_node_or_null("QuestManager") if loop is SceneTree else null


func _is_lord_gift_open(lmod: Node) -> bool:
	if lmod == null or not is_instance_valid(lmod):
		return false
	if lmod.has_method("is_starter_gift_open"):
		return bool(lmod.call("is_starter_gift_open"))
	var gf = lmod.get("_gift_fx_root")
	return gf != null and is_instance_valid(gf) and gf is Control and (gf as Control).visible


func _is_lord_detail_open(lmod: Node) -> bool:
	if lmod == null or not is_instance_valid(lmod):
		return false
	var det = lmod.get("_item_detail_overlay")
	return det != null and is_instance_valid(det) and det is Control and (det as Control).visible


func _is_lord_picker_open(lmod: Node) -> bool:
	if lmod == null or not is_instance_valid(lmod):
		return false
	var pk = lmod.get("_slot_picker_overlay")
	return pk != null and is_instance_valid(pk) and pk is Control and (pk as Control).visible


func _is_upg_confirm_open(umod: Node) -> bool:
	if umod == null or not is_instance_valid(umod):
		return false
	var cf = umod.get("_confirm_layer")
	return cf != null and is_instance_valid(cf) and cf is Control and (cf as Control).visible


func _get_sword_item(ld: Dictionary) -> Dictionary:
	var inv := ld.get("inventory", []) as Array
	var tut_sw_id := str(ld.get("tutorial_sword_id", ""))
	if not tut_sw_id.is_empty():
		for it in inv:
			if typeof(it) == TYPE_DICTIONARY and str((it as Dictionary).get("id", "")) == tut_sw_id:
				return it as Dictionary
	var eq_map: Dictionary = ld.get("equipped", {}) if typeof(ld.get("equipped")) == TYPE_DICTIONARY else {}
	var eq_sw_id := str(eq_map.get("sword", ""))
	if not eq_sw_id.is_empty():
		for it in inv:
			if typeof(it) == TYPE_DICTIONARY and str((it as Dictionary).get("id", "")) == eq_sw_id:
				return it as Dictionary
	for it in inv:
		if typeof(it) == TYPE_DICTIONARY:
			var d := it as Dictionary
			if str(d.get("slot_type", "")) == "sword" and str(d.get("source", "")) == "Eğitim Başlangıcı":
				return d
	for it in inv:
		if typeof(it) == TYPE_DICTIONARY and str((it as Dictionary).get("slot_type", "")) == "sword":
			return it as Dictionary
	return {}


func _is_starter_equipped(ld: Dictionary, slot_type: String) -> bool:
	var eq_map: Dictionary = ld.get("equipped", {}) if typeof(ld.get("equipped")) == TYPE_DICTIONARY else {}
	if slot_type == "earring":
		return not str(eq_map.get("earring_1", "")).is_empty() or not str(eq_map.get("earring_2", "")).is_empty()
	return not str(eq_map.get(slot_type, "")).is_empty()


func _next_unequipped_starter_info(ld: Dictionary) -> Dictionary:
	var eq_map: Dictionary = ld.get("equipped", {}) if typeof(ld.get("equipped")) == TYPE_DICTIONARY else {}
	var eq_ids: Dictionary = {}
	for k in eq_map.keys():
		var v := str(eq_map[k])
		if not v.is_empty():
			eq_ids[v] = true
	for slot_t in ["sword", "boots", "earring"]:
		if _is_starter_equipped(ld, slot_t):
			continue
		for it in (ld.get("inventory", []) as Array):
			if typeof(it) == TYPE_DICTIONARY:
				var d := it as Dictionary
				var iid := str(d.get("id", ""))
				if str(d.get("slot_type", "")) == slot_t and not eq_ids.has(iid):
					return {"slot_type": slot_t, "id": iid}
	return {}


func _get_lord_modal(scene_node: Node) -> CanvasLayer:
	if scene_node == null:
		return null
	var m := scene_node.find_child("LordModal", true, false)
	if m is CanvasLayer and (m as CanvasLayer).visible:
		return m as CanvasLayer
	return null


func _get_hunt_modal(scene_node: Node = null) -> CanvasLayer:
	if scene_node != null:
		var m := scene_node.find_child("LordHuntModal", true, false)
		if m is CanvasLayer and is_instance_valid(m) and not m.is_queued_for_deletion() and (m as CanvasLayer).visible:
			return m as CanvasLayer
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var m2 := (loop as SceneTree).root.find_child("LordHuntModal", true, false)
		if m2 is CanvasLayer and is_instance_valid(m2) and not m2.is_queued_for_deletion() and (m2 as CanvasLayer).visible:
			return m2 as CanvasLayer
	return null


func _is_hunt_in_combat_or_popup(hmod: CanvasLayer) -> bool:
	if hmod == null or not is_instance_valid(hmod):
		return false
	if bool(hmod.get("_in_arena")):
		return true
	for ov_key in ["_pause_overlay", "_confirm_exit_overlay", "_room_clear_overlay", "_skill_overlay", "_revive_overlay", "_result_overlay"]:
		var ov = hmod.get(ov_key)
		if ov != null and is_instance_valid(ov) and ov is Control and (ov as Control).visible:
			return true
	return false


func _is_hunt_forge_open(hmod: CanvasLayer) -> bool:
	if hmod == null or not is_instance_valid(hmod):
		return false
	var cov = hmod.get("_craft_overlay")
	return cov != null and is_instance_valid(cov) and cov is Control and (cov as Control).visible


func _get_lord_upgrade_modal(scene_node: Node) -> CanvasLayer:
	if scene_node == null:
		return null
	var m := scene_node.find_child("LordUpgradeModal", true, false)
	if m is CanvasLayer and (m as CanvasLayer).visible:
		return m as CanvasLayer
	var lm := _get_lord_modal(scene_node)
	if lm != null:
		var um = lm.get("_upgrade_modal")
		if um is CanvasLayer and (um as CanvasLayer).visible:
			return um as CanvasLayer
	return null


func _building_view_ctrl(scene_node: Node, b_key: String) -> Control:
	if scene_node == null:
		return null
	if scene_node.has_method("get_building_view"):
		var bv = scene_node.get_building_view(b_key)
		if bv is Control:
			return bv as Control
	return scene_node.find_child("BuildingView_" + b_key, true, false) as Control


func _bottom_nav_btn(scene_node: Node, btn_name: String) -> Control:
	if scene_node == null:
		return null
	var bnav := scene_node.get_node_or_null("BottomNav")
	if bnav == null:
		return null
	return bnav.find_child(btn_name, true, false) as Control


func _update_visual_animations(delta: float, scene_node: Node, scene_name: String, gs: Node) -> void:
	var vp_rect := get_viewport().get_visible_rect()
	var vp_size := vp_rect.size
	if vp_size.x <= 10.0 or vp_size.y <= 10.0:
		vp_size = Vector2(1080.0, 1920.0)
	vp_size = Vector2(ceilf(vp_size.x), ceilf(vp_size.y))

	if _current_step == Step.GRADUATION_MODAL:
		layer = 110
		_dim_top.hide()
		_dim_bottom.hide()
		_dim_left.hide()
		_dim_right.hide()
		_target_fx.has_target = false
		_target_fx.queue_redraw()
		_hand_sprite.hide()
		_hand_hint_pill.hide()
		var min_sz := _victory_modal.get_combined_minimum_size()
		var m_size := Vector2(920.0, clampf(min_sz.y, 580.0, 960.0))
		_victory_modal.size = m_size
		_victory_modal.position = Vector2(roundf((vp_size.x - m_size.x) * 0.5), roundf((vp_size.y - m_size.y) * 0.5))
		return

	var mkt_modal := _get_market_modal(scene_node)
	var spd_modal := _get_speedup_modal(scene_node)
	var lord_modal := _get_lord_modal(scene_node)
	var upg_modal := _get_lord_upgrade_modal(scene_node)
	var hunt_modal := _get_hunt_modal(scene_node)
	if _current_step == Step.LORD_HUNT_PLAY_FIRST_RUN and hunt_modal != null and _is_hunt_in_combat_or_popup(hunt_modal):
		_vizier_card.hide()
		_dim_top.hide()
		_dim_bottom.hide()
		_dim_left.hide()
		_dim_right.hide()
		_target_fx.has_target = false
		_target_fx.queue_redraw()
		_hand_sprite.hide()
		_hand_hint_pill.hide()
		return
	elif not _vizier_card.visible:
		_vizier_card.show()
	var modal_open := (mkt_modal != null or spd_modal != null or lord_modal != null or upg_modal != null or hunt_modal != null)
	layer = 170 if modal_open else 110

	var target_ctrl := _resolve_target_control(scene_node, scene_name, gs)
	var target_ctrl_id := target_ctrl.get_instance_id() if target_ctrl != null else 0
	if _last_valid_target_step != _current_step or _last_valid_target_ctrl_id != target_ctrl_id:
		_last_valid_target_step = _current_step
		_last_valid_target_ctrl_id = target_ctrl_id
		_last_valid_target_rect = Rect2()

	var has_target := (target_ctrl != null and target_ctrl.is_inside_tree() and target_ctrl.visible)
	var t_rect := Rect2()
	if has_target:
		t_rect = _snap_rect(target_ctrl.get_global_rect())
		var is_unlaid_goto := (target_ctrl.name.begins_with("GotoBtn_") and t_rect.position.x < vp_size.x * 0.45)
		if is_unlaid_goto or t_rect.size.x < 12.0 or t_rect.size.y < 12.0 or (t_rect.position.length_squared() < 2.0 and target_ctrl != _dim_top):
			if _last_valid_target_rect.size.x >= 12.0 and _last_valid_target_rect.size.y >= 12.0:
				t_rect = _snap_rect(_last_valid_target_rect)
			else:
				has_target = false
		else:
			_last_valid_target_rect = t_rect

	# Baş Vezir kartını hedefi, ResourceBar'ı veya açık pencereyi kapatmayacak şekilde konumlandır
	var bp = scene_node.get("building_panel") if scene_node != null else null
	var bp_vis: bool = (bp != null and bp.visible)
	var card_w := roundf(clampf(vp_size.x - 36.0, 560.0, 1044.0))
	_vizier_card.custom_minimum_size = Vector2(card_w, 0.0)
	var min_card_h := _vizier_card.get_combined_minimum_size().y
	var card_h := roundf(clampf(min_card_h, 250.0, 465.0))
	_vizier_card.size = Vector2(card_w, card_h)

	var dock_bottom := false
	if _current_step == Step.LORD_HUNT_CAMPAIGN_TOUR or _current_step == Step.LORD_HUNT_PLAY_FIRST_RUN:
		dock_bottom = (hunt_modal == null)
	elif _current_step == Step.LORD_HUNT_ENERGY_TOUR:
		dock_bottom = (hunt_modal != null)
	elif _current_step == Step.LORD_HUNT_FORGE_ACCESSORY and hunt_modal != null:
		dock_bottom = (target_ctrl != null and (target_ctrl.name == "BtnCloseForge" or target_ctrl.name == "BtnCloseLobby"))
	elif modal_open:
		if has_target and target_ctrl != _btn_next and target_ctrl != _btn_speedup:
			dock_bottom = (t_rect.get_center().y < vp_size.y * 0.56)
		else:
			dock_bottom = true
	elif bp_vis:
		dock_bottom = false
	elif _current_step in [Step.WELCOME_INTRO, Step.WORLD_MAP_TOUR, Step.ALLIANCE_TOUR, Step.RESOURCE_BAR_TOUR, Step.SELECT_MAIN_CASTLE, Step.OPEN_ALLIANCE, Step.LORD_BANDIT_MAP_TOUR]:
		dock_bottom = true
	elif _current_step == Step.QUEST_BAR_TOUR:
		dock_bottom = true
	elif has_target and target_ctrl != _btn_next and target_ctrl != _btn_speedup:
		dock_bottom = (t_rect.get_center().y < vp_size.y * 0.44)

	var safe_bottom := 0.0
	var gc_node = Engine.get_main_loop().root.get_node_or_null("GameConfig") if Engine.get_main_loop() is SceneTree else null
	if gc_node != null and gc_node.has_method("get_ios_safe_bottom"):
		safe_bottom = float(gc_node.get_ios_safe_bottom())

	var bar_h := _get_top_bar_height(scene_node)
	var top_bar_bottom := ceilf(bar_h)
	var top_card_y := roundf(bar_h + 10.0)
	var bottom_card_y := roundf(vp_size.y - safe_bottom - card_h - 18.0) if modal_open else roundf(clampf(vp_size.y - 266.0 - safe_bottom - card_h, 520.0, vp_size.y - safe_bottom - card_h - 20.0))
	var target_card_y := top_card_y if not dock_bottom else bottom_card_y
	var target_card_x := roundf((vp_size.x - card_w) * 0.5)
	var target_card_pos := Vector2(target_card_x, target_card_y)
	var card_dist := _vizier_card.position.distance_to(target_card_pos)
	if card_dist <= 2.0 or card_dist > 260.0 or DisplayServer.get_name() == "headless":
		_vizier_card.position = target_card_pos
	else:
		_vizier_card.position = _vizier_card.position.lerp(target_card_pos, clampf(delta * 14.0, 0.0, 1.0))

	# Tour adımlarında (Karşılama / Harita / İttifak / ResourceBar / Haydut Köyü / Görev Barı): spotlight büyük alanı aydınlatırken parmağı 'Devam Et' butonuna tut
	var passive_welcome := (_current_step == Step.WELCOME_INTRO)
	var spotlight_rect := t_rect
	var finger_ctrl := target_ctrl
	if _current_step == Step.LORD_BANDIT_MAP_TOUR and scene_name == "WorldMap.tscn" and scene_node != null and scene_node.has_method("get_tutorial_bandit_screen_rect"):
		var b_rect: Rect2 = scene_node.call("get_tutorial_bandit_screen_rect")
		if b_rect.size.x > 10.0 and b_rect.size.y > 10.0:
			has_target = true
			spotlight_rect = _snap_rect(b_rect)
	if _current_step in [Step.WELCOME_INTRO, Step.RESOURCE_BAR_TOUR, Step.WORLD_MAP_TOUR, Step.ALLIANCE_TOUR, Step.LORD_BANDIT_MAP_TOUR, Step.LORD_HUNT_CAMPAIGN_TOUR, Step.LORD_HUNT_ENERGY_TOUR] and _btn_next != null and _btn_next.visible:
		finger_ctrl = _btn_next
		t_rect = _snap_rect(_btn_next.get_global_rect())
	elif _current_step == Step.QUEST_BAR_TOUR and _btn_next != null and _btn_next.visible:
		finger_ctrl = _btn_next
		t_rect = _snap_rect(_btn_next.get_global_rect())

	var rbar := scene_node.get_node_or_null("ResourceBar") as Control if scene_node != null else null
	var target_in_rbar := (target_ctrl != null and rbar != null and (target_ctrl == rbar or rbar.is_ancestor_of(target_ctrl)))
	var target_in_modal := (target_ctrl != null) and ((mkt_modal != null and mkt_modal.is_ancestor_of(target_ctrl)) or (spd_modal != null and spd_modal.is_ancestor_of(target_ctrl)) or (lord_modal != null and lord_modal.is_ancestor_of(target_ctrl)) or (upg_modal != null and upg_modal.is_ancestor_of(target_ctrl)) or (hunt_modal != null and hunt_modal.is_ancestor_of(target_ctrl)))
	var target_in_self := (target_ctrl != null and _root_ctrl != null and _root_ctrl.is_ancestor_of(target_ctrl))
	var qm_chk := _qm()
	var target_in_quest := (target_ctrl != null and qm_chk != null and (target_ctrl == qm_chk or qm_chk.is_ancestor_of(target_ctrl)))

	# Vezir portre çerçevesinde hafif canlı altın parıltı
	if _vizier_portrait_box != null:
		var pulse_g := 0.94 + 0.06 * sin(_anim_time * 2.4)
		_vizier_portrait_box.self_modulate = Color(pulse_g, pulse_g, pulse_g, 1.0)

	# Spotlight karartma panelleri: İlk sahnede köy/Kale tamamen pasif karartılmış kalsın
	if passive_welcome:
		_dim_top.show()
		_dim_top.position = Vector2.ZERO
		_dim_top.size = vp_size
		_dim_bottom.hide()
		_dim_left.hide()
		_dim_right.hide()
	elif has_target:
		var hole := _snap_rect(spotlight_rect.grow(10.0)).intersection(Rect2(Vector2.ZERO, vp_size))
		if not target_in_rbar and not target_in_modal and not target_in_self and not target_in_quest and hole.end.y > top_bar_bottom and hole.position.y < top_bar_bottom:
			var clip_dy := top_bar_bottom - hole.position.y
			hole.position.y = top_bar_bottom
			hole.size.y = maxf(0.0, hole.size.y - clip_dy)
		hole = _snap_rect(hole)
		if hole.size.x >= 4.0 and hole.size.y >= 4.0:
			var top_h := floorf(hole.position.y)
			if top_h >= 4.0:
				_dim_top.show()
				_dim_top.position = Vector2.ZERO
				_dim_top.size = Vector2(vp_size.x, top_h)
			else:
				_dim_top.hide()

			var bot_y := ceilf(hole.end.y)
			var bot_h := maxf(0.0, vp_size.y - bot_y)
			if bot_h >= 4.0:
				_dim_bottom.show()
				_dim_bottom.position = Vector2(0.0, bot_y)
				_dim_bottom.size = Vector2(vp_size.x, bot_h)
			else:
				_dim_bottom.hide()

			var mid_y := floorf(hole.position.y)
			var mid_h := maxf(0.0, ceilf(hole.end.y) - mid_y)
			var left_w := floorf(hole.position.x)
			if left_w >= 4.0 and mid_h >= 4.0:
				_dim_left.show()
				_dim_left.position = Vector2(0.0, mid_y)
				_dim_left.size = Vector2(left_w, mid_h)
			else:
				_dim_left.hide()

			var right_x := ceilf(hole.end.x)
			var right_w := maxf(0.0, vp_size.x - right_x)
			if right_w >= 4.0 and mid_h >= 4.0:
				_dim_right.show()
				_dim_right.position = Vector2(right_x, mid_y)
				_dim_right.size = Vector2(right_w, mid_h)
			else:
				_dim_right.hide()
		else:
			_dim_top.hide()
			_dim_bottom.hide()
			_dim_left.hide()
			_dim_right.hide()
	else:
		_dim_top.hide()
		_dim_bottom.hide()
		_dim_left.hide()
		_dim_right.hide()

	# Hedef çizici & Yanıp Sönen Parmak Eldiveni
	var finger_rect := _snap_rect(t_rect) if (finger_ctrl != null and finger_ctrl.is_inside_tree() and finger_ctrl.visible) else Rect2()
	var finger_in_rbar := (finger_ctrl != null and rbar != null and (finger_ctrl == rbar or rbar.is_ancestor_of(finger_ctrl)))
	var finger_in_modal := (finger_ctrl != null) and ((mkt_modal != null and mkt_modal.is_ancestor_of(finger_ctrl)) or (spd_modal != null and spd_modal.is_ancestor_of(finger_ctrl)) or (lord_modal != null and lord_modal.is_ancestor_of(finger_ctrl)) or (upg_modal != null and upg_modal.is_ancestor_of(finger_ctrl)) or (hunt_modal != null and hunt_modal.is_ancestor_of(finger_ctrl)))
	var finger_in_self := (finger_ctrl != null and _root_ctrl != null and _root_ctrl.is_ancestor_of(finger_ctrl))
	if not finger_in_rbar and not finger_in_modal and not finger_in_self and finger_rect.end.y > top_bar_bottom + 12.0 and finger_rect.position.y < top_bar_bottom:
		var old_end_y := finger_rect.end.y
		finger_rect.position.y = top_bar_bottom
		finger_rect.size.y = maxf(12.0, old_end_y - top_bar_bottom)
		finger_rect = _snap_rect(finger_rect)

	if has_target and finger_rect.size.x > 12.0 and finger_rect.size.y > 12.0:
		var rect_changed := (not _current_has_target or _current_target_rect != finger_rect)
		_current_has_target = true
		_current_target_rect = finger_rect
		_target_fx.has_target = true
		_target_fx.target_rect = finger_rect
		_target_fx.anim_time = _anim_time
		_fx_redraw_accum += maxf(delta, 0.0)
		if rect_changed or _fx_redraw_accum >= 0.033:
			_fx_redraw_accum = 0.0
			_target_fx.queue_redraw()

		var blink_wave := 0.5 + 0.5 * sin(_anim_time * 5.2)
		var poke := (0.5 + 0.5 * sin(_anim_time * 4.6)) * 16.0
		var center := finger_rect.get_center()
		var is_card_btn := (finger_ctrl == _btn_next or finger_ctrl == _btn_speedup)
		var aim_pt := Vector2(finger_rect.position.x + finger_rect.size.x * 0.74, center.y + 8.0) if is_card_btn else center

		# Yanıp sönen altın parıltı ve saydamlık salınımı
		var flash := 0.92 + 0.28 * blink_wave
		_hand_sprite.modulate = Color(flash, flash, 0.78 + 0.22 * blink_wave, 0.72 + 0.28 * blink_wave)
		_hand_sprite.show()

		# Sağ kenara çok yakın butonlarda (✕ kapatma vb.) eldiveni yatay çevir ki işaret parmağı tam merkeze değsin.
		var flip_r := aim_pt.x > vp_size.x - 104.0
		_hand_sprite.flip_h = flip_r
		var tip_offset := Vector2(88.0, 11.0) if flip_r else Vector2(10.0, 11.0)
		var poke_dir := Vector2(-0.707, 0.707) if flip_r else Vector2(0.707, 0.707)
		var hand_pos := (aim_pt - tip_offset) + poke_dir * poke
		hand_pos.x = clampf(hand_pos.x, 4.0, vp_size.x - 100.0)
		hand_pos.y = clampf(hand_pos.y, 4.0, vp_size.y - 100.0)
		_hand_sprite.position = hand_pos

		# Yüzen İpucu Baloncuğu (kart içi butonlarda metni kapatmamak için gizle)
		if is_card_btn:
			_hand_hint_pill.hide()
		else:
			_hand_hint_pill.show()
			var pill_size := _hand_hint_pill.size
			if pill_size.x < 40.0:
				pill_size = Vector2(160.0, 42.0)
			var pill_x := roundf(clampf(center.x - pill_size.x * 0.5, 12.0, vp_size.x - pill_size.x - 12.0))
			var min_pill_y := (top_bar_bottom + 6.0) if (not finger_in_rbar and not finger_in_modal and not finger_in_self) else 14.0
			var pill_y := finger_rect.position.y - pill_size.y - 14.0
			if pill_y < min_pill_y:
				pill_y = finger_rect.end.y + 18.0
			pill_y = roundf(clampf(pill_y, 12.0, vp_size.y - pill_size.y - 12.0))
			_hand_hint_pill.position = Vector2(pill_x, pill_y)
			_hand_hint_pill.modulate = Color(1.0, 1.0, 1.0, 0.85 + 0.15 * blink_wave)
	else:
		var was_has_target: bool = _current_has_target or bool(_target_fx.has_target)
		_current_has_target = false
		_target_fx.has_target = false
		if was_has_target:
			_target_fx.queue_redraw()
		_hand_sprite.hide()
		_hand_hint_pill.hide()


# =============================================================================
#  MEZUNİYET / ÖDÜL EKRANI VE BUTON OLAYLARI
# =============================================================================

func _show_graduation_modal(gs: Node) -> void:
	_victory_backdrop.show()
	_victory_modal.show()
	_vizier_card.hide()
	_dim_top.hide()
	_dim_bottom.hide()
	_dim_left.hide()
	_dim_right.hide()
	_hand_sprite.hide()
	_hand_hint_pill.hide()
	_target_fx.has_target = false
	_target_fx.queue_redraw()

	if not _victory_reward_granted and gs != null and not bool(gs.player.get("tutorial_reward_claimed", false)):
		_victory_reward_granted = true
		var v: Dictionary = gs.get_active_village()
		if not v.is_empty():
			var res: Dictionary = v.get("resources", {})
			res["wood"] = int(res.get("wood", 0)) + 1000
			res["stone"] = int(res.get("stone", 0)) + 1000
			res["iron"] = int(res.get("iron", 0)) + 1000
			v["resources"] = res
			gs.player["tutorial_reward_claimed"] = true
			gs._emit_resources_changed(int(v.get("id", -1)))
			_save_game()


func _on_next_pressed() -> void:
	var gs := _gs()
	if gs == null:
		return
	var scene_node := _current_scene_node()
	match _current_step:
		Step.WELCOME_INTRO:
			_advance_to(Step.RESOURCE_BAR_TOUR, gs, scene_node)
		Step.RESOURCE_BAR_TOUR:
			_advance_to(Step.SELECT_MAIN_CASTLE, gs, scene_node)
		Step.INSPECT_MAIN_PANEL:
			if scene_node != null:
				var bp = scene_node.get("building_panel")
				if bp != null and bp.visible:
					bp.hide()
			_advance_to(Step.SELECT_WOOD_CAMP, gs, scene_node)
		Step.WORLD_MAP_TOUR:
			_advance_to(Step.RETURN_FROM_MAP, gs, scene_node)
		Step.ALLIANCE_TOUR:
			_advance_to(Step.RETURN_FROM_ALLIANCE, gs, scene_node)
		Step.LORD_BANDIT_MAP_TOUR:
			_advance_to(Step.RETURN_FROM_BANDIT_MAP, gs, scene_node)
		Step.LORD_HUNT_CAMPAIGN_TOUR:
			_advance_to(Step.LORD_HUNT_ENERGY_TOUR, gs, scene_node)
		Step.LORD_HUNT_ENERGY_TOUR:
			_advance_to(Step.LORD_HUNT_PLAY_FIRST_RUN, gs, scene_node)
		Step.QUEST_BAR_TOUR:
			_advance_to(Step.GRADUATION_MODAL, gs, scene_node)
		_:
			_advance_to(_current_step + 1, gs, scene_node)


func _on_skip_pressed() -> void:
	if DisplayServer.get_name() != "headless" and _skip_confirm_until <= _anim_time:
		_skip_confirm_until = _anim_time + 3.2
		_btn_skip.text = tr("tutorialmanager.emin_misin")
		return
	skip_tutorial()


func _on_speedup_pressed() -> void:
	var gs := _gs()
	if _current_step == Step.UPGRADE_WOOD_CAMP and _get_scroll_count("build_10m") > 0:
		var st := _store()
		if st != null and st.has_method("apply_scroll_to_queue"):
			var res = st.call("apply_scroll_to_queue", "build_10m", "build")
			if typeof(res) == TYPE_DICTIONARY and bool((res as Dictionary).get("ok", false)):
				if gs != null:
					gs.player["tutorial_scroll_taught"] = true
					_save_game()
				if gs != null and not _active_queues(gs, "build").is_empty():
					complete_active_queue_instantly()
				return
	complete_active_queue_instantly()


func _on_graduation_finish_pressed() -> void:
	var gs := _gs()
	if gs != null:
		gs.player["tutorial_completed"] = true
		gs.player["tutorial_skipped"] = false
		gs.player["tutorial_step"] = Step.GRADUATION_MODAL
	_active = false
	_victory_backdrop.hide()
	_victory_modal.hide()
	_set_overlay_visible(false)
	if DisplayServer.get_name() != "headless" and not tutorial_enabled_in_headless:
		set_process(false)
	_save_game()


## Baş Vezir 'Kraliyet Fermanı' yardımcısı: aktif kuyruktaki ilk işi simülasyon saatine çekerek hemen tamamlar.
func complete_active_queue_instantly() -> bool:
	var gs := _gs()
	if gs == null or not gs.has_active_village():
		return false
	var vid: int = gs.active_village_id
	var now: int = int(Time.get_unix_time_from_system())
	if GameLoopScript.instance != null and GameLoopScript.instance.now_unix() > 0:
		now = GameLoopScript.instance.now_unix()
	elif gs.world is Dictionary and (gs.world as Dictionary).has("sim_now_unix"):
		now = int((gs.world as Dictionary)["sim_now_unix"])

	var q_list := _active_queues(gs)
	if q_list.is_empty():
		return false

	var head: Dictionary = q_list[0]
	var head_type := str(head.get("type", ""))
	var finish := int(head.get("finish_unix", now))
	var delta_shift := maxi(0, finish - now)

	if head_type == "build":
		# İnşaat kuyruğu sıralıdır: yalnızca ilk inşaatı tamamla, arkadakileri zaman çizelgesinde öne çek
		for item in gs.queues:
			if typeof(item) == TYPE_DICTIONARY and int((item as Dictionary).get("village_id", -1)) == vid and str((item as Dictionary).get("type", "")) == "build":
				(item as Dictionary)["start_unix"] = maxi(1, int((item as Dictionary).get("start_unix", now)) - delta_shift)
				(item as Dictionary)["finish_unix"] = maxi(1, int((item as Dictionary).get("finish_unix", now)) - delta_shift)
		head["finish_unix"] = now - 1
	else:
		head["finish_unix"] = now - 1

	# Simülasyonu işlet ki canonical olaylar (building_completed / research_completed / unit_trained) yayınlansın
	if GameLoopScript.instance != null and GameLoopScript.instance.has_method("simulate"):
		GameLoopScript.instance.simulate(0.1)
	else:
		var state: Dictionary = gs.to_dict()
		if typeof(state.get("world")) != TYPE_DICTIONARY:
			state["world"] = {}
		(state["world"] as Dictionary)["sim_now_unix"] = now
		var ev1 := EconomySimulatorScript.process_tick(state, now, 0.1)
		var ev2 := ArmySimulatorScript.process_tick(state, now, 0.1)
		gs.from_dict(state)
		_emit_sim_events_fallback(ev1 + ev2)

	# Açık BuildingPanel ve Village görünümünü güncelle
	var scene_node := _current_scene_node()
	if scene_node != null:
		if scene_node.has_method("refresh_all"):
			scene_node.refresh_all()
		var bp = scene_node.get("building_panel")
		if bp != null and bp.visible and bp.has_method("refresh"):
			bp.refresh()

	_save_game()
	_shown_substate = ""
	return true


func _emit_sim_events_fallback(events: Array) -> void:
	var loop := Engine.get_main_loop()
	var bus = (loop as SceneTree).root.get_node_or_null("EventBus") if loop is SceneTree else null
	if bus == null:
		return
	for ev in events:
		if typeof(ev) != TYPE_DICTIONARY:
			continue
		var d := ev as Dictionary
		match str(d.get("type", "")):
			"building_completed":
				if bus.has_signal("building_completed"):
					bus.building_completed.emit(int(d.get("village_id", -1)), str(d.get("key", "")), int(d.get("level", 0)))
			"research_completed":
				if bus.has_signal("research_completed"):
					bus.research_completed.emit(int(d.get("village_id", -1)), str(d.get("key", "")))
			"training_completed":
				if bus.has_signal("unit_trained"):
					bus.unit_trained.emit(int(d.get("village_id", -1)), str(d.get("key", "")), int(d.get("count", 0)))
