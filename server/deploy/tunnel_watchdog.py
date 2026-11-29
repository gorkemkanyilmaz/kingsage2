#!/usr/bin/env python3
"""Taht ve Kilic (KingsAge 2) tunnel watchdog.

Bu betik SADECE tahtkilic servislerini ve ona bagli Tailscale Funnel'i izler.
PartyGames servislerine (cloudflared-tunnel.service, mobiloyun-*, port 3000/3001)
ASLA dokunmaz.

Yaptigi isler:
  1. Iki bagimsiz Cloudflare quick tunnel'in guncel URL'sini loglardan okur.
  2. URL'leri ve sabit Tailscale Funnel adresini
     /home/ubuntu/tahtkilic-backend/endpoints.json dosyasina yazar.
     Backend /api/endpoints ucu bu dosyayi istemcilere sunar.
  3. Yerel backend, tunel ve Tailscale Funnel sagligini kontrol eder.
  4. Servis gercekten ölmüsse systemd ile yeniden baslatir.
  5. URL degisikligi / uzun sureli arizada (env ile verilirse) Telegram'a haber verir.

Calistirma: systemd timer (dakikada bir). Elle: python3 tunnel_watchdog.py
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

BACKEND_DIR = Path(os.environ.get("TVK_BACKEND_DIR", "/home/ubuntu/tahtkilic-backend"))
ENDPOINTS_FILE = Path(os.environ.get("TVK_ENDPOINTS_PATH", str(BACKEND_DIR / "endpoints.json")))
STATE_FILE = Path(os.environ.get("TVK_WATCHDOG_STATE", "/var/lib/tahtkilic-tunnel-watchdog/state.json"))
LOG_FILE = Path(os.environ.get("TVK_WATCHDOG_LOG", "/var/log/tahtkilic-tunnel-watchdog.log"))

PRIMARY_URL = os.environ.get("TVK_PRIMARY_URL", "https://92.5.113.251.nip.io/tahtkilic")
# Sabit Tailscale Funnel adresi (IPv4 + IPv6, yeniden baslatmalarda degismez).
STABLE_URL = os.environ.get("TVK_STABLE_URL", "https://tahtkilic-oracle.tailbed2be.ts.net").rstrip("/")
TAILSCALE_SERVICE = os.environ.get("TVK_TAILSCALE_SERVICE", "tailscaled.service")
LOCAL_HEALTH_URL = os.environ.get("TVK_LOCAL_HEALTH_URL", "http://127.0.0.1:8085/api/health")

# Sadece bu iki servis izlenir. PartyGames servisi bilerek listede YOKTUR.
TUNNEL_SERVICES = {
    "cloudflared-tahtkilic.service": Path("/var/log/cloudflared-tahtkilic.log"),
    "cloudflared-tahtkilic-2.service": Path("/var/log/cloudflared-tahtkilic-2.log"),
}

URL_RE = re.compile(r"https://[a-z0-9-]+\.trycloudflare\.com")
HTTP_TIMEOUT = float(os.environ.get("TVK_WATCHDOG_HTTP_TIMEOUT", "6"))
MISSING_RESTART_SECS = int(os.environ.get("TVK_WATCHDOG_MISSING_RESTART_SECS", "600"))
HTTP_FAIL_NOTIFY_AT = int(os.environ.get("TVK_WATCHDOG_HTTP_FAIL_NOTIFY_AT", "5"))
HTTP_FAIL_RESTART_AT = int(os.environ.get("TVK_WATCHDOG_HTTP_FAIL_RESTART_AT", "15"))
RESTART_ON_HTTP_FAIL = os.environ.get("TVK_WATCHDOG_RESTART_ON_HTTP_FAIL", "0") == "1"
TELEGRAM_TOKEN = os.environ.get("TVK_TELEGRAM_BOT_TOKEN", "").strip()
TELEGRAM_CHAT_ID = os.environ.get("TVK_TELEGRAM_CHAT_ID", "").strip()
NOTIFY_COOLDOWN_SECS = int(os.environ.get("TVK_WATCHDOG_NOTIFY_COOLDOWN", "600"))


def log(message: str) -> None:
    line = f"{time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())} {message}"
    print(line, flush=True)
    try:
        LOG_FILE.parent.mkdir(parents=True, exist_ok=True)
        if LOG_FILE.exists() and LOG_FILE.stat().st_size > 2_000_000:
            backup = LOG_FILE.with_suffix(LOG_FILE.suffix + ".1")
            try:
                backup.unlink()
            except FileNotFoundError:
                pass
            LOG_FILE.rename(backup)
        with LOG_FILE.open("a", encoding="utf-8") as fh:
            fh.write(line + "\n")
    except Exception:
        pass


def load_state() -> dict:
    try:
        data = json.loads(STATE_FILE.read_text(encoding="utf-8"))
        if isinstance(data, dict):
            return data
    except Exception:
        pass
    return {}


def save_state(state: dict) -> None:
    try:
        STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
        tmp = STATE_FILE.with_suffix(".tmp")
        tmp.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding="utf-8")
        os.replace(tmp, STATE_FILE)
    except Exception as exc:
        log(f"state yazilamadi: {exc}")


def read_log_tail(path: Path, max_bytes: int = 400_000) -> str:
    try:
        with path.open("rb") as fh:
            fh.seek(0, os.SEEK_END)
            size = fh.tell()
            fh.seek(max(0, size - max_bytes))
            return fh.read().decode("utf-8", "replace")
    except Exception:
        return ""


def extract_tunnel_url(path: Path) -> str:
    text = read_log_tail(path)
    matches = URL_RE.findall(text)
    return matches[-1] if matches else ""


def _body_is_online(body: str) -> bool:
    try:
        data = json.loads(body)
        return isinstance(data, dict) and data.get("status") == "online"
    except Exception:
        return bool(body.strip())


def _http_ok_urllib(url: str) -> bool:
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "TahtKilic-Watchdog/1.0"})
        with urllib.request.urlopen(req, timeout=HTTP_TIMEOUT) as resp:
            if resp.status != 200:
                return False
            return _body_is_online(resp.read(4096).decode("utf-8", "replace"))
    except Exception:
        return False


def _public_ipv4(host: str) -> list[str]:
    """Oracle ic DNS'i yeni trycloudflare adini gec cozebiliyor; public DNS ile yedekle."""
    if not shutil.which("dig"):
        return []
    ips: list[str] = []
    for resolver in ("1.1.1.1", "8.8.8.8"):
        try:
            proc = subprocess.run(
                ["dig", "+short", "+time=3", "+tries=1", "@" + resolver, host, "A"],
                capture_output=True, text=True, timeout=8, check=False,
            )
            for line in (proc.stdout or "").splitlines():
                line = line.strip()
                if re.fullmatch(r"\d{1,3}(?:\.\d{1,3}){3}", line) and line not in ips:
                    ips.append(line)
        except Exception:
            pass
        if ips:
            break
    return ips


def _http_ok_curl(url: str) -> bool:
    curl = shutil.which("curl")
    if not curl:
        return False
    parsed = urllib.parse.urlparse(url)
    host = parsed.hostname or ""
    bases: list[list[str]] = []
    if host.endswith(".trycloudflare.com"):
        for ip in _public_ipv4(host):
            bases.append(["--resolve", f"{host}:443:{ip}"])
    bases.append([])
    for extra in bases:
        try:
            proc = subprocess.run(
                [curl, "-4", "-sS", "-m", str(int(HTTP_TIMEOUT)), "-w", "\n%{http_code}", *extra, url],
                capture_output=True, text=True, timeout=HTTP_TIMEOUT + 3, check=False,
            )
            out = proc.stdout or ""
            if "\n" not in out:
                continue
            body, code = out.rsplit("\n", 1)
            if code.strip() == "200" and _body_is_online(body):
                return True
        except Exception:
            continue
    return False


def http_ok(url: str) -> bool:
    if _http_ok_urllib(url):
        return True
    return _http_ok_curl(url)


def systemctl(*args: str) -> str:
    try:
        proc = subprocess.run(
            ["systemctl", *args],
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )
        return (proc.stdout or proc.stderr).strip()
    except Exception as exc:
        return f"ERR {exc}"


def service_active(service: str) -> bool:
    return systemctl("is-active", service) == "active"


def notify(state: dict, key: str, text: str, force: bool = False) -> None:
    if not TELEGRAM_TOKEN or not TELEGRAM_CHAT_ID:
        return
    now = int(time.time())
    last = int(state.get("last_notify", {}).get(key, 0))
    if not force and now - last < NOTIFY_COOLDOWN_SECS:
        return
    try:
        payload = urllib.parse.urlencode({
            "chat_id": TELEGRAM_CHAT_ID,
            "text": text,
            "disable_web_page_preview": "true",
        }).encode("utf-8")
        req = urllib.request.Request(
            f"https://api.telegram.org/bot{TELEGRAM_TOKEN}/sendMessage",
            data=payload,
            headers={"Content-Type": "application/x-www-form-urlencoded"},
        )
        with urllib.request.urlopen(req, timeout=10) as resp:
            resp.read(1024)
        state.setdefault("last_notify", {})[key] = now
    except Exception as exc:
        log(f"telegram bildirimi basarisiz ({key}): {exc}")


def write_endpoints(servers: list[str], details: dict) -> None:
    data = {
        "ok": True,
        "game": "Taht ve Kilic (KingsAge 2)",
        "updated_unix": int(time.time()),
        "primary": PRIMARY_URL,
        "servers": servers,
        "tunnels": details,
    }
    try:
        ENDPOINTS_FILE.parent.mkdir(parents=True, exist_ok=True)
        tmp = ENDPOINTS_FILE.with_suffix(".tmp")
        tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
        os.replace(tmp, ENDPOINTS_FILE)
        try:
            import pwd
            pw = pwd.getpwnam("ubuntu")
            os.chown(ENDPOINTS_FILE, pw.pw_uid, pw.pw_gid)
        except Exception:
            pass
        log(f"endpoints.json yazildi: {servers}")
    except Exception as exc:
        log(f"endpoints.json yazilamadi: {exc}")


def main() -> int:
    state = load_state()
    now = int(time.time())
    local_ok = http_ok(LOCAL_HEALTH_URL)
    if not local_ok:
        time.sleep(1.5)
        local_ok = http_ok(LOCAL_HEALTH_URL)
    if not local_ok:
        log("UYARI: yerel backend /api/health cevap vermiyor; tuneller suclanmayacak")
        notify(state, "local_down", "Taht ve Kilic: yerel backend (127.0.0.1:8085) cevap vermiyor!")

    servers: list[str] = [PRIMARY_URL]
    if STABLE_URL and STABLE_URL != PRIMARY_URL:
        servers.append(STABLE_URL)
    details: dict = {}
    changed = False

    # Sabit Tailscale Funnel: adresi degismez, sagligi ve servisi izlenir.
    if STABLE_URL:
        ts_active = service_active(TAILSCALE_SERVICE)
        ts_healthy = http_ok(STABLE_URL + "/api/health") if ts_active else False
        details["tailscale-funnel"] = {
            "service": TAILSCALE_SERVICE,
            "active": ts_active,
            "url": STABLE_URL,
            "healthy": ts_healthy,
        }
        if not ts_active:
            log(f"{TAILSCALE_SERVICE}: aktif degil, yeniden baslatiliyor")
            systemctl("restart", TAILSCALE_SERVICE)
            notify(state, "inactive:tailscale", "Taht ve Kilic: Tailscale servisi kapaliydi, yeniden baslatildi.")
            details["tailscale-funnel"]["restarted"] = True
        elif not ts_healthy:
            log(f"tailscale funnel saglik hatasi: {STABLE_URL}")
            notify(state, "httpfail:tailscale", "Taht ve Kilic: Tailscale Funnel saglik kontrolunden gecemedi.\n" + STABLE_URL)

    for service, log_path in TUNNEL_SERVICES.items():
        active = service_active(service)
        url = extract_tunnel_url(log_path)
        prev_url = str(state.get("urls", {}).get(service, ""))
        missing_since = int(state.get("missing_since", {}).get(service, 0))
        http_fail = int(state.get("http_fail", {}).get(service, 0))

        info = {
            "service": service,
            "active": active,
            "url": url,
            "healthy": False,
        }

        if not active:
            log(f"{service}: aktif degil, yeniden baslatiliyor")
            systemctl("restart", service)
            notify(state, f"inactive:{service}", f"Taht ve Kilic: {service} kapaliydi, yeniden baslatildi.")
            info["restarted"] = True
        elif not url:
            if missing_since == 0:
                missing_since = now
                state.setdefault("missing_since", {})[service] = missing_since
            elapsed = now - missing_since
            log(f"{service}: URL henuz yok ({elapsed}s)")
            if elapsed >= MISSING_RESTART_SECS:
                log(f"{service}: {MISSING_RESTART_SECS}s boyunca URL yok, yeniden baslatiliyor")
                systemctl("restart", service)
                state.setdefault("missing_since", {})[service] = 0
                notify(state, f"nourl:{service}", f"Taht ve Kilic: {service} URL uretmedi, yeniden baslatildi.")
                info["restarted"] = True
        else:
            state.setdefault("missing_since", {})[service] = 0
            if url not in servers:
                servers.append(url)
            if prev_url != url:
                log(f"{service}: URL degisti -> {url}")
                notify(state, f"url:{service}", f"Taht ve Kilic tunel URL degisti:\n{url}\n\nYeni URL istemciye eklenecek.", force=True)
                state.setdefault("urls", {})[service] = url
                changed = True
            healthy = http_ok(url + "/api/health")
            info["healthy"] = healthy
            if healthy:
                if http_fail:
                    log(f"{service}: saglikli (onceki hata {http_fail})")
                state.setdefault("http_fail", {})[service] = 0
            else:
                http_fail += 1
                state.setdefault("http_fail", {})[service] = http_fail
                log(f"{service}: saglik hatasi ({http_fail})")
                if http_fail == HTTP_FAIL_NOTIFY_AT:
                    notify(state, f"httpfail:{service}", f"Taht ve Kilic: {service} {http_fail} kez saglik kontrolunden gecemedi.\n{url}")
                if RESTART_ON_HTTP_FAIL and local_ok and http_fail >= HTTP_FAIL_RESTART_AT:
                    log(f"{service}: {http_fail} saglik hatasi, yeniden baslatiliyor")
                    systemctl("restart", service)
                    state.setdefault("http_fail", {})[service] = 0
                    info["restarted"] = True
        details[service] = info

    # URL degismediyse bile endpoints.json'u guncel tut (istemci kesfi icin).
    write_endpoints(servers, details)
    if changed:
        log("URL degisikligi tespit edildi; istemci kesif ucu guncel.")
    save_state(state)
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        log(f"watchdog beklenmeyen hata: {exc}")
        raise SystemExit(1)
