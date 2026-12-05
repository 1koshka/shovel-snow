"""Минимальная запись .glb: несколько именованных мешей, плоские грани (нормаль на грань).

  write(path, {"Needles": (verts, tris), "Snow": (verts, tris)})
verts — список (x, y, z) в стадах, tris — тройки индексов против часовой стрелки снаружи.
"""
import json
import math
import struct


def _smooth(verts, tris):
    acc = [[0.0, 0.0, 0.0] for _ in verts]
    for a, b, c in tris:
        n = _normal(verts[a], verts[b], verts[c], False)
        for i in (a, b, c):
            for k in range(3):
                acc[i][k] += n[k]
    pos, nrm = [], []
    for a, b, c in tris:
        for i in (a, b, c):
            L = math.sqrt(sum(x * x for x in acc[i])) or 1
            pos.append(verts[i])
            nrm.append([x / L for x in acc[i]])
    return pos, nrm


def _normal(pa, pb, pc, unit=True):
    u = [pb[i] - pa[i] for i in range(3)]
    v = [pc[i] - pa[i] for i in range(3)]
    n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    if not unit:
        return n
    L = math.sqrt(sum(x * x for x in n)) or 1
    return [x / L for x in n]


def _flat(verts, tris):
    pos, nrm = [], []
    for a, b, c in tris:
        pa, pb, pc = verts[a], verts[b], verts[c]
        u = [pb[i] - pa[i] for i in range(3)]
        v = [pc[i] - pa[i] for i in range(3)]
        n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
        L = math.sqrt(sum(x * x for x in n)) or 1
        n = [x / L for x in n]
        for p in (pa, pb, pc):
            pos.append(p)
            nrm.append(n)
    return pos, nrm


def write(path, meshes, roblox=True):
    """roblox=True: импорт Roblox зеркалит X, поэтому заранее отражаем X и порядок вершин.
    Меш можно передать как (verts, tris) или (verts, tris, "smooth")."""
    bin_ = bytearray()
    gl = {"asset": {"version": "2.0", "generator": "shovel-snow"}, "scene": 0,
          "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": [],
          "buffers": [], "materials": []}
    for name, m in meshes.items():
        verts, tris = m[0], m[1]
        if roblox:
            verts = [(-x, y, z) for x, y, z in verts]
            tris = [(a, c, b) for a, b, c in tris]
        pos, nrm = (_smooth if len(m) > 2 and m[2] == "smooth" else _flat)(verts, tris)
        for data, kind in ((pos, "pos"), (nrm, "nrm")):
            off = len(bin_)
            for p in data:
                bin_ += struct.pack("<3f", *p)
            gl["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(data) * 12, "target": 34962})
            acc = {"bufferView": len(gl["bufferViews"]) - 1, "componentType": 5126, "count": len(data), "type": "VEC3"}
            if kind == "pos":
                acc["min"] = [min(p[i] for p in data) for i in range(3)]
                acc["max"] = [max(p[i] for p in data) for i in range(3)]
            gl["accessors"].append(acc)
        gl["materials"].append({"name": name, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1],
                                                                        "metallicFactor": 0, "roughnessFactor": 1}})
        n = len(gl["accessors"])
        gl["meshes"].append({"name": name, "primitives": [{"attributes": {"POSITION": n - 2, "NORMAL": n - 1},
                                                           "material": len(gl["materials"]) - 1}]})
        gl["nodes"].append({"name": name, "mesh": len(gl["meshes"]) - 1})
        gl["scenes"][0]["nodes"].append(len(gl["nodes"]) - 1)
    while len(bin_) % 4:
        bin_ += b"\0"
    gl["buffers"].append({"byteLength": len(bin_)})
    js = json.dumps(gl).encode()
    while len(js) % 4:
        js += b" "
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_))
    out += struct.pack("<II", len(js), 0x4E4F534A) + js
    out += struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_)
    open(path, "wb").write(out)
