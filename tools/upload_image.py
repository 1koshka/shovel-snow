#!/usr/bin/env python3
"""Загружает PNG в Roblox как картинку от имени владельца (cookie из ROBLOX_COOKIE).

  python3 tools/upload_image.py путь.png "Название" [Image|Decal]

Печатает id готовой картинки (для ImageLabel.Image = "rbxassetid://ID").
Cookie никогда не печатается.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import roblox_web  # noqa: E402

OWNER = os.environ.get("ROBLOX_OWNER_ID", "12103883284")
BASE = "https://apis.roblox.com/assets/user-auth/v1"


def multipart(fields, file_name, file_bytes, ctype="image/png"):
    b = "----shovel" + uuid.uuid4().hex
    out = []
    for k, v in fields.items():
        out.append(f"--{b}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode())
    out.append(f"--{b}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{file_name}\"\r\n"
               f"Content-Type: {ctype}\r\n\r\n".encode() + file_bytes + b"\r\n")
    out.append(f"--{b}--\r\n".encode())
    return b"".join(out), "multipart/form-data; boundary=" + b


def raw(method, url, data=None, ctype=None):
    cookie = roblox_web._cookie()
    for _ in range(2):
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Cookie", ".ROBLOSECURITY=" + cookie)
        if ctype:
            req.add_header("Content-Type", ctype)
        if roblox_web._csrf:
            req.add_header("x-csrf-token", roblox_web._csrf)
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.status, json.loads(r.read().decode() or "{}")
        except urllib.error.HTTPError as e:
            tok = e.headers.get("x-csrf-token")
            if e.code == 403 and tok and tok != roblox_web._csrf:
                roblox_web._csrf = tok
                continue
            return e.code, e.read().decode(errors="replace")[:600]
    return 403, "csrf"


def upload(path, name, kind="Image", ctype="image/png", description="Shovel Snow UI"):
    req = {"assetType": kind, "displayName": name, "description": description,
           "creationContext": {"creator": {"userId": OWNER}}}
    body, ctype = multipart({"request": json.dumps(req)}, os.path.basename(path), open(path, "rb").read(), ctype)
    s, d = raw("POST", BASE + "/assets", body, ctype)
    if s >= 300:
        return None, f"{s} {d}"
    op = d.get("path") or ("operations/" + d.get("operationId", ""))
    for _ in range(30):
        if d.get("done"):
            break
        time.sleep(2)
        s, d = raw("GET", BASE + "/" + op)
        if s >= 300:
            return None, f"опрос {s} {d}"
    resp = d.get("response") or {}
    return resp.get("assetId"), d


if __name__ == "__main__":
    a = sys.argv[1:]
    aid, info = upload(a[0], a[1], a[2] if len(a) > 2 else "Image")
    print(aid if aid else f"ошибка: {info}")
