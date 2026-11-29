extends SceneTree
## test_build48_features.gd — Build 48 özellikleri doğrulama testi:
## 1) Sıralamada Haydut / Terk Edilmiş / Barbar köylerin gizlenmesi
## 2) Ayarlar'da Dünya Kural Profili seçicisinin kaldırılması
## 3) 4 Premiyum Lord Görevi (araya normal görevler serpiştirilmiş, Elmas ödüllü, slot 0/1 takipli, Nadir eşya görevli)
## 4) Kırmızı kalkan-kılıç ana ikonun project.godot ve iOS assetlerinde tekilleştirilmesi

const VM := preload("res://scripts/model/VillageModel.gd")
const RankingScript := preload("res://scenes/Ranking.gd")
const LordModelScript := preload("res://scripts/model/LordModel.gd")

var _passed: int = 0
var _failed: int = 0
var _fails: Array[String] = []
var _active_scene: Node = null


func _initialize() -> void:
	await _run_tests()
	print("")
	print("==================== BUILD 48 FEATURES TEST ====================")
	print("PASS: %d   FAIL: %d" % [_passed, _failed])
	if _failed > 0:
		for f in _fails:
			print("  FAIL -> ", f)
	print("================================================================")
	quit(1 if _failed > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("PASS: ", msg)
	else:
		_failed += 1
		_fails.append(msg)
		printerr("FAIL: ", msg)


func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await process_frame


func _swap_scene(res_path: String) -> Node:
	if _active_scene != null and is_instance_valid(_active_scene):
		root.remove_child(_active_scene)
		_active_scene.queue_free()
		_active_scene = null
		await _tick(2)
	var packed := load(res_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate()
	root.add_child(inst)
	_active_scene = inst
	await _tick(3)
	return inst


func _run_tests() -> void:
	# 1. Ranking: Haydutlar ve barbar/terk köyler sıralamadan hariç tutulmalı
	var state := {
		"villages": [
			{"id": 1, "name": "Baskent", "owner": "Lord Alpha", "points": 900, "x": 100, "y": 100, "is_bandit": false, "is_bot": false},
			{"id": 2, "name": "Haydut Köyü Sv.8", "owner": "Haydutlar", "points": 1880, "x": 102, "y": 102, "is_bandit": true, "is_bot": true},
			{"id": 3, "name": "Haydut Kampı", "owner": "Haydut", "points": 500, "x": 103, "y": 103, "is_bandit": false, "is_bot": true},
			{"id": 4, "name": "Terk Köy", "owner": "Terk Edilmiş Köy", "points": 600, "x": 104, "y": 104, "is_abandoned": true, "is_barbarian": true},
			{"id": 5, "name": "BotKalesi", "owner": "Lord Edward", "points": 750, "x": 105, "y": 105, "is_bandit": false, "is_bot": true},
		],
		"alliances": [],
	}
	var ranks := RankingScript.compute_player_rankings(state)
	_check(ranks.size() == 2, "Sıralamada yalnızca 2 gerçek/bot lord var, haydutlar hariç (%d)" % ranks.size())
	var owners: Array[String] = []
	for r in ranks:
		owners.append(str(r.get("owner", "")))
	_check("Lord Alpha" in owners and "Lord Edward" in owners, "Oyuncu ve normal bot lord sıralamada görünüyor")
	_check((not "Haydutlar" in owners) and (not "Haydut" in owners) and (not "Terk Edilmiş Köy" in owners), "Haydutlar ve terk köyler sıralamada yer almıyor")

	# 2. Settings: Dünya Kural Profili tamamen kaldırılmış olmalı
	var settings_scene := await _swap_scene("res://scenes/Settings.tscn")
	_check(settings_scene != null, "Settings.tscn hatasız yüklendi")
	if settings_scene != null:
		_check(settings_scene.find_child("ProfileRow", true, false) == null, "Settings ekranında ProfileRow düğümü yok")
		var opt := settings_scene.find_child("Option", true, false)
		_check(opt == null, "Settings ekranında Dünya Kural Profili OptionButton yok")
		var has_profile_text := false
		for lbl in settings_scene.find_children("*", "Label", true, false):
			if (lbl as Label).text.contains("Dünya Kural Profili"):
				has_profile_text = true
		_check(not has_profile_text, "Settings ekranında 'Dünya Kural Profili' yazısı yok")

	# 3. 4 Premium Lord Görevi: sıra, aralık, görsellik, slot 0/1 ilerleme ve Elmas ödülleri
	var gd := root.get_node_or_null("GameData")
	var gs := root.get_node_or_null("GameState")
	var qm := root.get_node_or_null("QuestManager")
	var lm := root.get_node_or_null("LordManager")
	var stm := root.get_node_or_null("StoreManager")
	_check(gd != null and gs != null and qm != null and lm != null and stm != null, "Autoloadlar hazır")
	if gd == null or gs == null or qm == null or lm == null or stm == null:
		return

	gd.call("load_all", true)
	qm.set("quest_enabled_in_headless", true)
	var v := VM.create(1, "Başkent", 100, 100, "TestLord", false)
	v["resources"] = {"wood": 50000, "stone": 50000, "iron": 50000}
	gs.set("villages", [v])
	gs.set("active_village_id", 1)
	gs.set("queues", [])
	gs.set("movements", [])
	gs.set("reports", [])
	gs.set("player", {
		"id": 1,
		"name": "TestLord",
		"diamonds": 35,
		"tutorial_step": 20,
		"tutorial_completed": true,
	})
	gs.set("world", {"id": 1, "speed": 1.0, "sim_now_unix": int(Time.get_unix_time_from_system())})
	lm.call("ensure_lord_state")

	var defs: Array = qm.get("QUEST_DEFS")
	var idx_map := {}
	for i in range(defs.size()):
		idx_map[str(defs[i].get("id", ""))] = i

	var i_cav := int(idx_map.get("q_train_cavalry", -1))
	var i_eq := int(idx_map.get("q_lord_full_set_equip", -1))
	var i_p3 := int(idx_map.get("q_lord_full_set_plus3", -1))
	var i_p5 := int(idx_map.get("q_lord_full_set_plus5", -1))
	var i_rare := int(idx_map.get("q_lord_rare_equipped", -1))

	_check(i_eq == i_cav + 1, "Tam set kuşama görevi q_train_cavalry'nin hemen ardından geliyor (%d == %d)" % [i_eq, i_cav + 1])
	_check(i_p3 - i_eq >= 3, "+3 set görevi tam set göreviyle arka arkaya değil, arada normal görevler var (fark=%d)" % (i_p3 - i_eq))
	_check(i_p5 - i_p3 >= 3, "+5 set görevi +3 göreviyle arka arkaya değil, arada normal görevler var (fark=%d)" % (i_p5 - i_p3))
	_check(i_rare - i_p5 >= 3, "Nadir eşya görevi +5 göreviyle arka arkaya değil, arada normal görevler var (fark=%d)" % (i_rare - i_p5))

	_check(bool(defs[i_eq].get("is_premium", false)) and int(defs[i_eq]["reward"].get("diamonds", 0)) == 50, "Tam set görevi premium ve 50 Elmas ödüllü")
	_check(bool(defs[i_p3].get("is_premium", false)) and int(defs[i_p3]["reward"].get("diamonds", 0)) == 30, "+3 set görevi premium ve 30 Elmas ödüllü")
	_check(bool(defs[i_p5].get("is_premium", false)) and int(defs[i_p5]["reward"].get("diamonds", 0)) == 50, "+5 set görevi premium ve 50 Elmas ödüllü")
	_check(bool(defs[i_rare].get("is_premium", false)) and int(defs[i_rare]["reward"].get("diamonds", 0)) >= 1, "Nadir eşya görevi premium ve Elmas ödüllü")

	var village := await _swap_scene("res://scenes/Village.tscn")
	_check(village != null, "Village.tscn yüklendi")

	# Detay modalda Göğüslük 0/1, Pantolon 0/1, Eldiven 0/1 listesi + Premium banner kontrolü
	qm.call("open_quest_modal", "q_lord_full_set_equip")
	await _tick(2)
	var req_lbl := qm.get("_modal_req_label") as RichTextLabel
	var prem_banner := qm.get("_modal_premium_banner") as Control
	_check(prem_banner != null and prem_banner.visible, "Premium görev detay modalında Premium kraliyet bandı görünüyor")
	_check(req_lbl != null and req_lbl.text.contains("Göğüslük 0/1") and req_lbl.text.contains("Pantolon 0/1") and req_lbl.text.contains("Eldiven 0/1"), "Detay modalda slotlar 'Göğüslük 0/1', 'Pantolon 0/1', 'Eldiven 0/1' olarak görünüyor")
	qm.call("close_quest_modal")

	# Normal görev açıldığında premium banner gizlenmeli
	qm.call("open_quest_modal", "q_iron_2")
	await _tick(2)
	_check(prem_banner != null and not prem_banner.visible, "Normal görevde Premium bandı gizli")
	qm.call("close_quest_modal")

	# Slotların sırayla +0 -> +3 -> +5 + Nadir eşya ile tamamlanması ve Elmasların ödenmesi
	var ld := lm.call("ensure_lord_state") as Dictionary
	var eq: Dictionary = ld["equipped"] as Dictionary
	var inv: Array = ld["inventory"] as Array
	for k in LordModelScript.BATTLE_DROP_SLOTS:
		var seq := maxi(1, int(ld.get("next_item_seq", 1)))
		ld["next_item_seq"] = seq + 1
		var rarity_v := "rare" if k == "sword" else "common"
		var it := LordModelScript.create_item(k, rarity_v, 0, seq, "Haydut Köyü Sv.8", 1000)
		inv.append(it)
		eq[k] = str(it["id"])
	lm.emit_signal("lord_changed")
	await _tick(2)

	var p_eq: Dictionary = qm.call("get_quest_progress", "q_lord_full_set_equip")
	_check(int(p_eq["current"]) == 7 and bool(p_eq["completed"]), "7 parça kuşanılınca q_lord_full_set_equip 7/7 tamamlandı")
	var p_r: Dictionary = qm.call("get_quest_progress", "q_lord_rare_equipped")
	_check(int(p_r["current"]) == 1 and bool(p_r["completed"]), "1 nadir eşya kuşanılınca q_lord_rare_equipped 1/1 tamamlandı")
	_check(not bool(qm.call("get_quest_progress", "q_lord_full_set_plus3")["completed"]), "+0 set ile +3 görevi henüz tamamlanmadı")

	var d0 := int(stm.call("get_diamonds"))
	_check(qm.call("claim_quest", "q_lord_full_set_equip"), "Tam set görevi ödülü alındı")
	_check(int(stm.call("get_diamonds")) == d0 + 50, "50 Elmas hesaba eklendi (%d -> %d)" % [d0, int(stm.call("get_diamonds"))])

	var ld2 := lm.call("ensure_lord_state") as Dictionary
	var inv2: Array = ld2["inventory"] as Array
	for it_raw in inv2:
		if typeof(it_raw) == TYPE_DICTIONARY:
			(it_raw as Dictionary)["plus"] = 3
	lm.emit_signal("lord_changed")
	await _tick(2)
	_check(bool(qm.call("get_quest_progress", "q_lord_full_set_plus3")["completed"]), "Tüm set +3 olunca q_lord_full_set_plus3 7/7 tamamlandı")
	_check(not bool(qm.call("get_quest_progress", "q_lord_full_set_plus5")["completed"]), "+3 set ile +5 görevi henüz tamamlanmadı")
	var d1 := int(stm.call("get_diamonds"))
	_check(qm.call("claim_quest", "q_lord_full_set_plus3"), "+3 set görevi ödülü alındı")
	_check(int(stm.call("get_diamonds")) == d1 + 30, "30 Elmas hesaba eklendi (%d -> %d)" % [d1, int(stm.call("get_diamonds"))])

	var ld3 := lm.call("ensure_lord_state") as Dictionary
	var inv3: Array = ld3["inventory"] as Array
	for it_raw2 in inv3:
		if typeof(it_raw2) == TYPE_DICTIONARY:
			(it_raw2 as Dictionary)["plus"] = 5
	lm.emit_signal("lord_changed")
	await _tick(2)
	_check(bool(qm.call("get_quest_progress", "q_lord_full_set_plus5")["completed"]), "Tüm set +5 olunca q_lord_full_set_plus5 7/7 tamamlandı")
	var d2 := int(stm.call("get_diamonds"))
	_check(qm.call("claim_quest", "q_lord_full_set_plus5"), "+5 set görevi ödülü alındı")
	_check(int(stm.call("get_diamonds")) == d2 + 50, "50 Elmas hesaba eklendi (%d -> %d)" % [d2, int(stm.call("get_diamonds"))])

	# 4. Ana ikon kontrolü
	_check(not FileAccess.file_exists("res://icon.svg"), "Eski yeşil res://icon.svg kaldırıldı")
	_check(ResourceLoader.exists("res://assets/icons/app_icon_1024.png"), "Kırmızı kalkan-kılıç ana ikonu (app_icon_1024.png) mevcut")
	var pg_txt := FileAccess.get_file_as_string("res://project.godot")
	_check(pg_txt.contains('config/icon="res://assets/icons/app_icon_1024.png"'), "project.godot config/icon kırmızı kalkan-kılıç ikonuna bağlı")

	if _active_scene != null and is_instance_valid(_active_scene):
		root.remove_child(_active_scene)
		_active_scene.queue_free()
		_active_scene = null
