extends SceneTree
## Localization altyapısı regresyon testi.
## Çalıştırma:
##   godot --headless --path game -s tests/test_localization.gd

var _failures: int = 0
var _checks: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		print("OK: ", label)
	else:
		_failures += 1
		print("FAIL: ", label)


func _run() -> void:
	await process_frame
	await process_frame

	var lm = root.get_node_or_null("LocalizationManager")
	_check(lm != null, "LocalizationManager autoload yüklü")
	if lm == null:
		quit(1)
		return

	var original: String = str(lm.get_locale())
	_check(original in ["tr", "en", "de", "fr"], "Başlangıç dili desteklenen bir dil")
	_check(lm.get_key_count() > 100, "CSV'den yüzden fazla anahtar yüklendi")

	var locales: Array = lm.get_supported_locales()
	for code in ["tr", "en", "de", "fr"]:
		_check(code in locales, "Desteklenen dil: " + code)

	# Türkçe kaynak ve eksik çeviri geri dönüşü.
	lm.set_locale("tr", false)
	_check(lm.get_locale() == "tr", "set_locale(tr)")
	_check(lm.translate("settings.title") == "⚙️ Ayarlar & Hesap", "Türkçe kaynak metni")
	_check(lm.translate("menu.new_game") == "Yeni Oyun", "Türkçe menü metni")

	lm.set_locale("en", false)
	_check(lm.get_locale() == "en", "set_locale(en)")
	_check(lm.translate("settings.title") == "⚙️ Settings & Account", "en ayar başlığı çevrildi")
	_check(lm.translate("menu.new_game") == "New Game", "en menü metni çevrildi")

	lm.set_locale("de", false)
	_check(lm.translate("settings.title") == "⚙️ Einstellungen & Konto", "de ayar başlığı çevrildi")

	lm.set_locale("fr", false)
	_check(lm.translate("settings.title") == "⚙️ Paramètres et compte", "fr ayar başlığı çevrildi")

	# Harita köyü koruma rozeti tüm dillerde çevrilmeli.
	var badge_texts := {
		"tr": "🛡️ Koruma",
		"en": "🛡️ Protection",
		"de": "🛡️ Schutz",
		"fr": "🛡️ Protection",
	}
	for code in ["tr", "en", "de", "fr"]:
		lm.set_locale(code, false)
		_check(lm.translate("world_map.protection_badge") == badge_texts[code], "koruma rozeti: " + code)

	# Geçersiz dil kodu Türkçeye düşer.
	lm.set_locale("xx_YY", false)
	_check(lm.get_locale() == "tr", "Geçersiz dil kodu tr'ye düşer")

	# Kalıcılık: ConfigFile'a yazılır.
	lm.set_locale("en", true)
	var cfg := ConfigFile.new()
	var cfg_err := cfg.load("user://localization.cfg")
	_check(cfg_err == OK, "localization.cfg okunabiliyor")
	_check(str(cfg.get_value("localization", "locale", "")) == "en", "Seçilen dil diske yazıldı")

	# TSCN metadata ile statik metin çevirisi ve canlı dil değişimi.
	var scene = load("res://scenes/Settings.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var title = scene.find_child("Title", true, false)
	var lang_option = scene.find_child("LangOption", true, false)
	_check(title != null and title.text == "⚙️ Settings & Account", "TSCN statik başlık en'de İngilizce")
	_check(lang_option != null, "Ayarlar ekranında dil seçici var")
	lm.set_locale("tr", false)
	await process_frame
	_check(title != null and title.text == "⚙️ Ayarlar & Hesap", "Dil değişince TSCN metni Türkçeye döndü")

	# Örnek anahtar kapsamı.
	for key in [
		"settings.title",
		"settings.language.title",
		"menu.new_game",
		"reports.title",
		"building_panel.tab_train",
		"world_map.title",
		"common.close",
	]:
		_check(lm.has_key(key), "CSV anahtarı mevcut: " + key)

	# Veri tablolarındaki ham Türkçe metinler kaynak-metin takma adıyla çevrilebilmeli.
	lm.set_locale("tr", false)
	_check(lm.translate("Avuç Dolusu Elmas") == "Avuç Dolusu Elmas", "Veri metni takma adı (ürün adı)")
	lm.set_locale("en", false)
	_check(lm.translate("Avuç Dolusu Elmas") == "Fistful of Diamonds", "Veri metni takma adı en'de çevrildi")

	# Seviye kısaltmaları dile göre doğru üretilmeli.
	lm.set_locale("tr", false)
	_check(lm.translate("village.level_short") % 1 == "Sv. 1", "tr seviye kısaltması Sv.")
	lm.set_locale("en", false)
	_check(lm.translate("village.level_short") % 1 == "Lvl 1", "en seviye kısaltması Lvl")
	lm.set_locale("de", false)
	_check(lm.translate("village.level_short") % 1 == "St. 1", "de seviye kısaltması St.")
	lm.set_locale("fr", false)
	_check(lm.translate("village.level_short") % 1 == "Niv. 1", "fr seviye kısaltması Niv.")

	# GameData bina/birim adları ve açıklamaları merkezi olarak yerelleştirilmeli.
	lm.set_locale("tr", false)
	var gd = root.get_node_or_null("GameData")
	_check(gd != null, "GameData autoload yüklü")
	if gd != null:
		_check(str(gd.call("get_building_name", "barracks")) == "Kışla", "GameData bina adı yerelleştirildi")
		_check(str(gd.call("get_unit_name", "axe")) == "Baltacı", "GameData birim adı yerelleştirildi")
		var b_data: Dictionary = gd.call("get_building", "barracks")
		_check(str(b_data.get("description", "")).length() > 20, "GameData bina açıklaması korunuyor")

	# Yer tutucular korunmalı.
	lm.set_locale("tr", false)
	_check(lm.translate("settings.account.active_village").contains("%s"), "active_village %s yer tutucusu korunuyor")
	_check(lm.translate("settings.account.active_village").contains("%d"), "active_village %d yer tutucusu korunuyor")
	_check(lm.translate("reports.message_meta").count("%s") >= 3, "message_meta üç %s yer tutucusu korunuyor")

	scene.queue_free()
	lm.set_locale(original, true)
	await process_frame
	print("\n%d kontrol, %d hata" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
