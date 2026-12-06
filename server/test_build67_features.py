"""Build 67 Python backend tests:
1) Forced Update endpoint (/api/app/version) with MIN_IOS_VERSION / MIN_IOS_BUILD
2) Account + Village complete purge for Lord Gorgi & Lord Aurelia Vane (preserving other players)
3) Offline incoming attack push notifications (send_troops & world save delta, localized)
"""

import json
import os
import sqlite3
import sys
import tempfile
import time

os.environ["DISABLE_ITUNES_LOOKUP"] = "1"

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

from fastapi.testclient import TestClient  # noqa: E402
import api.index as srv  # noqa: E402


def _setup_temp_db():
    fd, path = tempfile.mkstemp(prefix="tvk_b67_", suffix=".db")
    os.close(fd)
    srv.DB_PATH = path
    srv.IS_POSTGRES = False
    srv.DATABASE_URL = ""
    srv.init_db()
    return path


def _login(client: TestClient, name: str, uid: str) -> str:
    r = client.post("/api/auth/login", json={
        "display_name": name,
        "provider": "apple",
        "provider_uid": uid,
        "email": f"{uid}@privaterelay.appleid.com",
    })
    assert r.status_code == 200, r.text
    d = r.json()
    assert d.get("ok"), d
    return d["token"]


def run_all() -> None:
    db_path = _setup_temp_db()
    client = TestClient(srv.app)

    # 1. /api/app/version checks
    os.environ["MIN_IOS_VERSION"] = "1.1.0"
    os.environ["MIN_IOS_BUILD"] = "67"
    r_v = client.get("/api/app/version?platform=ios")
    assert r_v.status_code == 200, r_v.text
    vd = r_v.json()
    assert vd["ok"] and vd["min_version"] == "1.1.0" and vd["min_build"] == 67 and "6835198115" in vd["app_store_url"], vd
    os.environ["MIN_IOS_VERSION"] = "1.2.0"
    os.environ["MIN_IOS_BUILD"] = "70"
    r_v2 = client.get("/api/app/version?platform=ios").json()
    assert r_v2["min_version"] == "1.2.0" and r_v2["min_build"] == 70 and r_v2["force_update"] is True, r_v2
    print("OK: /api/app/version reflects version/build/store URL cleanly")

    # Reset version envs & seed health (so world_reset_epoch + account_purge_epoch initialize)
    os.environ["MIN_IOS_VERSION"] = "1.1.0"
    os.environ["MIN_IOS_BUILD"] = "0"
    assert client.get("/api/health").status_code == 200

    # 2. Seed Lord Gorgi (3 villages), Lord Aurelia Vane (1 village), and Lord bombi (bystander)
    tok_gorgi = _login(client, "Lord Gorgi", "uid_gorgi_test")
    tok_aurelia = _login(client, "Lord Aurelia Vane", "uid_aurelia_test")
    tok_bombi = _login(client, "Lord bombi", "uid_bombi_test")

    assert client.post("/api/worlds/join", json={"world_id": 1}, headers={"Authorization": f"Bearer {tok_gorgi}"}).status_code == 200
    assert client.post("/api/worlds/join", json={"world_id": 1}, headers={"Authorization": f"Bearer {tok_aurelia}"}).status_code == 200
    assert client.post("/api/worlds/join", json={"world_id": 1}, headers={"Authorization": f"Bearer {tok_bombi}"}).status_code == 200

    # Give Lord Gorgi two extra villages + world_state entries to test multi-village purge
    now = int(time.time())
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    cur = conn.cursor()
    cur.execute("SELECT id, user_id FROM villages WHERE LOWER(owner) = LOWER('Lord Gorgi') LIMIT 1")
    g_row = cur.fetchone()
    g_uid = str(g_row["user_id"])
    for extra_name, ex, ey in [("Baskent2", 156, 37), ("Baskent3", 161, 24)]:
        cur.execute(
            "INSERT INTO villages (world_id, user_id, name, x, y, owner, points, is_bot, is_barbarian, buildings_json, resources_json, units_json, protection_until_unix, last_calc_unix) VALUES (1, ?, ?, ?, ?, 'Lord Gorgi', 500, 0, 0, '{}', '{}', '{}', 0, ?)",
            (g_uid, extra_name, ex, ey, now),
        )
    # Also simulate world_states entries for Gorgi, Aurelia, and bombi
    ws_blob = json.dumps({
        "world": {"id": 1, "name": "Dunya 1", "map_width": 200, "map_height": 200, "player_profiles": {"Lord Gorgi": {}, "Lord Aurelia Vane": {}, "Lord bombi": {}}},
        "state": {
            "villages": [
                {"id": 13, "owner": "Lord Gorgi", "name": "Baskent2", "x": 156, "y": 37, "is_bot": False, "is_barbarian": False},
                {"id": 51, "owner": "Lord Gorgi", "name": "Baskentim", "x": 168, "y": 33, "is_bot": False, "is_barbarian": False},
                {"id": 53, "owner": "Lord Aurelia Vane", "name": "Baskent", "x": 165, "y": 42, "is_bot": False, "is_barbarian": False},
                {"id": 52, "owner": "Lord bombi", "name": "Baskent", "x": 35, "y": 35, "is_bot": False, "is_barbarian": False},
            ],
            "queues": [{"village_id": 13, "type": "build"}],
            "movements": [{"village_id": 53, "owner": "Lord Aurelia Vane", "from_village_id": 53, "to_village_id": 52}],
            "reports": [{"village_id": 51}],
            "messages": [{"from": "Lord Gorgi", "to": "Lord bombi", "subject": "Selam"}],
        },
    })
    cur.execute("INSERT OR REPLACE INTO world_states (world_id, state_json, updated_unix) VALUES (1, ?, ?)", (ws_blob, now))
    # Force purge epoch reset back to 0 as if DB came from pre-Build-67
    cur.execute("DELETE FROM server_meta WHERE k = 'account_purge_epoch'")
    conn.commit()
    conn.close()

    # Hitting /api/health automatically executes _ensure_account_purges once
    assert client.get("/api/health").status_code == 200

    map_res = client.get("/api/worlds/1/map").json()
    owners = {str(v.get("owner") or "") for v in map_res["villages"] if not v.get("is_bot")}
    assert "Lord Gorgi" not in owners, f"Lord Gorgi villages remain: {owners}"
    assert "Lord Aurelia Vane" not in owners, f"Lord Aurelia Vane villages remain: {owners}"
    assert "Lord bombi" in owners, f"Lord bombi was accidentally deleted: {owners}"

    conn2 = sqlite3.connect(db_path)
    conn2.row_factory = sqlite3.Row
    c2 = conn2.cursor()
    assert c2.execute("SELECT COUNT(*) FROM users WHERE LOWER(display_name) IN ('lord gorgi', 'lord aurelia vane')").fetchone()[0] == 0
    assert c2.execute("SELECT COUNT(*) FROM villages WHERE LOWER(owner) IN ('lord gorgi', 'lord aurelia vane')").fetchone()[0] == 0
    assert c2.execute("SELECT COUNT(*) FROM users WHERE LOWER(display_name) = 'lord bombi'").fetchone()[0] == 1
    ws_after = json.loads(c2.execute("SELECT state_json FROM world_states WHERE world_id = 1").fetchone()[0])
    ws_owners = {str(v.get("owner") or "") for v in ws_after["state"]["villages"]}
    assert "Lord Gorgi" not in ws_owners and "Lord Aurelia Vane" not in ws_owners and "Lord bombi" in ws_owners, ws_owners
    assert len(ws_after["state"]["queues"]) == 0 and len(ws_after["state"]["movements"]) == 0
    conn2.close()
    print("OK: Lord Gorgi & Lord Aurelia Vane accounts + all villages completely purged while preserving Lord bombi")

    # 3. Incoming attack push notification (localized & only defender)
    tok_atk = _login(client, "Lord Attacker", "uid_atk_b67")
    r_j_atk = client.post("/api/worlds/join", json={"world_id": 1}, headers={"Authorization": f"Bearer {tok_atk}"})
    assert r_j_atk.status_code == 200
    atk_vid = r_j_atk.json()["village_id"]
    assert client.post("/api/notifications/register", json={"platform": "ios", "token": "deadbeef0123456789abcdef01234567", "sandbox": True, "locale": "en"}, headers={"Authorization": f"Bearer {tok_bombi}"}).status_code == 200

    conn3 = sqlite3.connect(db_path)
    conn3.row_factory = sqlite3.Row
    c3 = conn3.cursor()
    atk_v = dict(c3.execute("SELECT * FROM villages WHERE id = ?", (atk_vid,)).fetchone())
    def_v = dict(c3.execute("SELECT * FROM villages WHERE LOWER(owner) = 'lord bombi'").fetchone())
    c3.execute("UPDATE villages SET protection_until_unix = 0 WHERE id IN (?, ?)", (atk_v["id"], def_v["id"]))
    c3.execute("UPDATE villages SET units_json = ? WHERE id = ?", (json.dumps({"spear": 50}), atk_v["id"]))
    conn3.commit()
    conn3.close()

    r_atk = client.post(
        "/api/action/send_troops",
        json={"from_village_id": atk_v["id"], "to_village_id": def_v["id"], "type": "attack", "units": {"spear": 20}},
        headers={"Authorization": f"Bearer {tok_atk}"},
    )
    assert r_atk.status_code == 200, r_atk.text

    # Defender fetches pending notifications -> must receive English incoming_attack alert!
    r_notifs = client.get("/api/notifications/pending?ack=0", headers={"Authorization": f"Bearer {tok_bombi}"})
    assert r_notifs.status_code == 200, r_notifs.text
    notifs = r_notifs.json().get("notifications", [])
    assert len(notifs) >= 1 and notifs[0]["type"] == "incoming_attack" and "UNDER ATTACK" in notifs[0]["title"], notifs

    # Attacker must NOT receive notification for own outgoing attack!
    r_atk_notifs = client.get("/api/notifications/pending?ack=0", headers={"Authorization": f"Bearer {tok_atk}"}).json()["notifications"]
    assert all(n["type"] != "incoming_attack" for n in r_atk_notifs), r_atk_notifs
    print("OK: Incoming attack triggers localized push/pending notification strictly for offline/remote defender")

    try:
        os.remove(db_path)
    except Exception:
        pass
    print("ALL BUILD 67 SERVER FEATURE TESTS PASSED!")


if __name__ == "__main__":
    run_all()
