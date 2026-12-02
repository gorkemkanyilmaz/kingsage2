extends PanelContainer

const DESKTOP_BAR_HEIGHT := 159.0
const LocMgrScript := preload("res://autoload/LocalizationManager.gd")
const EconomyAPI := preload("res://scripts/sim/economy/EconomyAPI.gd")
const RulesEngine := preload("res://scripts/rules/RulesEngine.gd")
const ICON_WOOD: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_wood.png")
const ICON_STONE: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_stone.png")
const ICON_IRON: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_iron.png")
const ICON_CITIZENS: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_citizens.png")
const ICON_STORAGE: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_storage.png")
const ICON_DIAMOND: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_diamond.png")
const ICON_MARKET: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_market.png")
const ICON_CASTLE_CREST: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_icon_castle_crest.png")
const TEX_ROYAL_BTN_BG: Texture2D = preload("res://assets/sprites/ui/nano_banana/sharp_ui_royal_btn_bg.png")
const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-Bold.ttf")
const FONT_SEMIBOLD: Font = preload("res://assets/fonts/Nunito-SemiBold.ttf")

var top_row: HBoxContainer
var resources_row: HBoxContainer
var vbox_root: VBoxContainer
var left_wing_wrap: MarginContainer
var left_wing: VBoxContainer
var village_info_box: HBoxContainer
var points_row: HBoxContainer
var left_flex_spacer: Control
var island_spacer: Control
var right_wing: HBoxContainer

var crest_icon: TextureRect
var village_name_label: Label
var btn_rename_village: Button
var points_box: Control
var points_label: Label
var wood_box: Control
var wood_title_label: Label
var wood_label: Label
var wood_bar: ProgressBar
var stone_box: Control
var stone_title_label: Label
var stone_label: Label
var stone_bar: ProgressBar
var iron_box: Control
var iron_title_label: Label
var iron_label: Label
var iron_bar: ProgressBar
var storage_box: Control
var storage_title_label: Label
var citizens_box: Control
var citizens_title_label: Label
var citizens_label: Label
var citizens_bar: ProgressBar

var storage_bar: ProgressBar
var storage_label: Label
var realm_label: Label
var btn_prev: Button
var btn_next: Button
var btn_switch_village: Button
var btn_diamonds: Button
var btn_market: Button
var _diamonds_count_lbl: Label = null
var _diamonds_sub_lbl: Label = null
var _diamonds_icon_rect: TextureRect = null
var _diamonds_plus_badge: PanelContainer = null
var _market_title_lbl: Label = null
var _market_sub_lbl: Label = null
var _market_icon_rect: TextureRect = null

var _pb_fill_ok: StyleBoxFlat
var _pb_fill_warn: StyleBoxFlat
var _pb_fill_full: StyleBoxFlat
var _village_info_sb: StyleBoxFlat = null
var _last_bar_height: float = DESKTOP_BAR_HEIGHT
var _switcher_modal: CanvasLayer = null
var _economy_modal: CanvasLayer = null
var _rename_modal: CanvasLayer = null
var _tooltip_layer: CanvasLayer = null
var _tooltip_panel: PanelContainer = null
var _tooltip_title: Label = null
var _tooltip_body: Label = null
var _tooltip_hide_timer: Timer = null
var _last_tooltip_key: String = ""
var _tooltip_opened_by_tap: bool = false
var _last_tooltip_touch_msec: int = 0
var _last_tooltip_touch_key: String = ""
var _wing_styles_done: bool = false
var _res_cards_styled: bool = false
var _applying_layout: bool = false
var _last_header_sig: String = ""
var _last_diamonds_val: int = -1
var _last_layout_sig: String = ""
var _last_gauge_sb_by_id: Dictionary = {}
var _last_res_texts: Dictionary = {}


func _ensure_nodes() -> void:
	if vbox_root == null:
		vbox_root = get_node_or_null("VBox") as VBoxContainer
	if top_row == null:
		top_row = find_child("TopRow", true, false) as HBoxContainer
	if resources_row == null:
		resources_row = find_child("ResourcesRow", true, false) as HBoxContainer
	if left_wing_wrap == null:
		left_wing_wrap = find_child("LeftWingWrap", true, false) as MarginContainer
	if left_wing == null:
		left_wing = find_child("LeftWing", true, false) as VBoxContainer
	if village_info_box == null:
		village_info_box = find_child("VillageInfo", true, false) as HBoxContainer
	if points_row == null:
		points_row = find_child("PointsRow", true, false) as HBoxContainer
	if left_flex_spacer == null:
		left_flex_spacer = find_child("LeftFlexSpacer", true, false) as Control
	if island_spacer == null:
		island_spacer = find_child("IslandSpacer", true, false) as Control
	if right_wing == null:
		right_wing = find_child("RightWing", true, false) as HBoxContainer

	if village_name_label == null:
		village_name_label = find_child("VillageName", true, false) as Label
	if btn_rename_village == null:
		btn_rename_village = find_child("BtnRenameVillage", true, false) as Button
	if points_box == null:
		points_box = find_child("PointsBox", true, false) as Control
	if points_label == null:
		points_label = find_child("Points", true, false) as Label
	if wood_box == null:
		wood_box = find_child("WoodBox", true, false) as Control
	if wood_label == null:
		wood_label = find_child("WoodLabel", true, false) as Label
	if wood_bar == null:
		wood_bar = find_child("WoodBar", true, false) as ProgressBar
	if stone_box == null:
		stone_box = find_child("StoneBox", true, false) as Control
	if stone_label == null:
		stone_label = find_child("StoneLabel", true, false) as Label
	if stone_bar == null:
		stone_bar = find_child("StoneBar", true, false) as ProgressBar
	if iron_box == null:
		iron_box = find_child("IronBox", true, false) as Control
	if iron_label == null:
		iron_label = find_child("IronLabel", true, false) as Label
	if iron_bar == null:
		iron_bar = find_child("IronBar", true, false) as ProgressBar
	if citizens_box == null:
		citizens_box = find_child("CitizensBox", true, false) as Control
	if citizens_label == null:
		citizens_label = find_child("CitizensLabel", true, false) as Label
	if citizens_bar == null:
		citizens_bar = find_child("CitizensBar", true, false) as ProgressBar

	if storage_box == null:
		storage_box = find_child("StorageBox", true, false) as Control
	if storage_bar == null:
		storage_bar = find_child("StorageBar", true, false) as ProgressBar
	if storage_label == null:
		storage_label = find_child("StorageLabel", true, false) as Label
	if crest_icon == null:
		crest_icon = find_child("CrestIcon", true, false) as TextureRect
	if realm_label == null:
		realm_label = find_child("RealmLabel", true, false) as Label
	if btn_prev == null:
		btn_prev = find_child("BtnPrevVillage", true, false) as Button
	if btn_next == null:
		btn_next = find_child("BtnNextVillage", true, false) as Button
	if btn_switch_village == null:
		btn_switch_village = find_child("BtnSwitchVillage", true, false) as Button
	if btn_switch_village == null and points_row != null:
		btn_switch_village = Button.new()
		btn_switch_village.name = "BtnSwitchVillage"
		btn_switch_village.visible = false
		btn_switch_village.custom_minimum_size = Vector2(0, 26)
		btn_switch_village.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn_switch_village.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_switch_village.tooltip_text = tr("resource_bar.switch_tooltip")
		btn_switch_village.text = tr("resource_bar.switch_villages")
		points_row.add_child(btn_switch_village)
	if btn_diamonds == null:
		btn_diamonds = find_child("BtnDiamonds", true, false) as Button
	if btn_market == null:
		btn_market = find_child("BtnMarket", true, false) as Button
	if btn_diamonds == null and right_wing != null:
		btn_diamonds = Button.new()
		btn_diamonds.name = "BtnDiamonds"
		right_wing.add_child(btn_diamonds)
		if btn_market != null:
			right_wing.move_child(btn_diamonds, btn_market.get_index())

	_ensure_right_wing_contents()
	_ensure_royal_wing_frames()
	_ensure_resource_box_titles()

	if _pb_fill_ok == null:
		_pb_fill_ok = StyleBoxFlat.new()
		_pb_fill_ok.bg_color = Color(0.28, 0.78, 0.44, 1.0)
		_pb_fill_ok.set_corner_radius_all(2)
	if _pb_fill_warn == null:
		_pb_fill_warn = StyleBoxFlat.new()
		_pb_fill_warn.bg_color = Color(0.94, 0.72, 0.22, 1.0)
		_pb_fill_warn.set_corner_radius_all(2)
	if _pb_fill_full == null:
		_pb_fill_full = StyleBoxFlat.new()
		_pb_fill_full.bg_color = Color(0.92, 0.30, 0.26, 1.0)
		_pb_fill_full.set_corner_radius_all(2)


func _scene_tree() -> SceneTree:
	if is_inside_tree():
		var t := get_tree()
		if t != null:
			return t
	var loop := Engine.get_main_loop()
	return loop as SceneTree if loop is SceneTree else null


func _autoload(node_name: String) -> Node:
	var tree := _scene_tree()
	if tree != null and tree.root != null:
		var found := tree.root.get_node_or_null(node_name)
		if found != null:
			return found
	var cur: Node = self
	while cur.get_parent() != null:
		cur = cur.get_parent()
	return cur.get_node_or_null(node_name) if cur != self else null


func _ready() -> void:
	_ensure_nodes()
	_apply_responsive_layout()

	var eb := _autoload("EventBus")
	if eb != null:
		if eb.has_signal("resources_changed") and not eb.resources_changed.is_connected(_on_resources_changed):
			eb.resources_changed.connect(_on_resources_changed)
		if eb.has_signal("building_completed") and not eb.building_completed.is_connected(_on_building_completed):
			eb.building_completed.connect(_on_building_completed)
		if eb.has_signal("realm_changed") and not eb.realm_changed.is_connected(_on_realm_changed):
			eb.realm_changed.connect(_on_realm_changed)
		if eb.has_signal("village_switched") and not eb.village_switched.is_connected(_on_village_switched):
			eb.village_switched.connect(_on_village_switched)
		if eb.has_signal("village_conquered") and not eb.village_conquered.is_connected(_on_village_conquered_bar):
			eb.village_conquered.connect(_on_village_conquered_bar)
		if eb.has_signal("state_changed") and not eb.state_changed.is_connected(_on_state_changed_refresh):
			eb.state_changed.connect(_on_state_changed_refresh)

	var sm := _autoload("StoreManager")
	if sm != null and sm.has_signal("diamonds_changed") and not sm.diamonds_changed.is_connected(_on_diamonds_changed):
		sm.diamonds_changed.connect(_on_diamonds_changed)

	if btn_prev != null and not btn_prev.pressed.is_connected(_on_prev_village_pressed):
		btn_prev.pressed.connect(_on_prev_village_pressed)
	if btn_next != null and not btn_next.pressed.is_connected(_on_next_village_pressed):
		btn_next.pressed.connect(_on_next_village_pressed)
	if btn_switch_village != null and not btn_switch_village.pressed.is_connected(_on_switch_village_btn_pressed):
		btn_switch_village.pressed.connect(_on_switch_village_btn_pressed)
	if btn_diamonds != null and not btn_diamonds.pressed.is_connected(_on_diamonds_pressed):
		btn_diamonds.pressed.connect(_on_diamonds_pressed)
	if btn_market != null and not btn_market.pressed.is_connected(_on_market_pressed):
		btn_market.pressed.connect(_on_market_pressed)

	if village_name_label != null:
		village_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
		village_name_label.clip_text = false
		village_name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		if not village_name_label.gui_input.is_connected(_on_village_name_gui_input):
			village_name_label.gui_input.connect(_on_village_name_gui_input)

	var is_mobile_touch := OS.has_feature("ios") or OS.has_feature("android")
	for pair in [["points", points_box], ["wood", wood_box], ["stone", stone_box], ["iron", iron_box], ["storage", storage_box], ["citizens", citizens_box]]:
		var bkey := str(pair[0])
		var bx := pair[1] as Control
		if bx != null:
			bx.mouse_filter = Control.MOUSE_FILTER_STOP
			if not bx.gui_input.is_connected(_on_economy_box_gui_input):
				bx.gui_input.connect(_on_economy_box_gui_input.bind(bkey, bx))
			if not is_mobile_touch:
				var hover_cb := _on_box_mouse_entered.bind(bkey, bx)
				if not bx.mouse_entered.is_connected(hover_cb):
					bx.mouse_entered.connect(hover_cb)

	if btn_rename_village != null and not btn_rename_village.pressed.is_connected(_on_rename_btn_pressed):
		btn_rename_village.pressed.connect(_on_rename_btn_pressed)

	if not resized.is_connected(_on_self_resized):
		resized.connect(_on_self_resized)

	refresh()


func _on_self_resized() -> void:
	_apply_responsive_layout()


func get_bar_height() -> float:
	if not _applying_layout:
		_apply_responsive_layout()
	return _last_bar_height


func _apply_responsive_layout() -> void:
	if _applying_layout:
		return
	_applying_layout = true
	_ensure_nodes()
	var gc := _autoload("GameConfig")
	var safe_top := 0.0
	var island_w := 0.0
	if gc != null:
		if gc.has_method("get_ios_safe_top"):
			safe_top = float(gc.call("get_ios_safe_top"))
		if gc.has_method("get_ios_dynamic_island_width"):
			island_w = float(gc.call("get_ios_dynamic_island_width"))

	var has_island := island_w > 0.0
	var switch_vis_chk := (btn_switch_village != null and btn_switch_village.visible)
	var vp_sz_chk := get_viewport_rect().size
	var next_layout_sig := "%d:%d:%d:%d:%d:%d" % [
		int(roundf(vp_sz_chk.x)),
		int(roundf(vp_sz_chk.y)),
		int(roundf(safe_top)),
		int(roundf(island_w)),
		1 if switch_vis_chk else 0,
		int(roundf(size.x)),
	]
	if next_layout_sig == _last_layout_sig and _last_bar_height > 0.0:
		_applying_layout = false
		return
	_last_layout_sig = next_layout_sig
	var effective_island_w := 348.0 if has_island else 0.0
	var top_pad := 6.0
	var bottom_pad := 7.0
	var sep := 6
	var top_row_h := 74.0
	var points_row_h := 26.0
	var res_row_h := 66.0

	if has_island:
		top_row_h = 84.0
		top_pad = clampf(safe_top - 122.0, 18.0, 40.0)
		bottom_pad = 6.0
		sep = 6
		points_row_h = 26.0
		res_row_h = 66.0
	elif safe_top > 0.0:
		top_pad = maxf(8.0, safe_top + 2.0)

	var total_h := top_pad + top_row_h + float(sep) + res_row_h + bottom_pad
	_last_bar_height = total_h

	var panel_sb := get_theme_stylebox("panel") as StyleBoxFlat
	if panel_sb != null:
		var mut_sb := panel_sb
		if not mut_sb.resource_local_to_scene:
			mut_sb = panel_sb.duplicate() as StyleBoxFlat
			mut_sb.resource_local_to_scene = true
			add_theme_stylebox_override("panel", mut_sb)
		mut_sb.bg_color = Color(0.06, 0.07, 0.11, 0.98)
		mut_sb.border_color = Color(0.88, 0.71, 0.30, 0.94)
		mut_sb.border_width_bottom = 2
		mut_sb.content_margin_top = top_pad
		mut_sb.content_margin_bottom = bottom_pad
		mut_sb.content_margin_left = 10.0 if has_island else 14.0
		mut_sb.content_margin_right = 8.0 if has_island else 14.0

	if vbox_root != null:
		vbox_root.add_theme_constant_override("separation", sep)
	if top_row != null:
		top_row.custom_minimum_size.y = top_row_h
		top_row.add_theme_constant_override("separation", 6 if has_island else 8)
	if left_wing_wrap != null:
		left_wing_wrap.add_theme_constant_override("margin_left", 16 if has_island else 0)
		left_wing_wrap.add_theme_constant_override("margin_right", 0)
		left_wing_wrap.add_theme_constant_override("margin_top", 0)
		left_wing_wrap.add_theme_constant_override("margin_bottom", 0)
		left_wing_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL if has_island else Control.SIZE_SHRINK_BEGIN
		left_wing_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		left_wing_wrap.size_flags_stretch_ratio = 1.0
		left_wing_wrap.clip_contents = has_island
	var switch_vis := (btn_switch_village != null and btn_switch_village.visible)
	if left_wing != null:
		left_wing.add_theme_constant_override("separation", 3)
		left_wing.size_flags_horizontal = Control.SIZE_EXPAND_FILL if has_island else Control.SIZE_SHRINK_BEGIN
		left_wing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if points_row != null:
		points_row.custom_minimum_size.y = points_row_h
		points_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		points_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		points_row.add_theme_constant_override("separation", 4 if (has_island and switch_vis) else 6)
	if resources_row != null:
		resources_row.custom_minimum_size.y = res_row_h
		resources_row.add_theme_constant_override("separation", 8)

	if village_info_box != null:
		village_info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if has_island else Control.SIZE_SHRINK_BEGIN
		village_info_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		village_info_box.alignment = BoxContainer.ALIGNMENT_BEGIN
		village_info_box.clip_contents = false
		village_info_box.add_theme_constant_override("separation", 5 if has_island else 8)

	if left_flex_spacer != null:
		left_flex_spacer.visible = not has_island

	if island_spacer != null:
		island_spacer.visible = has_island
		island_spacer.custom_minimum_size = Vector2(effective_island_w, 0.0)

	if right_wing != null:
		right_wing.size_flags_horizontal = Control.SIZE_SHRINK_END
		right_wing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		right_wing.alignment = BoxContainer.ALIGNMENT_END
		right_wing.clip_contents = false
		right_wing.add_theme_constant_override("separation", 6 if has_island else 10)

	if crest_icon != null:
		crest_icon.texture = ICON_CASTLE_CREST
		crest_icon.custom_minimum_size = Vector2(26, 26) if has_island else Vector2(32, 32)

	if points_box != null:
		points_box.visible = true
		points_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		points_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if points_label != null:
		points_label.add_theme_font_override("font", FONT_BOLD)
		var pts_fs := 16 if (has_island and switch_vis) else (18 if has_island else 19)
		points_label.add_theme_font_size_override("font_size", pts_fs)
		points_label.add_theme_color_override("font_color", Color(1.0, 0.89, 0.44))
		points_label.add_theme_constant_override("outline_size", 2)
		points_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.02, 0.95))
	if btn_switch_village != null:
		btn_switch_village.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn_switch_village.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_switch_village.custom_minimum_size = Vector2(0, 26)
		btn_switch_village.add_theme_font_override("font", FONT_BOLD)
		btn_switch_village.add_theme_font_size_override("font_size", 15 if has_island else 17)
		btn_switch_village.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
		btn_switch_village.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		btn_switch_village.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.72))
		btn_switch_village.add_theme_constant_override("outline_size", 2)
		btn_switch_village.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12, 0.96))
	if btn_prev != null:
		btn_prev.custom_minimum_size = Vector2(28, 32) if has_island else Vector2(36, 38)
	if btn_next != null:
		btn_next.custom_minimum_size = Vector2(28, 32) if has_island else Vector2(36, 38)
	if btn_rename_village != null:
		btn_rename_village.visible = true
		btn_rename_village.disabled = false
		btn_rename_village.mouse_filter = Control.MOUSE_FILTER_STOP
		btn_rename_village.custom_minimum_size = Vector2(38, 38) if has_island else Vector2(42, 42)
		btn_rename_village.add_theme_font_size_override("font_size", 20 if has_island else 23)
	if btn_diamonds != null:
		btn_diamonds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_diamonds.custom_minimum_size = Vector2(172, 72) if has_island else Vector2(224, 70)
		btn_diamonds.text = ""
		btn_diamonds.icon = null
	if _diamonds_icon_rect != null:
		var d_sz := 38 if has_island else 42
		_diamonds_icon_rect.custom_minimum_size = Vector2(d_sz, d_sz)
	if _diamonds_count_lbl != null:
		_diamonds_count_lbl.add_theme_font_size_override("font_size", 25 if has_island else 27)
	if _diamonds_sub_lbl != null:
		_diamonds_sub_lbl.add_theme_font_size_override("font_size", 15 if has_island else 17)
	if _diamonds_plus_badge != null:
		var pb_sz := 28 if has_island else 32
		_diamonds_plus_badge.custom_minimum_size = Vector2(pb_sz, pb_sz)
	if btn_market != null:
		btn_market.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn_market.custom_minimum_size = Vector2(174, 72) if has_island else Vector2(232, 70)
		btn_market.text = ""
		btn_market.icon = null
	if _market_icon_rect != null:
		var m_sz := 40 if has_island else 44
		_market_icon_rect.custom_minimum_size = Vector2(m_sz, m_sz)
	if _market_title_lbl != null:
		_market_title_lbl.add_theme_font_size_override("font_size", 24 if has_island else 26)
	if _market_sub_lbl != null:
		_market_sub_lbl.text = tr("resourcebar.dukkan") if has_island else tr("resourcebar.parsomen_paket")
		_market_sub_lbl.add_theme_font_size_override("font_size", 15 if has_island else 17)
	if village_name_label != null:
		village_name_label.add_theme_font_override("font", FONT_BOLD)
		village_name_label.add_theme_font_size_override("font_size", 22 if has_island else 26)
		village_name_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.82))
		village_name_label.add_theme_constant_override("outline_size", 3)
		village_name_label.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.07, 0.95))
		_update_village_name_fit(has_island)

	for pair_sz in [
		[wood_title_label, wood_label],
		[stone_title_label, stone_label],
		[iron_title_label, iron_label],
		[storage_title_label, storage_label],
		[citizens_title_label, citizens_label],
	]:
		var tl := pair_sz[0] as Label
		var vl := pair_sz[1] as Label
		if tl != null:
			tl.add_theme_font_size_override("font_size", 18 if has_island else 19)
		if vl != null:
			vl.add_theme_font_size_override("font_size", 23 if has_island else 25)

	if absf(custom_minimum_size.y - total_h) > 0.5:
		custom_minimum_size.y = total_h
	offset_top = 0.0
	if absf(offset_bottom - total_h) > 0.5:
		offset_bottom = total_h
	_applying_layout = false


func _update_village_name_fit(has_island: bool) -> void:
	if village_name_label == null:
		return
	if has_island:
		var multi_vis := (btn_prev != null and btn_prev.visible)
		var max_name_w := 190.0 if multi_vis else 248.0
		var text_w := FONT_BOLD.get_string_size(village_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		village_name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		village_name_label.clip_text = true
		village_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		village_name_label.custom_minimum_size.x = minf(ceilf(text_w) + 6.0, max_name_w)
	else:
		var multi_vis_d := (btn_prev != null and btn_prev.visible)
		var max_desk_w := 350.0 if multi_vis_d else 430.0
		var text_w_d := FONT_BOLD.get_string_size(village_name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		village_name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if text_w_d > max_desk_w:
			village_name_label.clip_text = true
			village_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			village_name_label.custom_minimum_size.x = max_desk_w
		else:
			village_name_label.clip_text = false
			village_name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			village_name_label.custom_minimum_size.x = 0.0


func _is_tap_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		return st.pressed
	return false


func _on_village_name_gui_input(event: InputEvent) -> void:
	if _is_tap_event(event):
		accept_event()
		_show_village_switcher_modal()


func _ensure_right_wing_contents() -> void:
	if btn_diamonds != null and _diamonds_count_lbl == null:
		btn_diamonds.text = ""
		btn_diamonds.icon = null
		var d_margin := MarginContainer.new()
		d_margin.name = "DiamondsContent"
		d_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		d_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d_margin.add_theme_constant_override("margin_left", 8)
		d_margin.add_theme_constant_override("margin_right", 8)
		d_margin.add_theme_constant_override("margin_top", 3)
		d_margin.add_theme_constant_override("margin_bottom", 3)
		btn_diamonds.add_child(d_margin)

		var d_row := HBoxContainer.new()
		d_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d_row.add_theme_constant_override("separation", 6)
		d_margin.add_child(d_row)

		_diamonds_icon_rect = TextureRect.new()
		_diamonds_icon_rect.name = "DiamondsIcon"
		_diamonds_icon_rect.texture = ICON_DIAMOND
		_diamonds_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_diamonds_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_diamonds_icon_rect.custom_minimum_size = Vector2(38, 38)
		_diamonds_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_diamonds_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d_row.add_child(_diamonds_icon_rect)

		var d_col := VBoxContainer.new()
		d_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		d_col.add_theme_constant_override("separation", 0)
		d_row.add_child(d_col)

		_diamonds_count_lbl = Label.new()
		_diamonds_count_lbl.name = "DiamondsCountLabel"
		_diamonds_count_lbl.text = "0"
		_diamonds_count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_diamonds_count_lbl.add_theme_font_override("font", FONT_BOLD)
		_diamonds_count_lbl.add_theme_font_size_override("font_size", 26)
		_diamonds_count_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88))
		_diamonds_count_lbl.add_theme_constant_override("outline_size", 2)
		_diamonds_count_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 0.96))
		d_col.add_child(_diamonds_count_lbl)

		_diamonds_sub_lbl = Label.new()
		_diamonds_sub_lbl.name = "DiamondsSubLabel"
		_diamonds_sub_lbl.text = tr("resourcebar.elmas")
		_diamonds_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_diamonds_sub_lbl.add_theme_font_override("font", FONT_SEMIBOLD)
		_diamonds_sub_lbl.add_theme_font_size_override("font_size", 15)
		_diamonds_sub_lbl.add_theme_color_override("font_color", Color(0.56, 0.88, 1.0))
		_diamonds_sub_lbl.add_theme_constant_override("outline_size", 1)
		_diamonds_sub_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.14, 0.95))
		d_col.add_child(_diamonds_sub_lbl)

		_diamonds_plus_badge = PanelContainer.new()
		_diamonds_plus_badge.name = "DiamondsPlusBadge"
		_diamonds_plus_badge.custom_minimum_size = Vector2(30, 30)
		_diamonds_plus_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_diamonds_plus_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.15, 0.58, 0.30, 1.0)
		psb.border_color = Color(0.62, 0.98, 0.72, 1.0)
		psb.set_border_width_all(2)
		psb.set_corner_radius_all(9)
		_diamonds_plus_badge.add_theme_stylebox_override("panel", psb)
		var plus_lbl := Label.new()
		plus_lbl.text = "+"
		plus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plus_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plus_lbl.add_theme_font_override("font", FONT_BOLD)
		plus_lbl.add_theme_font_size_override("font_size", 23)
		plus_lbl.add_theme_color_override("font_color", Color(1, 1, 1))
		_diamonds_plus_badge.add_child(plus_lbl)
		d_row.add_child(_diamonds_plus_badge)

	if btn_market != null and _market_title_lbl == null:
		btn_market.text = ""
		btn_market.icon = null
		var m_margin := MarginContainer.new()
		m_margin.name = "MarketContent"
		m_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		m_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m_margin.add_theme_constant_override("margin_left", 8)
		m_margin.add_theme_constant_override("margin_right", 8)
		m_margin.add_theme_constant_override("margin_top", 3)
		m_margin.add_theme_constant_override("margin_bottom", 3)
		btn_market.add_child(m_margin)

		var m_row := HBoxContainer.new()
		m_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m_row.add_theme_constant_override("separation", 6)
		m_margin.add_child(m_row)

		_market_icon_rect = TextureRect.new()
		_market_icon_rect.name = "MarketIcon"
		_market_icon_rect.texture = ICON_MARKET
		_market_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_market_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_market_icon_rect.custom_minimum_size = Vector2(42, 42)
		_market_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_market_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m_row.add_child(_market_icon_rect)

		var m_col := VBoxContainer.new()
		m_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		m_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m_col.add_theme_constant_override("separation", 0)
		m_row.add_child(m_col)

		_market_title_lbl = Label.new()
		_market_title_lbl.name = "MarketTitleLabel"
		_market_title_lbl.text = tr("resourcebar.pazar")
		_market_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_market_title_lbl.add_theme_font_override("font", FONT_BOLD)
		_market_title_lbl.add_theme_font_size_override("font_size", 24)
		_market_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64))
		_market_title_lbl.add_theme_constant_override("outline_size", 3)
		_market_title_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.04, 0.03, 0.96))
		m_col.add_child(_market_title_lbl)

		_market_sub_lbl = Label.new()
		_market_sub_lbl.name = "MarketSubLabel"
		_market_sub_lbl.text = tr("resourcebar.parsomen_paket")
		_market_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_market_sub_lbl.add_theme_font_override("font", FONT_SEMIBOLD)
		_market_sub_lbl.add_theme_font_size_override("font_size", 15)
		_market_sub_lbl.add_theme_color_override("font_color", Color(0.95, 0.87, 0.72))
		_market_sub_lbl.add_theme_constant_override("outline_size", 1)
		_market_sub_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.03, 0.03, 0.95))
		m_col.add_child(_market_sub_lbl)


func _ensure_royal_wing_frames() -> void:
	_village_info_sb = null
	if _wing_styles_done:
		return
	_wing_styles_done = true
	if points_box is PanelContainer:
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.18, 0.13, 0.06, 0.96)
		psb.border_color = Color(0.95, 0.78, 0.34, 0.95)
		psb.set_border_width_all(1)
		psb.border_width_bottom = 2
		psb.set_corner_radius_all(9)
		psb.content_margin_left = 8.0
		psb.content_margin_right = 8.0
		psb.content_margin_top = 2.0
		psb.content_margin_bottom = 2.0
		psb.shadow_color = Color(0, 0, 0, 0.40)
		psb.shadow_size = 0
		(points_box as PanelContainer).add_theme_stylebox_override("panel", psb)

	if btn_switch_village != null:
		var swsb := StyleBoxFlat.new()
		swsb.bg_color = Color(0.10, 0.24, 0.36, 0.98)
		swsb.border_color = Color(0.55, 0.86, 1.0, 0.95)
		swsb.set_border_width_all(1)
		swsb.border_width_bottom = 2
		swsb.set_corner_radius_all(9)
		swsb.content_margin_left = 8.0
		swsb.content_margin_right = 8.0
		swsb.content_margin_top = 1.0
		swsb.content_margin_bottom = 1.0
		swsb.shadow_color = Color(0, 0, 0, 0.35)
		swsb.shadow_size = 0
		var sw_hov := swsb.duplicate() as StyleBoxFlat
		sw_hov.bg_color = Color(0.16, 0.34, 0.50, 1.0)
		sw_hov.border_color = Color(0.80, 0.94, 1.0, 1.0)
		btn_switch_village.add_theme_stylebox_override("normal", swsb)
		btn_switch_village.add_theme_stylebox_override("hover", sw_hov)
		btn_switch_village.add_theme_stylebox_override("pressed", sw_hov)
		btn_switch_village.add_theme_stylebox_override("focus", swsb)

	if btn_rename_village != null:
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0.14, 0.13, 0.21, 0.96)
		rsb.border_color = Color(0.84, 0.68, 0.32, 0.85)
		rsb.set_border_width_all(1)
		rsb.set_corner_radius_all(10)
		rsb.set_content_margin_all(4)
		var rhov := rsb.duplicate() as StyleBoxFlat
		rhov.bg_color = Color(0.24, 0.21, 0.33, 1.0)
		rhov.border_color = Color(0.98, 0.84, 0.44, 1.0)
		btn_rename_village.add_theme_stylebox_override("normal", rsb)
		btn_rename_village.add_theme_stylebox_override("hover", rhov)
		btn_rename_village.add_theme_stylebox_override("pressed", rhov)

	if btn_diamonds != null:
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = Color(0.06, 0.14, 0.30, 0.98)
		dsb.border_color = Color(0.42, 0.78, 1.0, 0.95)
		dsb.set_border_width_all(2)
		dsb.border_width_bottom = 3
		dsb.set_corner_radius_all(14)
		dsb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
		dsb.shadow_size = 0
		dsb.shadow_offset = Vector2(0, 2)
		var d_hov := dsb.duplicate() as StyleBoxFlat
		d_hov.bg_color = Color(0.10, 0.22, 0.44, 1.0)
		d_hov.border_color = Color(0.75, 0.92, 1.0, 1.0)
		btn_diamonds.add_theme_stylebox_override("normal", dsb)
		btn_diamonds.add_theme_stylebox_override("hover", d_hov)
		btn_diamonds.add_theme_stylebox_override("pressed", d_hov)

	if btn_market != null:
		var msb := StyleBoxFlat.new()
		msb.bg_color = Color(0.25, 0.10, 0.11, 0.98)
		msb.border_color = Color(0.97, 0.79, 0.34, 0.98)
		msb.set_border_width_all(2)
		msb.border_width_bottom = 3
		msb.set_corner_radius_all(14)
		msb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
		msb.shadow_size = 0
		msb.shadow_offset = Vector2(0, 2)
		var m_hov := msb.duplicate() as StyleBoxFlat
		m_hov.bg_color = Color(0.36, 0.15, 0.16, 1.0)
		m_hov.border_color = Color(1.0, 0.90, 0.52, 1.0)
		btn_market.add_theme_stylebox_override("normal", msb)
		btn_market.add_theme_stylebox_override("hover", m_hov)
		btn_market.add_theme_stylebox_override("pressed", m_hov)


func _on_village_info_draw() -> void:
	pass


func _hide_resource_tooltip(expected_layer: CanvasLayer = null) -> void:
	if expected_layer != null and _tooltip_layer != expected_layer:
		return
	if is_instance_valid(_tooltip_layer):
		_tooltip_layer.queue_free()
	_tooltip_layer = null
	_last_tooltip_key = ""
	_tooltip_opened_by_tap = false


func _on_economy_box_gui_input(event: InputEvent, bound_key: String = "", bound_ctrl: Control = null) -> void:
	if not _is_tap_event(event):
		return
	var key := bound_key
	var src: Control = bound_ctrl
	if key.is_empty() or src == null:
		key = "points"
		for pair in [["wood", wood_box], ["stone", stone_box], ["iron", iron_box], ["storage", storage_box], ["citizens", citizens_box], ["points", points_box]]:
			var ctrl := pair[1] as Control
			if ctrl != null and ctrl.get_global_rect().has_point(get_global_mouse_position()):
				key = str(pair[0])
				src = ctrl
				break
	var now_ms := Time.get_ticks_msec()
	# iOS'ta tek bir dokunuş aynı karede hem InputEventMouseButton hem InputEventScreenTouch ürettiği için
	# ikinci olayı yoksay; aksi halde açılan pencere aynı karede tekrar kapanır.
	if _last_tooltip_touch_msec > 0 and (now_ms - _last_tooltip_touch_msec) < 220:
		accept_event()
		return
	_last_tooltip_touch_msec = now_ms
	_last_tooltip_touch_key = key
	accept_event()
	if is_instance_valid(_tooltip_layer) and _last_tooltip_key == key and _tooltip_opened_by_tap:
		_hide_resource_tooltip()
		return
	_show_resource_tooltip(key, src, 4.5, true)


func _on_box_mouse_entered(key: String, ctrl: Control) -> void:
	if OS.has_feature("ios") or OS.has_feature("android"):
		return
	if is_instance_valid(_tooltip_layer) and _tooltip_opened_by_tap:
		return
	_show_resource_tooltip(key, ctrl, 2.5, false)


func _fmt_num(val: int) -> String:
	if absi(val) < 10000:
		return str(val)
	var s := str(absi(val))
	var out := ""
	var c := 0
	for idx in range(s.length() - 1, -1, -1):
		out = s[idx] + out
		c += 1
		if c % 3 == 0 and idx > 0:
			out = "." + out
	return ("-" + out) if val < 0 else out


func _ensure_resource_box_titles() -> void:
	if _res_cards_styled:
		return
	_res_cards_styled = true
	var defs := [
		[wood_box, wood_label, wood_bar, "WoodTitle", "ODUN", Color(0.58, 0.92, 0.46), Color(0.32, 0.54, 0.24, 0.82)],
		[stone_box, stone_label, stone_bar, "StoneTitle", "TAŞ", Color(0.84, 0.86, 0.94), Color(0.46, 0.48, 0.56, 0.82)],
		[iron_box, iron_label, iron_bar, "IronTitle", "DEMİR", Color(0.62, 0.84, 1.0), Color(0.30, 0.48, 0.72, 0.82)],
		[storage_box, storage_label, storage_bar, "StorageTitle", "DEPO", Color(0.98, 0.82, 0.42), Color(0.66, 0.50, 0.20, 0.85)],
		[citizens_box, citizens_label, citizens_bar, "CitizensTitle", "NÜFUS", Color(0.74, 0.98, 0.80), Color(0.30, 0.58, 0.42, 0.82)],
	]
	for d in defs:
		var box := d[0] as Control
		var val_lbl := d[1] as Label
		var bar := d[2] as ProgressBar
		if box == null:
			continue
		if box is PanelContainer:
			var csb := StyleBoxFlat.new()
			csb.bg_color = Color(0.09, 0.11, 0.17, 0.96)
			csb.border_color = d[6] as Color
			csb.set_border_width_all(1)
			csb.border_width_bottom = 2
			csb.set_corner_radius_all(11)
			csb.content_margin_left = 8.0
			csb.content_margin_right = 8.0
			csb.content_margin_top = 5.0
			csb.content_margin_bottom = 5.0
			(box as PanelContainer).add_theme_stylebox_override("panel", csb)
		if bar != null:
			bar.custom_minimum_size.y = 6.0
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var inner_vbox := box.get_node_or_null("VBox") as Control
		if inner_vbox != null:
			inner_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := box.find_child("Row", true, false) as HBoxContainer
		if row == null:
			continue
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		var ico := row.get_node_or_null("Icon") as TextureRect
		if ico != null:
			ico.custom_minimum_size = Vector2(30, 30)
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stack := row.get_node_or_null("TextStack") as VBoxContainer
		if stack == null:
			stack = VBoxContainer.new()
			stack.name = "TextStack"
			stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			stack.alignment = BoxContainer.ALIGNMENT_CENTER
			stack.add_theme_constant_override("separation", -2)
			row.add_child(stack)
		var t := stack.get_node_or_null(str(d[3])) as Label
		if t == null:
			t = Label.new()
			t.name = str(d[3])
			t.text = tr(str(d[4]))
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			t.add_theme_font_override("font", FONT_BOLD)
			t.add_theme_font_size_override("font_size", 19)
			t.add_theme_color_override("font_color", d[5] as Color)
			t.add_theme_constant_override("outline_size", 2)
			t.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.06, 0.96))
			stack.add_child(t)
		if val_lbl != null and val_lbl.get_parent() != stack:
			val_lbl.owner = null
			if val_lbl.get_parent() != null:
				val_lbl.get_parent().remove_child(val_lbl)
			stack.add_child(val_lbl)
		if val_lbl != null:
			val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			val_lbl.add_theme_font_override("font", FONT_BOLD)
			val_lbl.add_theme_font_size_override("font_size", 24)
			val_lbl.add_theme_color_override("font_color", Color(0.99, 0.97, 0.91))
			val_lbl.add_theme_constant_override("outline_size", 3)
			val_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.06, 0.98))
		match str(d[3]):
			"WoodTitle": wood_title_label = t
			"StoneTitle": stone_title_label = t
			"IronTitle": iron_title_label = t
			"StorageTitle": storage_title_label = t
			"CitizensTitle": citizens_title_label = t


func _tooltip_text_for(key: String) -> Dictionary:
	var gs := _get_game_state()
	var v: Dictionary = gs.call("get_active_village") if gs != null and gs.has_method("get_active_village") else {}
	var b: Dictionary = v.get("buildings", {}) if typeof(v.get("buildings")) == TYPE_DICTIONARY else {}
	var res: Dictionary = v.get("resources", {}) if typeof(v.get("resources")) == TYPE_DICTIONARY else {}
	var st_lvl := maxi(1, int(b.get("storage", 1)))
	var cap := maxi(1000, int(RulesEngine.storage_capacity(st_lvl)))
	match key:
		"wood":
			var hr := int(round(RulesEngine.production_per_hour("wood", int(b.get("wood", 0)))))
			return {"title": tr("🪵 ODUN"), "body": tr("Mevcut: %s / %s (Depo Sv.%d)\nÜretim: +%s /saat (Oduncu Kampı Sv.%d)\nKullanım: bina inşaatı ve Silahtar, Okçu, Baltacı eğitimi.") % [_fmt_num(int(res.get("wood", 0))), _fmt_num(cap), st_lvl, _fmt_num(hr), int(b.get("wood", 0))]}
		"stone":
			var hr2 := int(round(RulesEngine.production_per_hour("stone", int(b.get("stone", 0)))))
			return {"title": tr("🪨 TAŞ"), "body": tr("Mevcut: %s / %s (Depo Sv.%d)\nÜretim: +%s /saat (Taş Ocağı Sv.%d)\nKullanım: Kale, Sur, Depo ve bina geliştirmeleri.") % [_fmt_num(int(res.get("stone", 0))), _fmt_num(cap), st_lvl, _fmt_num(hr2), int(b.get("stone", 0))]}
		"iron":
			var hr3 := int(round(RulesEngine.production_per_hour("iron", int(b.get("iron", 0)))))
			return {"title": tr("⛏️ DEMİR"), "body": tr("Mevcut: %s / %s (Depo Sv.%d)\nÜretim: +%s /saat (Maden Ocağı Sv.%d)\nKullanım: zırhlı birlikler, Baltacı, Süvari ve silahlar.") % [_fmt_num(int(res.get("iron", 0))), _fmt_num(cap), st_lvl, _fmt_num(hr3), int(b.get("iron", 0))]}
		"storage":
			var max_cur := maxi(int(res.get("wood", 0)), maxi(int(res.get("stone", 0)), int(res.get("iron", 0))))
			var pct := int(round(clampf(float(max_cur) / float(cap), 0.0, 1.0) * 100.0))
			return {"title": tr("🏛️ DEPO DURUMU"), "body": tr("Depo Seviyesi: Sv.%d • Azami Kapasite: %s\nEn Dolu Kaynak: %s / %s (%%%d dolu)\nKapasiteyi artırmak için köyde Depo binasını yükseltin.") % [st_lvl, _fmt_num(cap), _fmt_num(max_cur), _fmt_num(cap), pct]}
		"citizens":
			var st_ctx_t: Dictionary = {"queues": gs.get("queues")} if gs != null and typeof(gs.get("queues")) == TYPE_ARRAY else {}
			var pop: Dictionary = EconomyAPI.population_summary(v, st_ctx_t)
			return {"title": tr("👥 NÜFUS (BOŞ İŞÇİ)"), "body": tr("Boş: %d  •  Bina: %d  •  Ordu: %d  •  Eğitim: %d\nToplam kapasite: %d (Değirmen Sv.%d)\nYeni bina inşası ve asker eğitimi için boş vatandaş gerekir.") % [int(pop.get("free", 0)), int(pop.get("buildings_used", pop.get("used", 0))), int(pop.get("army_used", 0)), int(pop.get("reserved", 0)), int(pop.get("max", 0)), int(b.get("farm", 0))]}
		_:
			return {"title": tr("👑 LORD PUANI"), "body": tr("Köyünüzün toplam puanı (parantez içi tüm köylerinizin toplamı).\nPuan; bina seviyeleri arttıkça yükselir ve sıralamayı belirler.")}


func _show_resource_tooltip(key: String, anchor: Control, auto_hide_sec: float = 4.5, from_tap: bool = true) -> void:
	var tree := _scene_tree()
	if tree == null:
		return
	var root := tree.current_scene
	if root == null:
		root = tree.root
	if root == null:
		return
	_hide_resource_tooltip()
	var info := _tooltip_text_for(key)

	var layer := CanvasLayer.new()
	layer.name = "ResourceTooltipLayer"
	layer.layer = 137
	_tooltip_layer = layer
	_last_tooltip_key = key
	_tooltip_opened_by_tap = from_tap
	root.add_child(layer)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.12, 0.98)
	sb.border_color = Color(0.90, 0.74, 0.34, 0.98)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	sb.shadow_size = 0
	sb.shadow_color = Color(0, 0, 0, 0.6)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(520, 0)
	layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var t := Label.new()
	t.text = tr(str(info.get("title", "")))
	t.add_theme_font_override("font", FONT_BOLD)
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48))
	vb.add_child(t)
	var body := Label.new()
	body.text = str(info.get("body", ""))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(488, 0)
	body.add_theme_font_override("font", FONT_SEMIBOLD)
	body.add_theme_font_size_override("font_size", 20)
	body.add_theme_color_override("font_color", Color(0.94, 0.92, 0.86))
	vb.add_child(body)
	var more := Button.new()
	more.text = tr("resourcebar.economy_short")
	more.custom_minimum_size = Vector2(0, 40)
	_style_modal_btn(more, Color(0.20, 0.18, 0.28, 0.96), Color(0.78, 0.62, 0.30, 0.90))
	more.pressed.connect(func():
		_hide_resource_tooltip(layer)
		_show_economy_modal()
	)
	vb.add_child(more)

	var vp := tree.root.get_visible_rect().size
	if vp.x < 100.0:
		vp = Vector2(1080, 1920)
	var ax := 20.0
	var ay := _last_bar_height + 4.0
	if anchor != null:
		var gr := anchor.get_global_rect()
		ax = clampf(gr.position.x, 12.0, maxf(12.0, vp.x - 540.0))
		ay = gr.end.y + 6.0
	panel.position = Vector2(ax, ay)

	var timer := Timer.new()
	timer.wait_time = auto_hide_sec
	timer.one_shot = true
	timer.timeout.connect(func():
		_hide_resource_tooltip(layer)
	)
	layer.add_child(timer)
	timer.start()


func _on_switch_village_btn_pressed() -> void:
	_show_village_switcher_modal()


func _on_prev_village_pressed() -> void:
	var gs := _get_game_state()
	if gs != null:
		if gs.has_method("cycle_active_village"):
			gs.call("cycle_active_village", -1)
		refresh()


func _on_next_village_pressed() -> void:
	var gs := _get_game_state()
	if gs != null:
		if gs.has_method("cycle_active_village"):
			gs.call("cycle_active_village", 1)
		refresh()


func _on_diamonds_pressed() -> void:
	var sm := _autoload("StoreManager")
	if sm != null and sm.has_method("open_market"):
		sm.call("open_market", self, "diamonds")


func _on_market_pressed() -> void:
	var sm := _autoload("StoreManager")
	if sm != null and sm.has_method("open_market"):
		sm.call("open_market", self, "build")


func _on_resources_changed(village_id: int) -> void:
	var gs := _get_game_state()
	if gs != null and int(gs.get("active_village_id")) == village_id:
		refresh()


func _on_building_completed(village_id: int, _key: String, _level: int) -> void:
	var gs := _get_game_state()
	if gs != null and int(gs.get("active_village_id")) == village_id:
		refresh()


func _on_realm_changed(village_id: int, _val: int) -> void:
	var gs := _get_game_state()
	if gs != null and int(gs.get("active_village_id")) == village_id:
		refresh()


func _on_village_switched(_village_id: int) -> void:
	refresh()


func _on_village_conquered_bar(_village_id: int, _owner: String) -> void:
	refresh()


func _on_state_changed_refresh() -> void:
	refresh()


func _on_diamonds_changed(_amount: int) -> void:
	_update_market_button()


func _get_game_state() -> Node:
	return _autoload("GameState")


func _set_label_if_changed(lbl: Label, cache_key: String, txt: String) -> void:
	if lbl == null:
		return
	if _last_res_texts.has(cache_key) and str(_last_res_texts[cache_key]) == txt and lbl.text == txt:
		return
	_last_res_texts[cache_key] = txt
	lbl.text = txt


func _update_market_button() -> void:
	_ensure_nodes()
	var diamonds := 0
	var sm := _autoload("StoreManager")
	if sm != null and sm.has_method("get_diamonds"):
		diamonds = int(sm.call("get_diamonds"))
	else:
		var gs := _get_game_state()
		if gs != null:
			var p = gs.get("player")
			if p is Dictionary:
				diamonds = int((p as Dictionary).get("diamonds", 0))
	if _last_diamonds_val == diamonds and _diamonds_count_lbl != null and _diamonds_count_lbl.text == "%d" % diamonds:
		return
	_last_diamonds_val = diamonds
	if _diamonds_count_lbl != null:
		_diamonds_count_lbl.text = "%d" % diamonds
	if btn_diamonds != null:
		btn_diamonds.text = ""
		btn_diamonds.icon = null
		btn_diamonds.tooltip_text = tr("resourcebar.elmas_bakiyeniz_d_elmas_satin_almak_icin_dokunun") % diamonds
	if btn_market != null:
		btn_market.text = ""
		btn_market.icon = null
		btn_market.tooltip_text = tr("resourcebar.kraliyet_pazari_hizlandirma_parsomenleri_ve_kaynak_paket") % diamonds


func _apply_gauge(bar: ProgressBar, amount: float, cap: int) -> void:
	if bar == null:
		return
	var safe_cap := maxf(1.0, float(cap))
	if not is_equal_approx(bar.max_value, safe_cap):
		bar.max_value = safe_cap
	var clamped_val := clampf(amount, 0.0, safe_cap)
	if absf(bar.value - clamped_val) > 0.01:
		bar.value = clamped_val
	var ratio := amount / safe_cap
	var sb := _pb_fill_ok
	if ratio >= 0.95:
		sb = _pb_fill_full
	elif ratio >= 0.75:
		sb = _pb_fill_warn
	var bid := bar.get_instance_id()
	if _last_gauge_sb_by_id.get(bid, null) != sb:
		_last_gauge_sb_by_id[bid] = sb
		bar.add_theme_stylebox_override("fill", sb)


func refresh() -> void:
	_ensure_nodes()
	_apply_responsive_layout()
	_update_market_button()

	var gs := _get_game_state()
	if gs == null:
		return
	var v: Dictionary = gs.call("get_active_village") if gs.has_method("get_active_village") else {}
	if v.is_empty():
		return

	var player_dict: Dictionary = gs.get("player") if gs.get("player") is Dictionary else {}
	var p_name := str(player_dict.get("name", tr("Lord")))
	var v_name := LocMgrScript.localize_village_name(str(v.get("name", tr("Köy"))))
	var vx := int(v.get("x", 0))
	var vy := int(v.get("y", 0))

	var gc := _autoload("GameConfig")
	var island_w := float(gc.call("get_ios_dynamic_island_width")) if gc != null and gc.has_method("get_ios_dynamic_island_width") else 0.0

	var villages_list: Array = gs.call("get_player_villages") if gs.has_method("get_player_villages") else []
	var multi: bool = villages_list.size() > 1
	var v_pts := int(v.get("points", 0))
	var total_pts := 0
	if multi:
		for item in villages_list:
			total_pts += int((item as Dictionary).get("points", 0))

	var has_island_now := island_w > 0.0
	var header_sig := "%s|%s|%d|%d|%d|%d|%d|%d|%d" % [
		p_name,
		v_name,
		vx,
		vy,
		1 if multi else 0,
		villages_list.size(),
		v_pts,
		total_pts,
		1 if has_island_now else 0,
	]
	if header_sig != _last_header_sig:
		_last_header_sig = header_sig
		if btn_prev != null:
			btn_prev.visible = multi
		if btn_next != null:
			btn_next.visible = multi
		if btn_switch_village != null:
			btn_switch_village.visible = multi
			btn_switch_village.text = tr("resourcebar.koy_degistir") if island_w > 0.0 else (tr("resourcebar.koyler_arasi_gecis_d") % villages_list.size())

		if points_row != null:
			points_row.add_theme_constant_override("separation", 4 if (has_island_now and multi) else 6)
		if points_box is PanelContainer:
			var psb_cur := (points_box as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
			if psb_cur != null:
				psb_cur.content_margin_left = 6.0 if (has_island_now and multi) else 8.0
				psb_cur.content_margin_right = 6.0 if (has_island_now and multi) else 8.0

		if village_name_label != null:
			if island_w > 0.0:
				village_name_label.text = tr("resourcebar.village_name_coords") % [v_name, vx, vy]
			else:
				village_name_label.text = tr("resourcebar.player_village_coords") % [p_name, v_name, vx, vy]
			village_name_label.tooltip_text = tr("resourcebar.village_switch_tooltip") % [p_name, v_name, vx, vy]
			_update_village_name_fit(island_w > 0.0)

		if points_label != null:
			points_label.add_theme_font_size_override("font_size", 16 if (has_island_now and multi) else (18 if has_island_now else 19))
			if multi:
				points_label.text = (tr("resourcebar.kingdom_points") % [v_pts, total_pts]) if island_w > 0.0 else (tr("resourcebar.points_progress") % [v_pts, total_pts])
			else:
				points_label.text = tr("resourcebar.points_short") % v_pts

		_apply_responsive_layout()
		if has_island_now and left_wing_wrap != null:
			if points_row != null:
				points_row.reset_size()
			if left_wing != null:
				left_wing.reset_size()
			left_wing_wrap.reset_size()
			if top_row != null:
				top_row.queue_sort()

	var res: Dictionary = v.get("resources", {})
	var w := float(res.get("wood", 0))
	var s := float(res.get("stone", 0))
	var i := float(res.get("iron", 0))

	_set_label_if_changed(wood_label, "wood", _fmt_num(int(w)))
	_set_label_if_changed(stone_label, "stone", _fmt_num(int(s)))
	_set_label_if_changed(iron_label, "iron", _fmt_num(int(i)))

	var b: Dictionary = v.get("buildings", {})
	var wh_lvl := maxi(1, int(b.get("storage", 1)))
	var cap := int(RulesEngine.storage_capacity(wh_lvl))
	if cap <= 0:
		cap = 1000

	_apply_gauge(wood_bar, w, cap)
	_apply_gauge(stone_bar, s, cap)
	_apply_gauge(iron_bar, i, cap)

	var st_ctx_r: Dictionary = {"queues": gs.get("queues")} if typeof(gs.get("queues")) == TYPE_ARRAY else {}
	var pop: Dictionary = EconomyAPI.population_summary(v, st_ctx_r)
	var free_pop := int(pop.get("free", 0))
	var used_pop := int(pop.get("used", 0))
	var max_pop := maxi(1, int(pop.get("max", 1)))
	_set_label_if_changed(citizens_label, "citizens", tr("%d Boş") % free_pop)
	_apply_gauge(citizens_bar, float(used_pop), max_pop)

	var rlm: Dictionary = EconomyAPI.realm_summary(v)
	var max_res := maxf(w, maxf(s, i))
	_apply_gauge(storage_bar, max_res, cap)
	_set_label_if_changed(storage_label, "storage", _fmt_num(cap))
	_set_label_if_changed(realm_label, "realm", "%d / %d" % [int(rlm.get("value", 0)), int(rlm.get("cap", 0))])


func _get_sim_now_unix() -> int:
	var gl := _autoload("GameLoop")
	if gl != null and gl.has_method("now_unix"):
		return int(gl.call("now_unix"))
	var clock := _autoload("GameClock")
	if clock != null and clock.has_method("now_unix"):
		return int(clock.call("now_unix"))
	return int(Time.get_unix_time_from_system())


func _fmt_duration(secs: int) -> String:
	var s := maxi(0, secs)
	var sm := _autoload("StoreManager")
	if sm != null and sm.has_method("format_duration"):
		return str(sm.call("format_duration", s))
	var h := s / 3600
	var m := (s % 3600) / 60
	var rem := s % 60
	if h > 0:
		return "%02d:%02d:%02d" % [h, m, rem]
	return "%02d:%02d" % [m, rem]


func _show_economy_modal() -> void:
	var tree := _scene_tree()
	if tree == null:
		return
	var root := tree.current_scene
	if root == null:
		root = tree.root
	if root == null:
		return
	if is_instance_valid(_economy_modal):
		_economy_modal.queue_free()
	var prev := root.get_node_or_null("EconomySummaryModal")
	if prev != null:
		prev.queue_free()

	var gs := _get_game_state()
	if gs == null:
		return
	var v: Dictionary = gs.call("get_active_village") if gs.has_method("get_active_village") else {}
	if v.is_empty():
		return

	var b: Dictionary = v.get("buildings", {})
	var res: Dictionary = v.get("resources", {})
	var wh_lvl := maxi(1, int(b.get("storage", 1)))
	var cap := maxi(1000, int(RulesEngine.storage_capacity(wh_lvl)))

	var wood := int(res.get("wood", 0))
	var stone := int(res.get("stone", 0))
	var iron := int(res.get("iron", 0))
	var wood_hr := int(round(RulesEngine.production_per_hour("wood", int(b.get("wood", 0)))))
	var stone_hr := int(round(RulesEngine.production_per_hour("stone", int(b.get("stone", 0)))))
	var iron_hr := int(round(RulesEngine.production_per_hour("iron", int(b.get("iron", 0)))))

	var st_ctx_r: Dictionary = {"queues": gs.get("queues")} if typeof(gs.get("queues")) == TYPE_ARRAY else {}
	var pop: Dictionary = EconomyAPI.population_summary(v, st_ctx_r)
	var rlm: Dictionary = EconomyAPI.realm_summary(v)
	var now := _get_sim_now_unix()
	var prot_until := maxi(int(v.get("protection_until", 0)), int(v.get("protection_until_unix", 0)))
	var conq_until := maxi(int(v.get("conquest_protection_until", 0)), int(v.get("conquest_protection_until_unix", 0)))
	var prot_rem := maxi(0, prot_until - now)
	var conq_rem := maxi(0, conq_until - now)

	var layer := CanvasLayer.new()
	layer.name = "EconomySummaryModal"
	layer.layer = 136
	_economy_modal = layer
	root.add_child(layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.05, 0.72)
	layer.add_child(dim)
	dim.gui_input.connect(func(ev: InputEvent):
		if _is_tap_event(ev):
			layer.queue_free()
	)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.10, 0.09, 0.14, 0.98)
	card_sb.border_color = Color(0.86, 0.68, 0.28, 0.96)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(18)
	card_sb.content_margin_left = 24
	card_sb.content_margin_right = 24
	card_sb.content_margin_top = 20
	card_sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = tr("resourcebar.economy_title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", FONT_BOLD)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.98, 0.85, 0.45))
	head.add_child(title)

	var close_x := Button.new()
	close_x.text = "✕"
	close_x.custom_minimum_size = Vector2(44, 44)
	_style_modal_btn(close_x, Color(0.32, 0.14, 0.14, 0.95), Color(0.84, 0.38, 0.34, 0.9))
	close_x.pressed.connect(func(): layer.queue_free())
	head.add_child(close_x)

	var sub := Label.new()
	sub.text = tr("resourcebar.economy_summary") % [
		LocMgrScript.localize_village_name(str(v.get("name", tr("Köy")))), int(v.get("x", 0)), int(v.get("y", 0)), int(v.get("points", 0)), wh_lvl, cap
	]
	sub.add_theme_font_override("font", FONT_SEMIBOLD)
	sub.add_theme_font_size_override("font_size", 21)
	sub.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	vb.add_child(sub)

	var res_entries := [
		{"icon": ICON_WOOD, "name": tr("Odun (Oduncu Sv.%d)") % int(b.get("wood", 0)), "cur": wood, "rate": wood_hr, "tint": Color(0.56, 0.86, 0.46)},
		{"icon": ICON_STONE, "name": tr("Taş (Taş Ocağı Sv.%d)") % int(b.get("stone", 0)), "cur": stone, "rate": stone_hr, "tint": Color(0.78, 0.80, 0.84)},
		{"icon": ICON_IRON, "name": tr("Demir (Demir Madeni Sv.%d)") % int(b.get("iron", 0)), "cur": iron, "rate": iron_hr, "tint": Color(0.62, 0.78, 0.96)},
	]
	for entry in res_entries:
		var row_card := PanelContainer.new()
		var r_sb := StyleBoxFlat.new()
		r_sb.bg_color = Color(0.14, 0.12, 0.19, 0.94)
		r_sb.border_color = Color(0.38, 0.32, 0.24, 0.85)
		r_sb.set_border_width_all(1)
		r_sb.set_corner_radius_all(12)
		r_sb.content_margin_left = 14
		r_sb.content_margin_right = 14
		r_sb.content_margin_top = 10
		r_sb.content_margin_bottom = 10
		row_card.add_theme_stylebox_override("panel", r_sb)
		vb.add_child(row_card)

		var r_hb := HBoxContainer.new()
		r_hb.add_theme_constant_override("separation", 12)
		row_card.add_child(r_hb)

		var tex := TextureRect.new()
		tex.texture = entry["icon"]
		tex.custom_minimum_size = Vector2(36, 36)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r_hb.add_child(tex)

		var info_vb := VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 4)
		r_hb.add_child(info_vb)

		var top_line := HBoxContainer.new()
		info_vb.add_child(top_line)

		var nm := Label.new()
		nm.text = tr(str(entry["name"]))
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_override("font", FONT_BOLD)
		nm.add_theme_font_size_override("font_size", 22)
		nm.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
		top_line.add_child(nm)

		var val_lbl := Label.new()
		val_lbl.text = tr("resourcebar.stock_capacity_rate") % [int(entry["cur"]), cap, int(entry["rate"])]
		val_lbl.add_theme_font_override("font", FONT_BOLD)
		val_lbl.add_theme_font_size_override("font_size", 22)
		val_lbl.add_theme_color_override("font_color", entry["tint"])
		top_line.add_child(val_lbl)

		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(0, 8)
		pb.max_value = float(cap)
		pb.value = clampf(float(entry["cur"]), 0.0, float(cap))
		pb.add_theme_stylebox_override("background", _make_pb_bg())
		pb.add_theme_stylebox_override("fill", _make_pb_fill(entry["tint"]))
		info_vb.add_child(pb)

	var stats_card := PanelContainer.new()
	var s_sb := StyleBoxFlat.new()
	s_sb.bg_color = Color(0.13, 0.11, 0.17, 0.95)
	s_sb.border_color = Color(0.54, 0.44, 0.24, 0.85)
	s_sb.set_border_width_all(1)
	s_sb.set_corner_radius_all(12)
	s_sb.content_margin_left = 14
	s_sb.content_margin_right = 14
	s_sb.content_margin_top = 12
	s_sb.content_margin_bottom = 12
	stats_card.add_theme_stylebox_override("panel", s_sb)
	vb.add_child(stats_card)

	var stats_vb := VBoxContainer.new()
	stats_vb.add_theme_constant_override("separation", 8)
	stats_card.add_child(stats_vb)

	var pop_lbl := Label.new()
	pop_lbl.text = tr("resourcebar.citizen_summary") % [
		int(pop.get("free", 0)), int(pop.get("max", 0)), int(pop.get("buildings_used", pop.get("used", 0))), int(pop.get("army_used", 0)), int(pop.get("reserved", 0))
	]
	pop_lbl.add_theme_font_override("font", FONT_SEMIBOLD)
	pop_lbl.add_theme_font_size_override("font_size", 22)
	pop_lbl.add_theme_color_override("font_color", Color(0.84, 0.96, 0.86))
	stats_vb.add_child(pop_lbl)

	var rlm_lbl := Label.new()
	rlm_lbl.text = tr("resourcebar.realm_zone_summary") % [
		int(rlm.get("value", 0)), int(rlm.get("cap", 0)), int(round(float(rlm.get("hourly_gain", 0))))
	]
	rlm_lbl.add_theme_font_override("font", FONT_SEMIBOLD)
	rlm_lbl.add_theme_font_size_override("font_size", 22)
	rlm_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 0.98))
	stats_vb.add_child(rlm_lbl)

	var prot_txt := tr("🛡️ Saldırı Koruması: ")
	if prot_rem > 0:
		prot_txt += _fmt_duration(prot_rem)
	else:
		prot_txt += tr("Yok")
	if conq_rem > 0:
		prot_txt += tr("   •   🏰 Fetih Koruması: ") + _fmt_duration(conq_rem)
	var prot_lbl := Label.new()
	prot_lbl.text = prot_txt
	prot_lbl.add_theme_font_override("font", FONT_SEMIBOLD)
	prot_lbl.add_theme_font_size_override("font_size", 21)
	prot_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.52) if (prot_rem > 0 or conq_rem > 0) else Color(0.72, 0.70, 0.68))
	stats_vb.add_child(prot_lbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 10)
	vb.add_child(btns)

	var btn_rename := Button.new()
	btn_rename.text = tr("resourcebar.koy_adi_degistir")
	btn_rename.custom_minimum_size = Vector2(210, 48)
	_style_modal_btn(btn_rename, Color(0.20, 0.18, 0.28, 0.96), Color(0.78, 0.62, 0.30, 0.90))
	btn_rename.pressed.connect(func():
		layer.queue_free()
		_show_rename_modal()
	)
	btns.add_child(btn_rename)

	var btn_open_mkt := Button.new()
	btn_open_mkt.text = tr("resourcebar.kraliyet_pazari")
	btn_open_mkt.custom_minimum_size = Vector2(210, 48)
	_style_modal_btn(btn_open_mkt, Color(0.14, 0.28, 0.50, 0.98), Color(0.94, 0.78, 0.36, 0.96))
	btn_open_mkt.pressed.connect(func():
		layer.queue_free()
		_on_market_pressed()
	)
	btns.add_child(btn_open_mkt)

	var btn_ok := Button.new()
	btn_ok.text = tr("common.close")
	btn_ok.custom_minimum_size = Vector2(130, 48)
	_style_modal_btn(btn_ok, Color(0.22, 0.19, 0.24, 0.95), Color(0.62, 0.56, 0.44, 0.85))
	btn_ok.pressed.connect(func(): layer.queue_free())
	btns.add_child(btn_ok)


func _make_pb_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.05, 0.09, 0.96)
	sb.set_corner_radius_all(4)
	return sb


func _make_pb_fill(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	return sb


func _style_modal_btn(b: Button, bg: Color, border: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.12)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.add_theme_font_override("font", FONT_BOLD)
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", Color(0.98, 0.95, 0.86))


func _show_village_switcher_modal() -> void:
	var gs := _get_game_state()
	if gs == null:
		return
	var tree := _scene_tree()
	if tree == null:
		return
	var root := tree.current_scene
	if root == null:
		root = tree.root
	if root == null:
		return
	if is_instance_valid(_switcher_modal):
		_switcher_modal.queue_free()
	var prev := root.get_node_or_null("VillageSwitcherModal")
	if prev != null:
		prev.queue_free()

	var layer := CanvasLayer.new()
	layer.name = "VillageSwitcherModal"
	layer.layer = 135
	_switcher_modal = layer
	root.add_child(layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.05, 0.72)
	layer.add_child(dim)
	dim.gui_input.connect(func(ev: InputEvent):
		if _is_tap_event(ev):
			layer.queue_free()
	)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.10, 0.09, 0.14, 0.98)
	card_sb.border_color = Color(0.86, 0.68, 0.28, 0.96)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(18)
	card_sb.content_margin_left = 24
	card_sb.content_margin_right = 24
	card_sb.content_margin_top = 20
	card_sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)
	var title := Label.new()
	title.text = tr("resourcebar.koylerim")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", FONT_BOLD)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.98, 0.85, 0.45))
	header.add_child(title)

	var close_top := Button.new()
	close_top.text = "✕"
	close_top.custom_minimum_size = Vector2(44, 44)
	_style_modal_btn(close_top, Color(0.32, 0.14, 0.14, 0.95), Color(0.84, 0.38, 0.34, 0.9))
	close_top.pressed.connect(func(): layer.queue_free())
	header.add_child(close_top)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	vb.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 10)
	scroll.add_child(list_vb)

	var active_id := int(gs.get("active_village_id"))
	var villages_arr: Array = gs.call("get_player_villages") if gs.has_method("get_player_villages") else []
	if true:
		for item in villages_arr:
			if not (item is Dictionary):
				continue
			var v: Dictionary = item
			var vid := int(v.get("id", -1))
			var is_cur := (vid == active_id)

			var row := PanelContainer.new()
			row.mouse_filter = Control.MOUSE_FILTER_PASS
			var r_sb := StyleBoxFlat.new()
			r_sb.bg_color = Color(0.18, 0.16, 0.24, 0.98) if is_cur else Color(0.13, 0.11, 0.17, 0.94)
			r_sb.border_color = Color(0.95, 0.78, 0.34, 0.95) if is_cur else Color(0.42, 0.36, 0.26, 0.85)
			r_sb.set_border_width_all(2 if is_cur else 1)
			r_sb.set_corner_radius_all(12)
			r_sb.content_margin_left = 14
			r_sb.content_margin_right = 14
			r_sb.content_margin_top = 10
			r_sb.content_margin_bottom = 10
			row.add_theme_stylebox_override("panel", r_sb)
			list_vb.add_child(row)

			var hb := HBoxContainer.new()
			hb.mouse_filter = Control.MOUSE_FILTER_PASS
			hb.add_theme_constant_override("separation", 10)
			row.add_child(hb)

			var info_vb := VBoxContainer.new()
			info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(info_vb)

			var nm := Label.new()
			nm.text = tr("resourcebar.s_s_d_d_d_p") % [
				"▶ " if is_cur else "🏰 ", LocMgrScript.localize_village_name(str(v.get("name", tr("Köy")))), int(v.get("x", 0)), int(v.get("y", 0)), int(v.get("points", 0))
			]
			nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nm.add_theme_font_override("font", FONT_BOLD)
			nm.add_theme_font_size_override("font_size", 23)
			nm.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56) if is_cur else Color(0.96, 0.93, 0.85))
			info_vb.add_child(nm)

			var v_res: Dictionary = v.get("resources", {})
			var st_ctx_s: Dictionary = {"queues": gs.get("queues")} if typeof(gs.get("queues")) == TYPE_ARRAY else {}
			var v_pop: Dictionary = EconomyAPI.population_summary(v, st_ctx_s)
			var sub := Label.new()
			sub.text = tr("resourcebar.village_economy_row") % [
				int(v_res.get("wood", 0)), int(v_res.get("stone", 0)), int(v_res.get("iron", 0)), int(v_pop.get("free", 0))
			]
			sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sub.add_theme_font_override("font", FONT_SEMIBOLD)
			sub.add_theme_font_size_override("font_size", 20)
			sub.add_theme_color_override("font_color", Color(0.80, 0.78, 0.72))
			info_vb.add_child(sub)

			var ren_btn := Button.new()
			ren_btn.text = tr("resourcebar.isim")
			ren_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			ren_btn.custom_minimum_size = Vector2(110, 44)
			ren_btn.tooltip_text = tr("resourcebar.koy_adini_degistir")
			_style_modal_btn(ren_btn, Color(0.20, 0.18, 0.28, 0.96), Color(0.78, 0.62, 0.30, 0.90))
			ren_btn.pressed.connect(func():
				layer.queue_free()
				_show_rename_modal(vid)
			)
			hb.add_child(ren_btn)

			var sel_btn := Button.new()
			sel_btn.text = tr("resourcebar.secili") if is_cur else tr("resourcebar.koye_gec")
			sel_btn.disabled = is_cur
			sel_btn.mouse_filter = Control.MOUSE_FILTER_PASS
			sel_btn.custom_minimum_size = Vector2(140, 44)
			_style_modal_btn(sel_btn, Color(0.18, 0.42, 0.24, 0.96), Color(0.45, 0.84, 0.52, 0.90))
			var select_this_village := func():
				if is_cur:
					return
				if gs.has_method("set_active_village"):
					gs.call("set_active_village", vid)
				refresh()
				if is_instance_valid(layer):
					layer.queue_free()
			sel_btn.pressed.connect(select_this_village)
			if not is_cur:
				row.gui_input.connect(func(ev: InputEvent):
					if _is_tap_event(ev):
						accept_event()
						select_this_village.call()
				)
			hb.add_child(sel_btn)

	var close_btn := Button.new()
	close_btn.text = tr("common.close")
	close_btn.custom_minimum_size = Vector2(160, 46)
	_style_modal_btn(close_btn, Color(0.22, 0.19, 0.24, 0.95), Color(0.62, 0.56, 0.44, 0.85))
	close_btn.pressed.connect(func(): layer.queue_free())
	vb.add_child(close_btn)


func _on_rename_btn_pressed() -> void:
	_show_rename_modal(-1)


func _show_rename_modal(target_vid: int = -1) -> void:
	var gs := _get_game_state()
	if gs == null:
		return
	var v: Dictionary = {}
	if target_vid > 0 and gs.has_method("get_village"):
		v = gs.call("get_village", target_vid)
	if v.is_empty():
		v = gs.call("get_active_village") if gs.has_method("get_active_village") else {}
	if v.is_empty():
		return

	var tree := _scene_tree()
	if tree == null:
		return
	var root := tree.current_scene
	if root == null:
		root = tree.root
	if root == null:
		return
	if is_instance_valid(_rename_modal):
		var old_m := _rename_modal
		_rename_modal = null
		if old_m.get_parent() != null:
			old_m.get_parent().remove_child(old_m)
		old_m.queue_free()
	var prev := root.get_node_or_null("VillageRenameModal")
	if prev != null:
		if prev.get_parent() != null:
			prev.get_parent().remove_child(prev)
		prev.queue_free()

	var layer := CanvasLayer.new()
	layer.name = "VillageRenameModal"
	layer.layer = 138
	_rename_modal = layer
	root.add_child(layer)

	var close_modal := func():
		if _rename_modal == layer:
			_rename_modal = null
		if is_instance_valid(layer):
			layer.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.05, 0.76)
	layer.add_child(dim)
	dim.gui_input.connect(func(ev: InputEvent):
		if _is_tap_event(ev):
			close_modal.call()
	)

	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_margin.add_theme_constant_override("margin_top", 190)
	top_margin.add_theme_constant_override("margin_left", 24)
	top_margin.add_theme_constant_override("margin_right", 24)
	layer.add_child(top_margin)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(640, 0)
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.10, 0.09, 0.14, 0.98)
	card_sb.border_color = Color(0.86, 0.68, 0.28, 0.96)
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(18)
	card_sb.content_margin_left = 24
	card_sb.content_margin_right = 24
	card_sb.content_margin_top = 20
	card_sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", card_sb)
	top_margin.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	var title := Label.new()
	title.text = tr("resourcebar.rename_village_title")
	title.add_theme_font_override("font", FONT_BOLD)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.98, 0.85, 0.45))
	vb.add_child(title)

	var line := LineEdit.new()
	line.text = str(v.get("name", ""))
	line.max_length = 24
	line.placeholder_text = tr("resourcebar.yeni_koy_adini_girin")
	line.custom_minimum_size = Vector2(0, 58)
	line.mouse_filter = Control.MOUSE_FILTER_STOP
	line.add_theme_font_override("font", FONT_BOLD)
	line.add_theme_font_size_override("font_size", 24)
	line.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88))
	line.add_theme_color_override("font_placeholder_color", Color(0.62, 0.58, 0.50))
	var inp_sb := StyleBoxFlat.new()
	inp_sb.bg_color = Color(0.05, 0.05, 0.09, 1.0)
	inp_sb.border_color = Color(0.84, 0.68, 0.28, 0.92)
	inp_sb.set_border_width_all(2)
	inp_sb.set_corner_radius_all(12)
	inp_sb.set_content_margin_all(12)
	line.add_theme_stylebox_override("normal", inp_sb)
	line.add_theme_stylebox_override("focus", inp_sb)
	vb.add_child(line)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)

	var cancel_btn := Button.new()
	cancel_btn.text = tr("common.cancel_plain")
	cancel_btn.custom_minimum_size = Vector2(140, 52)
	_style_modal_btn(cancel_btn, Color(0.22, 0.19, 0.24, 0.95), Color(0.62, 0.56, 0.44, 0.85))
	cancel_btn.pressed.connect(func():
		var gc_r := _autoload("GameConfig")
		if gc_r != null and gc_r.has_method("dismiss_keyboard_for"):
			gc_r.call("dismiss_keyboard_for", line)
		close_modal.call()
	)
	hb.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.text = tr("resourcebar.kaydet")
	save_btn.custom_minimum_size = Vector2(160, 52)
	_style_modal_btn(save_btn, Color(0.18, 0.44, 0.24, 0.96), Color(0.45, 0.86, 0.52, 0.95))
	var done_ref: Array = [false]
	var apply_rename_fn := func(override_text: String = "__FROM_LINE__"):
		if bool(done_ref[0]):
			return
		done_ref[0] = true
		var raw_txt := line.text if (override_text == "__FROM_LINE__" and is_instance_valid(line)) else override_text
		var new_name := raw_txt.strip_edges()
		var gc_r := _autoload("GameConfig")
		if gc_r != null and gc_r.has_method("dismiss_keyboard_for"):
			gc_r.call("dismiss_keyboard_for", line if is_instance_valid(line) else null)
		if not new_name.is_empty():
			var vid_r := int(v.get("id", -1))
			if gs.has_method("rename_village"):
				gs.call("rename_village", vid_r, new_name)
			else:
				v["name"] = new_name
			var wm_r := _autoload("WorldManager")
			if wm_r != null and wm_r.has_method("save_active_world"):
				var lseq: int = int(wm_r.get("_local_mutation_seq")) if wm_r.get("_local_mutation_seq") != null else 0
				var cseq: int = int(wm_r.get("_last_cloud_save_seq")) if wm_r.get("_last_cloud_save_seq") != null else -1
				if cseq < lseq:
					wm_r.call("save_active_world", true)
			refresh()
		close_modal.call()
	save_btn.pressed.connect(func(): apply_rename_fn.call("__FROM_LINE__"))
	hb.add_child(save_btn)
	line.set_meta("keep_focus_controls", [save_btn, cancel_btn])
	var gc_bind := _autoload("GameConfig")
	if gc_bind != null and gc_bind.has_method("bind_keyboard_dismiss"):
		gc_bind.call("bind_keyboard_dismiss", line, func(txt: String): apply_rename_fn.call(txt))
	line.call_deferred("grab_focus")
	line.call_deferred("select_all")
