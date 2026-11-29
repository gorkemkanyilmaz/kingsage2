extends SceneTree
## test_backend_failover.gd — Yedek sunucu keşfi ve otomatik geçiş testi.
## 1) /api/endpoints listesinin aday listesine birleştirilmesi ve eski tünellerin temizlenmesi
## 2) Özel/web adreslerinin (localhost) korunması
## 3) Sağlıklı sunucuya dönünce rotasyon sayacının sıfırlanması
## 4) Üç canlı uç noktanın (/api/health) ve keşif ucunun (/api/endpoints) erişilebilirliği

const NM_SCRIPT := preload("res://autoload/NetworkManager.gd")
const PRIMARY := "https://92.5.113.251.nip.io/tahtkilic"
const STABLE := "https://tahtkilic-oracle.tailbed2be.ts.net"
const TUNNEL_1 := "https://lighter-truck-northeast-bikini.trycloudflare.com"
const TUNNEL_2 := "https://insider-minutes-pubs-arrangement.trycloudflare.com"

var _passed: int = 0
var _failed: int = 0
var _fails: Array[String] = []


func _initialize() -> void:
	await _run_tests()
	print("")
	print("==================== BACKEND FAILOVER TEST ====================")
	print("PASS: %d   FAIL: %d" % [_passed, _failed])
	for f in _fails:
		print("  FAIL -> ", f)
	print("===============================================================")
	quit(1 if _failed > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("PASS: ", msg)
	else:
		_failed += 1
		_fails.append(msg)
		printerr("FAIL: ", msg)


func _run_tests() -> void:
	var nm = NM_SCRIPT.new()

	# 1) Keşif listesi birleşir, sondaki / temizlenir, tekrarlar ayıklanır.
	nm._server_candidates = [PRIMARY, STABLE, TUNNEL_1, TUNNEL_2]
	nm.server_url = PRIMARY
	nm._merge_server_candidates([PRIMARY, STABLE + "/", TUNNEL_1, TUNNEL_2, TUNNEL_2])
	_check(nm._server_candidates == [PRIMARY, STABLE, TUNNEL_1, TUNNEL_2],
		"Keşif listesi tekrarsız ve normalize edilmiş birleşiyor")

	# 2) Sunucunun artık bildirmediği eski trycloudflare tüneli listeden çıkar;
	#    sabit Tailscale adresi korunur ve birincilden hemen sonra kalır.
	nm._merge_server_candidates([PRIMARY, STABLE, "https://yeni-tunnel.trycloudflare.com"])
	_check(nm._server_candidates == [PRIMARY, STABLE, "https://yeni-tunnel.trycloudflare.com"],
		"Eski trycloudflare tüneli temizleniyor, sabit adres korunuyor")

	# 3) Özel/web kaynaklı adres (localhost) keşifle ezilmez.
	nm._server_candidates = [PRIMARY, STABLE, TUNNEL_1, TUNNEL_2]
	nm.server_url = "http://localhost:8000"
	nm._merge_server_candidates([PRIMARY, STABLE, TUNNEL_2])
	_check(nm.server_url == "http://localhost:8000",
		"Web/özel kaynaklı sunucu adresi korunuyor")

	# 4) Ölmüş tünel listeden çıkarılınca birincil adrese dönülür.
	nm._server_candidates = [PRIMARY, STABLE, TUNNEL_1, TUNNEL_2]
	nm.server_url = TUNNEL_1
	nm._merge_server_candidates([PRIMARY, STABLE, TUNNEL_2])
	_check(nm.server_url == PRIMARY,
		"Kaldırılan tüneldeyken birincil adrese dönülüyor")

	# 5) Rotasyon sırayla ilerler, deneme sınırında durur, başarıda sıfırlanır.
	nm._server_candidates = [PRIMARY, STABLE, TUNNEL_1, TUNNEL_2]
	nm.server_url = PRIMARY
	nm._rotations_without_success = 0
	nm._last_rotation_unix = 0
	_check(nm._rotate_server_url() and nm.server_url == STABLE, "İlk arızada sabit Tailscale adresine geçiliyor")
	_check(nm._rotate_server_url() and nm.server_url == TUNNEL_1, "İkinci arızada 1. Cloudflare tüneline geçiliyor")
	_check(nm._rotate_server_url() and nm.server_url == TUNNEL_2, "Üçüncü arızada 2. Cloudflare tüneline geçiliyor")
	_check(nm._rotate_server_url() and nm.server_url == PRIMARY, "Tüm adaylar denendikten sonra birincile dönülüyor")
	_check(not nm._rotate_server_url(), "Döngü sınırında duruyor")
	nm._mark_server_ok()
	_check(nm._rotate_server_url() and nm.server_url == STABLE,
		"Başarılı yanıttan sonra rotasyon sayacı sıfırlanıyor")

	nm.free()

	# 6) Canlı uç noktalar (ağ istekleri için sahnenin hazır olmasını bekle).
	await process_frame
	for url in [PRIMARY, STABLE, TUNNEL_1, TUNNEL_2]:
		var res = await _http_get(str(url) + "/api/health")
		var body := str(res[1])
		var parsed = JSON.parse_string(body)
		var online := typeof(parsed) == TYPE_DICTIONARY and str(parsed.get("status", "")) == "online"
		_check(int(res[0]) == 200 and online, "Canlı sağlık: " + str(url))

	# 6b) Gerçek keşif akışı: /api/endpoints yanıtı aday listesine işleniyor.
	var nm2 = NM_SCRIPT.new()
	root.add_child(nm2)
	await process_frame
	nm2._server_candidates = [PRIMARY]
	nm2.server_url = PRIMARY
	nm2._endpoints_discovery_in_flight = true
	nm2._discover_from_candidate(PRIMARY, [PRIMARY])
	var waited := 0
	while nm2._endpoints_discovery_in_flight and waited < 100:
		await create_timer(0.1).timeout
		waited += 1
	_check(not nm2._endpoints_discovery_in_flight, "Keşif isteği zamanında tamamlanıyor")
	_check(STABLE in nm2._server_candidates and TUNNEL_1 in nm2._server_candidates and TUNNEL_2 in nm2._server_candidates,
		"Keşif sabit adresi ve canlı tünelleri aday listesine ekliyor")
	nm2.queue_free()

	# 6c) Gerçek ağ arızası: erişilemeyen ilk adresten sabit adrese otomatik geçiş.
	var nm3 = NM_SCRIPT.new()
	root.add_child(nm3)
	await process_frame
	nm3._server_candidates = ["https://127.0.0.1:1", STABLE]
	nm3.server_url = "https://127.0.0.1:1"
	var reachable := [false]
	nm3.server_status_changed.connect(func(ok: bool, _data: Dictionary):
		if ok:
			reachable[0] = true
	)
	nm3.check_server()
	var waited_failover := 0
	while not reachable[0] and waited_failover < 100:
		await create_timer(0.1).timeout
		waited_failover += 1
	_check(reachable[0], "Erişilemeyen ilk adresten sabit adrese otomatik geçiş yapılıyor")
	_check(nm3.server_url == STABLE, "Arıza sonrası aktif adres sabit Tailscale adresi oluyor")
	nm3.queue_free()

	# 7) Keşif ucu üç adresi de yayınlıyor.
	var ep = await _http_get(PRIMARY + "/api/endpoints")
	var ep_data = JSON.parse_string(str(ep[1]))
	var servers: Array = []
	if typeof(ep_data) == TYPE_DICTIONARY:
		var s = ep_data.get("servers", [])
		if typeof(s) == TYPE_ARRAY:
			servers = s
	_check(int(ep[0]) == 200 and PRIMARY in servers, "Keşif ucu birincil adresi yayınlıyor")
	_check(STABLE in servers, "Keşif ucu sabit Tailscale adresini yayınlıyor")
	_check(TUNNEL_1 in servers and TUNNEL_2 in servers, "Keşif ucu iki yedek tüneli yayınlıyor")


func _http_get(url: String) -> Array:
	var req := HTTPRequest.new()
	root.add_child(req)
	req.timeout = 12.0
	var err := req.request(url)
	if err != OK:
		req.queue_free()
		return [0, ""]
	var res = await req.request_completed
	req.queue_free()
	return [int(res[1]), (res[3] as PackedByteArray).get_string_from_utf8()]
