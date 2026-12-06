extends SceneTree
## test_lord_hunt.gd — Lord'un Avı 17 maddelik kapsamlı uçtan uca doğrulama:
## 1) Village'de BtnLordHunt ile giriş & LordHuntModal açılışı
## 2) 20 enerjiyle maceraya başlama
## 3) Oda geçişlerinin 0 enerji maliyetli olması & gerçek zamanlı enerji yenileme kalıcılığı
## 4) Tüm düşmanlar ölmeden kapının açılmaması
## 5) 14 düşman + Dark Knight Boss saldırı/telegraph/kalkan blok/çağrı mekanikleri
## 6) Hareket ederken otomatik saldırının durması
## 7) Durulduğunda otomatik saldırının başlaması
## 8) Gerçek Lord ekipmanlarının hasar, savunma, hareket ve saldırı hızına etkisi (+0 -> +5)
## 9) Yeteneklerin (Double/Triple/Power/MaxHP/Shield/Lightning/Explosion vb.) gerçek savaş etkileri
## 10) Boss 1. ve 2. aşama (<=50% HP) geçişi
## 11) Erken çıkışta %100 taş aktarımı
## 12) Ölümde %50 taş aktarımı
## 13) Boss zaferinde tüm ödüllerin %100 aktarımı
## 14) Ödüllerin ana oyun Lord state ve envanterine doğru yansıması
## 15) Taş birleştirme (10 taş -> %50 Takı ana envantere eklenmesi / %50 kayıp)
## 16) Aynı run_id ödülünün ikinci kez alınamaması (double claim engeli)
## 17) Enerjinin yalnızca macera başında bir kez düşülmesi + TR/EN/DE/FR çeviri kontrolü.

const LordModelScript := preload("res://scripts/model/LordModel.gd")
const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")
const HuntArenaCtrlScript := preload("res://scripts/hunt/HuntArenaController.gd")
const LordHuntModalScript := preload("res://ui/LordHuntModal.gd")

var _passed: int = 0
var _failed: int = 0
var _fail_labels: Array[String] = []


func _initialize() -> void:
	await process_frame
	await _run_all()
	print("")
	print("==================== LORD HUNT E2E ÖZET ====================")
	print("PASS: %d   FAIL: %d" % [_passed, _failed])
	if _failed > 0:
		print("Başarısız kontroller:")
		for l in _fail_labels:
			print("  - ", l)
	print("============================================================")
	quit(1 if _failed > 0 else 0)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		_fail_labels.append(label)
		printerr("FAIL: ", label)


func _run_all() -> void:
	var gs := root.get_node_or_null("GameState")
	var lm := root.get_node_or_null("LordManager")
	var loc := root.get_node_or_null("LocalizationManager")
	_check(gs != null and lm != null and loc != null, "Autoloads (GameState, LordManager, LocalizationManager) hazır")
	if gs == null or lm == null:
		return

	# Temiz başlangıç state
	gs.set("player", {
		"name": "TestLord",
		"diamonds": 500,
		"lord": LordModelScript.default_lord_state(),
	})
	var ld_clean: Dictionary = lm.call("ensure_lord_state")
	ld_clean["hunt_energy"] = 100
	ld_clean["hunt_energy_updated_unix"] = 1760000000
	ld_clean["hunt_gems"] = 0
	ld_clean["hunt_claimed_runs"] = []

	# 1. Köy sahnesi + BtnLordHunt butonu ve LordHuntModal girişi
	var village_ps := load("res://scenes/Village.tscn") as PackedScene
	var village := village_ps.instantiate()
	root.add_child(village)
	await process_frame
	await process_frame
	var hunt_btn := village.get_node_or_null("BtnLordHunt") as Button
	var lord_btn := village.get_node_or_null("BtnLord") as Button
	_check(hunt_btn != null and lord_btn != null, "1. Village.tscn içinde BtnLord ve BtnLordHunt butonları mevcut")
	if hunt_btn != null and lord_btn != null:
		_check(hunt_btn.offset_top >= lord_btn.offset_bottom + 8.0, "1a. BtnLordHunt ile BtnLord kesinlikle üst üste binmiyor (lord_bot=%.1f, hunt_top=%.1f)" % [lord_btn.offset_bottom, hunt_btn.offset_top])
	if hunt_btn != null:
		hunt_btn.pressed.emit()
		await process_frame
	var hunt_modal := village.get_node_or_null("LordHuntModal")
	_check(hunt_modal != null and bool(hunt_modal.get("visible")), "1b. BtnLordHunt basılınca LordHuntModal açıldı")
	if hunt_modal != null:
		var arena_vp_c := hunt_modal.find_child("ArenaViewportContainer", true, false) as Control
		var pause_b := hunt_modal.find_child("BtnPauseHunt", true, false) as Button
		var exit_b := hunt_modal.find_child("BtnExitHunt", true, false) as Button
		_check(
			arena_vp_c != null and arena_vp_c.anchor_left == 0.0 and arena_vp_c.anchor_top == 0.0 and arena_vp_c.anchor_right == 1.0 and arena_vp_c.anchor_bottom == 1.0 and arena_vp_c.position == Vector2.ZERO,
			"1c. 3D Arena Viewport tam ekran (PRESET_FULL_RECT)"
		)
		_check(pause_b != null and exit_b != null, "1d. Üst header'da Duraklat ve Mini Oyundan Çık butonları mevcut")
		var gc := root.get_node_or_null("GameClock")
		_check(gc != null and int(gc.call("get_current_target_fps")) == 60, "1e. Lord'un Avı açıkken GameClock 60 FPS moduna kilitleniyor (dururken kasma engellendi)")

		# Lord'un Avı içinden Envanter açma & ekipman tak/çıkar kontrolü
		var inv_btn := hunt_modal.find_child("BtnHuntInventory", true, false) as Button
		_check(inv_btn != null, "1j. Lord'un Avı ekranında Envanter butonu mevcut")
		if inv_btn != null:
			inv_btn.pressed.emit()
			await process_frame
			var lord_mod := village.get_node_or_null("LordModal") as CanvasLayer
			_check(lord_mod != null and lord_mod.visible and lord_mod.layer > int(hunt_modal.get("layer")), "1k. Envanter butonuna basınca LordModal Av ekranının üstünde açıldı")
			if lord_mod != null:
				lord_mod.call("close_modal")
				await process_frame

		var wave_ok := true
		for rk in LordHuntModelScript.ROOM_DEFS.keys():
			var rw: Array = (LordHuntModelScript.ROOM_DEFS[rk] as Dictionary).get("waves", []) as Array
			if rw.size() != 3:
				wave_ok = false
		_check(wave_ok, "1f. Tüm 5 odada da tam 3 dalga canavar tanımlı")

		# Room Clear -> Continue -> 3D Skill Selection akışı
		var enter_b := hunt_modal.find_child("BtnEnterHunt", true, false) as Button
		var arena_c := hunt_modal.find_child("ArenaController", true, false)
		if enter_b != null and arena_c != null:
			enter_b.pressed.emit()
			await process_frame
			arena_c.call("force_clear_room_for_test")
			await process_frame
			var rc_ov := hunt_modal.find_child("RoomClearOverlay", true, false) as Control
			var cont_b := hunt_modal.find_child("BtnContinueHunt", true, false) as Button
			var take_b := hunt_modal.find_child("BtnTakeAllExit", true, false) as Button
			_check(rc_ov != null and rc_ov.visible and cont_b != null and take_b != null, "1g. Oda temizlenince Ganimet & Risk Karar Ekranı açıldı")
			if cont_b != null:
				cont_b.pressed.emit()
				await process_frame
			var sk_ov := hunt_modal.find_child("SkillOverlay", true, false) as Control
			_check(sk_ov != null and sk_ov.visible, "1h. Devam Et sonrası 3'lü 3D Yetenek Seçim ekranı açıldı")

		hunt_modal.call("close_modal")
		_check(gc == null or not bool(gc.get("_realtime_action_active")), "1i. Modal kapanınca GameClock normal moduna döndü")
	village.queue_free()
	await process_frame

	# 2 için temiz başlangıç state
	ld_clean = lm.call("ensure_lord_state")
	ld_clean["hunt_energy"] = 100
	ld_clean["hunt_energy_updated_unix"] = 1760000000
	ld_clean["hunt_gems"] = 0
	ld_clean["hunt_claimed_runs"] = []
	ld_clean["hunt_boss_kills"] = 0
	ld_clean["hunt_unlocked_map"] = 1
	ld_clean["hunt_selected_map"] = 1
	ld_clean["hunt_first_craft_done"] = false

	# 2 & 17 & 3: Enerji sistemi (100 -> start 80 -> +60 dk regen -> 100)
	var t0 := 1760000000
	var st_init: Dictionary = lm.call("get_hunt_status", t0)
	_check(int(st_init.get("energy", 0)) == 100 and int(st_init.get("entry_cost", 0)) == 20, "2. Başlangıç enerjisi 100 ve giriş maliyeti 20")

	var start_res: Dictionary = lm.call("start_hunt_run", t0, "run_e2e_1")
	_check(bool(start_res.get("ok", false)) and int(start_res.get("energy", -1)) == 80, "2b. İlk girişte yalnızca 20 enerji tüketildi (100 -> 80)")
	var rid1 := str(start_res.get("run_id", ""))

	# Enerji yenilenme süresi yenilemede sıfırlanmamalı
	var half_res: Dictionary = lm.call("get_hunt_status", t0 + 1800)
	_check(int(half_res.get("energy", -1)) == 80 and int(half_res.get("next_regen_secs", 0)) == 1800, "2c. 30 dk sonra enerji 80, kalan süre tam 1800 sn (sayfa yenileme korumalı)")
	var full_res: Dictionary = lm.call("get_hunt_status", t0 + 3600)
	_check(int(full_res.get("energy", -1)) == 100, "2d. 60 dk sonra +20 enerji eklendi (80 -> 100)")

	# 2e. 25 Elmas ile enerjiyi %100 yapma (doluysa ret, eksik elmas varsa ret, yeterliyse 25 düş + 100 yap)
	var ref_full: Dictionary = lm.call("refill_hunt_energy", t0 + 3600)
	_check(not bool(ref_full.get("ok", true)), "2e1. Enerji zaten %100 iken elmas harcanmadı")
	ld_clean = lm.call("ensure_lord_state")
	ld_clean["hunt_energy"] = 10
	ld_clean["hunt_energy_updated_unix"] = t0 + 3600
	var p_ref: Dictionary = gs.get("player") as Dictionary
	p_ref["diamonds"] = 10
	var ref_low_d: Dictionary = lm.call("refill_hunt_energy", t0 + 3600)
	_check(not bool(ref_low_d.get("ok", true)) and bool(ref_low_d.get("need_diamonds", false)), "2e2. Elmas 25'ten azken yenileme engellendi")
	p_ref["diamonds"] = 500
	var ref_ok: Dictionary = lm.call("refill_hunt_energy", t0 + 3600)
	_check(
		bool(ref_ok.get("ok", false)) and int(ref_ok.get("energy", -1)) == 100 and int(ref_ok.get("diamonds", -1)) == 475,
		"2e3. 25 Elmas karşılığında enerji %100 yenilendi (500 -> 475 elmas, 100/100)"
	)

	# 8. Ekipmanların gerçek savaş etkisi (çıplak vs +5 kılıç, +5 kalkan, +5 çizme, +5 eldiven)
	var stats_naked: Dictionary = LordHuntModelScript.compute_hunt_combat_stats(ld_clean)
	var inv: Array = ld_clean["inventory"] as Array
	var eq: Dictionary = ld_clean["equipped"] as Dictionary
	var sw := LordModelScript.create_item("sword", "rare", 5, 10, "Test", t0)
	var sh := LordModelScript.create_item("shield", "rare", 5, 11, "Test", t0)
	var hm := LordModelScript.create_item("helmet", "rare", 5, 12, "Test", t0)
	var gl := LordModelScript.create_item("gloves", "rare", 5, 13, "Test", t0)
	var bt := LordModelScript.create_item("boots", "rare", 5, 14, "Test", t0)
	for xit in [sw, sh, hm, gl, bt]:
		inv.append(xit)
	eq["sword"] = sw["id"]
	eq["shield"] = sh["id"]
	eq["helmet"] = hm["id"]
	eq["gloves"] = gl["id"]
	eq["boots"] = bt["id"]
	var stats_geared: Dictionary = LordHuntModelScript.compute_hunt_combat_stats(ld_clean)
	_check(
		float(stats_geared["damage"]) > float(stats_naked["damage"]) * 1.5
		and float(stats_geared["damage_reduction"]) > float(stats_naked["damage_reduction"]) + 0.20
		and int(stats_geared["max_hp"]) > int(stats_naked["max_hp"]) + 150
		and float(stats_geared["attack_speed"]) > float(stats_naked["attack_speed"]) + 0.30
		and float(stats_geared["move_speed"]) > float(stats_naked["move_speed"]) + 40.0,
		"8. Silah/kalkan/miğfer/eldiven/çizme gerçek savaş istatistiklerini artırdı"
	)

	# 3, 4, 5, 6, 7, 9, 10: Arena simülasyonu
	var arena := HuntArenaCtrlScript.new()
	root.add_child(arena)
	await process_frame
	arena.start_run(rid1, stats_geared, 4242)

	# 4. Düşmanlar hayattayken kapı kilitli
	_check(not arena.gate_is_open, "4. Düşmanlar ölmeden kapı kilitli")

	# 6. Hareket ederken otomatik saldırı DURMALI
	var shots_before_move: int = arena.lord_shots_fired
	arena.set_input_vector(Vector2(1, 0))
	for _f in range(18):
		arena.step_simulation(0.05)
	_check(arena.lord_shots_fired == shots_before_move, "6. Hareket ederken otomatik saldırı durdu (0 atış)")

	# 7. Durulduğunda otomatik saldırı BAŞLAMALI
	arena.set_input_vector(Vector2.ZERO)
	for _f2 in range(18):
		arena.step_simulation(0.05)
	_check(arena.lord_shots_fired > shots_before_move, "7. Durunca otomatik hedefleme & saldırı başladı (atış=%d)" % arena.lord_shots_fired)

	# 9. Yetenek seçimi & etkileri (Double Arrow, Power Shot, Max HP Up)
	var pre_hp_cap: float = arena.lord_max_hp
	var pre_shots: int = arena.lord_shots_fired
	var pre_proj_count := 0
	arena.apply_skill_choice("double_arrow")
	arena.apply_skill_choice("power_shot")
	arena.apply_skill_choice("max_hp_up")
	_check(arena.lord_max_hp > pre_hp_cap and arena._effective_damage() > float(stats_geared["damage"]) * 1.15, "9. Yetenekler (Max HP Up & Power Shot) gerçek etki gösterdi")

	# Oda temizliği -> kapı açılışı -> sonraki odaya 0 enerji ile geçiş!
	arena.gate_is_open = false
	arena.force_clear_room_for_test()
	_check(arena.rooms_cleared == 1 and arena.pending_gems >= 1, "4b. Oda 1 temizlenince pending_gems eklendi (%d)" % arena.pending_gems)
	arena.apply_skill_choice("triple_arrow")
	_check(arena.gate_is_open, "4c. Yetenek seçilince kuzey kapısı açıldı")

	var energy_before_room2: int = int((lm.call("get_hunt_status", t0 + 3600) as Dictionary).get("energy", -1))
	var moved_room2 := arena.trigger_gate_transition()
	var energy_after_room2: int = int((lm.call("get_hunt_status", t0 + 3600) as Dictionary).get("energy", -1))
	_check(moved_room2 and arena.room_index == 2 and energy_before_room2 == energy_after_room2, "3 & 17. Oda 2'ye geçişte enerji tüketilmedi (0 enerji)")

	# 5. Tüm düşman sınıfları + 10 Bölüm Boss tanımı ve Zırhlı Muhafız ön kalkan blok + Boss 2. aşama testi
	_check(LordHuntModelScript.ENEMY_DEFS.size() >= 31, "5. 20 düşman + 11 Boss (31+) benzersiz sınıf tanımlı (adet=%d)" % LordHuntModelScript.ENEMY_DEFS.size())
	arena._clear_enemies()
	var guard_en: Dictionary = arena.spawn_enemy("armored_guard", Vector2(460, 400), false)
	guard_en["facing"] = Vector2.DOWN
	var guard_hp_start: float = float(guard_en["hp"])
	# Önden gelen ok (%12 hasara indirgenmeli = BLOK)
	arena._on_player_projectile_hit_enemy({"damage": 100.0, "vel": Vector2.UP * 500.0}, guard_en)
	var dmg_front := guard_hp_start - float(guard_en["hp"])
	# Arkadan gelen ok (tam hasar almalı)
	var guard_hp_mid: float = float(guard_en["hp"])
	arena._on_player_projectile_hit_enemy({"damage": 100.0, "vel": Vector2.DOWN * 500.0}, guard_en)
	var dmg_back := guard_hp_mid - float(guard_en["hp"])
	_check(dmg_front < dmg_back * 0.4, "5b. Zırhlı Muhafız önden blokladı (ön=%.1f, arka=%.1f)" % [dmg_front, dmg_back])

	# 8b. Ana oyunda LordManager üzerinden kılıç geliştirdikçe Lord'un Avı hasarının artması
	var ld_cur: Dictionary = lm.call("ensure_lord_state")
	var upg_sw := LordModelScript.create_item("sword", "common", 0, 99, "Test", t0)
	(ld_cur["inventory"] as Array).append(upg_sw)
	lm.call("equip_item", "sword", str(upg_sw["id"]))
	var dmg_p0 := float((lm.call("get_hunt_status", t0) as Dictionary)["combat"]["damage"])
	lm.call("unequip_slot", "sword")
	lm.call("add_upgrade_scrolls", 5)
	var upg_res: Dictionary = lm.call("upgrade_item", str(upg_sw["id"]), 1)
	lm.call("equip_item", "sword", str(upg_sw["id"]))
	var dmg_p1 := float((lm.call("get_hunt_status", t0) as Dictionary)["combat"]["damage"])
	_check(bool(upg_res.get("ok", false)) and bool(upg_res.get("upgraded", false)) and dmg_p1 > dmg_p0, "8b. Ana oyunda kılıç +0->+1 geliştirmesi Av hasarını artırdı (%.1f -> %.1f)" % [dmg_p0, dmg_p1])
	lm.call("equip_item", "sword", str(sw["id"]))

	# 10. Boss 2. aşama testi (%50 altı can) & 15 düşman AI davranış döngüsü
	var all_ai_ok := true
	for etype in LordHuntModelScript.ENEMY_DEFS.keys():
		arena._clear_enemies()
		arena.lord_hp = arena.lord_max_hp
		var e_inst: Dictionary = arena.spawn_enemy(str(etype), Vector2(460, 260), false)
		e_inst["cooldown_t"] = 0.0
		for _s in range(32):
			arena.step_simulation(0.05)
		if arena.vfx == null:
			all_ai_ok = false
	_check(all_ai_ok, "5c. 14 düşman + Dark Knight Boss AI döngüleri hatasız çalıştı")

	arena._clear_enemies()
	var boss_en: Dictionary = arena.spawn_enemy("dark_knight", Vector2(460, 260), false)
	boss_en["hp"] = float(boss_en["max_hp"]) * 0.45
	arena._step_enemies(0.05)
	_check(int(boss_en["phase"]) == 2, "10. Karanlık Şövalye %50 can altında 2. saldırı aşamasına geçti")

	arena.stop_run()
	arena.queue_free()
	await process_frame

	# 11 & 16. Erken çıkışta %100 taş aktarımı & Çift talep (double-claim) engeli
	var claim_early: Dictionary = lm.call("claim_hunt_run", rid1, "early_exit", 2, 10)
	_check(bool(claim_early.get("ok", false)) and int(claim_early.get("awarded_gems", 0)) == 10 and int(lm.call("get_hunt_gems")) == 10, "11. Erken çıkışta toplanan taşların %100'ü ana envantere aktarıldı (10 taş)")
	var dup_claim: Dictionary = lm.call("claim_hunt_run", rid1, "early_exit", 2, 10)
	_check(not bool(dup_claim.get("ok", true)) and str(dup_claim.get("error", "")) == "already_claimed" and int(lm.call("get_hunt_gems")) == 10, "16. Aynı macera run_id ödülü ikinci kez alınamadı")

	# 12. Ölümde %50 taş aktarımı
	var s2: Dictionary = lm.call("start_hunt_run", t0 + 4000, "run_e2e_death")
	var claim_death: Dictionary = lm.call("claim_hunt_run", str(s2.get("run_id", "")), "death", 3, 15)
	_check(bool(claim_death.get("ok", false)) and int(claim_death.get("awarded_gems", 0)) == 7 and int(lm.call("get_hunt_gems")) == 17, "12. Ölümde 15 taşın %50'si (7 taş) aktarıldı")

	# 13 & 14. Boss zaferinde %100 ödül + ana envanter senkronu
	var s3: Dictionary = lm.call("start_hunt_run", t0 + 8000, "run_e2e_win")
	var claim_win: Dictionary = lm.call("claim_hunt_run", str(s3.get("run_id", "")), "victory", 5, 24)
	var after_ld: Dictionary = lm.call("get_lord_state")
	_check(bool(claim_win.get("ok", false)) and int(claim_win.get("awarded_gems", 0)) == 24 and int(after_ld.get("hunt_boss_kills", 0)) == 1 and int(lm.call("get_hunt_gems")) == 41, "13 & 14. Boss zaferinde 24 taşın %100'ü ana state'e aktarıldı (toplam=41)")

	# 15. Taş birleştirme (%50 başarı -> ana envantere Takı; %50 başarısızlık -> 10 taş tüketimi)
	var inv_cnt_before: int = (after_ld.get("inventory", []) as Array).size()
	var craft_ok: Dictionary = lm.call("craft_hunt_accessory", 25)  # roll 25 <= 50 => başarı
	var inv_after_ok: Array = (lm.call("get_lord_state") as Dictionary).get("inventory", []) as Array
	var new_acc: Dictionary = inv_after_ok[inv_after_ok.size() - 1] if inv_after_ok.size() > inv_cnt_before else {}
	_check(
		bool(craft_ok.get("ok", false))
		and bool(craft_ok.get("success", false))
		and inv_after_ok.size() == inv_cnt_before + 1
		and (str(new_acc.get("slot_type", "")) in LordModelScript.ACCESSORY_SLOTS)
		and int(lm.call("get_hunt_gems")) == 31,
		"15a. 10 taş birleştirme başarılı (50%%): %s ana Lord envanterine eklendi (kalan=31)" % str(new_acc.get("slot_type", ""))
	)
	var craft_fail: Dictionary = lm.call("craft_hunt_accessory", 85)  # roll 85 > 50 => başarısız
	_check(
		bool(craft_fail.get("ok", false))
		and not bool(craft_fail.get("success", true))
		and (lm.call("get_lord_state") as Dictionary).get("inventory", []).size() == inv_cnt_before + 1
		and int(lm.call("get_hunt_gems")) == 21,
		"15b. 10 taş birleştirme başarısız (%50): takı verilmedi, 10 taş düştü (kalan=21)"
	)

	# TR/EN/DE/FR çeviri kontrolü
	var hunt_i18n_ok := true
	for lc in ["tr", "en", "de", "fr"]:
		loc.call("set_locale", lc, false)
		var ttl := TranslationServer.translate("hunt.title")
		var btn := TranslationServer.translate("hunt.enter_room_btn")
		if ttl == "hunt.title" or btn == "hunt.enter_room_btn":
			hunt_i18n_ok = false
		if lc != "tr" and (ttl.find("Avı") >= 0 or btn.find("ODAYA") >= 0):
			hunt_i18n_ok = false
	loc.call("set_locale", "tr", false)
	_check(hunt_i18n_ok, "17b. TR/EN/DE/FR Lord'un Avı tüm başlık ve butonları çevrildi")

	# 18. 10 Harita dizilimi, artan zorluk/ödül çarpanları ve her haritada engel/boss doğrulaması
	var maps_ok := LordHuntModelScript.MAP_DEFS.size() == 10
	var prev_hp_m := 0.0
	var seen_bosses := {}
	for m_i in range(1, 11):
		var md := LordHuntModelScript.get_map_def(m_i)
		var map_hp_m := float(md.get("hp_mult", 0.0))
		var b_t := str(md.get("boss_type", ""))
		if map_hp_m <= prev_hp_m or b_t.is_empty() or not LordHuntModelScript.ENEMY_DEFS.has(b_t) or seen_bosses.has(b_t):
			maps_ok = false
		prev_hp_m = map_hp_m
		seen_bosses[b_t] = true
		var rl := LordHuntModelScript.build_room_layout(m_i, 1)
		if (rl.get("obstacles", []) as Array).is_empty():
			maps_ok = false
	_check(maps_ok, "18. 10 farklı harita artan zorlukta, benzersiz bosslu ve 3D engellerle tanımlı")

	# 19. Sıralı harita kilit açma (Bölüm 1 zaferi -> Bölüm 2 açılır, kilitli harita enerji harcatmaz)
	ld_clean = lm.call("ensure_lord_state")
	ld_clean["hunt_unlocked_map"] = 1
	ld_clean["hunt_selected_map"] = 1
	ld_clean["hunt_energy"] = 100
	var try_locked: Dictionary = lm.call("start_hunt_run", t0 + 9000, "run_locked_2", 2)
	_check(
		not bool(try_locked.get("ok", true)) and bool(try_locked.get("locked_map", false)) and int(lm.call("get_hunt_status", t0 + 9000).get("energy", -1)) == 100,
		"19a. Kilitli Bölüm 2'ye giriş engellendi ve 0 enerji harcandı"
	)
	var s_m1: Dictionary = lm.call("start_hunt_run", t0 + 9000, "run_unlock_m1", 1)
	var c_m1: Dictionary = lm.call("claim_hunt_run", str(s_m1.get("run_id", "")), "victory", 5, 20, 1)
	var st_after_m1: Dictionary = lm.call("get_hunt_status", t0 + 9000)
	var s_m2: Dictionary = lm.call("start_hunt_run", t0 + 9100, "run_enter_m2", 2)
	_check(
		int(c_m1.get("unlocked_new_map", 0)) == 2 and int(st_after_m1.get("unlocked_map", 0)) == 2 and bool(s_m2.get("ok", false)),
		"19b. Bölüm 1 tamamlanınca Bölüm 2 kilidi açıldı ve giriş başarılı"
	)

	# 20. Archero mekanikleri: KayKit AnimationPlayer, vuruş parlaması, geri sekme, bölünen düşman, uçan düşman & engel farkı, seken tırpan
	var a2 := HuntArenaCtrlScript.new()
	root.add_child(a2)
	await process_frame
	a2.start_run("run_archero_v3", stats_geared, 777, 4)
	var lord_ap: AnimationPlayer = a2.lord_rig.call("get_anim_player") as AnimationPlayer
	_check(lord_ap != null and lord_ap.has_animation("Idle") and lord_ap.has_animation("Run"), "20a. 3D Lord karakter iskeleti ve AnimationPlayer gerçek animasyonlarla yüklendi")

	# Geri sekme + hit_flash
	a2._clear_enemies()
	var split_en: Dictionary = a2.spawn_enemy("bone_splitter", Vector2(460, 640), false)
	var pre_y: float = float((split_en["pos"] as Vector2).y)
	a2._on_player_projectile_hit_enemy({"damage": 25.0, "vel": Vector2.UP * 500.0}, split_en)
	var flash_now: float = float(split_en["rig"].get("hit_flash"))
	for _kf in range(6):
		a2.step_simulation(0.03)
	var post_y: float = float((split_en["pos"] as Vector2).y)
	_check(flash_now > 0.05 and post_y < pre_y - 2.0, "20b. Vuruş anında beyaz hit_flash (%.2f) ve yumuşak geri sekme (dy=%.1f) çalışıyor" % [flash_now, post_y - pre_y])

	# Bölünen kemik düşmanı ölünce 2 mini iskelet çıkmalı
	a2._kill_enemy(split_en)
	var mini_cnt := 0
	for en_c in a2.enemies:
		if str(en_c["state"]) != "dead" and str(en_c["type"]) == "mini_skeleton":
			mini_cnt += 1
	_check(mini_cnt == 2, "20c. Kemik Bölücü ölünce 2 adet Mini İskelet doğurdu (adet=%d)" % mini_cnt)

	# Seken tırpan düşman mermisi
	a2._clear_enemies()
	var sc_en: Dictionary = a2.spawn_enemy("scythe_mage", Vector2(460, 260), false)
	sc_en["pending_action"] = "scythe"
	a2._execute_enemy_action(sc_en, LordHuntModelScript.ENEMY_DEFS["scythe_mage"])
	var has_bouncing_scythe := false
	for pr_e in a2.vfx.projectiles:
		if bool(pr_e.get("enemy", false)) and str(pr_e.get("kind", "")) == "scythe" and int(pr_e.get("bounce", 0)) > 0:
			has_bouncing_scythe = true
	_check(has_bouncing_scythe, "20d. Tırpanlı Büyücü duvardan seken tırpan mermisi fırlattı")

	# Alçak siper (barrier) yürümeyi durdurur ama oku GEÇİRİR
	a2._walk_rects = [Rect2(400, 500, 120, 60)]
	a2._proj_rects = []
	var blocked_pos: Vector2 = a2._resolve_arena_and_pillars(Vector2(460, 530), 24.0)
	var proj_hit: Vector2 = a2._is_out_of_bounds_or_pillar(Vector2(460, 530), 4.0)
	_check(not Rect2(400, 500, 120, 60).has_point(blocked_pos) and proj_hit == Vector2.ZERO, "20e. Alçak siper yürümeyi durdurdu ancak okun üzerinden geçmesine izin verdi")

	a2.stop_run()
	a2.queue_free()
	await process_frame

	# 21. Tüm 10 Harita ve 10 Boss TR/EN/DE/FR çeviri kontrolü
	var m_i18n_ok := true
	for lc2 in ["tr", "en", "de", "fr"]:
		loc.call("set_locale", lc2, false)
		for mi2 in range(1, 11):
			var mk := "hunt.map.%d.name" % mi2
			if TranslationServer.translate(mk) == mk:
				m_i18n_ok = false
			var bk := str((LordHuntModelScript.ENEMY_DEFS[LordHuntModelScript.get_map_def(mi2)["boss_type"]] as Dictionary)["name_key"])
			if TranslationServer.translate(bk) == bk:
				m_i18n_ok = false
	loc.call("set_locale", "tr", false)
	_check(m_i18n_ok, "21. Tüm 10 harita ve 10 boss ismi 4 dilde eksiksiz çevrildi")

	# 22. Engel etrafından BFS flow-field pathfinding (canavar duvarın arkasında takılı kalmamalı)
	var a3 := HuntArenaCtrlScript.new()
	root.add_child(a3)
	await process_frame
	a3.start_run("run_ai_v4", stats_geared, 4242, 1)
	a3._clear_enemies()
	a3.lord_pos = Vector2(460.0, 1080.0)
	a3._walk_rects = [Rect2(200.0, 620.0, 520.0, 70.0)]
	a3._proj_rects = [Rect2(200.0, 620.0, 520.0, 70.0)]
	a3._rebuild_nav_grid()
	a3._update_flow_field(true)
	var skel: Dictionary = a3.spawn_enemy("skeleton_warrior", Vector2(460.0, 440.0), false)
	var nav_d: Vector2 = a3._get_nav_dir(Vector2(460.0, 440.0), a3.lord_pos, false)
	a3.lord_shot_timer = 99.0
	a3.input_move_vec = Vector2.ZERO
	for _np in range(55):
		a3.step_simulation(0.05)
	var skel_after: Vector2 = skel["pos"] as Vector2
	var skel_ok := absf(nav_d.x) > 0.25 and (absf(skel_after.x - 460.0) > 65.0 or skel_after.y > 700.0)
	# Büyük boyutlu troll + alçak siper/sandık düzeninde (Oda 2 düzeni) engellere takılmadan ilerleme
	a3._clear_enemies()
	a3._walk_rects = [Rect2(180.0, 390.0, 88.0, 88.0), Rect2(652.0, 390.0, 88.0, 88.0), Rect2(416.0, 610.0, 88.0, 88.0), Rect2(240.0, 790.0, 120.0, 62.0), Rect2(560.0, 790.0, 120.0, 62.0)]
	a3._proj_rects = [Rect2(180.0, 390.0, 88.0, 88.0), Rect2(652.0, 390.0, 88.0, 88.0), Rect2(416.0, 610.0, 88.0, 88.0)]
	a3._rebuild_nav_grid()
	a3._update_flow_field(true)
	var troll_en: Dictionary = a3.spawn_enemy("troll", Vector2(460.0, 480.0), false)
	var start_d_troll := (troll_en["pos"] as Vector2).distance_to(a3.lord_pos)
	for _nt in range(55):
		a3.step_simulation(0.05)
	var end_d_troll := (troll_en["pos"] as Vector2).distance_to(a3.lord_pos)
	_check(skel_ok and end_d_troll < start_d_troll - 110.0, "22. İskelet ve dev Troll duvar/sandık/siper engellerinin etrafından kayarak Lord'a yaklaştı (skel=%s, troll_dh=%.1f)" % [str(skel_after), start_d_troll - end_d_troll])

	# 23. İskelet silah BoneAttachment3D + melee saldırı slash_arcs ve gerçek hasar
	a3._clear_enemies()
	a3._walk_rects = []
	a3._proj_rects = []
	a3._rebuild_nav_grid()
	var skel2: Dictionary = a3.spawn_enemy("skeleton_warrior", a3.lord_pos + Vector2(0.0, -54.0), false)
	var skel_rig: Node = skel2.get("rig", null) as Node
	var bone_att_cnt := skel_rig.find_children("*", "BoneAttachment3D", true, false).size() if skel_rig != null else 0
	skel2["state"] = "chase"
	skel2["cooldown_t"] = 0.0
	a3.lord_invuln_t = 0.0
	a3.base_stats["dodge_chance"] = 0.0
	var hp_pre_melee := float(a3.lord_hp)
	a3._begin_enemy_windup(skel2, LordHuntModelScript.ENEMY_DEFS["skeleton_warrior"], Vector2.DOWN, 54.0)
	var saw_slash := false
	for _ml in range(28):
		a3.step_simulation(0.04)
		if a3.vfx != null and a3.vfx.slash_arcs.size() > 0:
			saw_slash = true
	_check(bone_att_cnt >= 1 and saw_slash and a3.lord_hp < hp_pre_melee, "23. İskelet 3D silah taşıyor (%d) ve yakında Lord'a kesik efektiyle hasar verdi (HP %.0f->%.0f)" % [bone_att_cnt, hp_pre_melee, a3.lord_hp])

	# 24. KayKit 3D ok/balta mesh'leri + uçuş izi (trails) + muzzle flash
	var has_arrow_mesh: bool = a3.vfx._get_proj_mesh("arrow") != null
	var has_axe_mesh: bool = a3.vfx._get_proj_mesh("axe_1handed") != null
	a3._clear_enemies()
	a3.spawn_enemy("goblin_raider", a3.lord_pos + Vector2(0.0, -280.0), false)
	a3.input_move_vec = Vector2.ZERO
	a3.lord_shot_timer = 0.0
	for _pt in range(5):
		a3.step_simulation(0.04)
		a3.vfx.step(0.04)
	_check(has_arrow_mesh and has_axe_mesh and a3.vfx.projectiles.size() >= 1 and a3.vfx.trails.size() >= 1, "24. KayKit 3D ok/balta mesh'leri yüklendi ve atışta uçuş izleri (trails=%d) oluştu" % a3.vfx.trails.size())

	# 25. Çoklu Archero Boss skill rotasyonları
	var boss_variety_ok := true
	for b_type in ["boss_scythe_archmage", "boss_inferno_lord", "boss_dark_emperor", "boss_shadow_sovereign"]:
		a3._clear_enemies()
		var ben: Dictionary = a3.spawn_enemy(b_type, Vector2(460.0, 320.0), false)
		var bdef: Dictionary = LordHuntModelScript.ENEMY_DEFS[b_type] as Dictionary
		var seen_skills := {}
		for _sk in range(6):
			ben["state"] = "chase"
			ben["cd"] = 0.0
			a3._begin_enemy_windup(ben, bdef, Vector2.DOWN, 280.0)
			seen_skills[str(ben.get("pending_action", ""))] = true
			a3._execute_enemy_action(ben, bdef)
			for _bs in range(6):
				a3.step_simulation(0.04)
		if seen_skills.size() < 2:
			boss_variety_ok = false
	_check(boss_variety_ok, "25. Bölüm Boss'ları çoklu özgün Archero skill rotasyonlarını (radial/laser/spiral/meteor/scythe) sorunsuz çalıştırdı")

	a3.stop_run()
	a3.queue_free()
	await process_frame

	# 26. İlk giriş 2 adımlı interaktif mini tutorial + kalıcılık + 4 dil çevirisi + Ortaçağ lobi replay butonu
	lm.call("set_hunt_tutorial_done", false)
	var ld_tut: Dictionary = lm.call("ensure_lord_state")
	ld_tut["hunt_energy"] = 100
	var modal2 := LordHuntModalScript.new()
	root.add_child(modal2)
	await process_frame
	modal2.open_modal()
	await process_frame
	var replay_btn := modal2.find_child("BtnHuntTutorialReplay", true, false) as Button
	var enter_b2 := modal2.find_child("BtnEnterHunt", true, false) as Button
	if enter_b2 != null:
		enter_b2.pressed.emit()
		await process_frame
	var tut_step1_ok := bool(modal2.get("_tut_active")) and int(modal2.get("_tut_step")) == 1
	var ac2 = modal2.get("_arena_ctrl")
	if ac2 != null:
		ac2.set("input_move_vec", Vector2.RIGHT)
		modal2.call("_advance_tutorial", 0.5)
	var tut_step2_ok := bool(modal2.get("_tut_active")) and int(modal2.get("_tut_step")) == 2
	if ac2 != null:
		ac2.set("input_move_vec", Vector2.ZERO)
		ac2.set("lord_shots_fired", int(ac2.get("lord_shots_fired")) + 2)
		modal2.call("_advance_tutorial", 0.1)
	var tut_done_ok := (not bool(modal2.get("_tut_active"))) and bool((lm.call("get_hunt_status") as Dictionary).get("tutorial_done", false))
	var tut_i18n_ok := true
	for lc3 in ["tr", "en", "de", "fr"]:
		loc.call("set_locale", lc3, false)
		for tk in ["hunt.tut.step_fmt", "hunt.tut.step1_title", "hunt.tut.step1_desc", "hunt.tut.step2_title", "hunt.tut.step2_desc", "hunt.tut.skip", "hunt.tut.done_toast"]:
			if TranslationServer.translate(tk) == tk:
				tut_i18n_ok = false
	loc.call("set_locale", "tr", false)
	_check(replay_btn != null and tut_step1_ok and tut_step2_ok and tut_done_ok and tut_i18n_ok, "26. 2 adımlı mini tutorial akışı, kalıcılık, tekrar butonu ve 4 dil çevirisi doğrulandı")
	modal2.queue_free()
	await process_frame

	# 27. Lobi vitrininde Pantolon (+3) ve tüm 8 ekipman yuvasının (4+4) eksiksiz görünmesi
	var ld_g: Dictionary = lm.call("ensure_lord_state")
	var pants_it := LordModelScript.create_item("pants", "rare", 3, 9901, "Test", 1760000000)
	var ring_it := LordModelScript.create_item("ring", "rare", 2, 9902, "Test", 1760000000)
	(ld_g["inventory"] as Array).append(pants_it)
	(ld_g["inventory"] as Array).append(ring_it)
	(ld_g["equipped"] as Dictionary)["pants"] = pants_it["id"]
	(ld_g["equipped"] as Dictionary)["ring_1"] = ring_it["id"]
	var modal3 := LordHuntModalScript.new()
	root.add_child(modal3)
	await process_frame
	modal3.open_modal()
	await process_frame
	var gear_slots_ok := true
	for g_sk in ["helmet", "chest", "pants", "boots", "sword", "shield", "gloves", "accessories"]:
		if modal3.find_child("GearSlot_" + g_sk, true, false) == null:
			gear_slots_ok = false
	var pants_slot := modal3.find_child("GearSlot_pants", true, false)
	var pants_txt_ok := false
	if pants_slot != null:
		for ch_lbl in pants_slot.find_children("*", "Label", true, false):
			if (ch_lbl as Label).text == "+3":
				pants_txt_ok = true
	_check(gear_slots_ok and pants_txt_ok, "27. Lobi vitrininde Pantolon (+3) dahil 8 ekipman yuvası (4+4) ve takı özeti görünüyor")
	modal3.queue_free()
	await process_frame

	# 28. Yarıya indirilmiş oda ve düşman taş düşme ödülleri doğrulaması
	var expected_base := {1: 1, 2: 1, 3: 2, 4: 2, 5: 4}
	var halved_rooms_ok := true
	for r_idx in expected_base.keys():
		var rdef: Dictionary = LordHuntModelScript.ROOM_REWARD_DEFS.get(r_idx, {}) as Dictionary
		if int(rdef.get("guaranteed", -1)) != int(expected_base[r_idx]):
			halved_rooms_ok = false
	var drops: Dictionary = LordHuntModelScript.ENEMY_GEM_DROP
	var halved_drops_ok := (
		absf(float((drops.get("normal", {}) as Dictionary).get("chance", 0.0)) - 0.05) < 0.001
		and absf(float((drops.get("elite", {}) as Dictionary).get("chance", 0.0)) - 0.25) < 0.001
		and absf(float((drops.get("boss", {}) as Dictionary).get("chance", 0.0)) - 1.00) < 0.001
	)
	_check(halved_rooms_ok and halved_drops_ok, "28. Odalarda ve düşmanlarda taş ödülleri yarıya indirilmiş")

	# 29. Header Elmas göstergesi + Pazar butonu sinyali + 4 dil anlık canlı çeviri yenilemesi
	var sm := root.get_node_or_null("StoreManager")
	if gs != null and typeof(gs.get("player")) == TYPE_DICTIONARY:
		(gs.get("player") as Dictionary)["diamonds"] = 345
	var modal4 := LordHuntModalScript.new()
	root.add_child(modal4)
	await process_frame
	modal4.open_modal()
	await process_frame
	var hdr_diam_lbl := modal4.find_child("LblHeaderDiamonds", true, false) as Label
	var mkt_btn := modal4.find_child("BtnHuntMarket", true, false) as Button
	var enter_cta_lbl := modal4.get("_enter_cta_lbl") as Label
	var hdr_diam_ok := (hdr_diam_lbl != null and hdr_diam_lbl.text.contains("345"))
	var market_sig_ok := [false]
	modal4.open_diamonds_market_requested.connect(func(): market_sig_ok[0] = true)
	if mkt_btn != null:
		mkt_btn.pressed.emit()
		await process_frame

	loc.call("set_locale", "en", false)
	await process_frame
	var en_mkt_ok := (mkt_btn != null and mkt_btn.text == TranslationServer.translate("hunt.lobby.market_btn") and mkt_btn.text != "hunt.lobby.market_btn")
	var en_cta_ok := (enter_cta_lbl != null and enter_cta_lbl.text == TranslationServer.translate("hunt.lobby.enter_cta") and enter_cta_lbl.text != "hunt.lobby.enter_cta")

	loc.call("set_locale", "de", false)
	await process_frame
	var de_mkt_ok := (mkt_btn != null and mkt_btn.text == TranslationServer.translate("hunt.lobby.market_btn") and mkt_btn.text != "hunt.lobby.market_btn")

	loc.call("set_locale", "fr", false)
	await process_frame
	var fr_mkt_ok := (mkt_btn != null and mkt_btn.text == TranslationServer.translate("hunt.lobby.market_btn") and mkt_btn.text != "hunt.lobby.market_btn")

	loc.call("set_locale", "tr", false)
	await process_frame
	_check(hdr_diam_ok and market_sig_ok[0] and en_mkt_ok and en_cta_ok and de_mkt_ok and fr_mkt_ok, "29. Header elmas (%s), Pazar sinyali ve TR/EN/DE/FR canlı çeviri yenilemesi çalışıyor" % (hdr_diam_lbl.text if hdr_diam_lbl != null else "?"))
	modal4.queue_free()
	await process_frame

	# 30. Realistic 3D Rigged Lion Knight Hero (yay/sadak/iskelet) ve onayli canavar/boss rigleri dogrulamasi
	var RigScript := preload("res://scripts/hunt/HuntRig3D.gd")
	var hero_rig: Node3D = RigScript.new()
	root.add_child(hero_rig)
	hero_rig.call("configure_lord", {})
	var hero_meshes: Array = hero_rig.get("_model_meshes") as Array
	var hero_skel: Skeleton3D = hero_rig.get("_skeleton") as Skeleton3D
	var hero_bones_ok := hero_skel != null and hero_skel.get_bone_count() >= 16
	var quiver_ok := hero_rig.find_child("*quiver*", true, false) != null
	var bow_ok := hero_rig.find_child("*Wooden_Bow*", true, false) != null
	var hero_ap: AnimationPlayer = hero_rig.call("get_anim_player") as AnimationPlayer
	var hero_anim_ok := hero_ap != null and hero_ap.has_animation("Idle") and hero_ap.has_animation("Run") and hero_ap.has_animation("Attack") and hero_ap.has_animation("Death")
	var enemies_ok := true
	var failed_etypes: Array = []
	for etype_3d in ["goblin_raider", "skeleton_warrior", "goblin_archer", "flame_mage", "bone_splitter", "crypt_wraith", "wolf", "boss_iron_bastion", "boss_dread_necromancer", "boss_dark_emperor"]:
		var erig: Node3D = RigScript.new()
		root.add_child(erig)
		erig.call("configure_enemy", etype_3d, false, str(etype_3d).begins_with("boss_"))
		var em_arr: Array = erig.get("_model_meshes") as Array
		var eap: AnimationPlayer = erig.call("get_anim_player") as AnimationPlayer
		if em_arr.is_empty() or eap == null:
			enemies_ok = false
			failed_etypes.append(str(etype_3d))
		erig.queue_free()
	hero_rig.queue_free()
	await process_frame
	_check(not hero_meshes.is_empty() and hero_bones_ok and quiver_ok and bow_ok and hero_anim_ok and enemies_ok, "30. 3D LionKnight Hero (skelet/yay/sadak/anim) ve onayli canavar/boss rigleri eksiksiz yukleniyor (meshes=%d bones=%s qv=%s bow=%s ha=%s en=%s bad=%s)" % [hero_meshes.size(), hero_bones_ok, quiver_ok, bow_ok, hero_anim_ok, enemies_ok, str(failed_etypes)])

	# 31. Aktif Atıl (Dash) ve Yaylım (Volley) becerileri + ekran üzeri can çubuğu projeksiyonu
	var act_vp := SubViewport.new()
	act_vp.size = Vector2i(1080, 1920)
	act_vp.own_world_3d = true
	root.add_child(act_vp)
	var act_ctrl: Node3D = HuntArenaCtrlScript.new()
	act_vp.add_child(act_ctrl)
	await process_frame
	act_ctrl.call("start_run", "test_run_31", {"max_hp": 500.0, "damage": 60.0, "attack_speed": 1.4, "move_speed": 300.0}, 0, 1)
	var start_pos: Vector2 = act_ctrl.get("lord_pos") as Vector2
	var dash1: bool = bool(act_ctrl.call("trigger_dash"))
	var dash_cd_after: float = float(act_ctrl.get("dash_cd"))
	var dash2: bool = bool(act_ctrl.call("trigger_dash"))
	act_ctrl.call("step_simulation", 0.10)
	var dashed_pos: Vector2 = act_ctrl.get("lord_pos") as Vector2
	var dash_moved_fast: bool = start_pos.distance_to(dashed_pos) > 55.0

	var vfx_node: Node3D = act_ctrl.get("vfx") as Node3D
	var projs_before: int = (vfx_node.get("projectiles") as Array).size() if vfx_node != null else 0
	var volley1: bool = bool(act_ctrl.call("trigger_volley"))
	var volley_cd_after: float = float(act_ctrl.get("volley_cd"))
	var volley2: bool = bool(act_ctrl.call("trigger_volley"))
	var projs_after: int = (vfx_node.get("projectiles") as Array).size() if vfx_node != null else 0

	var anchors: Array = act_ctrl.call("get_hp_bar_anchors") as Array
	var has_lord_anchor := false
	var has_enemy_anchor := false
	for anc in anchors:
		var ad := anc as Dictionary
		if bool(ad.get("is_lord", false)):
			has_lord_anchor = true
		else:
			has_enemy_anchor = true
	act_ctrl.call("stop_run")
	act_vp.queue_free()
	await process_frame
	_check(dash1 and dash_cd_after > 0.0 and not dash2 and dash_moved_fast and volley1 and volley_cd_after > 0.0 and not volley2 and (projs_after - projs_before) >= 5 and has_lord_anchor and has_enemy_anchor, "31. Aktif Atıl (Dash), 5-ok Yaylım (Volley) bekleme süreleri ve ekran üzeri HP bar projeksiyonu çalışıyor")

	# 32. Tek Ekranda Birlesik Lobi + 10 Bolum Sefer Haritasi, Savas Kureleri ve Canli 3D Yetenek Kamerasi
	var modal5 := LordHuntModalScript.new()
	root.add_child(modal5)
	await process_frame
	modal5.open_modal()
	await process_frame
	var hero_bg5 := modal5.find_child("HeroStageBg", true, false) as Control
	var camp_panel := modal5.find_child("CampaignMapPanel", true, false) as Control
	var callout5 := modal5.find_child("CampaignActiveCallout", true, false) as Control
	var enter_b5 := modal5.find_child("BtnEnterHunt", true, false) as Button
	var inv_b5 := modal5.find_child("BtnHuntInventory", true, false) as Button
	var forge_b5 := modal5.find_child("BtnOpenForge", true, false) as Button
	var dash_btn := modal5.find_child("BtnHuntDash", true, false) as Button
	var volley_btn := modal5.find_child("BtnHuntVolley", true, false) as Button
	var confirm_sk := modal5.find_child("BtnConfirmSkill", true, false) as Button
	var stages_ok := true
	for s_i in range(1, 11):
		if modal5.find_child("CampaignStageBtn_%d" % s_i, true, false) == null:
			stages_ok = false
	var unified_vis_ok := (hero_bg5 != null and hero_bg5.is_visible_in_tree() and camp_panel != null and camp_panel.is_visible_in_tree() and callout5 != null and callout5.is_visible_in_tree())
	var ctrl5 := modal5.get("_arena_ctrl") as Node3D
	var ren5 := ctrl5.get("arena_renderer") as Node3D if ctrl5 != null else null
	var sk_cam_ok := false
	if ren5 != null and ren5.has_method("set_skill_camera_mode"):
		ren5.call("set_skill_camera_mode", true, Vector3.ZERO)
		var cam_on := bool(ren5.get("skill_camera_active"))
		ren5.call("set_skill_camera_mode", false, Vector3.ZERO)
		var cam_off := not bool(ren5.get("skill_camera_active"))
		sk_cam_ok = cam_on and cam_off
	var nodes32_ok := (enter_b5 != null and inv_b5 != null and forge_b5 != null and dash_btn != null and volley_btn != null and confirm_sk != null)
	modal5.queue_free()
	await process_frame
	_check(nodes32_ok and stages_ok and unified_vis_ok and sk_cam_ok, "32. Birlesik Lobi + 10 Bolum Sefer Haritasi, Atil/Yaylim kureleri ve Canli 3D Yetenek Kamerasi dogrulandi")

	# 33. Lobi siyah film seridinin kaldirilmasi + Dynamic Island guvenli ust/alt bosluk kontrolu
	var gc33 := root.get_node_or_null("GameConfig")
	if gc33 != null:
		gc33.set("_safe_top_px", 150.0)
		gc33.set("_safe_bottom_px", 72.0)
	var modal33 := LordHuntModalScript.new()
	root.add_child(modal33)
	await process_frame
	modal33.open_modal()
	modal33.call("_apply_safe_area_insets")
	await process_frame
	var lobby_p33 := modal33.find_child("LobbyPanel", true, false) as Control
	var has_dark_strip := false
	if lobby_p33 != null:
		for ch33 in lobby_p33.get_children():
			if ch33 is ColorRect and (ch33 as ColorRect).anchor_top >= 0.5:
				has_dark_strip = true
	var main_vb33 := modal33.get("_lobby_main_vb") as Control
	var arena_hdr33 := modal33.get("_arena_hud_panel") as Control
	var boss_box33 := modal33.get("_boss_bar_box") as Control
	var safe_top_ok := (
		main_vb33 != null and main_vb33.offset_top >= 164.0
		and arena_hdr33 != null and arena_hdr33.offset_top >= 162.0
		and boss_box33 != null and boss_box33.offset_top >= arena_hdr33.offset_bottom
	)
	modal33.queue_free()
	if gc33 != null:
		gc33.set("_safe_top_px", 0.0)
		gc33.set("_safe_bottom_px", 0.0)
	await process_frame
	_check(not has_dark_strip and safe_top_ok, "33. Lobi alt siyah serit yok edildi ve Dynamic Island guvenli ust bosluk tum basliklarda aktif")

	# 34. KEEP_WIDTH kamera ve duvar/kose sinirlama (ekran disi kacis engeli)
	var a34 := HuntArenaCtrlScript.new()
	root.add_child(a34)
	await process_frame
	a34.start_run("run_bounds_34", stats_geared, 888, 1)
	var ren34 := a34.get("arena_renderer") as Node3D
	var cam34 := ren34.get("camera") as Camera3D if ren34 != null else null
	var keep_w_ok := cam34 != null and cam34.keep_aspect == Camera3D.KEEP_WIDTH
	a34._clear_enemies()
	var en_fly34: Dictionary = a34.spawn_enemy("crypt_wraith", Vector2(2000.0, 2000.0), false)
	var en_gnd34: Dictionary = a34.spawn_enemy("skeleton_warrior", Vector2(-300.0, -200.0), false)
	var pos_f34: Vector2 = en_fly34.get("pos", Vector2.ZERO) as Vector2
	var pos_g34: Vector2 = en_gnd34.get("pos", Vector2.ZERO) as Vector2
	var lord_c34: Vector2 = a34.call("_resolve_arena_and_pillars", Vector2(-400.0, 2000.0), 24.0, true) as Vector2
	var bounds_ok := (
		pos_f34.x <= LordHuntModelScript.ARENA_WIDTH - 48.0
		and pos_f34.y <= LordHuntModelScript.ARENA_HEIGHT - 54.0
		and pos_g34.x >= 48.0 and pos_g34.y >= 52.0
		and lord_c34.x >= 72.0 and lord_c34.y <= LordHuntModelScript.ARENA_HEIGHT - 78.0
	)
	var vp34 := cam34.get_viewport() if cam34 != null else null
	var vs34 := vp34.get_visible_rect().size if vp34 != null else Vector2(1080.0, 1920.0)
	var en_r34: Dictionary = a34.spawn_enemy("flame_mage", Vector2(1300.0, 1100.0), false)
	var lord_scr34: Vector2 = a34.call("_resolve_arena_and_pillars", Vector2(-300.0, 1100.0), 24.0, true) as Vector2
	var pos_r34: Vector2 = en_r34.get("pos", Vector2.ZERO) as Vector2
	var Arena34 := preload("res://scripts/hunt/HuntArena3D.gd")
	var sp_l34: Vector2 = cam34.unproject_position(Arena34.arena_to_world(lord_scr34)) if cam34 != null else Vector2.ZERO
	var sp_r34: Vector2 = cam34.unproject_position(Arena34.arena_to_world(pos_r34)) if cam34 != null else Vector2.ZERO
	var screen_ok := (
		cam34 != null and vs34.x > 0.0
		and sp_l34.x >= 0.0 and sp_l34.x <= vs34.x and sp_l34.y >= 0.0 and sp_l34.y <= vs34.y
		and sp_r34.x >= 0.0 and sp_r34.x <= vs34.x and sp_r34.y >= 0.0 and sp_r34.y <= vs34.y
	)
	a34.stop_run()
	a34.queue_free()
	await process_frame
	_check(keep_w_ok and bounds_ok and screen_ok, "34. Kamera KEEP_WIDTH yakın kadrajda ve Lord/canavarlar hem duvar hem ekran icinde tutuluyor")

	# 35. Tamamlanan bolumun tekrar acilmamasi, sonraki bolume otomatik gecis ve UAL/material paylasim cache
	var ld35: Dictionary = lm.call("ensure_lord_state")
	ld35["hunt_unlocked_map"] = 2
	ld35["hunt_selected_map"] = 1
	ld35["hunt_energy"] = 100
	var replay_res: Dictionary = lm.call("start_hunt_run", t0 + 9500, "run_replay_1", 1)
	var next_res: Dictionary = lm.call("start_hunt_run", t0 + 9505, "run_auto_2", 0)
	var status35: Dictionary = lm.call("get_hunt_status", t0 + 9510)
	var modal35 := LordHuntModalScript.new()
	root.add_child(modal35)
	await process_frame
	modal35.open_modal()
	await process_frame
	var sel_m35 := int(modal35.get("_selected_map"))
	var st1_btn35 := modal35.find_child("CampaignStageBtn_1", true, false) as Button
	var st1_star35 := st1_btn35.find_child("StageStarLbl", true, false) as Label if st1_btn35 != null else null
	var c35_btn := (st1_star35 != null and st1_star35.text == "★★★")
	var Rig35 := preload("res://scripts/hunt/HuntRig3D.gd")
	var Arena35 := preload("res://scripts/hunt/HuntArena3D.gd")
	var ual_cache: Dictionary = Rig35._ual_remapped_cache
	var dark_cache: Dictionary = Arena35._dark_mat_cache
	modal35.queue_free()
	await process_frame
	var c35_rep := (not bool(replay_res.get("ok", true)) and bool(replay_res.get("already_cleared", false)))
	var c35_nxt := (bool(next_res.get("ok", false)) and int(next_res.get("map_index", 0)) == 2)
	var c35_st := (int(status35.get("selected_map", 0)) == 2 and sel_m35 == 2)
	var c35_cache := (not ual_cache.is_empty() and not dark_cache.is_empty())
	_check(
		c35_rep and c35_nxt and c35_st and c35_btn and c35_cache,
		"35. Tamamlanan bolum tekrar oynanamaz, otomatik sonraki bolume gecilir ve UAL/materyal cache aktif (rep=%s nxt=%s st=%s(%d,%d) btn=%s ual=%d dark=%d)" % [c35_rep, c35_nxt, c35_st, int(status35.get("selected_map", 0)), sel_m35, c35_btn, ual_cache.size(), dark_cache.size()]
	)

	# 36. Archero Yetenek Havuzu (>=54 yetenek) ve alinan tek-kilit yeteneklerin tekrar gelmemesi
	var sk_defs := LordHuntModelScript.SKILL_DEFS
	var single_keys := ["piercing_arrow", "ricochet", "bouncing_arrow", "multishot", "fire_circle", "extra_life"]
	var single_ok := true
	var picked_single := {}
	for sk in single_keys:
		var sdef_s: Dictionary = sk_defs.get(sk, {}) as Dictionary
		if sdef_s.is_empty() or int(sdef_s.get("max_level", 0)) != 1:
			single_ok = false
		picked_single[sk] = 1
	var rng36 := RandomNumberGenerator.new()
	rng36.seed = 4242
	var no_reoffer_ok := true
	for _r36 in range(50):
		var roll36 := LordHuntModelScript.roll_skill_choices(picked_single, rng36, 3)
		for ch36 in roll36:
			if picked_single.has(str(ch36.get("id", ""))):
				no_reoffer_ok = false
	_check(
		sk_defs.size() >= 54 and single_ok and no_reoffer_ok,
		"36. Archero yetenek havuzu (%d>=54), tek-kilit kurallari ve alinan yetenegin 50 rolde tekrar gelmemesi" % sk_defs.size()
	)

	# 37. Bolum 1-10 ozel dusman cesitliligi ve 8 yeni dusman sinifinin gecerliligi
	var expected_new_enemies := ["venom_viper", "plague_spider", "crystal_golem", "void_bat", "crimson_drake", "frost_wolf", "ice_spider", "void_drake"]
	var found_new_in_maps := {}
	var all_pools_valid := true
	var adjacent_diff_ok := true
	for mi in range(1, LordHuntModelScript.TOTAL_MAPS + 1):
		var mdef := LordHuntModelScript.get_map_def(mi)
		var pool_all: Array[String] = []
		for pk in ["pool_basic", "pool_ranged", "pool_special"]:
			var arr_p: Array = mdef.get(pk, []) as Array
			for ek in arr_p:
				var eks := str(ek)
				if not LordHuntModelScript.ENEMY_DEFS.has(eks):
					all_pools_valid = false
				if eks in expected_new_enemies:
					found_new_in_maps[eks] = true
				pool_all.append(eks)
		if mi > 1:
			var prev_def := LordHuntModelScript.get_map_def(mi - 1)
			if str(prev_def.get("pool_basic", [])) == str(mdef.get("pool_basic", [])) and str(prev_def.get("pool_ranged", [])) == str(mdef.get("pool_ranged", [])):
				adjacent_diff_ok = false
	_check(
		all_pools_valid and found_new_in_maps.size() == expected_new_enemies.size() and adjacent_diff_ok,
		"37. Bolum 1-10 ozel dusman havuzlari (%d/%d yeni dusman, gecerli=%s, komsu farkli=%s)" % [found_new_in_maps.size(), expected_new_enemies.size(), all_pools_valid, adjacent_diff_ok]
	)

	# 38. Canli arenada yeni Archero kabiliyetleri (Multishot, Side/Rear, Fire Circle, Blaze Sword, Extra Life) & yeni dusmanlar
	var a38 := HuntArenaCtrlScript.new()
	root.add_child(a38)
	await process_frame
	var stats38 := LordHuntModelScript.compute_hunt_combat_stats(ld35)
	a38.start_run("run_archero_b62", stats38, 6262, 8)
	a38._clear_enemies()
	var en_v38: Dictionary = a38.spawn_enemy("crimson_drake", Vector2(460.0, 420.0), false)
	var en_g38: Dictionary = a38.spawn_enemy("crystal_golem", Vector2(260.0, 520.0), false)
	var en_f38: Dictionary = a38.spawn_enemy("frost_wolf", Vector2(660.0, 520.0), false)
	var en_p38: Dictionary = a38.spawn_enemy("venom_viper", Vector2(460.0, 620.0), false)
	a38.apply_skill_choice("multishot")
	a38.apply_skill_choice("side_arrows")
	a38.apply_skill_choice("rear_arrow")
	a38.apply_skill_choice("fire_circle")
	a38.apply_skill_choice("blaze_sword")
	a38.apply_skill_choice("extra_life")
	a38.apply_skill_choice("slow_projectile")
	a38._fire_lord_volley(Vector2.UP)
	var proj_after_fan: int = a38.vfx.projectiles.size()
	a38.step_simulation(0.05)
	a38.step_simulation(0.05)
	var orbit_cnt: int = a38.vfx.orbit_nodes.size()
	var hp_before_revive: float = a38.lord_hp
	a38._damage_lord(hp_before_revive + 9999.0)
	var revived_ok := (not a38.lord_dead and bool(a38.extra_life_used) and a38.lord_hp > 0.0)
	var spawned_ok := (not en_v38.is_empty() and not en_g38.is_empty() and not en_f38.is_empty() and not en_p38.is_empty())
	a38.stop_run()
	a38.queue_free()
	await process_frame
	_check(
		proj_after_fan >= 4 and orbit_cnt >= 3 and revived_ok and spawned_ok,
		"38. Yeni Archero yetenekleri (fan=%d orbit=%d revive=%s) & bolum dusmanlari calisiyor" % [proj_after_fan, orbit_cnt, revived_ok]
	)

	# 39. LordUpgradeModal & LordModal 1080x1920 ekrana sigiyor ve kapatma tuslari gorunur/erisilebilir
	var prev_vp_sz := root.size
	root.size = Vector2i(1080, 1920)
	var LordUpgradeModalScript := preload("res://ui/LordUpgradeModal.gd")
	var LordModalScript := preload("res://ui/LordModal.gd")
	var upg39 := LordUpgradeModalScript.new()
	root.add_child(upg39)
	upg39.open_modal()
	var lord39 := LordModalScript.new()
	root.add_child(lord39)
	lord39.open_modal()
	await process_frame
	await process_frame
	var upg_card := upg39.find_child("UpgradeAnvilCard", true, false) as Control
	var upg_close := upg39.find_child("BtnCloseUpgrade", true, false) as Button
	var lord_card := lord39.find_child("LordModalCard", true, false) as Control
	var lord_close := lord39.find_child("BtnCloseLordModal", true, false) as Button
	var upg_fit_ok := (
		upg_card != null and upg_close != null and upg_close.is_visible_in_tree()
		and upg_card.get_global_rect().end.x <= 1080.5
		and upg_close.get_global_rect().position.x >= 0.0
		and upg_close.get_global_rect().end.x <= 1080.5
		and upg_close.get_global_rect().position.y >= 40.0
	)
	var lord_fit_ok := (
		lord_card != null and lord_close != null and lord_close.is_visible_in_tree()
		and lord_card.get_global_rect().end.x <= 1080.5
		and lord_close.get_global_rect().position.x >= 0.0
		and lord_close.get_global_rect().end.x <= 1080.5
		and lord_close.get_global_rect().position.y >= 40.0
	)
	upg39.queue_free()
	lord39.queue_free()
	root.size = prev_vp_sz
	await process_frame
	_check(
		upg_fit_ok and lord_fit_ok,
		"39. Gelistirme & Lord ekranlari 1080px genislige sigiyor ve kapatma tuslari gorunur (upg=%s lord=%s)" % [upg_fit_ok, lord_fit_ok]
	)

	# 40. Karanlik Elf Okcu (goblin_archer) uzaktan veya yakin duvarda buga girmeden yaklasip ok atiyor
	var a40 := HuntArenaCtrlScript.new()
	root.add_child(a40)
	await process_frame
	a40.start_run("run_archer_fix_40", stats38, 4040, 1)
	a40._clear_enemies()
	var arch_far := a40.spawn_enemy("goblin_archer", Vector2(220.0, 260.0), false)
	arch_far["cooldown_t"] = 0.2
	var start_d40: float = (arch_far["pos"] as Vector2).distance_to(a40.lord_pos)
	var far_fired := false
	for _t40 in range(110):
		a40.lord_shot_timer = 10.0
		a40.lord_invuln_t = 10.0
		a40.step_simulation(0.05)
		for pr in a40.vfx.projectiles:
			if bool((pr as Dictionary).get("enemy", false)):
				far_fired = true
	var end_d40: float = (arch_far["pos"] as Vector2).distance_to(a40.lord_pos)
	var close_fired := false
	a40._clear_enemies()
	var arch_close := a40.spawn_enemy("goblin_archer", Vector2(460.0, 960.0), false)
	arch_close["cooldown_t"] = 0.2
	for _t40c in range(60):
		a40.lord_shot_timer = 10.0
		a40.lord_invuln_t = 10.0
		a40.step_simulation(0.05)
		for pr in a40.vfx.projectiles:
			if bool((pr as Dictionary).get("enemy", false)):
				close_fired = true
	a40.stop_run()
	a40.queue_free()
	await process_frame
	_check(
		far_fired and close_fired and end_d40 < start_d40,
		"40. Okcu Lorda yaklasip saldiriyor ve etrafinda yuvarlak buga girmiyor (far=%s close=%s dist=%.1f->%.1f)" % [far_fired, close_fired, start_d40, end_d40]
	)

	# 41. Zemin ve ucan canavarlar engellerin icine asla girmiyor
	var a41 := HuntArenaCtrlScript.new()
	root.add_child(a41)
	await process_frame
	a41.start_run("run_obs_fix_41", stats38, 4141, 1)
	a41._clear_enemies()
	var g_types := ["goblin_archer", "skeleton_warrior", "troll"]
	var f_types := ["crypt_wraith", "crimson_drake"]
	var spawned_ground: Array[Dictionary] = []
	var spawned_fly: Array[Dictionary] = []
	for wr_raw in a41._walk_rects:
		if wr_raw is Rect2:
			var wr: Rect2 = wr_raw
			for gt in g_types:
				spawned_ground.append(a41.spawn_enemy(gt, wr.get_center(), false))
	for pr_raw in a41._proj_rects:
		if pr_raw is Rect2:
			var pr_r: Rect2 = pr_raw
			for ft in f_types:
				spawned_fly.append(a41.spawn_enemy(ft, pr_r.get_center(), false))
	for _t41 in range(30):
		a41.lord_shot_timer = 10.0
		a41.lord_invuln_t = 10.0
		a41.step_simulation(0.05)
	var ground_clip := false
	for gen in spawned_ground:
		var gp: Vector2 = gen["pos"] as Vector2
		var gr: float = float(gen["radius"])
		for wr_raw in a41._walk_rects:
			if wr_raw is Rect2 and (wr_raw as Rect2).grow(gr - 1.0).has_point(gp):
				ground_clip = true
	var fly_clip := false
	for fen in spawned_fly:
		var fp: Vector2 = fen["pos"] as Vector2
		var fr: float = float(fen["radius"])
		for pr_raw in a41._proj_rects:
			if pr_raw is Rect2 and (pr_raw as Rect2).grow(fr - 1.0).has_point(fp):
				fly_clip = true
	a41.stop_run()
	a41.queue_free()
	await process_frame
	_check(
		not ground_clip and not fly_clip and spawned_ground.size() > 0,
		"41. Tum canavarlar engellerin disinda tutuluyor (ground_clip=%s fly_clip=%s g=%d f=%d)" % [ground_clip, fly_clip, spawned_ground.size(), spawned_fly.size()]
	)

	# 42. Elit Elf/Golge Suikastci (shadow_assassin) uzaktan 3lu ok firlatiyor & Berserker atilma yapiyor
	var a42 := HuntArenaCtrlScript.new()
	root.add_child(a42)
	await process_frame
	a42.start_run("run_elf_triple_42", stats38, 4242, 7)
	a42._clear_enemies()
	var sh42 := a42.spawn_enemy("shadow_assassin", Vector2(460.0, 620.0), false)
	sh42["cooldown_t"] = 0.1
	var arrow_cnt := 0
	for _t42 in range(50):
		a42.lord_shot_timer = 10.0
		a42.lord_invuln_t = 10.0
		a42.step_simulation(0.05)
		var cur_arrows := 0
		for pr in a42.vfx.projectiles:
			var pd := pr as Dictionary
			if bool(pd.get("enemy", false)) and str(pd.get("kind", "")) == "arrow":
				cur_arrows += 1
		arrow_cnt = maxi(arrow_cnt, cur_arrows)
	a42._clear_enemies()
	var bz42 := a42.spawn_enemy("barbarian_berserker", Vector2(460.0, 880.0), false)
	bz42["cooldown_t"] = 0.05
	var bz_dashed := false
	for _tb42 in range(30):
		a42.lord_shot_timer = 10.0
		a42.lord_invuln_t = 10.0
		a42.step_simulation(0.05)
		if str(bz42.get("pending_action", "")) == "dash" or str(bz42.get("state", "")) == "dash":
			bz_dashed = true
			break
	a42.stop_run()
	a42.queue_free()
	await process_frame
	_check(
		arrow_cnt >= 3 and bz_dashed,
		"42. shadow_assassin uzaktan 3lu ok firlatiyor (%d>=3) & barbarian_berserker atilma yapiyor (%s)" % [arrow_cnt, bz_dashed]
	)

	# 43. Sefer haritasi dokunmatik kaydirma, buyutulmus skill tuslari & 20 Elmas canlanma akisi (TR/EN/DE/FR)
	var m43 := LordHuntModalScript.new()
	root.add_child(m43)
	await process_frame
	m43.open_modal()
	await process_frame
	var c_canvas := m43.get("_campaign_canvas") as Control
	var c_scroll := m43.get("_campaign_scroll") as ScrollContainer
	if c_scroll != null:
		# Başlangıç konumu ne olursa olsun testi deterministik yap.
		c_scroll.scroll_vertical = 0
		await process_frame
	var scroll_before := c_scroll.scroll_vertical if c_scroll != null else 0
	var rect_m := c_scroll.get_global_rect() if c_scroll != null else Rect2(0, 900, 1080, 600)
	var ev_touch := InputEventScreenTouch.new()
	ev_touch.index = 0
	ev_touch.pressed = true
	ev_touch.position = rect_m.get_center()
	m43._input(ev_touch)
	var ev_drag := InputEventScreenDrag.new()
	ev_drag.index = 0
	ev_drag.position = rect_m.get_center() + Vector2(0, -320)
	m43._input(ev_drag)
	var scroll_after := c_scroll.scroll_vertical if c_scroll != null else 0
	var ev_rel := InputEventScreenTouch.new()
	ev_rel.index = 0
	ev_rel.pressed = false
	ev_rel.position = ev_drag.position
	m43._input(ev_rel)
	await process_frame
	var scroll_final := c_scroll.scroll_vertical if c_scroll != null else 0
	# Parmak kalktıktan ve lobi yenilendikten sonra konum korunmalı (geri sıçramamalı).
	m43.call("_refresh_lobby")
	await process_frame
	var scroll_persist := c_scroll.scroll_vertical if c_scroll != null else 0
	var scroll_ok := c_canvas != null and c_canvas.mouse_filter == Control.MOUSE_FILTER_PASS \
		and scroll_after > scroll_before \
		and absi(scroll_final - scroll_after) <= 1 \
		and absi(scroll_persist - scroll_final) <= 1

	var d43 := m43.find_child("BtnHuntDash", true, false) as Button
	var v43 := m43.find_child("BtnHuntVolley", true, false) as Button
	var skill_btns_ok := d43 != null and v43 != null and (d43.offset_right - d43.offset_left) >= 150.0 and d43.offset_bottom <= -80.0 and (v43.offset_right - v43.offset_left) >= 150.0 and v43.offset_bottom <= -80.0

	# Revive flow: < 20 elmas -> pazar sinyali + elmas eklenince guncelleme -> Evet -> full HP canlanma -> Hayir -> normal olum
	var sm43 := root.get_node_or_null("StoreManager")
	var p43: Dictionary = gs.get("player") as Dictionary
	p43["diamonds"] = 5
	ld_clean["hunt_energy"] = 100
	var market_opened := [false]
	m43.open_diamonds_market_requested.connect(func(): market_opened[0] = true)
	m43.call("_on_enter_hunt_pressed")
	await process_frame
	var a43 := m43.get("_arena_ctrl") as Node3D
	a43.set("lord_hp", 0.0)
	a43.set("lord_dead", true)
	m43.call("_on_arena_run_finished", "death", 1, 4)
	await process_frame
	var rev_ov := m43.get("_revive_overlay") as Control
	var rev_d_lbl := m43.get("_revive_diamonds_lbl") as Label
	var rev_yes := m43.find_child("BtnReviveYes", true, false) as Button
	var rev_no := m43.find_child("BtnReviveNo", true, false) as Button
	var shown_5 := rev_ov != null and rev_ov.visible and rev_d_lbl != null and "5" in rev_d_lbl.text
	if rev_yes != null:
		rev_yes.pressed.emit()
	await process_frame
	var opened_mkt_ok := bool(market_opened[0]) and rev_ov.visible
	# Simdi elmas satin alinmis gibi 30 elmas ekle ve diamonds_changed yay
	p43["diamonds"] = 30
	if sm43 != null and sm43.has_signal("diamonds_changed"):
		sm43.emit_signal("diamonds_changed", 30)
	await process_frame
	var updated_30 := rev_d_lbl != null and "30" in rev_d_lbl.text
	if rev_yes != null:
		rev_yes.pressed.emit()
	await process_frame
	var revived_43_ok := (not rev_ov.visible) and (not bool(a43.get("lord_dead"))) and is_equal_approx(float(a43.get("lord_hp")), float(a43.get("lord_max_hp"))) and int((gs.get("player") as Dictionary).get("diamonds", 0)) == 10
	# Ikinci olumde Hayir secilince normal olum ekrani acilmali
	m43.call("_on_arena_run_finished", "death", 1, 4)
	await process_frame
	if rev_no != null:
		rev_no.pressed.emit()
	await process_frame
	var res_ov43 := m43.get("_result_overlay") as Control
	var declined_ok := res_ov43 != null and res_ov43.visible

	# 4 dilde revive anahtarlari eksiksiz
	var rev_i18n_ok := true
	for lc43 in ["tr", "en", "de", "fr"]:
		loc.call("set_locale", lc43, false)
		for rk in ["hunt.revive.title", "hunt.revive.yes_btn", "hunt.revive.no_btn"]:
			if tr(rk) == rk:
				rev_i18n_ok = false
	loc.call("set_locale", "tr", false)
	m43.queue_free()
	await process_frame
	_check(
		scroll_ok and skill_btns_ok and shown_5 and opened_mkt_ok and updated_30 and revived_43_ok and declined_ok and rev_i18n_ok,
		"43. Harita dokunmatik kaydirma, buyuk skill tuslari ve 20 Elmas canlanma + pazar akisi (%s,%s,%s,%s,%s,%s,%s,%s)" % [scroll_ok, skill_btns_ok, shown_5, opened_mkt_ok, updated_30, revived_43_ok, declined_ok, rev_i18n_ok]
	)

	# 44. Ilk tas birlestirmede %100 garanti taki cikisi
	var ld44: Dictionary = lm.call("ensure_lord_state")
	ld44["hunt_first_craft_done"] = false
	ld44["hunt_gems"] = 10
	var fc_res: Dictionary = lm.call("craft_hunt_accessory") as Dictionary
	var ld44_after: Dictionary = lm.call("get_lord_state")
	var fc_ok := bool(fc_res.get("ok", false)) and bool(fc_res.get("success", false)) and bool(fc_res.get("first_craft_guaranteed", false)) and bool(ld44_after.get("hunt_first_craft_done", false))
	_check(fc_ok, "44. Ilk tas birlestirmede %%100 garanti taki cikiyor ve hunt_first_craft_done islendi (%s)" % fc_ok)
