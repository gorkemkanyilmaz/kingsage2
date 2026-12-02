extends Node
## LocalizationManager — Merkezi çok dilli metin yönetimi.
##
## CSV kaynağı: res://localization/strings.csv
## Sütunlar: keys,tr,en,de,fr
##
## • Türkçe kaynak dildir ve boş çeviri alanları için çalışma zamanında
##   geri dönüş (fallback) sağlar.
## • Seçilen dil user://localization.cfg içinde saklanır.
## • TSCN sahnelerindeki statik metinler `metadata/i18n_<property>` ile
##   işaretlenir; bu düğümler dil değişince otomatik güncellenir.

signal locale_changed(locale: String)

const SUPPORTED_LOCALES: Array[String] = ["tr", "en", "de", "fr"]
const FALLBACK_LOCALE := "tr"
const TRANSLATION_DIR := "res://localization"
const CONFIG_PATH := "user://localization.cfg"
const CONFIG_SECTION := "localization"
const CONFIG_KEY := "locale"
const LOCALE_LABELS := {
	"tr": "Türkçe",
	"en": "English",
	"de": "Deutsch",
	"fr": "Français",
}

var _current_locale: String = FALLBACK_LOCALE
var _keys: Dictionary = {}
var _translations: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_translations()
	var initial_locale := FALLBACK_LOCALE
	if has_saved_locale():
		initial_locale = _load_saved_locale()
	elif DisplayServer.get_name() != "headless":
		initial_locale = resolve_locale_from_system(OS.get_locale())
	_apply_locale(initial_locale, false)
	var tree := get_tree()
	if tree != null and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	call_deferred("localize_tree", tree.root if tree != null else null)


func _load_translations() -> void:
	_keys.clear()
	_translations.clear()

	var tr_source := _load_translation("tr")
	if tr_source == null:
		push_error("LocalizationManager: res://localization/strings.tr.translation bulunamadı. Önce CSV içe aktarılmalı.")
		return

	for key in tr_source.get_message_list():
		_keys[str(key)] = true

	# Daha önce yüklenmiş desteklenen dilleri temizle; fallback'li kopyaları ekle.
	var existing: Array = []
	for t in TranslationServer.get_translations():
		if t != null and t is Translation and str(t.locale) in SUPPORTED_LOCALES:
			existing.append(t)
	for t in existing:
		TranslationServer.remove_translation(t)

	for code in SUPPORTED_LOCALES:
		var target := _load_translation(code)
		var merged := Translation.new()
		merged.locale = code
		# Önce Türkçe kaynak: boş çeviriler otomatik olarak Türkçeye düşer.
		for key in tr_source.get_message_list():
			merged.add_message(str(key), str(tr_source.get_message(key)))
		if target != null:
			for key in target.get_message_list():
				var value := str(target.get_message(key))
				if not value.is_empty():
					merged.add_message(str(key), value)
		# Veri tablolarındaki ham Türkçe metinlerin de çevrilebilmesi için
		# kaynak metin -> çeviri takma adları ekle. Böylece `tr("Ham metin")`
		# çağrıları semantik anahtar olmadan da doğru çeviriyi bulur.
		for key in tr_source.get_message_list():
			var source_text := str(tr_source.get_message(key))
			if source_text.is_empty() or source_text == str(key):
				continue
			var translated := str(merged.get_message(key))
			if translated.is_empty():
				translated = source_text
			merged.add_message(source_text, translated)
		_translations[code] = merged
		TranslationServer.add_translation(merged)


func _load_translation(code: String) -> Translation:
	var path := "%s/strings.%s.translation" % [TRANSLATION_DIR, code]
	if not ResourceLoader.exists(path):
		return null
	var res = load(path)
	return res as Translation


static func resolve_locale_from_system(raw_locale: String) -> String:
	var raw := str(raw_locale).strip_edges().to_lower().replace("-", "_")
	if raw.is_empty():
		return "en"
	var base: String = str(raw.split("_")[0])
	if base in SUPPORTED_LOCALES:
		return base
	return "en"


func has_saved_locale() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return false
	if not cfg.has_section_key(CONFIG_SECTION, CONFIG_KEY):
		return false
	var code := str(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, "")).strip_edges().to_lower().replace("-", "_")
	var base: String = str(code.split("_")[0])
	return base in SUPPORTED_LOCALES


func get_legal_url(page: String) -> String:
	var p := str(page).strip_edges().to_lower()
	if not (p in ["privacy", "terms", "support"]):
		p = "privacy"
	var code := _normalize_locale(_current_locale)
	if code == "tr":
		return "https://tahtkilic.vercel.app/%s" % p
	return "https://tahtkilic.vercel.app/%s/%s" % [p, code]


func _load_saved_locale() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return FALLBACK_LOCALE
	var code := str(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, FALLBACK_LOCALE)).strip_edges().to_lower()
	var base: String = str(code.split("_")[0])
	if base in SUPPORTED_LOCALES:
		return base
	return FALLBACK_LOCALE


func _save_locale(code: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(CONFIG_SECTION, CONFIG_KEY, code)
	var err := cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("LocalizationManager: dil ayarı kaydedilemedi (%s)." % err)


func _apply_locale(code: String, persist: bool) -> void:
	var normalized := _normalize_locale(code)
	_current_locale = normalized
	TranslationServer.set_locale(normalized)
	if persist:
		_save_locale(normalized)
	locale_changed.emit(normalized)
	if is_inside_tree():
		var st := get_tree()
		if st != null:
			localize_tree(st.root)


func _normalize_locale(code: String) -> String:
	var raw := str(code).strip_edges().to_lower()
	if raw in SUPPORTED_LOCALES:
		return raw
	var base: String = str(raw.split("_")[0])
	return base if base in SUPPORTED_LOCALES else FALLBACK_LOCALE


## Dili değiştirir. `persist=false` yalnızca testler/önizleme içindir.
func set_locale(code: String, persist: bool = true) -> void:
	_apply_locale(code, persist)


func get_locale() -> String:
	return _current_locale


func get_supported_locales() -> Array[String]:
	return SUPPORTED_LOCALES.duplicate()


func get_locale_label(code: String) -> String:
	return str(LOCALE_LABELS.get(_normalize_locale(code), code))


func get_locale_labels() -> Dictionary:
	return LOCALE_LABELS.duplicate()


func has_key(key: String) -> bool:
	return _keys.has(key)


func get_key_count() -> int:
	return _keys.size()


func get_keys() -> Array:
	var out := _keys.keys()
	out.sort()
	return out


## Çeviri anahtarını mevcut dile göre döndürür. `args` verilirse
## GDScript format operatörü uygulanır: translate("key", [değer]).
func translate(key: String, args: Variant = null) -> String:
	var out := TranslationServer.translate(str(key))
	if args == null:
		return out
	if args is Array:
		return out % (args as Array)
	if args is Dictionary:
		return out.format(args as Dictionary)
	return out % [args]


## Veri katmanında Türkçe üretilmiş sistem köyü adlarını (haydut köyleri,
## fethedilen köyler) görüntüleme anında yerelleştirir. Oyuncu adları aynen kalır.
static func localize_village_name(raw_name: String) -> String:
	var text := str(raw_name).strip_edges()
	if text.is_empty():
		return text
	var direct := str(TranslationServer.translate(text))
	if not direct.is_empty() and direct != text:
		return direct
	var templates := [
		["Haydut Köyü Sv.", "auto.lordmodel.haydut_koyu_sv_d"],
		["Haydut Reisi Sv.", "auto.lordmodel.haydut_reisi_sv_d"],
	]
	for pair in templates:
		var prefix := str(pair[0])
		if text.begins_with(prefix):
			var tail := text.substr(prefix.length()).strip_edges()
			if tail.is_valid_int():
				var fmt := str(TranslationServer.translate(str(pair[1])))
				if fmt.contains("%"):
					return fmt % [int(tail)]
				return fmt
	return text


## Kodla oluşturulan bir Control metnini güvenli biçimde ayarlar.
func set_control_text(ctrl: Control, key: String, args: Variant = null) -> void:
	if ctrl == null:
		return
	if ctrl.has_meta("i18n_text"):
		ctrl.remove_meta("i18n_text")
	ctrl.set("text", translate(key, args))


func localize_tree(root: Node) -> void:
	if root == null:
		return
	if root is Control:
		_localize_control(root as Control)
	for child in root.get_children():
		localize_tree(child)


func _on_node_added(node: Node) -> void:
	if node is Control:
		localize_tree(node)


func _localize_control(ctrl: Control) -> void:
	for prop in ["text", "tooltip_text", "placeholder_text"]:
		var meta_name: String = "i18n_" + str(prop)
		if not ctrl.has_meta(meta_name):
			continue
		var key := str(ctrl.get_meta(meta_name))
		if key.is_empty():
			continue
		var value := translate(key)
		if value != str(ctrl.get(prop)):
			ctrl.set(prop, value)
