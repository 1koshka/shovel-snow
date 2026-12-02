"""Запись дерева Node (из build_place.py) в бинарный формат Roblox .rbxl.

Чанки пишутся без сжатия (compressedLength = 0) — формат это допускает.
Поддерживаются только строковые свойства (Name, Source), этого хватает
для плейса из папок и скриптов.
"""
import struct

MAGIC = b"<roblox!\x89\xff\r\n\x1a\n"
SERVICES = {
    "Workspace", "ReplicatedStorage", "ServerScriptService", "StarterPlayer",
    "Lighting", "ServerStorage", "StarterGui", "StarterPack", "SoundService",
}
TYPE_STRING = 0x01


def _u8(v):
    return struct.pack("<B", v)


def _u32(v):
    return struct.pack("<I", v)


def _string(s):
    b = s.encode("utf-8")
    return _u32(len(b)) + b


def _interleave_i32(values):
    words = [(((v << 1) ^ (v >> 31)) & 0xFFFFFFFF).to_bytes(4, "big") for v in values]
    return bytes(w[i] for i in range(4) for w in words)


def _referents(refs):
    deltas = []
    prev = 0
    for r in refs:
        deltas.append(r - prev)
        prev = r
    return _interleave_i32(deltas)


def _chunk(name, data):
    assert len(name) == 4
    return name + _u32(0) + _u32(len(data)) + _u32(0) + data


def write(services, path):
    # Обход в глубину: присваиваем referent и запоминаем родителя
    flat = []  # (node, ref, parentRef)

    def visit(node, parent_ref):
        ref = len(flat)
        flat.append((node, ref, parent_ref))
        for c in node.children:
            visit(c, ref)

    for s in services:
        visit(s, -1)

    classes = sorted({n.cls for n, _, _ in flat})
    class_id = {c: i for i, c in enumerate(classes)}
    by_class = {c: [] for c in classes}
    for n, ref, _ in flat:
        by_class[n.cls].append((n, ref))

    out = bytearray()
    out += MAGIC
    out += struct.pack("<H", 0)
    out += struct.pack("<i", len(classes))
    out += struct.pack("<i", len(flat))
    out += b"\x00" * 8

    for cls in classes:
        items = by_class[cls]
        is_service = cls in SERVICES
        data = _u32(class_id[cls]) + _string(cls) + _u8(1 if is_service else 0)
        data += _u32(len(items)) + _referents([r for _, r in items])
        if is_service:
            data += b"\x01" * len(items)
        out += _chunk(b"INST", data)

    for cls in classes:
        items = by_class[cls]
        data = _u32(class_id[cls]) + _string("Name") + _u8(TYPE_STRING)
        data += b"".join(_string(n.name) for n, _ in items)
        out += _chunk(b"PROP", data)
        if all(n.source is not None for n, _ in items):
            data = _u32(class_id[cls]) + _string("Source") + _u8(TYPE_STRING)
            data += b"".join(_string(n.source) for n, _ in items)
            out += _chunk(b"PROP", data)

    children = [ref for _, ref, _ in flat]
    parents = [p for _, _, p in flat]
    out += _chunk(b"PRNT", _u8(0) + _u32(len(flat)) + _referents(children) + _referents(parents))
    out += _chunk(b"END\x00", b"</roblox>")

    with open(path, "wb") as f:
        f.write(bytes(out))
