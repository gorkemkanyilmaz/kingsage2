extends Control
## Settings — Ayarlar ve Hesap Yönetimi Ekranı (Taht ve Kılıç / Royal Dark-Gold Tema).

const FontCinzelBold: Font = preload("res://assets/fonts/Cinzel-Bold.ttf")
const FontNunitoBold: Font = preload("res://assets/fonts/Nunito-Bold.ttf")
const FontNunitoSemiBold: Font = preload("res://assets/fonts/Nunito-SemiBold.ttf")

@onready var resource_bar: Control = get_node_or_null("ResourceBar") as Control
@onready var header_panel: Control = get_node_or_null("Header") as Control
@onready var scroll_center: ScrollContainer = get_node_or_null("Center") as ScrollContainer
@onready var account_info_lbl: Label = find_child("AccountInfo", true, false) as Label
@onready var btn_logout: Button = find_child("BtnLogout", true, false) as Button
@onready var btn_back: Button = find_child("BtnBack", true, false) as Button
@onready var btn_main_menu: Button = find_child("BtnMainMenu", true, false) as Button
@onready var btn_delete_account: Button = find_child("BtnDeleteAccount", true, false) as Button
@onready var btn_toggle_notifications: Button = find_child("BtnToggleNotifications", true, false) as Button
@onready var btn_privacy_policy: Button = find_child("BtnPrivacyPolicy", true, false) as Button
@onready var btn_terms_eula: Button = find_child("BtnTermsEula", true, false) as Button
@onready var btn_support: Button = find_child("BtnSupport", true, false) as Button
@onready var btn_clear_blocked: Button = find_child("BtnClearBlocked", true, false) as Button
@onready var language_option: OptionButton = find_child("LangOption", true, false) as OptionButton
@onready var bottom_nav: Control = get_node_or_null("BottomNav") as Control

var _delete_modal: CanvasLayer = null


func _autoload(node_name: String) -> Node:
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		return (loop as SceneTree).root.get_node_or_null(node_name)
	return null


func _ready() -> void:
	_apply_royal_styles()
	_sync_layout_bounds()
	if not resized.is_connected(_sync_layout_bounds):
		resized.connect(_sync_layout_bounds)
	if resource_bar != null and not resource_bar.resized.is_connected(_sync_layout_bounds):
		resource_bar.resized.connect(_sync_layout_bounds)

	_refresh_account_info()

	if btn_logout != null and not btn_logout.pressed.is_connected(_on_btn_logout_pressed):
		btn_logout.pressed.connect(_on_btn_logout_pressed)

	if btn_back != null and not btn_back.pressed.is_connected(_on_btn_back_pressed):
		btn_back.pressed.connect(_on_btn_back_pressed)

	if btn_main_menu != null and not btn_main_menu.pressed.is_connected(_on_btn_main_menu_pressed):
		btn_main_menu.pressed.connect(_on_btn_main_menu_pressed)

	if btn_delete_account != null and not btn_delete_account.pressed.is_connected(_on_btn_delete_account_pressed):
		btn_delete_account.pressed.connect(_on_btn_delete_account_pressed)

	if btn_toggle_notifications != null and not btn_toggle_notifications.pressed.is_connected(_on_btn_toggle_notifications_pressed):
		btn_toggle_notifications.pressed.connect(_on_btn_toggle_notifications_pressed)
	_refresh_notifications_button()
	if btn_privacy_policy != null and not btn_privacy_policy.pressed.is_connected(_on_btn_privacy_pressed):
		btn_privacy_policy.pressed.connect(_on_btn_privacy_pressed)
	if btn_terms_eula != null and not btn_terms_eula.pressed.is_connected(_on_btn_eula_pressed):
		btn_terms_eula.pressed.connect(_on_btn_eula_pressed)
	if btn_support != null and not btn_support.pressed.is_connected(_on_btn_support_pressed):
		btn_support.pressed.connect(_on_btn_support_pressed)
	if btn_clear_blocked != null and not btn_clear_blocked.pressed.is_connected(_on_btn_clear_blocked_pressed):
		btn_clear_blocked.pressed.connect(_on_btn_clear_blocked_pressed)
	_style_legal_buttons()
	_refresh_blocked_button()
	_setup_language_selector()
	var lm = _localization()
	if lm != null and not lm.locale_changed.is_connected(_on_locale_changed):
		lm.locale_changed.connect(_on_locale_changed)


func _localization():
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/LocalizationManager")


func _setup_language_selector() -> void:
	if language_option == null:
		return
	var lm = _localization()
	if lm == null:
		return
	language_option.clear()
	var locales: Array = lm.get_supported_locales()
	for i in range(locales.size()):
		var code := str(locales[i])
		language_option.add_item(lm.get_locale_label(code), i)
		language_option.set_item_metadata(i, code)
	_sync_language_selector()
	if not language_option.item_selected.is_connected(_on_language_selected):
		language_option.item_selected.connect(_on_language_selected)


func _sync_language_selector() -> void:
	if language_option == null:
		return
	var lm = _localization()
	if lm == null:
		return
	var current: String = str(lm.get_locale())
	for i in range(language_option.item_count):
		if str(language_option.get_item_metadata(i)) == current:
			language_option.select(i)
			return


func _on_language_selected(index: int) -> void:
	if language_option == null:
		return
	var lm = _localization()
	if lm == null:
		return
	var code := str(language_option.get_item_metadata(index))
	if code.is_empty() or code == str(lm.get_locale()):
		return
	lm.set_locale(code)


func _on_locale_changed(_code: String) -> void:
	_refresh_account_info()
	_refresh_notifications_button()
	_refresh_blocked_button()
	_sync_language_selector()


func _sync_layout_bounds() -> void:
	var gs := _autoload("GameState")
	var has_village := (gs != null and gs.has_method("has_active_village") and bool(gs.call("has_active_village")))
	var top_y := 16.0
	var gc := _autoload("GameConfig")
	var safe_top := float(gc.call("get_ios_safe_top")) if (gc != null and gc.has_method("get_ios_safe_top")) else 0.0

	if resource_bar != null:
		resource_bar.visible = has_village
		if has_village:
			var bar_h := 116.0
			if resource_bar.has_method("get_bar_height"):
				bar_h = float(resource_bar.call("get_bar_height"))
			elif resource_bar.size.y > 0.0:
				bar_h = resource_bar.size.y
			top_y = bar_h + 10.0
		else:
			top_y = maxf(24.0, safe_top + 14.0)
	else:
		top_y = maxf(24.0, safe_top + 14.0)

	var hdr_h := 88.0
	if header_panel != null:
		header_panel.offset_top = top_y
		header_panel.offset_bottom = top_y + hdr_h

	if scroll_center != null:
		scroll_center.offset_top = top_y + hdr_h + 14.0
		scroll_center.offset_bottom = -258.0 if (bottom_nav != null and bottom_nav.visible) else -28.0


func _open_legal_page(page_key: String) -> void:
	var lm = get_node_or_null("/root/LocalizationManager")
	var url: String = lm.get_legal_url(page_key) if lm and lm.has_method("get_legal_url") else ("https://tahtkilic.vercel.app/%s" % page_key)
	OS.shell_open(url)


func _on_btn_privacy_pressed() -> void:
	_open_legal_page("privacy")


func _on_btn_eula_pressed() -> void:
	_open_legal_page("terms")


func _on_btn_support_pressed() -> void:
	_open_legal_page("support")


func _on_btn_clear_blocked_pressed() -> void:
	var gs := _autoload("GameState")
	if gs == null or typeof(gs.get("player")) != TYPE_DICTIONARY:
		return
	var p: Dictionary = gs.get("player")
	var blocked: Array = p.get("blocked_players", []) as Array
	if blocked.is_empty():
		return
	p["blocked_players"] = []
	var sm := _autoload("SaveManager")
	if sm != null and sm.has_method("save_game"):
		sm.call("save_game")
	_refresh_blocked_button()


func _refresh_blocked_button() -> void:
	if btn_clear_blocked == null:
		return
	var gs := _autoload("GameState")
	var count := 0
	if gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		var p: Dictionary = gs.get("player")
		var arr = p.get("blocked_players", [])
		if typeof(arr) == TYPE_ARRAY:
			count = (arr as Array).size()
	btn_clear_blocked.text = (tr("settings.blocked.none") if count == 0 else tr("settings.blocked.clear")) % count
	btn_clear_blocked.disabled = (count == 0)


func _style_legal_buttons() -> void:
	for b in [btn_privacy_policy, btn_terms_eula, btn_support, btn_clear_blocked]:
		if b == null:
			continue
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.09, 0.16, 0.94)
		sb.border_color = Color(0.62, 0.49, 0.25, 0.85)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(10)
		b.add_theme_stylebox_override("normal", sb)
		var sb_h := sb.duplicate() as StyleBoxFlat
		sb_h.bg_color = Color(0.17, 0.14, 0.24, 0.98)
		sb_h.border_color = Color(0.90, 0.75, 0.38, 0.95)
		b.add_theme_stylebox_override("hover", sb_h)
		b.add_theme_stylebox_override("pressed", sb_h)
		b.add_theme_color_override("font_color", Color(0.94, 0.88, 0.70))
		b.add_theme_color_override("font_disabled_color", Color(0.55, 0.52, 0.48))


func _refresh_account_info() -> void:
	if account_info_lbl == null:
		return
	var auth := _autoload("AuthManager")
	var gs := _autoload("GameState")
	var wm := _autoload("WorldManager")

	var is_guest := true
	var p_name := tr("settings.account.guest_lord")
	var prov_str := tr("settings.account.local_session")
	var is_logged := false
	if auth != null:
		is_logged = bool(auth.get("is_logged_in"))
		var dn := str(auth.get("display_name")).strip_edges()
		if not dn.is_empty():
			p_name = dn
			is_guest = false
		var pv := str(auth.get("auth_provider")).strip_edges().to_lower()
		if pv == "apple":
			prov_str = tr("settings.account.provider_apple")
		elif pv == "google":
			prov_str = tr("settings.account.provider_google")

	if is_guest and gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		var gp: String = str((gs.get("player") as Dictionary).get("name", "")).strip_edges()
		if not gp.is_empty():
			p_name = gp

	var wid := int(wm.get("current_world_id")) if wm != null and wm.get("current_world_id") != null else 1
	var v_text := tr("settings.account.active_village_none")
	var v_count := 0
	if gs != null and gs.has_method("get_player_villages"):
		var pv_list: Array = gs.call("get_player_villages")
		v_count = pv_list.size()
	if gs != null and gs.has_method("get_active_village"):
		var av: Dictionary = gs.call("get_active_village")
		if not av.is_empty():
			v_text = tr("settings.account.active_village") % [
				str(av.get("name", tr("settings.account.default_capital"))),
				int(av.get("x", 0)),
				int(av.get("y", 0)),
				maxi(1, v_count),
			]

	account_info_lbl.text = tr("settings.account.summary") % [p_name, prov_str, wid, v_text]
	if btn_logout != null:
		btn_logout.visible = is_logged


func _style_btn(btn: Button, bg: Color, border: Color, font_col: Color = Color(0.99, 0.96, 0.88)) -> void:
	if btn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(0, 2)

	var sb_hov := sb.duplicate() as StyleBoxFlat
	sb_hov.bg_color = bg.lightened(0.12)
	sb_hov.border_color = border.lightened(0.18)

	var sb_dis := sb.duplicate() as StyleBoxFlat
	sb_dis.bg_color = bg.darkened(0.35)
	sb_dis.border_color = border.darkened(0.35)

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_hov)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_font_override("font", FontNunitoBold)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.63, 0.60))
	btn.add_theme_constant_override("outline_size", 2)
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05, 0.95))


func _apply_royal_styles() -> void:
	_style_btn(btn_logout, Color(0.24, 0.20, 0.30, 0.98), Color(0.76, 0.62, 0.32, 0.90))
	_style_btn(btn_back, Color(0.14, 0.38, 0.22, 0.98), Color(0.46, 0.84, 0.54, 0.95))
	_style_btn(btn_main_menu, Color(0.15, 0.20, 0.34, 0.98), Color(0.68, 0.76, 0.94, 0.88))
	_style_btn(btn_delete_account, Color(0.48, 0.11, 0.13, 0.98), Color(0.94, 0.34, 0.34, 0.96), Color(1.0, 0.92, 0.90))


func _refresh_notifications_button() -> void:
	if btn_toggle_notifications == null:
		return
	if OS.has_feature("web"):
		var n_card: Node = btn_toggle_notifications
		while n_card != null and str(n_card.name) != "NotificationsCard":
			n_card = n_card.get_parent()
		if n_card is CanvasItem:
			(n_card as CanvasItem).visible = false
		return
	var nm := _autoload("NotificationManager")
	var enabled := true
	if nm != null and nm.has_method("is_notifications_enabled"):
		enabled = bool(nm.call("is_notifications_enabled"))
	if enabled:
		btn_toggle_notifications.text = tr("settings.notifications.enabled")
		_style_btn(btn_toggle_notifications, Color(0.14, 0.42, 0.24, 0.98), Color(0.46, 0.88, 0.56, 0.95))
	else:
		btn_toggle_notifications.text = tr("settings.notifications.disabled")
		_style_btn(btn_toggle_notifications, Color(0.28, 0.16, 0.18, 0.98), Color(0.76, 0.46, 0.44, 0.90))
	btn_toggle_notifications.add_theme_font_size_override("font_size", 22)


func _on_btn_toggle_notifications_pressed() -> void:
	var nm := _autoload("NotificationManager")
	var cur := true
	if nm != null and nm.has_method("is_notifications_enabled"):
		cur = bool(nm.call("is_notifications_enabled"))
	if nm != null and nm.has_method("set_notifications_enabled"):
		nm.call("set_notifications_enabled", not cur)
	_refresh_notifications_button()


func _on_btn_logout_pressed() -> void:
	var auth := _autoload("AuthManager")
	if auth != null and auth.has_method("logout"):
		auth.call("logout")
	get_tree().change_scene_to_file("res://scenes/VillageSelect.tscn")


func _on_btn_back_pressed() -> void:
	var gs := _autoload("GameState")
	if gs != null and gs.has_method("has_active_village") and bool(gs.call("has_active_village")):
		get_tree().change_scene_to_file("res://scenes/Village.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/VillageSelect.tscn")


func _on_btn_main_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/VillageSelect.tscn")


func _on_btn_delete_account_pressed() -> void:
	_show_delete_account_modal()


func _show_delete_account_modal() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.current_scene if tree.current_scene != null else tree.root
	if root == null:
		return
	if is_instance_valid(_delete_modal):
		var old_m := _delete_modal
		_delete_modal = null
		if old_m.get_parent() != null:
			old_m.get_parent().remove_child(old_m)
		old_m.queue_free()

	var layer := CanvasLayer.new()
	layer.name = "DeleteAccountConfirmModal"
	layer.layer = 160
	_delete_modal = layer
	root.add_child(layer)

	var close_modal := func():
		if _delete_modal == layer:
			_delete_modal = null
		if is_instance_valid(layer):
			layer.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.04, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(740, 0)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.11, 0.07, 0.09, 0.99)
	csb.border_color = Color(0.92, 0.30, 0.30, 0.98)
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(20)
	csb.set_content_margin_all(28)
	csb.shadow_color = Color(0, 0, 0, 0.65)
	csb.shadow_size = 0
	card.add_theme_stylebox_override("panel", csb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	card.add_child(vb)

	var title := Label.new()
	title.text = tr("settings.delete.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", FontCinzelBold)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.56, 0.50))
	vb.add_child(title)

	var body := Label.new()
	body.text = tr("settings.delete.body")
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(660, 0)
	body.add_theme_font_override("font", FontNunitoSemiBold)
	body.add_theme_font_size_override("font_size", 23)
	body.add_theme_color_override("font_color", Color(0.95, 0.91, 0.88))
	vb.add_child(body)

	var status_lbl := Label.new()
	status_lbl.text = ""
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_lbl.add_theme_font_override("font", FontNunitoBold)
	status_lbl.add_theme_font_size_override("font_size", 22)
	status_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
	vb.add_child(status_lbl)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)

	var cancel_btn := Button.new()
	cancel_btn.text = tr("settings.delete.cancel")
	cancel_btn.custom_minimum_size = Vector2(240, 68)
	_style_btn(cancel_btn, Color(0.20, 0.19, 0.26, 0.98), Color(0.66, 0.60, 0.48, 0.90))
	cancel_btn.add_theme_font_size_override("font_size", 24)
	cancel_btn.pressed.connect(close_modal)
	hb.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = tr("settings.delete.confirm")
	confirm_btn.custom_minimum_size = Vector2(280, 68)
	_style_btn(confirm_btn, Color(0.62, 0.12, 0.14, 0.99), Color(1.0, 0.42, 0.40, 1.0))
	confirm_btn.add_theme_font_size_override("font_size", 24)
	hb.add_child(confirm_btn)

	confirm_btn.pressed.connect(func():
		cancel_btn.disabled = true
		confirm_btn.disabled = true
		confirm_btn.text = tr("settings.delete.deleting_button")
		status_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
		status_lbl.text = tr("settings.delete.deleting_status")

		var wm := _autoload("WorldManager")
		if wm != null:
			wm.set("_suppress_reset_save", true)

		var finalize_local_wipe := func():
			var auth := _autoload("AuthManager")
			if auth != null and auth.has_method("clear_all_account_data"):
				auth.call("clear_all_account_data")
			if wm != null and wm.has_method("wipe_all_local_data"):
				wm.call("wipe_all_local_data")
			close_modal.call()
			if is_inside_tree() and get_tree() != null:
				get_tree().change_scene_to_file("res://scenes/VillageSelect.tscn")

		var net := _autoload("NetworkManager")
		if net != null and net.has_method("delete_account_online"):
			net.call("delete_account_online", func(ok: bool, res_data: Dictionary):
				if not is_instance_valid(layer):
					return
				if ok:
					finalize_local_wipe.call()
				else:
					if wm != null:
						wm.set("_suppress_reset_save", false)
					cancel_btn.disabled = false
					confirm_btn.disabled = false
					confirm_btn.text = tr("settings.delete.confirm")
					status_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.40))
					var det := str(res_data.get("detail", "")).strip_edges()
					status_lbl.text = det if not det.is_empty() else tr("settings.delete.server_error")
			)
		else:
			finalize_local_wipe.call()
	)
