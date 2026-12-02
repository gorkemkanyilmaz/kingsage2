extends Node2D
## HuntArenaRenderer — 5 farklı Orta Çağ odası için taş zemin, duvar siperleri,
## yanan meşale ışıkları, taş sütun engeller ve kilitli/açık kuzey kapısı çizimi.

const LordHuntModelScript := preload("res://scripts/model/LordHuntModel.gd")

var room_index: int = 1
var room_def: Dictionary = {}
var gate_open: bool = false
var gate_anim_t: float = 0.0
var anim_time: float = 0.0


func configure_room(idx: int) -> void:
	room_index = clampi(idx, 1, LordHuntModelScript.TOTAL_ROOMS)
	room_def = LordHuntModelScript.ROOM_DEFS.get(room_index, LordHuntModelScript.ROOM_DEFS[1])
	gate_open = false
	gate_anim_t = 0.0
	queue_redraw()


func set_gate_open(open: bool) -> void:
	gate_open = open
	queue_redraw()


func step(delta: float) -> void:
	anim_time += delta
	var target := 1.0 if gate_open else 0.0
	gate_anim_t = move_toward(gate_anim_t, target, delta * 2.4)
	queue_redraw()


func get_gate_rect() -> Rect2:
	var gx := (LordHuntModelScript.ARENA_WIDTH - LordHuntModelScript.GATE_WIDTH) * 0.5
	return Rect2(gx, 0.0, LordHuntModelScript.GATE_WIDTH, LordHuntModelScript.GATE_HEIGHT + 24.0)


func get_pillars() -> Array:
	return room_def.get("pillars", []) as Array if typeof(room_def.get("pillars")) == TYPE_ARRAY else []


func _draw() -> void:
	var w: float = LordHuntModelScript.ARENA_WIDTH
	var h: float = LordHuntModelScript.ARENA_HEIGHT
	var col_a: Color = room_def.get("floor_a", Color(0.16, 0.14, 0.14))
	var col_b: Color = room_def.get("floor_b", Color(0.13, 0.11, 0.12))
	var accent: Color = room_def.get("accent", Color(0.75, 0.58, 0.28))

	# 1) Dış taş çerçeve arka planı
	draw_rect(Rect2(-40, -56, w + 80, h + 96), Color(0.06, 0.05, 0.07), true)

	# 2) Taş karo zemin
	var tile := 92.0
	var cols := int(ceil(w / tile))
	var rows := int(ceil(h / tile))
	for ry in range(rows):
		for cx in range(cols):
			var rx := float(cx) * tile
			var ty := float(ry) * tile
			var rw := minf(tile, w - rx)
			var rh := minf(tile, h - ty)
			var checker := ((cx + ry) % 2) == 0
			var tc := col_a if checker else col_b
			if ((cx * 7 + ry * 13 + room_index * 5) % 9) == 0:
				tc = tc.darkened(0.10)
			draw_rect(Rect2(rx + 1.0, ty + 1.0, maxf(1.0, rw - 2.0), maxf(1.0, rh - 2.0)), tc, true)

	# 3) Oda temasına özgü Orta Çağ zemin detayı
	if room_index == 5:
		# Kraliyet kırmızı halısı & Boss rün dairesi
		draw_rect(Rect2(w * 0.5 - 86, 40, 172, h - 100), Color(0.32, 0.08, 0.10, 0.72), true)
		draw_rect(Rect2(w * 0.5 - 76, 40, 152, h - 100), Color(0.75, 0.55, 0.20, 0.30), false, 3.0)
		draw_arc(Vector2(w * 0.5, 290), 145.0, 0.0, TAU, 36, Color(0.86, 0.28, 0.22, 0.35), 3.0)
	elif room_index == 3 or room_index == 4:
		draw_arc(Vector2(w * 0.5, h * 0.5), 118.0, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.24), 2.5)
	else:
		draw_circle(Vector2(w * 0.5, h * 0.52), 95.0, Color(accent.r, accent.g, accent.b, 0.07))

	# 4) Kuzey duvar siperleri ve Çıkış Kapısı
	var wall_thick := 36.0
	draw_rect(Rect2(-24, -36, w + 48, wall_thick), Color(0.20, 0.18, 0.22), true)
	draw_rect(Rect2(-24, h, w + 48, 28), Color(0.18, 0.16, 0.20), true)
	draw_rect(Rect2(-24, 0, 24, h), Color(0.18, 0.16, 0.20), true)
	draw_rect(Rect2(w, 0, 24, h), Color(0.18, 0.16, 0.20), true)
	draw_rect(Rect2(0, 0, w, h), Color(accent.r, accent.g, accent.b, 0.48), false, 3.0)

	# Kapı kemeri (Kuzey ortası)
	var gx := (w - LordHuntModelScript.GATE_WIDTH) * 0.5
	var gw := LordHuntModelScript.GATE_WIDTH
	draw_rect(Rect2(gx - 14, -40, gw + 28, 52), Color(0.28, 0.25, 0.28), true)
	draw_rect(Rect2(gx, -28, gw, 40), Color(0.04, 0.03, 0.05), true)

	if gate_anim_t > 0.05:
		var glow_a := gate_anim_t * (0.45 + 0.20 * sin(anim_time * 5.0))
		draw_rect(Rect2(gx + 6, -24, gw - 12, 34), Color(1.0, 0.82, 0.34, glow_a), true)
		draw_rect(Rect2(gx + 8, 8, gw - 16, 56), Color(1.0, 0.80, 0.28, glow_a * 0.38), true)
		# Yön okları (Yukarı geç!)
		for a_i in range(2):
			var ay := 52.0 - float(a_i) * 18.0 - fmod(anim_time * 32.0, 14.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(w * 0.5, ay - 12), Vector2(w * 0.5 - 16, ay + 4), Vector2(w * 0.5 + 16, ay + 4)
			]), Color(1.0, 0.88, 0.38, gate_anim_t * 0.85))

	# Demir parmaklık (kilitliyken aşağıda, açılınca yukarı kalkar)
	var bars_drop := (1.0 - gate_anim_t) * 38.0
	if bars_drop > 2.0:
		for b_i in range(6):
			var bx := gx + 14.0 + float(b_i) * ((gw - 28.0) / 5.0)
			draw_line(Vector2(bx, -28), Vector2(bx, -28 + bars_drop), Color(0.42, 0.44, 0.50), 4.0)
		draw_line(Vector2(gx + 6, -28 + bars_drop * 0.5), Vector2(gx + gw - 6, -28 + bars_drop * 0.5), Color(0.38, 0.40, 0.46), 3.0)

	# 5) Köşe Meşale / Mangalları ve sıcak ışık hareleri
	var torches := [
		Vector2(34, 34), Vector2(w - 34, 34),
		Vector2(34, h - 34), Vector2(w - 34, h - 34),
	]
	for i in range(torches.size()):
		var tp: Vector2 = torches[i]
		var flk := 0.88 + 0.12 * sin(anim_time * 11.0 + float(i) * 1.7)
		draw_circle(tp, 74.0 * flk, Color(1.0, 0.54, 0.16, 0.11))
		draw_circle(tp, 34.0 * flk, Color(1.0, 0.68, 0.24, 0.22))
		draw_circle(tp, 11.0, Color(0.24, 0.20, 0.18))
		draw_circle(tp + Vector2(0, -2), 6.5 * flk, Color(1.0, 0.72, 0.24))
		draw_circle(tp + Vector2(0, -3), 3.2 * flk, Color(1.0, 0.96, 0.78))

	# 6) Oda taş sütunları (gerçek çarpışma ve gölgeli)
	for pr_raw in get_pillars():
		if not (pr_raw is Rect2):
			continue
		var pr: Rect2 = pr_raw
		draw_rect(Rect2(pr.position + Vector2(8, 12), pr.size), Color(0.0, 0.0, 0.0, 0.42), true)
		draw_rect(pr, Color(0.25, 0.23, 0.27), true)
		draw_rect(Rect2(pr.position + Vector2(6, 6), pr.size - Vector2(12, 16)), Color(0.34, 0.31, 0.36), true)
		draw_rect(pr, Color(accent.r, accent.g, accent.b, 0.55), false, 2.5)
