extends SceneTree
## Yerelleştirilmiş (baked-in) görsel varlıkların seçimini doğrular.
## Çalıştırma: godot --headless --path game -s tests/test_baked_art.gd

var _failures: int = 0
var _checks: int = 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		print("OK: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _path_of(tex: Texture2D) -> String:
	return tex.resource_path if tex != null else ""


func _run() -> void:
	await process_frame
	await process_frame
	var lm = root.get_node_or_null("LocalizationManager")
	_check(lm != null, "LocalizationManager yüklü")
	if lm == null:
		quit(1)
		return

	var original: String = str(lm.get_locale())
	for code in ["tr", "en", "de", "fr"]:
		lm.set_locale(code, false)
		await process_frame

		var select = load("res://scenes/VillageSelect.tscn").instantiate()
		root.add_child(select)
		await process_frame
		await process_frame

		var bg: TextureRect = select.get_node_or_null("Background")
		var bg_path := _path_of(bg.texture if bg != null else null)
		if code == "tr":
			_check(bg_path.ends_with("world_select_art.png"), "tr dünya seçimi arka planı orijinal")
		else:
			_check(bg_path.ends_with("world_select_art_%s.webp" % code), "dünya seçimi arka planı %s yerelleştirilmiş" % code)

		var rows: Control = select.get_node_or_null("RowsContainer")
		_check(rows != null and rows.get_child_count() > 0, "%s dünya satırları oluşturuldu" % code)
		if rows != null:
			var banner = rows.get_node_or_null("Banner_1")
			_check(banner != null, "%s aktif dünya banner'ı var" % code)
			if banner != null and banner is TextureButton:
				var bpath := _path_of(banner.texture_normal)
				if code == "tr":
					_check(bpath.ends_with("banner_world_1_active.png"), "tr banner orijinal")
				else:
					_check(bpath.ends_with("banner_world_1_active_%s.png" % code), "banner %s yerelleştirilmiş" % code)

			var gray_banner = rows.get_node_or_null("Banner_2")
			if code == "tr":
				_check(gray_banner == null, "tr pasif satır orijinal arka planı kullanıyor")
			else:
				_check(gray_banner != null, "%s pasif satır banner'ı var" % code)
				if gray_banner != null and gray_banner is TextureButton:
					_check(_path_of(gray_banner.texture_normal).ends_with("banner_world_2_gray_%s.png" % code), "gri banner %s yerelleştirilmiş" % code)

		select.queue_free()
		await process_frame

		var nav = load("res://ui/BottomNav.tscn").instantiate()
		root.add_child(nav)
		await process_frame
		await process_frame
		var dock: TextureRect = nav.get_node_or_null("DockTexture")
		var dpath := _path_of(dock.texture if dock != null else null)
		if code == "tr":
			_check(dpath.ends_with("bottom_nav_dock_pixel_perfect.png"), "tr alt menü görseli orijinal")
		else:
			_check(dpath.ends_with("bottom_nav_dock_pixel_perfect_%s.png" % code), "alt menü görseli %s yerelleştirilmiş" % code)
		nav.queue_free()
		await process_frame

		var menu = load("res://scenes/MainMenu.tscn").instantiate()
		root.add_child(menu)
		await process_frame
		await process_frame
		var mbg: TextureRect = menu.get_node_or_null("Background")
		var mbg_path := _path_of(mbg.texture if mbg != null else null)
		if code == "tr":
			_check(mbg_path.ends_with("main_menu_bg.webp"), "tr ana menü arka planı orijinal")
		else:
			_check(mbg_path.ends_with("main_menu_bg_%s.webp" % code), "ana menü arka planı %s yerelleştirilmiş" % code)
		menu.queue_free()
		await process_frame

	lm.set_locale(original, false)
	await process_frame
	print("%d kontrol, %d hata" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _init() -> void:
	call_deferred("_run")
