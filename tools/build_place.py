#!/usr/bin/env python3
"""Собирает файл плейса .rbxlx из default.project.json без Rojo и Studio.

Правила как у Rojo:
  папка                 -> Folder
  init.server.lua       -> папка становится Script
  init.client.lua       -> папка становится LocalScript
  name.server.lua       -> Script
  name.client.lua       -> LocalScript
  name.lua              -> ModuleScript

Использование:
  python3 tools/build_place.py [выходной_файл]   (по умолчанию build/ShovelSnow.rbxl)
  .rbxl  — бинарный формат (его принимает Open Cloud), .rbxlx — XML
"""
import json
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

_ref = 0


def next_ref():
    global _ref
    _ref += 1
    return "RBX%d" % _ref


def cdata(text):
    # "]]>" нельзя внутри CDATA — разбиваем на две секции
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


class Node:
    def __init__(self, cls, name, source=None):
        self.cls = cls
        self.name = name
        self.source = source
        self.children = []

    def to_xml(self, indent=1):
        pad = "  " * indent
        out = [pad + '<Item class="%s" referent="%s">' % (self.cls, next_ref())]
        out.append(pad + "  <Properties>")
        out.append(pad + '    <string name="Name">%s</string>' % escape(self.name))
        if self.source is not None:
            out.append(pad + '    <ProtectedString name="Source">%s</ProtectedString>' % cdata(self.source))
        out.append(pad + "  </Properties>")
        for c in self.children:
            out.append(c.to_xml(indent + 1))
        out.append(pad + "</Item>")
        return "\n".join(out)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def script_class(filename):
    if filename.endswith(".server.lua") or filename.endswith(".server.luau"):
        return "Script"
    if filename.endswith(".client.lua") or filename.endswith(".client.luau"):
        return "LocalScript"
    return "ModuleScript"


def strip_ext(filename):
    for ext in (".server.luau", ".client.luau", ".server.lua", ".client.lua", ".luau", ".lua"):
        if filename.endswith(ext):
            return filename[: -len(ext)]
    return filename


def from_path(path, name):
    if os.path.isfile(path):
        return Node(script_class(os.path.basename(path)), name, read(path))

    entries = sorted(os.listdir(path))
    init = next((e for e in entries if strip_ext(e) == "init" and e.endswith((".lua", ".luau"))), None)
    if init:
        node = Node(script_class(init), name, read(os.path.join(path, init)))
    else:
        node = Node("Folder", name)
    for e in entries:
        if e == init or e.startswith("."):
            continue
        full = os.path.join(path, e)
        if os.path.isdir(full):
            node.children.append(from_path(full, e))
        elif e.endswith((".lua", ".luau")):
            node.children.append(from_path(full, strip_ext(e)))
    return node


def from_tree(name, tree):
    if "$path" in tree:
        node = from_path(os.path.join(ROOT, tree["$path"]), name)
    else:
        node = Node(tree.get("$className", name), name)
    for key, sub in tree.items():
        if key.startswith("$"):
            continue
        node.children.append(from_tree(key, sub))
    return node


def build(out_path):
    project = json.loads(read(os.path.join(ROOT, "default.project.json")))
    tree = project["tree"]
    services = [from_tree(k, v) for k, v in tree.items() if not k.startswith("$")]
    # Workspace явно, чтобы файл был полноценным плейсом
    if not any(s.name == "Workspace" for s in services):
        services.insert(0, Node("Workspace", "Workspace"))

    xml = [
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
    ]
    for s in services:
        xml.append(s.to_xml())
    xml.append("</roblox>")

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    if out_path.endswith(".rbxl"):
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import rbxl_binary
        rbxl_binary.write(services, out_path)
        return services
    with open(out_path, "w", encoding="utf-8") as f:
        # Без перевода строки после </roblox>: иначе Open Cloud отвечает
        # 400 "Invalid Content stream".
        f.write("\n".join(xml))
    return services


def dump(node, depth=0):
    print("  " * depth + "%s (%s)" % (node.name, node.cls))
    for c in node.children:
        dump(c, depth + 1)


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "build", "ShovelSnow.rbxl")
    for s in build(out):
        dump(s)
    print("Готово:", out)
