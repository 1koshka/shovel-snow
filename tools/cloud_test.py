#!/usr/bin/env python3
"""Прогоняет tests/*.luau в живом сервере Roblox (Open Cloud Luau Execution).

Плейс собирается и сохраняется как НЕопубликованная версия (Saved), тесты
идут именно на ней — игроки ничего не увидят, пока не запустить publish.py.

Нужно: ROBLOX_API_KEY (права universe-places:write и
luau-execution-sessions:write), ROBLOX_UNIVERSE_ID, ROBLOX_PLACE_ID.

  python3 tools/cloud_test.py                 # все тесты
  python3 tools/cloud_test.py tests/x.luau    # один файл
  python3 tools/cloud_test.py --version 25    # без сохранения, на готовой версии
"""
import glob
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
API = "https://apis.roblox.com"


def env():
    u, p, k = (os.environ.get(n) for n in ("ROBLOX_UNIVERSE_ID", "ROBLOX_PLACE_ID", "ROBLOX_API_KEY"))
    if not (u and p and k):
        sys.exit("Задайте ROBLOX_API_KEY, ROBLOX_UNIVERSE_ID и ROBLOX_PLACE_ID")
    return u, p, k


def call(key, method, url, body=None, ctype="application/json"):
    data = body if isinstance(body, bytes) else (json.dumps(body).encode() if body is not None else None)
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"x-api-key": key, "Content-Type": ctype})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status, json.loads(r.read().decode() or "{}")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode(errors="replace")[:1000]


def save_version(u, p, k):
    out = os.path.join(ROOT, "build", "ShovelSnow.rbxl")
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build_place.py"), out],
                   check=True, stdout=subprocess.DEVNULL)
    with open(out, "rb") as f:
        s, d = call(k, "POST", f"{API}/universes/v1/{u}/places/{p}/versions?versionType=Saved",
                    f.read(), "application/octet-stream")
    if s >= 300:
        sys.exit(f"Не удалось сохранить версию: {s} {d}")
    return d["versionNumber"]


def run(u, p, k, version, path):
    script = open(path, encoding="utf-8").read()
    for attempt in range(6):  # Roblox ограничивает частоту запусков (429)
        s, t = call(k, "POST",
                    f"{API}/cloud/v2/universes/{u}/places/{p}/versions/{version}/luau-execution-session-tasks",
                    {"script": script, "timeout": "180s"})
        if s != 429:
            break
        time.sleep(10 * (attempt + 1))
    if s >= 300:
        return None, f"запуск не удался: {s} {t}"
    task_path = t["path"]
    while True:
        time.sleep(3)
        s, t = call(k, "GET", f"{API}/cloud/v2/{task_path}")
        if s >= 300:
            return None, f"опрос не удался: {s} {t}"
        if t.get("state") not in ("QUEUED", "PROCESSING"):
            break
    if t.get("state") != "COMPLETE":
        return None, f"{t.get('state')}: {json.dumps(t.get('error'), ensure_ascii=False)}"
    res = (t.get("output") or {}).get("results") or [None]
    return res[0], None


def main():
    args = sys.argv[1:]
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import check_glyphs
    bad = check_glyphs.check()
    if bad:
        print("\n".join(bad))
        sys.exit("Есть символы, которых может не быть в шрифтах Roblox (tools/check_glyphs.py)")
    u, p, k = env()
    version = None
    if "--version" in args:
        i = args.index("--version")
        version = int(args[i + 1])
        del args[i:i + 2]
    files = args or sorted(glob.glob(os.path.join(ROOT, "tests", "*.luau")))
    if version is None:
        version = save_version(u, p, k)
    print(f"Версия плейса для тестов: {version}")
    failed = 0
    for path in files:
        res, err = run(u, p, k, version, path)
        name = os.path.relpath(path, ROOT)
        if err:
            print(f"✗ {name}: {err}")
            failed += 1
            continue
        res = res or {}
        print(f"{name}: пройдено {len(res.get('passed', []))}, упало {len(res.get('failed', []))}")
        for f in res.get("failed", []):
            print("  ✗", f)
        for line in res.get("logs", []):
            print("  log:", line[:300])
        failed += len(res.get("failed", []))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
