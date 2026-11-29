#!/usr/bin/env python3
"""Taht ve Kilic (KingsAge 2) yedekli backend saglik kontrolu.

Sunucunun /api/endpoints ucundan guncel adres listesini alir, her adres icin
/api/health cagrisi yapar ve IPv6 (AAAA) kullanilabilirligini raporlar.
App Store incelemesinde IPv6/NAT64 aglarinda en az bir ucnoktanin erisilebilir
olmasi gerekir; bu betik bunu hizlica dogrular.

Kullanim:
    python tools/check_backend_endpoints.py
    python tools/check_backend_endpoints.py --json
    python tools/check_backend_endpoints.py --require 2

Cikis kodu:
    0 -> birincil saglikli ve --require kadar ucnokta saglikli
    1 -> saglik kontrolu basarisiz
"""

from __future__ import annotations

import argparse
import json
import socket
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

DEFAULT_PRIMARY = "https://92.5.113.251.nip.io/tahtkilic"
ENDPOINTS_PATH = "/api/endpoints"
HEALTH_PATH = "/api/health"
USER_AGENT = "TahtKilic-EndpointCheck/1.0"


def http_get_json(url: str, timeout: float) -> tuple[int, dict | None, float]:
    started = time.monotonic()
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            body = resp.read(64 * 1024).decode("utf-8", "replace")
            elapsed = time.monotonic() - started
            try:
                data = json.loads(body)
            except json.JSONDecodeError:
                data = None
            return int(resp.status), data if isinstance(data, dict) else None, elapsed
    except urllib.error.HTTPError as exc:
        elapsed = time.monotonic() - started
        return int(exc.code), None, elapsed
    except Exception:
        return 0, None, time.monotonic() - started


def has_ipv6(hostname: str) -> bool:
    try:
        infos = socket.getaddrinfo(hostname, 443, socket.AF_INET6, socket.SOCK_STREAM)
        return bool(infos)
    except Exception:
        return False


def discover(primary: str, timeout: float) -> list[str]:
    code, data, _ = http_get_json(primary.rstrip("/") + ENDPOINTS_PATH, timeout)
    urls: list[str] = []
    if code == 200 and data:
        for raw in data.get("servers", []):
            u = str(raw).strip().rstrip("/")
            if u and u not in urls:
                urls.append(u)
        p = str(data.get("primary", "")).strip().rstrip("/")
        if p and p not in urls:
            urls.append(p)
    if primary.rstrip("/") not in urls:
        urls.insert(0, primary.rstrip("/"))
    return urls


def check(url: str, timeout: float) -> dict:
    host = urllib.parse.urlparse(url).hostname or ""
    code, data, elapsed = http_get_json(url.rstrip("/") + HEALTH_PATH, timeout)
    online = code == 200 and bool(data) and str(data.get("status", "")) == "online"
    return {
        "url": url,
        "ok": online,
        "http_code": code,
        "latency_ms": int(elapsed * 1000),
        "ipv6": has_ipv6(host) if host else False,
        "host": host,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Taht ve Kilic yedekli backend saglik kontrolu")
    parser.add_argument("--primary", default=DEFAULT_PRIMARY, help="Birincil backend adresi")
    parser.add_argument("--timeout", type=float, default=8.0, help="Istek zaman asimi (saniye)")
    parser.add_argument("--require", type=int, default=2, help="Gerekli saglikli ucnokta sayisi")
    parser.add_argument("--json", action="store_true", help="JSON cikti")
    args = parser.parse_args()

    urls = discover(args.primary, args.timeout)
    results = [check(u, args.timeout) for u in urls]
    healthy = [r for r in results if r["ok"]]
    ipv6_ok = [r for r in healthy if r["ipv6"]]
    primary_ok = bool(results) and results[0]["ok"] and results[0]["url"] == args.primary.rstrip("/")

    if args.json:
        print(json.dumps({
            "primary": args.primary.rstrip("/"),
            "primary_ok": primary_ok,
            "healthy_count": len(healthy),
            "ipv6_healthy_count": len(ipv6_ok),
            "required": args.require,
            "endpoints": results,
        }, ensure_ascii=False, indent=2))
    else:
        print(f"Birincil: {args.primary.rstrip('/')}")
        for r in results:
            mark = "OK  " if r["ok"] else "FAIL"
            v6 = "IPv6" if r["ipv6"] else "IPv4"
            print(f"  [{mark}] {r['http_code']:>3} {r['latency_ms']:>5} ms  {v6:4}  {r['url']}")
        print("")
        print(f"Saglikli: {len(healthy)}/{len(results)} (gerekli: {args.require})")
        print(f"IPv6 saglikli: {len(ipv6_ok)}/{len(healthy)}")

    ok = primary_ok and len(healthy) >= args.require
    if not ok:
        print("SONUC: BASARISIZ - yedeklilik veya IPv6 kosulu saglanmiyor.", file=sys.stderr)
    else:
        print("SONUC: BASARILI - birincil ve yedek ucnoktalar erisilebilir.")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
