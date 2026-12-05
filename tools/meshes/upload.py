"""Собирает props.glb и загружает его в Roblox как модель (cookie из ROBLOX_COOKIE).
  python3 tools/meshes/upload.py
Новый id записывается в src/server/Props.lua (строка ASSET_ID = ...)."""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.dirname(HERE))
import upload_image  # noqa: E402

subprocess.check_call([sys.executable, os.path.join(HERE, "make.py")])
aid, info = upload_image.upload(os.path.join(HERE, "props.glb"), "Winter props", "Model",
                                "model/gltf-binary", "Shovel Snow decor")
if not aid:
    sys.exit(f"ошибка: {info}")
path = os.path.join(ROOT, "src", "server", "Props.lua")
s = open(path, encoding="utf-8").read()
s = re.sub(r"local ASSET_ID = \d+", f"local ASSET_ID = {aid}", s)
open(path, "w", encoding="utf-8").write(s)
print("модель", aid, "-> src/server/Props.lua")
