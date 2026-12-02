#!/usr/bin/env python3
"""Публикует плейс в Roblox через Open Cloud (без Studio).

Нужно:
  ROBLOX_API_KEY     — API-ключ с правом universe-places:write
  ROBLOX_UNIVERSE_ID — ID игры (Universe ID)
  ROBLOX_PLACE_ID    — ID стартового плейса (Start Place ID)

Использование:
  python3 tools/publish.py            # собрать и опубликовать (Published)
  python3 tools/publish.py --saved    # только сохранить версию, не публиковать
"""
import json
import os
import subprocess
import sys
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    universe = os.environ.get("ROBLOX_UNIVERSE_ID")
    place = os.environ.get("ROBLOX_PLACE_ID")
    key = os.environ.get("ROBLOX_API_KEY")
    if not (universe and place and key):
        sys.exit("Задайте ROBLOX_API_KEY, ROBLOX_UNIVERSE_ID и ROBLOX_PLACE_ID")

    out = os.path.join(ROOT, "build", "ShovelSnow.rbxl")
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_place.py"), out], check=True,
                   stdout=subprocess.DEVNULL)
    with open(out, "rb") as f:
        body = f.read()

    version_type = "Saved" if "--saved" in sys.argv else "Published"
    url = "https://apis.roblox.com/universes/v1/%s/places/%s/versions?versionType=%s" % (
        universe, place, version_type)
    req = urllib.request.Request(url, data=body, method="POST", headers={
        "x-api-key": key,
        "Content-Type": "application/octet-stream",
    })
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            data = json.loads(resp.read().decode() or "{}")
            print("Опубликовано! Версия:", data.get("versionNumber"))
    except urllib.error.HTTPError as e:
        sys.exit("Ошибка %d: %s" % (e.code, e.read().decode(errors="replace")))


if __name__ == "__main__":
    main()
