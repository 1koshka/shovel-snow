#!/usr/bin/env python3
"""Загружает PNG иконок в Roblox и пишет src/shared/Icons.lua.

  python3 tools/icons/upload_all.py <папка_с_png>

Уже загруженные (есть в tools/icons/ids.json) повторно не грузит.
"""
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import upload_image  # noqa: E402

src = sys.argv[1]
ids_path = os.path.join(HERE, "ids.json")
ids = json.load(open(ids_path)) if os.path.exists(ids_path) else {}
for f in sorted(os.listdir(src)):
    name, ext = os.path.splitext(f)
    if ext != ".png" or name == "sheet" or name in ids:
        continue
    for attempt in range(3):
        aid, info = upload_image.upload(os.path.join(src, f), "ShovelSnow_" + name, "Image")
        if aid:
            break
        print(name, "повтор:", str(info)[:200])
        time.sleep(5 * (attempt + 1))
    if aid:
        ids[name] = int(aid)
        print(name, aid)
        json.dump(ids, open(ids_path, "w"), indent=1, sort_keys=True)
    time.sleep(1)

lines = ["-- Иконки интерфейса (картинки из tools/icons, загружены tools/icons/upload_all.py).",
         "-- Icons.coin → \"rbxassetid://...\"", "", "return {"]
for k in sorted(ids):
    lines.append(f'\t{k} = "rbxassetid://{ids[k]}",')
lines.append("}")
open(os.path.join(HERE, "..", "..", "src", "shared", "Icons.lua"), "w").write("\n".join(lines) + "\n")
print("иконок:", len(ids))
