import sys
import os
import io

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from fastapi.testclient import TestClient
from api.index import app, init_db, get_db, ensure_lord_hunt_tables

init_db()
client = TestClient(app)

print("==================================================")
print("LORD'UN AVI SUNUCU YETKI VE ODUL TESTLERI")
print("==================================================")

res_auth = client.post("/api/auth/login", json={"provider": "google", "display_name": "HuntTester_" + str(os.getpid())})
assert res_auth.status_code == 200
data_auth = res_auth.json()
token = data_auth["token"]
hdrs = {"Authorization": f"Bearer {token}"}
me_res = client.get("/api/auth/me", headers=hdrs)
assert me_res.status_code == 200
uid = str((me_res.json().get("user") or {}).get("id", "")).strip()
assert len(uid) > 0

# Temiz test profili
with get_db() as conn:
    cur = conn.cursor()
    ensure_lord_hunt_tables(cur, conn.is_pg)
    cur.execute("DELETE FROM lord_hunt_runs WHERE user_id = ?", (uid,))
    cur.execute("DELETE FROM lord_hunt_profiles WHERE user_id = ?", (uid,))

# 1. Baslangic enerjisi 100 & kilitli bolum 1
st0 = client.get("/api/hunt/state", headers=hdrs)
assert st0.status_code == 200 and st0.json()["energy"] == 100 and st0.json()["unlocked_map"] == 1
print("OK: Baslangic enerjisi 100, acik harita=1")

# 1b. Kilitli haritaya giris HTTP 400 vermeli ve enerji dusmemeli
lock_start = client.post("/api/hunt/start", json={"run_id": f"api_locked_{uid}", "map_index": 2}, headers=hdrs)
assert lock_start.status_code == 400 and lock_start.json().get("detail") == "map_locked"
assert client.get("/api/hunt/state", headers=hdrs).json()["energy"] == 100
print("OK: Kilitli Bolum 2 engellendi ve enerji tuketilmedi")

# 2. Maceraya giris -> 20 enerji duser (100 -> 80)
start1 = client.post("/api/hunt/start", json={"run_id": f"api_run_1_{uid}", "map_index": 1}, headers=hdrs)
assert start1.status_code == 200 and start1.json()["energy"] == 80
rid1 = start1.json()["run_id"]
print("OK: Macera baslangici 20 enerji tuketti (100 -> 80)")

# 3. Erken cikis %100 odul aktarimi
c1 = client.post("/api/hunt/claim", json={"run_id": rid1, "outcome": "early_exit", "rooms_cleared": 2, "pending_gems": 11}, headers=hdrs)
assert c1.status_code == 200 and c1.json()["awarded_gems"] == 11 and c1.json()["gems"] == 11
print("OK: Erken cikista 11 tasin %100'u aktarildi")

# 4. Ayni run_id ikinci kez claim edilememeli (409 already_claimed)
c1_dup = client.post("/api/hunt/claim", json={"run_id": rid1, "outcome": "early_exit", "rooms_cleared": 2, "pending_gems": 11}, headers=hdrs)
assert c1_dup.status_code == 409
print("OK: Ayni macera odulu ikinci kez alinamadi (HTTP 409)")

# 5. Olumde %50 tas aktarimi & Boss zaferinde %100 aktarim
start2 = client.post("/api/hunt/start", json={"run_id": f"api_run_2_{uid}"}, headers=hdrs)
assert start2.status_code == 200 and start2.json()["energy"] == 60
c2 = client.post("/api/hunt/claim", json={"run_id": start2.json()["run_id"], "outcome": "death", "rooms_cleared": 3, "pending_gems": 15}, headers=hdrs)
assert c2.status_code == 200 and c2.json()["awarded_gems"] == 7 and c2.json()["gems"] == 18
print("OK: Olumde %50 tas aktarildi (15 -> 7, toplam=18)")

# 6. 10 tas birlestirme -> kalan 8 tas
craft1 = client.post("/api/hunt/craft_accessory", json={"success": True, "slot_type": "ring", "rarity": "rare"}, headers=hdrs)
assert craft1.status_code == 200 and craft1.json()["gems"] == 8 and craft1.json()["success"] is True
print("OK: 10 tas birlestirme basarili (kalan=8)")

# 7. Yetersiz tasta 400 donmeli
craft_fail = client.post("/api/hunt/craft_accessory", json={}, headers=hdrs)
assert craft_fail.status_code == 400
print("OK: Yetersiz tasta HTTP 400 engeli calisiyor")

# 8. 25 Elmas ile %100 Enerji Yenileme (enerji şu an 60)
with get_db() as conn:
    cur = conn.cursor()
    cur.execute("UPDATE users SET diamonds = 40 WHERE id = ?", (uid,))
ref1 = client.post("/api/hunt/refill_energy", headers=hdrs)
assert ref1.status_code == 200 and ref1.json()["energy"] == 100 and ref1.json()["diamonds"] == 15
print("OK: 25 elmas ile enerji %100 yapildi (60 -> 100, kalan elmas=15)")

ref_full = client.post("/api/hunt/refill_energy", headers=hdrs)
assert ref_full.status_code == 400
with get_db() as conn:
    cur = conn.cursor()
    cur.execute("UPDATE lord_hunt_profiles SET energy = 10 WHERE user_id = ?", (uid,))
ref_low = client.post("/api/hunt/refill_energy", headers=hdrs)
assert ref_low.status_code == 400
print("OK: Dolu enerjide ve yetersiz elmasta HTTP 400 engeli calisiyor")

# 9. Bolum 1 zaferi (rooms_cleared=5) -> Bolum 2 kilidinin acilmasi
with get_db() as conn:
    cur = conn.cursor()
    cur.execute("UPDATE lord_hunt_profiles SET energy = 100 WHERE user_id = ?", (uid,))
start_v = client.post("/api/hunt/start", json={"run_id": f"api_win1_{uid}", "map_index": 1}, headers=hdrs)
assert start_v.status_code == 200
claim_v = client.post("/api/hunt/claim", json={"run_id": start_v.json()["run_id"], "outcome": "victory", "rooms_cleared": 5, "pending_gems": 25, "map_index": 1}, headers=hdrs)
assert claim_v.status_code == 200 and claim_v.json()["unlocked_map"] == 2 and claim_v.json()["unlocked_new_map"] == 2
start_m2 = client.post("/api/hunt/start", json={"run_id": f"api_run2_{uid}", "map_index": 2}, headers=hdrs)
assert start_m2.status_code == 200 and start_m2.json()["map_index"] == 2
replay_m1 = client.post("/api/hunt/start", json={"run_id": f"api_replay_{uid}", "map_index": 1}, headers=hdrs)
assert replay_m1.status_code == 400 and replay_m1.json().get("detail") == "map_already_cleared"
print("OK: Bolum 1 zaferi ile Bolum 2 kilidi acildi, Bolum 1 tekrar girisi engellendi ve Bolum 2 girisi basarili!")

# 10. RevenueCat Webhook dogrulama (401 engeli, TEST, NON_RENEWING_PURCHASE elmas yükleme & idempotency)
wh_unauth = client.post("/api/store/revenuecat_webhook", json={"event": {"type": "TEST"}})
assert wh_unauth.status_code == 401
wh_hdrs = {"Authorization": "Bearer tvk_rc_wh_2026_tahtkilic_secure"}
wh_test = client.post("/api/store/revenuecat_webhook", json={"event": {"type": "TEST"}}, headers=wh_hdrs)
assert wh_test.status_code == 200 and wh_test.json()["ignored"] is True
rc_tx_id = f"rc_tx_{uid}_50"
wh_buy = client.post(
    "/api/store/revenuecat_webhook",
    json={
        "event": {
            "type": "NON_RENEWING_PURCHASE",
            "id": rc_tx_id,
            "transaction_id": rc_tx_id,
            "app_user_id": uid,
            "product_id": "com.tahtkilic.kingsage2.diamonds_50",
        }
    },
    headers=wh_hdrs,
)
assert wh_buy.status_code == 200 and wh_buy.json().get("credited") is True and wh_buy.json().get("added") == 50
wh_dup = client.post(
    "/api/store/revenuecat_webhook",
    json={
        "event": {
            "type": "NON_RENEWING_PURCHASE",
            "id": rc_tx_id,
            "transaction_id": rc_tx_id,
            "app_user_id": uid,
            "product_id": "com.tahtkilic.kingsage2.diamonds_50",
        }
    },
    headers=wh_hdrs,
)
assert wh_dup.status_code == 200 and wh_dup.json().get("duplicate") is True
print("OK: RevenueCat Webhook 401, TEST, NON_RENEWING_PURCHASE (+50 elmas) ve idempotency calisiyor!")

print("TUM SUNUCU LORD'UN AVI TESTLERI BASARILI!")
