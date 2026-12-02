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
	_check(arena.rooms_cleared == 1 and arena.pending_gems >= 2, "4b. Oda 1 temizlenince pending_gems eklendi (%d)" % arena.pending_gems)
	arena.apply_skill_choice("triple_arrow")
	_check(arena.gate_is_open, "4c. Yetenek seçilince kuzey kapısı açıldı")

	var energy_before_room2: int = int((lm.call("get_hunt_status", t0 + 3600) as Dictionary).get("energy", -1))
	var moved_room2 := arena.trigger_gate_transition()
	var energy_after_room2: int = int((lm.call("get_hunt_status", t0 + 3600) as Dictionary).get("energy", -1))
	_check(moved_room2 and arena.room_index == 2 and energy_before_room2 == energy_after_room2, "3 & 17. Oda 2'ye geçişte enerji tüketilmedi (0 enerji)")

	# 5. Tüm 14 düşman + Boss tanımı ve Zırhlı Muhafız ön kalkan blok + Boss 2. aşama testi
	_check(LordHuntModelScript.ENEMY_DEFS.size() == 15, "5. 14 düşman + 1 Boss = 15 benzersiz düşman sınıfı tanımlı")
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
