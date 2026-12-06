extends CanvasLayer
## UpdateManager — Zorunlu Uygulama Güncelleme Denetleyicisi.
##
## Sunucu (/api/app/version) veya Apple App Store (iTunes Lookup) üzerinde
## daha yeni bir sürüm yayınlandığında kapatılamayan tam ekran uyarı gösterir ve
## "Güncelle" butonuna basıldığında doğrudan App Store sayfasını açar.

const GameConfigScript := preload("res://autoload/GameConfig.gd")
const FontCinzelBold := preload("res://assets/fonts/Cinzel-Bold.ttf")
const FontNunitoBold := preload("res://assets/fonts/Nunito-Bold.ttf")
const FontNunitoSemiBold := preload("res://assets/fonts/Nunito-SemiBold.ttf")
const TexAppIcon := preload("res://assets/icons/app_icon_1024.png")

const CHECK_COOLDOWN_SEC := 30.0
const ITUNES_LOOKUP_URL := "https://itunes.apple.com/lookup?bundleId=com.tahtkilic.kingsage2"

signal force_update_triggered(info: Dictionary)

var force_enable_in_headless: bool = false
var is_blocking_update: bool = false
var last_remote_info: Dictionary = {}
var last_opened_store_url: String = ""

var _ui_built: bool = false
var _overlay: Control
var _title_lbl: Label
var _desc_lbl: Label
var _version_lbl: Label
var _update_btn: Button

var _http_req: HTTPRequest = null
var _checking: bool = false
var _last_check_unix: float = -100.0
var _app_store_url: String = GameConfigScript.APP_STORE_URL
var _app_store_native_url: String = GameConfigScript.APP_STORE_NATIVE_URL
var _required_ver_str: String = ""


func _ready() -> void:
	layer = 250
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_overlay.hide()
	var loop := Engine.get_main_loop()
	if loop is SceneTree and (loop as SceneTree).root != null:
		var loc := (loop as SceneTree).root.get_node_or_null("LocalizationManager")
		if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
			loc.connect("locale_changed", _on_locale_changed)
	if DisplayServer.get_name() != "headless" or force_enable_in_headless:
		call_deferred("_schedule_initial_check")


func _schedule_initial_check() -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(0.8).timeout
	if is_inside_tree():
		check_for_update_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if DisplayServer.get_name() != "headless" or force_enable_in_headless:
			var now_mono := Time.get_ticks_msec() / 1000.0
			if (now_mono - _last_check_unix) >= CHECK_COOLDOWN_SEC:
				call_deferred("check_for_update_now")


func _input(event: InputEvent) -> void:
	if not is_blocking_update:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.pressed and (ek.keycode == KEY_ESCAPE or ek.keycode == KEY_BACK):
			get_viewport().set_input_as_handled()


func _on_locale_changed(_loc: String = "") -> void:
	_apply_locale()


func _apply_locale() -> void:
	if not _ui_built:
		return
	if _title_lbl != null:
		_title_lbl.text = tr("update.force.title")
	if _desc_lbl != null:
		_desc_lbl.text = tr("update.force.desc")
	if _version_lbl != null:
		var cur_s := "%s (%d)" % [GameConfigScript.CLIENT_APP_VERSION, GameConfigScript.CLIENT_BUILD_NUMBER]
		var req_s := _required_ver_str if not _required_ver_str.is_empty() else GameConfigScript.CLIENT_APP_VERSION
		_version_lbl.text = tr("update.force.version_fmt") % [cur_s, req_s]
	if _update_btn != null:
		_update_btn.text = tr("update.force.btn")


static func is_update_required(remote_info: Dictionary, current_version: String, current_build: int) -> bool:
	if typeof(remote_info) != TYPE_DICTIONARY or remote_info.is_empty():
		return false
	if remote_info.has("force_update") and not bool(remote_info.get("force_update", true)):
		return false
	var min_ver := str(remote_info.get("min_version", "")).strip_edges()
	var latest_ver := str(remote_info.get("latest_version", "")).strip_edges()
	var min_build := int(remote_info.get("min_build", 0))
	if not min_ver.is_empty() and GameConfigScript.compare_semver(current_version, min_ver) < 0:
		return true
	if not latest_ver.is_empty() and GameConfigScript.compare_semver(current_version, latest_ver) < 0:
		return true
	if min_build > 0 and current_build < min_build:
		return true
	return false


func apply_remote_version_info(remote_info: Dictionary) -> bool:
	if typeof(remote_info) != TYPE_DICTIONARY or remote_info.is_empty():
		return false
	last_remote_info = remote_info.duplicate(true)
	var u_web := str(remote_info.get("app_store_url", "")).strip_edges()
	if not u_web.is_empty():
		_app_store_url = u_web
	var u_nat := str(remote_info.get("app_store_native_url", "")).strip_edges()
	if not u_nat.is_empty():
		_app_store_native_url = u_nat

	var need := is_update_required(remote_info, GameConfigScript.CLIENT_APP_VERSION, GameConfigScript.CLIENT_BUILD_NUMBER)
	if need:
		var lv := str(remote_info.get("latest_version", remote_info.get("min_version", GameConfigScript.CLIENT_APP_VERSION))).strip_edges()
		var lb := int(remote_info.get("latest_build", remote_info.get("min_build", 0)))
		_required_ver_str = ("%s (%d)" % [lv, lb]) if lb > 0 else lv
		show_blocking_update()
		force_update_triggered.emit(last_remote_info)
		return true
	return false


func show_blocking_update() -> void:
	_build_ui()
	is_blocking_update = true
	_apply_locale()
	if _overlay != null:
		_overlay.show()


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	_overlay = Control.new()
	_overlay.name = "ForceUpdateOverlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.hide()
	add_child(_overlay)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.02, 0.05, 0.94)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(bg)

	var pc := PanelContainer.new()
	pc.name = "ForceUpdateCard"
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.offset_left = -430
	pc.offset_top = -390
	pc.offset_right = 430
	pc.offset_bottom = 390
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.09, 0.08, 0.14, 0.99)
	card_sb.border_color = Color(0.95, 0.78, 0.34, 0.98)
	card_sb.set_border_width_all(3)
	card_sb.set_corner_radius_all(24)
	card_sb.set_content_margin_all(28)
	pc.add_theme_stylebox_override("panel", card_sb)
	_overlay.add_child(pc)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 20)
	pc.add_child(vb)

	var ico_wrap := PanelContainer.new()
	ico_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ic_sb := StyleBoxFlat.new()
	ic_sb.bg_color = Color(0.14, 0.11, 0.18, 1.0)
	ic_sb.border_color = Color(0.96, 0.78, 0.36, 0.95)
	ic_sb.set_border_width_all(3)
	ic_sb.set_corner_radius_all(26)
	ic_sb.set_content_margin_all(6)
	ico_wrap.add_theme_stylebox_override("panel", ic_sb)
	vb.add_child(ico_wrap)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(148, 148)
	ico.texture = TexAppIcon
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico_wrap.add_child(ico)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_override("font", FontCinzelBold)
	_title_lbl.add_theme_font_size_override("font_size", 36)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	vb.add_child(_title_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.add_theme_font_override("font", FontNunitoSemiBold)
	_desc_lbl.add_theme_font_size_override("font_size", 24)
	_desc_lbl.add_theme_color_override("font_color", Color(0.92, 0.93, 0.97))
	vb.add_child(_desc_lbl)

	var v_badge := PanelContainer.new()
	v_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var vb_sb := StyleBoxFlat.new()
	vb_sb.bg_color = Color(0.06, 0.10, 0.18, 0.95)
	vb_sb.border_color = Color(0.38, 0.56, 0.84, 0.82)
	vb_sb.set_border_width_all(2)
	vb_sb.set_corner_radius_all(12)
	vb_sb.content_margin_left = 18; vb_sb.content_margin_right = 18
	vb_sb.content_margin_top = 8; vb_sb.content_margin_bottom = 8
	v_badge.add_theme_stylebox_override("panel", vb_sb)
	vb.add_child(v_badge)

	_version_lbl = Label.new()
	_version_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_version_lbl.add_theme_font_override("font", FontNunitoBold)
	_version_lbl.add_theme_font_size_override("font_size", 22)
	_version_lbl.add_theme_color_override("font_color", Color(0.70, 0.90, 1.0))
	v_badge.add_child(_version_lbl)

	# Yalnızca Güncelle butonu vardır — kapatma/atlama butonu kesinlikle yoktur
	_update_btn = Button.new()
	_update_btn.name = "BtnForceUpdate"
	_update_btn.custom_minimum_size = Vector2(540, 98)
	_update_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_update_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_update_btn.add_theme_font_override("font", FontNunitoBold)
	_update_btn.add_theme_font_size_override("font_size", 30)
	_update_btn.add_theme_color_override("font_color", Color.WHITE)
	var b_sb := StyleBoxFlat.new()
	b_sb.bg_color = Color(0.11, 0.52, 0.30, 1.0)
	b_sb.border_color = Color(0.50, 0.96, 0.64, 1.0)
	b_sb.set_border_width_all(3)
	b_sb.border_width_bottom = 6
	b_sb.set_corner_radius_all(18)
	var b_hov := b_sb.duplicate() as StyleBoxFlat
	b_hov.bg_color = b_sb.bg_color.lightened(0.12)
	var b_prs := b_sb.duplicate() as StyleBoxFlat
	b_prs.bg_color = b_sb.bg_color.darkened(0.14)
	_update_btn.add_theme_stylebox_override("normal", b_sb)
	_update_btn.add_theme_stylebox_override("hover", b_hov)
	_update_btn.add_theme_stylebox_override("pressed", b_prs)
	_update_btn.pressed.connect(_on_update_pressed)
	vb.add_child(_update_btn)

	_apply_locale()


func _on_update_pressed() -> void:
	var target_url := _app_store_native_url if OS.get_name() == "iOS" else _app_store_url
	last_opened_store_url = target_url
	if DisplayServer.get_name() == "headless":
		return
	var err := OS.shell_open(target_url)
	if err != OK and target_url != _app_store_url:
		last_opened_store_url = _app_store_url
		OS.shell_open(_app_store_url)


func check_for_update_now() -> void:
	if _checking or not is_inside_tree():
		return
	if DisplayServer.get_name() == "headless" and not force_enable_in_headless:
		return
	var net := get_tree().root.get_node_or_null("NetworkManager") if get_tree() != null else null
	if net == null:
		return
	var srv_url := str(net.get("server_url")).strip_edges().trim_suffix("/")
	if srv_url.is_empty():
		return
	_last_check_unix = Time.get_ticks_msec() / 1000.0
	_request_json(srv_url + "/api/app/version?platform=ios", "_on_backend_version_resp")


func _request_json(url: String, cb_method: String) -> void:
	if _checking or not is_inside_tree():
		return
	_checking = true
	if _http_req != null and is_instance_valid(_http_req):
		_http_req.queue_free()
	_http_req = HTTPRequest.new()
	_http_req.timeout = 5.0
	add_child(_http_req)
	_http_req.request_completed.connect(Callable(self, cb_method), CONNECT_ONE_SHOT)
	var err := _http_req.request(url, ["Accept: application/json"], HTTPClient.METHOD_GET)
	if err != OK:
		_checking = false


func _on_backend_version_resp(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_checking = false
	var triggered := false
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY and bool((parsed as Dictionary).get("ok", false)):
			triggered = apply_remote_version_info(parsed as Dictionary)
	if not triggered and OS.get_name() == "iOS":
		_request_json(ITUNES_LOOKUP_URL, "_on_itunes_lookup_resp")


func _on_itunes_lookup_resp(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_checking = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		return
	var parsed = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var results = (parsed as Dictionary).get("results", [])
	if typeof(results) != TYPE_ARRAY or (results as Array).is_empty():
		return
	var first = (results as Array)[0]
	if typeof(first) != TYPE_DICTIONARY:
		return
	var store_ver := str((first as Dictionary).get("version", "")).strip_edges()
	var track_url := str((first as Dictionary).get("trackViewUrl", "")).strip_edges()
	if store_ver.is_empty():
		return
	apply_remote_version_info({
		"ok": true,
		"min_version": store_ver,
		"latest_version": store_ver,
		"min_build": 0,
		"force_update": true,
		"app_store_url": track_url if not track_url.is_empty() else GameConfigScript.APP_STORE_URL,
		"app_store_native_url": GameConfigScript.APP_STORE_NATIVE_URL,
	})
