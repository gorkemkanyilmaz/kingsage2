extends Node2D
## HuntVFX — Ok/büyü mermileri, saldırı uyarı alanları (telegraph), ateş/zehir havuzları,
## patlamalar, yıldırım zinciri, kutsal aura, kalkan blok kıvılcımları ve yüzen hasar metinleri.

const FontNunitoBold := preload("res://assets/fonts/Nunito-Bold.ttf")

var projectiles: Array[Dictionary] = []
var bombs: Array[Dictionary] = []
var zones: Array[Dictionary] = []
var bursts: Array[Dictionary] = []
var lightnings: Array[Dictionary] = []
var slash_arcs: Array[Dictionary] = []
var telegraphs: Array[Dictionary] = []
var floating_texts: Array[Dictionary] = []
var holy_aura_radius: float = 0.0
var holy_aura_center: Vector2 = Vector2.ZERO
var spirit_pos: Vector2 = Vector2.ZERO
var spirit_active: bool = false
var anim_time: float = 0.0
var shake_strength: float = 0.0


func clear_all() -> void:
	projectiles.clear()
	bombs.clear()
	zones.clear()
	bursts.clear()
	lightnings.clear()
	slash_arcs.clear()
	telegraphs.clear()
	floating_texts.clear()
	holy_aura_radius = 0.0
	spirit_active = false
	shake_strength = 0.0
	queue_redraw()


func add_shake(amount: float) -> void:
	shake_strength = maxf(shake_strength, amount)


func add_burst(pos: Vector2, radius: float, color: Color, duration: float = 0.35) -> void:
	bursts.append({
		"pos": pos,
		"radius": radius,
		"color": color,
		"t": 0.0,
		"dur": duration,
	})


func add_lightning(points: PackedVector2Array, color: Color = Color(0.62, 0.88, 1.0)) -> void:
	lightnings.append({
		"points": points,
		"color": color,
		"t": 0.0,
		"dur": 0.24,
	})


func add_slash_arc(center: Vector2, angle: float, radius: float, color: Color) -> void:
	slash_arcs.append({
		"center": center,
		"angle": angle,
		"radius": radius,
		"color": color,
		"t": 0.0,
		"dur": 0.26,
	})


func add_floating_text(pos: Vector2, text: String, color: Color, scale_mult: float = 1.0) -> void:
	floating_texts.append({
		"pos": pos + Vector2(randf_range(-14.0, 14.0), -22.0),
		"text": text,
		"color": color,
		"scale": scale_mult,
		"t": 0.0,
		"dur": 0.72,
	})


func step(delta: float) -> void:
	anim_time += delta
	shake_strength = maxf(0.0, shake_strength - delta * 28.0)

	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		b["t"] = float(b["t"]) + delta
		if float(b["t"]) >= float(b["dur"]):
			bursts.remove_at(i)

	for i in range(lightnings.size() - 1, -1, -1):
		var l: Dictionary = lightnings[i]
		l["t"] = float(l["t"]) + delta
		if float(l["t"]) >= float(l["dur"]):
			lightnings.remove_at(i)

	for i in range(slash_arcs.size() - 1, -1, -1):
		var sa: Dictionary = slash_arcs[i]
		sa["t"] = float(sa["t"]) + delta
		if float(sa["t"]) >= float(sa["dur"]):
			slash_arcs.remove_at(i)

	for i in range(floating_texts.size() - 1, -1, -1):
		var ft: Dictionary = floating_texts[i]
		ft["t"] = float(ft["t"]) + delta
		ft["pos"] = (ft["pos"] as Vector2) + Vector2(0, -48.0 * delta)
		if float(ft["t"]) >= float(ft["dur"]):
			floating_texts.remove_at(i)

	queue_redraw()


func _draw() -> void:
	# 1) Zemin ateş/zehir havuzları
	for z in zones:
		var zp: Vector2 = z.get("pos", Vector2.ZERO)
		var zr: float = float(z.get("radius", 90.0))
		var zc: Color = z.get("color", Color(1.0, 0.42, 0.14))
		var pulse := 0.85 + 0.15 * sin(anim_time * 8.0)
		draw_circle(zp, zr, Color(zc.r, zc.g, zc.b, 0.24 * pulse))
		draw_arc(zp, zr, 0.0, TAU, 28, Color(zc.r, zc.g, zc.b, 0.65), 2.5)
		for f_i in range(4):
			var ang := anim_time * 2.2 + float(f_i) * (TAU * 0.25)
			var ep := zp + Vector2(cos(ang), sin(ang)) * (zr * 0.48)
			draw_circle(ep, 6.0 * pulse, Color(1.0, 0.72, 0.24, 0.55))

	# 2) Saldırı uyarı alanları (daire, çizgi, koni)
	for tg in telegraphs:
		var kind: String = str(tg.get("kind", "circle"))
		var p: float = clampf(float(tg.get("progress", 0.5)), 0.0, 1.0)
		if kind == "circle":
			var tp: Vector2 = tg.get("pos", Vector2.ZERO)
			var tr: float = float(tg.get("radius", 100.0))
			draw_circle(tp, tr * p, Color(0.98, 0.22, 0.16, 0.25))
			draw_arc(tp, tr, 0.0, TAU, 28, Color(1.0, 0.34, 0.22, 0.88), 3.0)
		elif kind == "line":
			var a: Vector2 = tg.get("from", Vector2.ZERO)
			var b: Vector2 = tg.get("to", Vector2.ZERO)
			var lw: float = float(tg.get("width", 14.0))
			draw_line(a, b, Color(1.0, 0.24, 0.18, 0.22 + p * 0.25), lw)
			draw_line(a, b, Color(1.0, 0.48, 0.32, 0.80), 2.0)

	# 3) Kutsal Aura & Ruh Muhafızı
	if holy_aura_radius > 5.0:
		draw_circle(holy_aura_center, holy_aura_radius, Color(1.0, 0.90, 0.42, 0.10))
		draw_arc(holy_aura_center, holy_aura_radius, anim_time * 1.4, anim_time * 1.4 + TAU * 0.85, 32, Color(1.0, 0.92, 0.48, 0.52), 2.5)
	if spirit_active:
		var sp := spirit_pos + Vector2(0, sin(anim_time * 6.0) * 5.0)
		draw_circle(sp, 14.0, Color(0.70, 0.52, 1.0, 0.35))
		draw_circle(sp, 8.0, Color(0.88, 0.78, 1.0, 0.95))

	# 4) Havadaki bombalar
	for bm in bombs:
		var start_p: Vector2 = bm.get("start", Vector2.ZERO)
		var end_p: Vector2 = bm.get("target", Vector2.ZERO)
		var prog: float = clampf(float(bm.get("t", 0.0)) / maxf(0.01, float(bm.get("fuse", 1.2))), 0.0, 1.0)
		var blast_r: float = float(bm.get("radius", 110.0))
		draw_circle(end_p, blast_r * prog, Color(1.0, 0.35, 0.12, 0.26))
		draw_arc(end_p, blast_r, 0.0, TAU, 26, Color(1.0, 0.48, 0.14, 0.90), 2.6)
		var flight_p: float = minf(1.0, prog * 1.35)
		var cur_p := start_p.lerp(end_p, flight_p) + Vector2(0, -sin(flight_p * PI) * 95.0)
		draw_circle(cur_p, 10.0, Color(0.18, 0.18, 0.22))
		draw_circle(cur_p + Vector2(4, -6), 4.0, Color(1.0, 0.70, 0.20))

	# 5) Mermiler (Oyuncu ve Düşman)
	for pr in projectiles:
		var pos: Vector2 = pr.get("pos", Vector2.ZERO)
		var vel: Vector2 = pr.get("vel", Vector2.RIGHT)
		var ang := vel.angle()
		var kind: String = str(pr.get("kind", "arrow"))
		var is_enemy: bool = bool(pr.get("enemy", false))

		if is_enemy:
			if kind == "boss_wave":
				var perp := Vector2(-sin(ang), cos(ang))
				draw_line(pos - perp * 22.0, pos + perp * 22.0, Color(0.92, 0.24, 0.32, 0.65), 11.0)
				draw_line(pos - perp * 20.0, pos + perp * 20.0, Color(1.0, 0.80, 0.85), 4.0)
			elif kind == "spear":
				var dir := vel.normalized()
				draw_line(pos - dir * 20.0, pos + dir * 16.0, Color(0.84, 0.72, 0.56), 3.6)
				draw_circle(pos + dir * 16.0, 4.5, Color(0.96, 0.94, 0.98))
			elif kind == "dark_orb" or kind == "necro_bolt":
				var oc := Color(0.76, 0.32, 1.0) if kind == "dark_orb" else Color(0.32, 0.96, 0.62)
				draw_circle(pos, 11.0, Color(oc.r, oc.g, oc.b, 0.36))
				draw_circle(pos, 6.5, oc)
			else:
				var dir := vel.normalized()
				draw_line(pos - dir * 14.0, pos + dir * 10.0, Color(0.95, 0.32, 0.26), 3.2)
				draw_circle(pos + dir * 10.0, 3.6, Color(1.0, 0.88, 0.78))
		else:
			var dir := vel.normalized()
			var col: Color = Color(0.98, 0.88, 0.44)
			if bool(pr.get("fire", false)):
				col = Color(1.0, 0.46, 0.16)
			elif bool(pr.get("frost", false)):
				col = Color(0.48, 0.92, 1.0)
			elif bool(pr.get("poison", false)):
				col = Color(0.44, 0.96, 0.42)
			draw_line(pos - dir * 18.0, pos + dir * 12.0, Color(col.r, col.g, col.b, 0.38), 6.0)
			draw_line(pos - dir * 15.0, pos + dir * 12.0, col, 2.8)
			draw_circle(pos + dir * 12.0, 3.8, Color(1.0, 0.98, 0.92))

	# 6) Kılıç/Büyü Savurma Yayları, Patlamalar, Yıldırım
	for sa in slash_arcs:
		var prog := clampf(float(sa["t"]) / float(sa["dur"]), 0.0, 1.0)
		var sc: Color = sa["color"]
		sc.a = (1.0 - prog) * 0.88
		var ang: float = float(sa["angle"])
		draw_arc(sa["center"] as Vector2, float(sa["radius"]), ang - 0.95, ang + 0.95, 14, sc, 7.0 * (1.0 - prog * 0.5))

	for b in bursts:
		var prog := clampf(float(b["t"]) / float(b["dur"]), 0.0, 1.0)
		var bc: Color = b["color"]
		var rad := float(b["radius"]) * (0.35 + prog * 0.65)
		draw_circle(b["pos"] as Vector2, rad, Color(bc.r, bc.g, bc.b, (1.0 - prog) * 0.36))
		draw_arc(b["pos"] as Vector2, rad, 0.0, TAU, 24, Color(bc.r, bc.g, bc.b, (1.0 - prog) * 0.9), 3.2)

	for l in lightnings:
		var prog := clampf(float(l["t"]) / float(l["dur"]), 0.0, 1.0)
		var lc: Color = l["color"]
		lc.a = 1.0 - prog
		draw_polyline(l["points"] as PackedVector2Array, lc, 3.6)

	# 7) Yüzen Hasar / Blok / Kritik / Taş Metinleri
	var fnt: Font = FontNunitoBold if FontNunitoBold != null else ThemeDB.fallback_font
	if fnt != null:
		for ft in floating_texts:
			var prog := clampf(float(ft["t"]) / float(ft["dur"]), 0.0, 1.0)
			var fc: Color = ft["color"]
			fc.a = 1.0 - prog * prog
			var fsz := int(round(20.0 * float(ft.get("scale", 1.0))))
			var fpos: Vector2 = ft["pos"]
			draw_string(fnt, fpos + Vector2(1, 1), str(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsz, Color(0, 0, 0, fc.a * 0.85))
			draw_string(fnt, fpos, str(ft["text"]), HORIZONTAL_ALIGNMENT_CENTER, -1, fsz, fc)
