#!/usr/bin/env bash
# Taht ve Kilic (KingsAge 2) — yedekli backend kurulumu.
#
# SADECE tahtkilic servislerini kurar. PartyGames'e (cloudflared-tunnel.service,
# mobiloyun-backend/staging, port 3000/3001, nginx) DOKUNMAZ.
#
# Kullanim (sunucuda):
#   cd /home/ubuntu/tahtkilic-backend
#   bash deploy/install_redundancy.sh
#
# Idempotenttir; tekrar calistirilabilir.

set -euo pipefail

BACKEND_DIR="/home/ubuntu/tahtkilic-backend"
DEPLOY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG2="/var/log/cloudflared-tahtkilic-2.log"
WATCHDOG_LOG="/var/log/tahtkilic-tunnel-watchdog.log"
API_FILE="$BACKEND_DIR/api/index.py"

say() { printf '\n\033[1;36m== %s ==\033[0m\n' "$*"; }

if [[ ! -f "$API_FILE" ]]; then
  echo "HATA: $API_FILE bulunamadi. Bu betik tahtkilic sunucusunda calistirilmali." >&2
  exit 1
fi

say "1/6 PartyGames koruma kontrolu"
# Bu servisler varsa sadece bilgi amacli listelenir; hicbirine dokunulmaz.
systemctl is-active cloudflared-tunnel.service >/dev/null 2>&1 && echo "  PartyGames tuneli: aktif (dokunulmuyor)" || echo "  PartyGames tuneli: aktif degil (dokunulmuyor)"
systemctl is-active mobiloyun-backend.service >/dev/null 2>&1 && echo "  PartyGames backend: aktif (dokunulmuyor)" || true

say "2/6 Ikinci bagimsiz Cloudflare tuneli kuruluyor"
sudo touch "$LOG2"
sudo chown ubuntu:ubuntu "$LOG2"
sudo install -m 0644 "$DEPLOY_DIR/cloudflared-tahtkilic-2.service" /etc/systemd/system/cloudflared-tahtkilic-2.service
sudo systemctl daemon-reload
sudo systemctl enable cloudflared-tahtkilic-2.service >/dev/null
sudo systemctl restart cloudflared-tahtkilic-2.service

say "3/6 Watchdog betigi kuruluyor"
install -m 0755 "$DEPLOY_DIR/tunnel_watchdog.py" "$BACKEND_DIR/tunnel_watchdog.py"
sudo mkdir -p /var/lib/tahtkilic-tunnel-watchdog
sudo touch "$WATCHDOG_LOG"
sudo chown root:adm "$WATCHDOG_LOG" 2>/dev/null || true
sudo chmod 0644 "$WATCHDOG_LOG"

say "4/6 Watchdog servisi + zamanlayici kuruluyor"
sudo install -m 0644 "$DEPLOY_DIR/tahtkilic-tunnel-watchdog.service" /etc/systemd/system/tahtkilic-tunnel-watchdog.service
sudo install -m 0644 "$DEPLOY_DIR/tahtkilic-tunnel-watchdog.timer" /etc/systemd/system/tahtkilic-tunnel-watchdog.timer
sudo systemctl daemon-reload
sudo systemctl enable tahtkilic-tunnel-watchdog.timer >/dev/null
sudo systemctl restart tahtkilic-tunnel-watchdog.timer

say "5/6 Backend'e /api/endpoints kesif ucu ekleniyor"
BACKUP="$API_FILE.bak.$(date +%Y%m%d-%H%M%S)"
cp "$API_FILE" "$BACKUP"
echo "  Yedek: $BACKUP"
python3 - "$API_FILE" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text(encoding="utf-8")
marker = "# === TVK REDUNDANCY ENDPOINTS ==="
if marker in text:
    print("  /api/endpoints zaten mevcut; atlandi.")
    raise SystemExit(0)

block = '''

# === TVK REDUNDANCY ENDPOINTS ===
# Istemci, hangi sunucuya ulasirsa ulassin guncel yedek tunel adreslerini buradan kesfeder.
# Oracle sunucusunda watchdog endpoints.json dosyasini yazar; Vercel'de TVK_SERVERS
# ortam degiskeni (virgulle ayrilmis) kullanilir.
TVK_PRIMARY_URL = os.environ.get("TVK_PRIMARY_URL", "https://92.5.113.251.nip.io/tahtkilic").rstrip("/")
TVK_STABLE_URL = os.environ.get("TVK_STABLE_URL", "https://tahtkilic-oracle.tailbed2be.ts.net").rstrip("/")
TVK_DEFAULT_SERVERS = [
    TVK_STABLE_URL,
    "https://lighter-truck-northeast-bikini.trycloudflare.com",
    "https://insider-minutes-pubs-arrangement.trycloudflare.com",
]


@app.get("/api/endpoints")
def api_endpoints():
    path = os.environ.get("TVK_ENDPOINTS_PATH", "")
    if not path:
        _default_path = "/home/ubuntu/tahtkilic-backend/endpoints.json"
        if os.path.exists(_default_path):
            path = _default_path
    if path:
        try:
            with open(path, "r", encoding="utf-8") as fh:
                data = json.load(fh)
            if isinstance(data, dict) and isinstance(data.get("servers"), list) and data["servers"]:
                data["ok"] = True
                return data
        except Exception:
            pass
    servers = [TVK_PRIMARY_URL]
    for raw in os.environ.get("TVK_SERVERS", "").split(","):
        u = raw.strip().rstrip("/")
        if u and u not in servers:
            servers.append(u)
    if len(servers) == 1:
        for u in TVK_DEFAULT_SERVERS:
            if u not in servers:
                servers.append(u)
    return {
        "ok": True,
        "game": "Taht ve Kilic (KingsAge 2)",
        "updated_unix": 0,
        "primary": TVK_PRIMARY_URL,
        "servers": servers,
        "source": "fallback",
    }
# === END TVK REDUNDANCY ENDPOINTS ===
'''
if not text.endswith("\n"):
    text += "\n"
path.write_text(text + block, encoding="utf-8")
print("  /api/endpoints eklendi.")
PY
sudo systemctl restart tahtkilic-backend.service
sleep 2

say "6/6 Ilk watchdog calistirmasi ve dogrulama"
sudo systemctl start tahtkilic-tunnel-watchdog.service || true
sleep 3

echo "--- Yerel backend ---"
curl -s -m 8 http://127.0.0.1:8085/api/health | head -c 300; echo
echo "--- Kesif ucu ---"
curl -s -m 8 http://127.0.0.1:8085/api/endpoints; echo
echo "--- Tunel URL'leri ---"
for f in /var/log/cloudflared-tahtkilic.log "$LOG2"; do
  echo -n "$f -> "
  grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' "$f" 2>/dev/null | tail -n 1 || echo "(henuz yok)"
done
echo
echo "--- Servis durumlari ---"
systemctl --no-pager --lines=0 status cloudflared-tahtkilic.service cloudflared-tahtkilic-2.service tahtkilic-tunnel-watchdog.timer | sed -n '1,30p'
echo
echo "Kurulum tamam. PartyGames servislerine dokunulmadi."
