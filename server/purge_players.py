"""Belirtilen oyuncu hesaplarını ve tüm köylerini kalıcı olarak siler.

Kullanım:
    python server/purge_players.py "Lord Gorgi" "Lord Aurelia Vane"
"""

import os
import sys
import time

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import api.index as srv  # noqa: E402


def purge_players(names):
    now = int(time.time())
    conn = srv.get_db()
    summary = []
    with conn:
        cursor = conn.cursor()
        srv.ensure_cloud_saves_table(cursor, conn.is_pg)
        for nm in names:
            res = srv._purge_player_account_completely(cursor, conn.is_pg, nm, now)
            summary.append(res)
        srv._sync_worlds_table_from_states(cursor, now)
    try:
        conn.close()
    except Exception:
        pass
    return summary


if __name__ == "__main__":
    targets = sys.argv[1:] or ["Lord Gorgi", "Lord Aurelia Vane"]
    out = purge_players(targets)
    for item in out:
        print(item)
