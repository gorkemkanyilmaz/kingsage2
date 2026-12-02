extends Control
## BuildingView — King's Age Orijinal Tarzı Profesyonel 2.5D Köy Binası Hotspot ve Büyük Belirgin Seviye Plaketi.

signal clicked()
signal dragged(relative_delta: Vector2)

const Palette := preload("res://themes/Palette.gd")

class PolygonHitButton extends Button:
	var click_polygon: PackedVector2Array = []
	var building_view: Control = null

	func _has_point(point: Vector2) -> bool:
		if building_view != null:
			if building_view._level_badge != null and building_view._level_badge.visible and building_view._level_badge.get_rect().has_point(point):
				return true
			if building_view._name_plate != null and building_view._name_plate.visible and building_view._name_plate.get_rect().has_point(point):
				return true
		if click_polygon.is_empty():
			return Rect2(Vector2.ZERO, size).has_point(point)
		return Geometry2D.is_point_in_polygon(point, click_polygon)


var building_key: String = ""
var building_name: String = ""
var current_level: int = 0
var is_locked: bool = false
var is_upgrading: bool = false
var custom_badge_offset: Vector2 = Vector2(-1, -1)
var click_polygon: PackedVector2Array = []

# Sürükleme / Tıklama Ayrımı (Mobilde harita kaydırırken bina paneli kazara açılmasın)
const DRAG_CANCEL_PX := 10.0
var _mouse_press_pos := Vector2.ZERO
var _mouse_drag_accum := 0.0
var _touch_press_pos := Vector2.ZERO
var _press_screen_pos := Vector2.ZERO
var _touch_drag_accum := 0.0
var _touch_id: int = -1
var _is_dragging := false
var _press_cancelled := false
var _touch_active := false
var _mouse_active := false
var _last_touch_ms: int = -10000
var _last_click_frame: int = -1

# Düğümler
var _btn: Button
var _hover_highlight: Panel
var _sprite: TextureRect # Geriye dönük uyumluluk için var, boş bırakılır
var _name_plate: PanelContainer
var _name_label: Label
var _level_badge: PanelContainer
var _badge_label: Label

# İnşaat Düğümleri
var _scaffold_panel: Panel
var _hammer_icon: Label
var _hammer_tween: Tween
var _progress_bar: ProgressBar
var _countdown_pill: PanelContainer
var _countdown_label: Label
var _level_up_popup: Node = null
var _level_up_tween: Tween = null
var _cached_badge_state: String = ""
var _cached_badge_sb: StyleBoxFlat = null
var _cached_name_sb: StyleBoxFlat = null
var _last_visual_mode: int = -1
var _last_visual_level: int = -1
var _last_rem_seconds: int = -1
var _last_progress_int: int = -1

static var _sb_badge_by_mode: Dictionary = {}
static var _sb_name_by_mode: Dictionary = {}


static func _ensure_shared_badge_styles() -> void:
	if not _sb_badge_by_mode.is_empty():
		return
	var specs := {
		0: [Color(0.96, 0.68, 0.18, 0.98), Color(1.0, 0.94, 0.55, 1.0)],
		1: [Color(0.99, 0.98, 0.95, 0.96), Color(0.42, 0.32, 0.18, 0.95)],
		2: [Color(0.18, 0.16, 0.14, 0.94), Color(0.55, 0.48, 0.38, 0.90)],
		3: [Color(0.18, 0.46, 0.76, 0.96), Color(0.60, 0.85, 1.0, 1.0)],
	}
	for m in specs.keys():
		var pair: Array = specs[m]
		var b_sb := StyleBoxFlat.new()
		b_sb.set_corner_radius_all(6)
		b_sb.content_margin_left = 8
		b_sb.content_margin_right = 8
		b_sb.content_margin_top = 4
		b_sb.content_margin_bottom = 4
		b_sb.shadow_size = 0
		b_sb.bg_color = pair[0]
		b_sb.border_color = pair[1]
		b_sb.set_border_width_all(2)
		b_sb.border_width_bottom = 3
		_sb_badge_by_mode[m] = b_sb

		var n_sb := StyleBoxFlat.new()
		n_sb.set_corner_radius_all(6)
		n_sb.content_margin_left = 12
		n_sb.content_margin_right = 12
		n_sb.content_margin_top = 3
		n_sb.content_margin_bottom = 3
		n_sb.shadow_size = 0
		n_sb.bg_color = pair[0]
		n_sb.border_color = pair[1]
		n_sb.set_border_width_all(2)
		n_sb.border_width_bottom = 3
		_sb_name_by_mode[m] = n_sb


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _hammer_tween != null and _hammer_tween.is_valid():
			_hammer_tween.pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if is_upgrading:
			if _hammer_tween != null and _hammer_tween.is_valid():
				_hammer_tween.play()
			else:
				_start_hammer_anim()


func _exit_tree() -> void:
	_stop_hammer_anim()
	if _level_up_tween != null and _level_up_tween.is_valid():
		_level_up_tween.kill()
		_level_up_tween = null
	if _level_up_popup != null and is_instance_valid(_level_up_popup):
		_level_up_popup.queue_free()
		_level_up_popup = null


func _init() -> void:
	custom_minimum_size = Vector2.ZERO
	size = Vector2(100, 100)
	mouse_filter = MOUSE_FILTER_PASS
	resized.connect(_update_button_size)


func _ready() -> void:
	_build_ui()
	var loc_mgr := get_node_or_null("/root/LocalizationManager")
	if loc_mgr != null and loc_mgr.has_signal("locale_changed") and not loc_mgr.locale_changed.is_connected(_on_locale_changed):
		loc_mgr.locale_changed.connect(_on_locale_changed)


func _on_locale_changed(_locale: String) -> void:
	if _badge_label == null:
		return
	if _last_visual_mode == 0:
		_badge_label.text = "🔨%d" % (current_level + 1)
	elif _last_visual_mode == 1:
		_badge_label.text = tr("village.level_short") % current_level


func _build_ui() -> void:
	if _btn != null:
		return

	# 1. Fare Üzerine Gelince (Hover) Şeffaf Vurgu Paneli (sarı kare gizlendi)
	_hover_highlight = Panel.new()
	_hover_highlight.anchors_preset = PRESET_FULL_RECT
	_hover_highlight.size = size
	_hover_highlight.mouse_filter = MOUSE_FILTER_IGNORE
	var h_sb := StyleBoxEmpty.new()
	_hover_highlight.add_theme_stylebox_override("panel", h_sb)
	_hover_highlight.hide()
	add_child(_hover_highlight)

	# 2. Kukla Sprite (Kod uyumluluğu)
	_sprite = TextureRect.new()
	_sprite.mouse_filter = MOUSE_FILTER_IGNORE
	_sprite.visible = false
	add_child(_sprite)

	# 3. İskele (Geriye uyumluluk)
	_scaffold_panel = Panel.new()
	_scaffold_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_scaffold_panel.visible = false
	add_child(_scaffold_panel)

	# 4. İnşaat Çekici (🔨)
	_hammer_icon = Label.new()
	_hammer_icon.text = "🔨"
	_hammer_icon.add_theme_font_size_override("font_size", 30)
	_hammer_icon.position = Vector2(size.x - 52, -26)
	_hammer_icon.pivot_offset = Vector2(14, 26)
	_hammer_icon.mouse_filter = MOUSE_FILTER_IGNORE
	_hammer_icon.hide()
	add_child(_hammer_icon)

	# 5. Mini İnşaat İlerleme Çubuğu ve Kalan Süre
	_progress_bar = ProgressBar.new()
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size = Vector2(114, 10)
	_progress_bar.size = Vector2(114, 10)
	_progress_bar.position = Vector2((size.x - 114.0) * 0.5, size.y - 12.0)
	_progress_bar.mouse_filter = MOUSE_FILTER_IGNORE
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.08, 0.06, 0.05, 0.94)
	pb_bg.border_color = Color(0.84, 0.68, 0.30, 0.94)
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(5)
	var pb_fg := StyleBoxFlat.new()
	pb_fg.bg_color = Color(0.96, 0.72, 0.20, 1.0)
	pb_fg.border_color = Color(1.0, 0.90, 0.52, 0.95)
	pb_fg.border_width_top = 1
	pb_fg.set_corner_radius_all(5)
	_progress_bar.add_theme_stylebox_override("background", pb_bg)
	_progress_bar.add_theme_stylebox_override("fill", pb_fg)
	_progress_bar.hide()
	add_child(_progress_bar)

	_countdown_pill = PanelContainer.new()
	_countdown_pill.custom_minimum_size = Vector2(120, 28)
	_countdown_pill.size = Vector2(120, 28)
	_countdown_pill.position = Vector2((size.x - 120.0) * 0.5, size.y - 44.0)
	_countdown_pill.mouse_filter = MOUSE_FILTER_IGNORE
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.06, 0.05, 0.08, 0.94)
	pill_sb.border_color = Color(0.95, 0.78, 0.34, 0.96)
	pill_sb.set_border_width_all(2)
	pill_sb.set_corner_radius_all(8)
	pill_sb.content_margin_left = 8.0
	pill_sb.content_margin_right = 8.0
	pill_sb.content_margin_top = 2.0
	pill_sb.content_margin_bottom = 2.0
	_countdown_pill.add_theme_stylebox_override("panel", pill_sb)
	_countdown_pill.hide()
	add_child(_countdown_pill)

	_countdown_label = Label.new()
	_countdown_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var nunito_bold: Font = ResourceLoader.load("res://assets/fonts/Nunito-Bold.ttf") as Font
	if nunito_bold != null:
		_countdown_label.add_theme_font_override("font", nunito_bold)
	_countdown_label.add_theme_font_size_override("font_size", 21)
	_countdown_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.56))
	_countdown_label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05, 0.98))
	_countdown_label.add_theme_constant_override("outline_size", 2)
	_countdown_label.mouse_filter = MOUSE_FILTER_IGNORE
	_countdown_pill.add_child(_countdown_label)

	# 6. King's Age Tarzı: BÜYÜK, NET, OKUNAKLI SEVİYE PLAKETİ (76x40 px)
	_level_badge = PanelContainer.new()
	_level_badge.custom_minimum_size = Vector2(76, 40)
	_level_badge.size = Vector2(76, 40)
	_level_badge.mouse_filter = MOUSE_FILTER_IGNORE

	_badge_label = Label.new()
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge_label.add_theme_font_override("font", preload("res://assets/fonts/Nunito-Bold.ttf"))
	_badge_label.add_theme_font_size_override("font_size", 22)
	_badge_label.text = tr("village.level_short") % 1
	_level_badge.add_child(_badge_label)
	add_child(_level_badge)

	# 7. Seviye / Kilit Rozetinin Hemen Üstünde BÜYÜK VE NET Arka Planlı Bina İsmi
	_name_plate = PanelContainer.new()
	_name_plate.mouse_filter = MOUSE_FILTER_IGNORE

	_name_label = Label.new()
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.add_theme_font_override("font", preload("res://assets/fonts/Nunito-Bold.ttf"))
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.mouse_filter = MOUSE_FILTER_IGNORE
	_name_label.text = building_name
	_name_plate.add_child(_name_label)
	add_child(_name_plate)
	_update_badge_position()

	# 8. Binanın Tüm Alanını Kapsayan Şeffaf Tıklama Butonu
	_btn = PolygonHitButton.new()
	_btn.flat = true
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_sb := StyleBoxEmpty.new()
	_btn.add_theme_stylebox_override("normal", empty_sb)
	_btn.add_theme_stylebox_override("hover", empty_sb)
	_btn.add_theme_stylebox_override("pressed", empty_sb)
	_btn.add_theme_stylebox_override("disabled", empty_sb)
	_btn.add_theme_stylebox_override("focus", empty_sb)

	# Dokunmatik + fare sürükleme ayrımı yalnızca _on_btn_gui_input üzerinden yönetilir;
	# _btn.pressed iOS dokunmatik emülasyonunda kaydırma sonrası yanlış tetikleyebildiği için bağlanmaz.
	_btn.gui_input.connect(_on_btn_gui_input)
	_btn.mouse_entered.connect(_on_mouse_entered)
	_btn.mouse_exited.connect(_on_mouse_exited)
	add_child(_btn)
	_update_button_size()

	_update_visuals()


func _has_point(point: Vector2) -> bool:
	if _level_badge != null and _level_badge.visible and _level_badge.get_rect().has_point(point):
		return true
	if _name_plate != null and _name_plate.visible and _name_plate.get_rect().has_point(point):
		return true
	if click_polygon.is_empty():
		return Rect2(Vector2.ZERO, size).has_point(point)
	return Geometry2D.is_point_in_polygon(point, click_polygon)


func _update_button_size() -> void:
	if _btn == null:
		return
	_btn.position = Vector2.ZERO
	_btn.size = size
	_btn.custom_minimum_size = size
	if _btn is PolygonHitButton:
		var phb := _btn as PolygonHitButton
		phb.click_polygon = click_polygon
		phb.building_view = self


func cancel_press() -> void:
	_is_dragging = true
	_press_cancelled = true
	_touch_active = false
	_mouse_active = false
	_touch_id = -1
	_touch_drag_accum = 0.0
	_mouse_drag_accum = 0.0
	if _btn != null:
		_btn.set_pressed_no_signal(false)
		_btn.release_focus()


func _trigger_click() -> void:
	var current_frame := Engine.get_process_frames()
	if current_frame > 0 and current_frame == _last_click_frame:
		return
	_last_click_frame = current_frame
	clicked.emit()


func _to_screen_pos(local_pos: Vector2) -> Vector2:
	if is_inside_tree():
		return get_global_transform_with_canvas() * local_pos
	return local_pos


func _to_screen_delta(local_delta: Vector2) -> Vector2:
	if is_inside_tree():
		return get_global_transform_with_canvas().basis_xform(local_delta)
	return local_delta


func _on_btn_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		_last_touch_ms = Time.get_ticks_msec()
		if st.pressed:
			if _touch_active and st.index != _touch_id:
				cancel_press()
				return
			_touch_active = true
			_touch_id = st.index
			_touch_press_pos = st.position
			_press_screen_pos = _to_screen_pos(st.position)
			_touch_drag_accum = 0.0
			_is_dragging = false
			_press_cancelled = false
		else:
			if _touch_active and st.index == _touch_id:
				var screen_disp := _to_screen_pos(st.position).distance_to(_press_screen_pos)
				var local_disp := st.position.distance_to(_touch_press_pos)
				if not _is_dragging and not _press_cancelled and _touch_drag_accum <= DRAG_CANCEL_PX and screen_disp <= DRAG_CANCEL_PX and local_disp <= DRAG_CANCEL_PX:
					_trigger_click()
			_is_dragging = false
			_press_cancelled = false
			_touch_active = false
			_touch_id = -1
			_touch_drag_accum = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_last_touch_ms = Time.get_ticks_msec()
		if _touch_active and sd.index == _touch_id:
			_touch_drag_accum += _to_screen_delta(sd.relative).length()
			var screen_disp := _to_screen_pos(sd.position).distance_to(_press_screen_pos)
			var local_disp := sd.position.distance_to(_touch_press_pos)
			if _touch_drag_accum > DRAG_CANCEL_PX or screen_disp > DRAG_CANCEL_PX or local_disp > DRAG_CANCEL_PX:
				_is_dragging = true
				_press_cancelled = true
	elif event is InputEventMouseButton:
		if _touch_active or (Time.get_ticks_msec() - _last_touch_ms) < 400:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_mouse_active = true
				_mouse_press_pos = mb.global_position
				_mouse_drag_accum = 0.0
				_is_dragging = false
				_press_cancelled = false
			else:
				var m_disp := (mb.global_position - _mouse_press_pos).length()
				if _mouse_active and not _is_dragging and not _press_cancelled and _mouse_drag_accum <= DRAG_CANCEL_PX and m_disp <= DRAG_CANCEL_PX:
					_trigger_click()
				_is_dragging = false
				_press_cancelled = false
				_mouse_active = false
				_mouse_drag_accum = 0.0
	elif event is InputEventMouseMotion:
		if _touch_active or (Time.get_ticks_msec() - _last_touch_ms) < 400:
			return
		var mm := event as InputEventMouseMotion
		if _mouse_active and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_mouse_drag_accum += mm.relative.length()
			if not _is_dragging and (_mouse_drag_accum > DRAG_CANCEL_PX or (mm.global_position - _mouse_press_pos).length() > DRAG_CANCEL_PX):
				_is_dragging = true
				_press_cancelled = true
			if _is_dragging:
				dragged.emit(mm.relative)


func _update_badge_position() -> void:
	if _level_badge == null:
		return
	if custom_badge_offset.x >= 0 and custom_badge_offset.y >= 0:
		_level_badge.position = custom_badge_offset
	else:
		_level_badge.position = Vector2(size.x - 76, 4)

	if _name_plate != null and _name_label != null:
		_name_plate.reset_size()
		var plate_sz := _name_plate.get_combined_minimum_size()
		if plate_sz.x < 70:
			plate_sz.x = 70
		if plate_sz.y < 30:
			plate_sz.y = 32
		_name_plate.size = plate_sz
		var badge_center_x := _level_badge.position.x + (_level_badge.size.x * 0.5)
		_name_plate.position = Vector2(
			badge_center_x - (plate_sz.x * 0.5),
			_level_badge.position.y - plate_sz.y - 2.0
		)
		_name_plate.show()


func setup(key: String, b_name: String, _texture_path: String = "", custom_size: Vector2 = Vector2.ZERO, badge_offset: Vector2 = Vector2(-1, -1), polygon: PackedVector2Array = PackedVector2Array()) -> void:
	building_key = key
	building_name = b_name
	click_polygon = polygon
	if custom_size != Vector2.ZERO:
		custom_minimum_size = custom_size
		size = custom_size
	if badge_offset.x >= 0 and badge_offset.y >= 0:
		custom_badge_offset = badge_offset

	_build_ui()
	_update_button_size()
	if _hover_highlight != null:
		_hover_highlight.size = size
	if _name_label != null:
		_name_label.text = b_name
	if _progress_bar != null:
		_progress_bar.position = Vector2((size.x - 114.0) * 0.5, size.y - 12.0)
	if _countdown_pill != null:
		_countdown_pill.position = Vector2((size.x - maxf(_countdown_pill.size.x, _countdown_pill.custom_minimum_size.x)) * 0.5, size.y - 40.0)
	_update_badge_position()



func set_state(level: int, locked: bool, upgrading: bool, progress_pct: float = 0.0, rem_seconds: int = 0) -> void:
	var prog_q := int(round(progress_pct))
	if level == current_level and locked == is_locked and upgrading == is_upgrading and _last_visual_mode >= 0 and (not upgrading or (prog_q == _last_progress_int and rem_seconds == _last_rem_seconds)):
		return
	current_level = level
	is_locked = locked
	is_upgrading = upgrading
	_update_visuals(progress_pct, rem_seconds)


func _update_visuals(progress_pct: float = 0.0, rem_seconds: int = 0) -> void:
	if _badge_label == null or _level_badge == null:
		return

	_ensure_shared_badge_styles()
	var mode: int = 0 if is_upgrading else (1 if current_level > 0 else (2 if is_locked else 3))
	var mode_or_lvl_changed := (mode != _last_visual_mode or current_level != _last_visual_level)

	if mode_or_lvl_changed:
		_last_visual_mode = mode
		_last_visual_level = current_level
		_last_rem_seconds = -1
		_last_progress_int = -1

		var badge_sb: StyleBoxFlat = _sb_badge_by_mode[mode]
		var name_sb: StyleBoxFlat = _sb_name_by_mode[mode]

		if mode == 0:
			_badge_label.text = "🔨%d" % (current_level + 1)
			_badge_label.add_theme_color_override("font_color", Color(0.10, 0.07, 0.03))
			if _name_label != null:
				_name_label.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
			if _hammer_icon != null:
				_hammer_icon.hide()
			_stop_hammer_anim()
			_progress_bar.show()
			if _countdown_pill != null:
				_countdown_pill.show()
		elif mode == 1:
			_badge_label.text = tr("village.level_short") % current_level
			_badge_label.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
			if _name_label != null:
				_name_label.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
			_stop_hammer_anim()
			if _hammer_icon != null:
				_hammer_icon.hide()
			_progress_bar.hide()
			if _countdown_pill != null:
				_countdown_pill.hide()
		elif mode == 2:
			_badge_label.text = "🔒"
			_badge_label.add_theme_color_override("font_color", Color(0.90, 0.90, 0.90))
			if _name_label != null:
				_name_label.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
			_stop_hammer_anim()
			if _hammer_icon != null:
				_hammer_icon.hide()
			_progress_bar.hide()
			if _countdown_pill != null:
				_countdown_pill.hide()
		else:
			_badge_label.text = "+"
			_badge_label.add_theme_color_override("font_color", Color(1, 1, 1))
			if _name_label != null:
				_name_label.add_theme_color_override("font_color", Color(1, 1, 1))
			_stop_hammer_anim()
			if _hammer_icon != null:
				_hammer_icon.hide()
			_progress_bar.hide()
			if _countdown_pill != null:
				_countdown_pill.hide()

		_level_badge.add_theme_stylebox_override("panel", badge_sb)
		if _name_plate != null:
			_name_plate.add_theme_stylebox_override("panel", name_sb)
		_update_badge_position()

	if mode == 0:
		var prog_i := int(round(progress_pct))
		if prog_i != _last_progress_int:
			_last_progress_int = prog_i
			_progress_bar.value = progress_pct
		if rem_seconds != _last_rem_seconds:
			_last_rem_seconds = rem_seconds
			_countdown_label.text = "⏱ %s" % _format_countdown(rem_seconds)
			if _countdown_pill != null:
				_countdown_pill.reset_size()
				var pill_w := maxf(_countdown_pill.size.x, _countdown_pill.custom_minimum_size.x)
				_countdown_pill.position = Vector2((size.x - pill_w) * 0.5, size.y - 40.0)


func _start_hammer_anim() -> void:
	_stop_hammer_anim()


func _stop_hammer_anim() -> void:
	if _hammer_tween != null:
		_hammer_tween.kill()
		_hammer_tween = null
	if _hammer_icon != null:
		_hammer_icon.rotation_degrees = 0


func trigger_level_up(new_level: int) -> void:
	if _level_up_tween != null and _level_up_tween.is_valid():
		_level_up_tween.kill()
		_level_up_tween = null
	if _level_up_popup != null and is_instance_valid(_level_up_popup):
		_level_up_popup.queue_free()
		_level_up_popup = null

	var popup := PanelContainer.new()
	var popup_sb := StyleBoxFlat.new()
	popup_sb.bg_color = Color(0.12, 0.10, 0.08, 0.96)
	popup_sb.border_color = Color(1.0, 0.85, 0.35, 1.0)
	popup_sb.set_border_width_all(2)
	popup_sb.set_corner_radius_all(10)
	popup_sb.content_margin_left = 16
	popup_sb.content_margin_right = 16
	popup_sb.content_margin_top = 8
	popup_sb.content_margin_bottom = 8
	popup_sb.shadow_size = 0
	popup_sb.shadow_color = Color(0, 0, 0, 0)
	popup.add_theme_stylebox_override("panel", popup_sb)

	var lbl := Label.new()
	lbl.text = tr("✨ SEVİYE %d! ✨") % new_level
	lbl.add_theme_font_override("font", preload("res://assets/fonts/Nunito-Bold.ttf"))
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.40))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_child(lbl)

	popup.position = Vector2((size.x - 180) * 0.5, -20)
	popup.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(popup)
	_level_up_popup = popup

	popup.scale = Vector2(0.85, 0.85)
	popup.modulate.a = 0.0

	# Tam 2.0 saniyelik animasyon:
	# 0.0 - 0.25s: Pop in (büyüyerek beliriş)
	# 0.25 - 1.50s: 1.25s boyunca ekranda tam net ve sabit kalış
	# 1.50 - 2.00s: 0.5s yumuşak kayboluş ve yukarı hafif süzülüş
	# 2.00s: queue_free()
	var pt := popup.create_tween()
	_level_up_tween = pt
	pt.tween_property(popup, "scale", Vector2(1.0, 1.0), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pt.parallel().tween_property(popup, "modulate:a", 1.0, 0.20)
	pt.tween_property(popup, "position:y", -35.0, 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pt.tween_property(popup, "modulate:a", 0.0, 0.50).set_ease(Tween.EASE_IN)
	pt.parallel().tween_property(popup, "position:y", -55.0, 0.50)
	pt.tween_callback(popup.queue_free)


func _on_mouse_entered() -> void:
	if _hover_highlight != null:
		_hover_highlight.show()
	if _name_plate != null:
		_name_plate.show()
	if _level_badge != null:
		var t := create_tween()
		t.tween_property(_level_badge, "scale", Vector2(1.10, 1.10), 0.12).set_trans(Tween.TRANS_QUAD)


func _on_mouse_exited() -> void:
	if _hover_highlight != null:
		_hover_highlight.hide()
	if _level_badge != null:
		var t := create_tween()
		t.tween_property(_level_badge, "scale", Vector2(1.0, 1.0), 0.12).set_trans(Tween.TRANS_QUAD)


func get_button() -> Button:
	return _btn


func get_level_label() -> Label:
	return _badge_label


func get_name_label() -> Label:
	return _name_label


func _format_countdown(secs: int) -> String:
	var s := maxi(0, secs)
	var loop := Engine.get_main_loop()
	var sm: Node = (loop as SceneTree).root.get_node_or_null("StoreManager") if loop is SceneTree and (loop as SceneTree).root != null else null
	if sm != null and sm.has_method("format_duration"):
		return str(sm.call("format_duration", s))
	var h := s / 3600
	var m := (s % 3600) / 60
	var rem := s % 60
	if h > 0:
		return "%02d:%02d:%02d" % [h, m, rem]
	return "%02d:%02d" % [m, rem]
