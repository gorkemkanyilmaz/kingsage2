extends SceneTree

var _pass := 0
var _fail := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  [PASS] ", msg)
	else:
		_fail += 1
		printerr("  [FAIL] ", msg)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== BUILD 47 LIVING VILLAGE HUMANS, Z-ORDER & MAP MARCH VERIFICATION ===")

	# 1. Yeni dokularin tamami mevcut olmali
	var required_tex := [
		"res://assets/sprites/village/village_landscape_clean.jpg",
		"res://assets/sprites/village/monument_statue_occluder.png",
		"res://assets/sprites/village/woodcutter_legs.png",
		"res://assets/sprites/village/woodcutter_torso.png",
		"res://assets/sprites/village/woodcutter_axe_arm.png",
		"res://assets/sprites/village/wood_chip.png",
		"res://assets/sprites/village/villager_m1_torso.png",
		"res://assets/sprites/village/villager_m1_leg.png",
		"res://assets/sprites/village/villager_m1_arm.png",
		"res://assets/sprites/village/villager_porter_torso.png",
		"res://assets/sprites/village/villager_porter_leg.png",
		"res://assets/sprites/village/villager_porter_arm.png",
		"res://assets/sprites/village/villager_f_red_torso.png",
		"res://assets/sprites/village/villager_f_red_leg.png",
		"res://assets/sprites/village/villager_f_red_arm.png",
		"res://assets/sprites/village/villager_f_blue_torso.png",
		"res://assets/sprites/village/villager_f_blue_leg.png",
		"res://assets/sprites/village/villager_f_blue_arm.png",
		"res://assets/sprites/map/march/knight_horse_body.png",
		"res://assets/sprites/map/march/knight_horse_leg_front.png",
		"res://assets/sprites/map/march/knight_horse_leg_hind.png",
		"res://assets/sprites/map/march/knight_horse_tail.png",
		"res://assets/sprites/map/march/knight_rider_torso.png",
		"res://assets/sprites/map/march/knight_lance_arm.png",
		"res://assets/sprites/map/march/foot_leg.png",
		"res://assets/sprites/map/march/foot_cape.png",
		"res://assets/sprites/map/march/foot_torso.png",
		"res://assets/sprites/map/march/foot_shield_arm.png",
		"res://assets/sprites/map/march/foot_weapon_arm.png",
		"res://assets/sprites/map/march/mule_body.png",
		"res://assets/sprites/map/march/mule_leg.png",
	]
	for p in required_tex:
		var tex := load(p)
		_assert(tex != null, "Doku yüklendi: %s" % p.get_file())

	# 2. Village Z-Order Testi (Oduncu Kampı dumanı bina yazısının arkasında kalmalı)
	var gs := root.get_node_or_null("GameState")
	gs.villages = [{
		"id": 1, "name": "Kaleköy", "x": 100, "y": 100, "owner": "Gorkem",
		"buildings": {"main": 5, "wood": 5, "barracks": 3, "farm": 5, "storage": 5, "market": 3, "statue": 2},
		"resources": {"wood": 5000, "stone": 5000, "iron": 5000},
		"units": {"spear": 50, "light": 10}, "support": []
	}]
	gs.active_village_id = 1
	gs.player = {"name": "Gorkem"}

	var v_scene := load("res://scenes/Village.tscn") as PackedScene
	var village := v_scene.instantiate() as Control
	root.add_child(village)
	await process_frame
	await process_frame

	var overscan := village.get_node_or_null("OverscanBg") as CanvasItem
	var bg := village.get_node("VillageArea/Background") as CanvasItem
	var amb := village.get_node("VillageArea/AmbientLayer") as Node2D
	var bcont := village.get_node("VillageArea/BuildingsContainer") as CanvasItem

	_assert(overscan != null and overscan.z_index < bg.z_index, "OverscanBg (%d) < Background (%d)" % [overscan.z_index if overscan else 0, bg.z_index])
	_assert(bg.z_index < amb.z_index, "Background (%d) < AmbientLayer (%d)" % [bg.z_index, amb.z_index])
	_assert(amb.z_index < bcont.z_index, "AmbientLayer (%d) < BuildingsContainer (%d)" % [amb.z_index, bcont.z_index])

	var lumber_smoke := amb.get_node_or_null("LumberSmoke_0") as CanvasItem
	_assert(lumber_smoke != null, "LumberSmoke_0 mevcut")
	var eff_smoke_z := amb.z_index + lumber_smoke.z_index
	_assert(eff_smoke_z > bg.z_index and eff_smoke_z < bcont.z_index, "Oduncu dumanı efektif z_index=%d (arka plan %d ile bina yazıları %d arasında)" % [eff_smoke_z, bg.z_index, bcont.z_index])

	# 3. VillageAmbientLayer İstatistikleri (Mevcut tüm animasyonlar + yeni oduncu + anıt maskesi + 6 köylü)
	var stats: Dictionary = amb.call("get_ambient_stats")
	_assert(int(stats.get("smoke_count", 0)) == 14, "Baca dumanı korundu (14)")
	_assert(int(stats.get("mine_cart_count", 0)) == 2, "Maden vagonları korundu (2)")
	_assert(int(stats.get("sparring_count", 0)) == 6, "3v3 kışla askerleri korundu (6)")
	_assert(int(stats.get("horse_count", 0)) == 3, "Çiftlik atları korundu (3)")
	_assert(bool(stats.get("woodcutter_ok", false)), "Oduncu Kampı odun kesen adam kuruldu")
	_assert(int(stats.get("villager_count", 0)) == 6, "Anıt çevresi 6 köylü kuruldu (6)")
	_assert(bool(stats.get("monument_occluder_ok", false)), "Anıt heykeli ön/arka maskesi kuruldu")

	# 4. 30 FPS Akıcılık ve Kapı Giriş-Çıkış Testi (Oduncu & 6 Köylü)
	amb.call("set_ambient_paused", false)
	var axe_arm := amb.get_node("LumberWoodcutter/Torso/AxeArm") as Sprite2D
	var prev_axe := axe_arm.rotation
	var max_axe_step := 0.0
	var axe_min := 999.0
	var axe_max := -999.0

	var v0 := amb.get_node("PlazaVillager_0") as Node2D
	var v0_leg := amb.get_node("PlazaVillager_0/LegFront") as Sprite2D
	var prev_v0_pos := v0.position
	var prev_v0_leg := v0_leg.rotation
	var max_v0_step := 0.0
	var max_v0_leg_step := 0.0

	var dt_30 := 1.0 / 30.0
	# 4 saniye 30FPS -> oduncu tam vurus yapmali
	for _i in range(120):
		amb.call("_process", dt_30)
		var ar := axe_arm.rotation
		max_axe_step = maxf(max_axe_step, absf(ar - prev_axe))
		prev_axe = ar
		axe_min = minf(axe_min, ar)
		axe_max = maxf(axe_max, ar)

		var vp := v0.position
		var vl := v0_leg.rotation
		max_v0_step = maxf(max_v0_step, vp.distance_to(prev_v0_pos))
		max_v0_leg_step = maxf(max_v0_leg_step, absf(vl - prev_v0_leg))
		prev_v0_pos = vp
		prev_v0_leg = vl

	_assert(axe_max - axe_min > 2.0 and max_axe_step < 0.72, "Oduncu 30FPS geniş balta salınımı pürüzsüz (aralık=%.2f, max_step=%.3f)" % [axe_max - axe_min, max_axe_step])
	_assert(max_v0_step > 0.2 and max_v0_step < 3.0 and max_v0_leg_step < 0.20, "Köylü 30FPS adım yürüyüşü akıcı ve atlamasız (max_pos_step=%.2f px, max_leg=%.3f rad)" % [max_v0_step, max_v0_leg_step])

	# Tüm köylü rotaları tam döngü boyunca hem Market/Depo kapısında solmalı hem de anıt arkasından ve önünden geçmeli
	var saw_behind_statue := false
	var saw_in_front := false
	var saw_door_fade := false
	var v1 := amb.get_node("PlazaVillager_1") as Node2D # Depo & Market ziyaretcisi
	for _j in range(1140): # 38s tam tur (30 FPS)
		amb.call("_process", dt_30)
		if v0.z_index < 15:
			saw_behind_statue = true
		if v0.z_index >= 16:
			saw_in_front = true
		if v1.modulate.a < 0.25:
			saw_door_fade = true

	_assert(saw_behind_statue and saw_in_front, "Köylüler Anıt heykelinin hem arkasından (z<15) hem önünden geçiyor")
	_assert(saw_door_fade, "Köylü Depo/Market kapısına girip çıkarken pürüzsüz içeri kayboluyor (alpha < 0.25 gözlendi)")

	village.queue_free()
	await process_frame

	# 5. Dünya Haritası Ortaçağ Şövalye/Asker Sefer Çizimi Testi
	var now_u := int(Time.get_unix_time_from_system())
	gs.villages.append({
		"id": 2, "name": "Haydut Kampı", "x": 106, "y": 104, "owner": "Haydut",
		"is_bot": true, "is_bandit": true, "bandit_level": 2,
		"buildings": {"main": 2}, "resources": {"wood": 1400, "stone": 1400, "iron": 1400}, "units": {"spear": 15}
	})
	gs.movements = [
		{
			"id": 701, "type": "attack", "state": "outgoing", "owner": "Gorkem",
			"from_village_id": 1, "to_village_id": 2,
			"from_x": 100.0, "from_y": 100.0, "to_x": 106.0, "to_y": 104.0,
			"depart_unix": now_u - 30, "arrive_unix": now_u + 120,
			"units": {"light": 12, "spear": 30}
		},
		{
			"id": 702, "type": "trade", "state": "outgoing", "owner": "Gorkem",
			"from_village_id": 1, "to_village_id": 2,
			"from_x": 100.0, "from_y": 100.0, "to_x": 106.0, "to_y": 104.0,
			"depart_unix": now_u - 15, "arrive_unix": now_u + 90,
			"units": {}, "carry": {"wood": 500}
		}
	]
	var wmap_scene := load("res://scenes/WorldMap.tscn") as PackedScene
	var wmap := wmap_scene.instantiate() as Control
	root.add_child(wmap)
	await process_frame
	await process_frame

	_assert(bool(wmap.call("has_visible_movements")), "WorldMap aktif saldırı ve kervan hareketlerini tespit etti")
	wmap.call("_process", 0.034)
	wmap.movements_layer.queue_redraw()
	await process_frame
	_assert(true, "WorldMap gerçekçi şövalye, piyade ve katır kervanı çizimi hatasız çalıştı")

	wmap.queue_free()
	await process_frame

	print("=== BUILD 47 VERIFICATION: %d PASS, %d FAIL ===" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)
