#!/usr/bin/env python3
"""Запросы к веб-API Roblox (develop.roblox.com и др.) от имени владельца.

Cookie `.ROBLOSECURITY` берётся из переменной среды ROBLOX_COOKIE и никогда
не печатается. CSRF-токен получается автоматически из ответа 403.

Примеры:
  python3 tools/roblox_web.py info
  python3 tools/roblox_web.py rename "Shovel Snow"
  python3 tools/roblox_web.py public
  python3 tools/roblox_web.py private
  python3 tools/roblox_web.py raw GET https://develop.roblox.com/v1/universes/ID
  python3 tools/roblox_web.py raw PATCH URL '{"json": "body"}'

Universe/Place ID: ROBLOX_UNIVERSE_ID / ROBLOX_PLACE_ID, иначе ID этой игры.
"""
import json
import os
import sys
import urllib.error
import urllib.request

UNIVERSE_ID = os.environ.get("ROBLOX_UNIVERSE_ID", "10780492139")
PLACE_ID = os.environ.get("ROBLOX_PLACE_ID", "87734686567805")
DEV = "https://develop.roblox.com"

_csrf = ""


def _cookie():
    c = os.environ.get("ROBLOX_COOKIE", "").strip()
    if not c:
        sys.exit("ROBLOX_COOKIE не задана")
    if c.startswith(".ROBLOSECURITY="):
        c = c.split("=", 1)[1]
    return c


def call(method, url, body=None):
    """Возвращает (status, parsed_json_or_text). Cookie в вывод не попадает."""
    global _csrf
    cookie = _cookie()
    for _ in range(2):
        data = None
        if body is not None:
            data = json.dumps(body).encode()
        elif method in ("POST", "PATCH", "PUT"):
            data = b""
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Cookie", ".ROBLOSECURITY=" + cookie)
        req.add_header("Content-Type", "application/json")
        req.add_header("Accept", "application/json")
        if _csrf:
            req.add_header("x-csrf-token", _csrf)
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                status, text = r.status, r.read().decode()
        except urllib.error.HTTPError as e:
            token = e.headers.get("x-csrf-token")
            if e.code == 403 and token and token != _csrf:
                _csrf = token
                continue
            status, text = e.code, e.read().decode()
        try:
            return status, json.loads(text) if text else None
        except ValueError:
            return status, text[:1000]
    return 403, "CSRF-токен не принят"


def show(status, payload):
    print(status, json.dumps(payload, ensure_ascii=False, indent=2)
          if not isinstance(payload, str) else payload)
    return 0 if status and status < 300 else 1


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    cmd, args = argv[0], argv[1:]
    if cmd == "info":
        return show(*call("GET", f"{DEV}/v1/universes/{UNIVERSE_ID}"))
    if cmd == "rename":
        name = args[0]
        rc = show(*call("PATCH", f"{DEV}/v2/universes/{UNIVERSE_ID}/configuration",
                        {"name": name}))
        if rc == 0:
            s, p = call("PATCH", f"{DEV}/v2/places/{PLACE_ID}", {"name": name})
            print("place:", s)
        return rc
    if cmd == "public":
        return show(*call("POST", f"{DEV}/v1/universes/{UNIVERSE_ID}/activate"))
    if cmd == "private":
        return show(*call("POST", f"{DEV}/v1/universes/{UNIVERSE_ID}/deactivate"))
    if cmd == "raw":
        body = json.loads(args[2]) if len(args) > 2 else None
        return show(*call(args[0].upper(), args[1], body))
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
