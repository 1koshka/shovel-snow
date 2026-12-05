"""Низкополигональные модели декора: ёлки, камни, сугробы, кусты.
  python3 tools/meshes/make.py  ->  tools/meshes/props.glb
Каждый меш называется <Модель>_<Деталь>, например PineA_Needles. Начало координат модели —
точка на земле под её центром. Цвет и материал задаёт игра (MeshPart.Color)."""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glb  # noqa: E402

TAU = math.pi * 2


class Mesh:
    def __init__(self):
        self.v, self.t = [], []

    def add(self, p):
        self.v.append(tuple(p))
        return len(self.v) - 1

    def tri(self, a, b, c):
        self.t.append((a, b, c))

    def quad(self, a, b, c, d):  # против часовой снаружи
        self.tri(a, b, c)
        self.tri(a, c, d)

    def out(self, smooth=False):
        return (self.v, self.t, "smooth") if smooth else (self.v, self.t)


def ring(m, n, r, y, rng, jr=0.0, jy=0.0, phase=0.0, cx=0.0, cz=0.0, sx=1.0, sz=1.0):
    ids = []
    for i in range(n):
        a = phase + TAU * i / n + rng.uniform(-0.12, 0.12) * (TAU / n) * (1 if jr else 0)
        rr = r * (1 + rng.uniform(-jr, jr))
        ids.append(m.add((cx + math.cos(a) * rr * sx, y + rng.uniform(-jy, jy), cz + math.sin(a) * rr * sz)))
    return ids


def strip(m, lo, hi):
    """Боковая поверхность между двумя кольцами одинаковой длины (lo снизу)."""
    n = len(lo)
    for i in range(n):
        j = (i + 1) % n
        m.quad(lo[i], lo[j], hi[j], hi[i])


def cap(m, ring_ids, center, up=True):
    n = len(ring_ids)
    c = m.add(center)
    for i in range(n):
        j = (i + 1) % n
        if up:
            m.tri(c, ring_ids[j], ring_ids[i])
        else:
            m.tri(c, ring_ids[i], ring_ids[j])


def pine(seed, tiers, height, width):
    rng = random.Random(seed)
    nd, sn, tr = Mesh(), Mesh(), Mesh()
    # ствол — шестигранник, чуть сужается
    lo = ring(tr, 6, width * 0.07, 0, rng)
    hi = ring(tr, 6, width * 0.05, height * 0.35, rng)
    strip(tr, lo, hi)
    cap(tr, hi, (0, height * 0.35, 0))
    base = height * 0.16
    span = height - base
    for k in range(tiers):
        f = k / tiers
        y0 = base + span * f * 0.82
        y1 = y0 + span * (0.42 - 0.06 * f) if k < tiers - 1 else height
        r = width / 2 * (1 - f * 0.68) * rng.uniform(0.93, 1.07)
        sides = 9 if r > 1.2 else 7
        ph = rng.uniform(0, TAU)
        rim = ring(nd, sides, r, y0, rng, 0.14, 0.18, ph)
        under = ring(nd, sides, r * 0.45, y0 + 0.35 * (y1 - y0) * 0.25, rng, 0.0, 0.0, ph)
        top = nd.add((rng.uniform(-0.1, 0.1) * r, y1, rng.uniform(-0.1, 0.1) * r))
        for i in range(sides):
            j = (i + 1) % sides
            nd.tri(rim[i], top, rim[j])
        for i in range(sides):  # низ яруса: от края к стволу, чуть вверх
            j = (i + 1) % sides
            nd.quad(rim[i], under[i], under[j], rim[j])
        # снежная шапка: верхняя часть конуса, чуть снаружи, с неровным краем
        rv = [nd.v[i] for i in rim]
        tv = nd.v[top]
        lift = 0.12 + 0.04 * r
        edge_o, edge_i = [], []
        for i in range(sides):
            t = rng.uniform(0.55, 0.85)  # насколько низко спускается снег
            px = tv[0] + (rv[i][0] - tv[0]) * t
            py = tv[1] + (rv[i][1] - tv[1]) * t
            pz = tv[2] + (rv[i][2] - tv[2]) * t
            d = math.hypot(px, pz) or 1
            edge_o.append(sn.add((px + px / d * lift * 2, py + lift, pz + pz / d * lift * 2)))
            edge_i.append(sn.add((px * 0.88, py - 0.25 - 0.08 * r, pz * 0.88)))
        apex = sn.add((tv[0], tv[1] + lift * 1.6, tv[2]))
        for i in range(sides):
            j = (i + 1) % sides
            sn.tri(edge_o[i], apex, edge_o[j])
            sn.quad(edge_i[i], edge_o[i], edge_o[j], edge_i[j])
    return {"Needles": nd.out(), "Snow": sn.out(), "Trunk": tr.out()}


def blob(rng, rx, ry, rz, n_lat=5, n_lon=10, jitter=0.12, flat_bottom=True, sink=0.0):
    """Неровный «купол» или камень. Возвращает Mesh и список (index, нормаль_y) для верха."""
    m = Mesh()
    rows = []
    for a in range(1, n_lat):
        lat = (math.pi / 2) * (1 - a / n_lat) if flat_bottom else math.pi * (0.5 - a / n_lat)
        row = []
        ph = rng.uniform(0, 0.4)
        for b in range(n_lon):
            lon = TAU * b / n_lon + ph
            k = 1 + rng.uniform(-jitter, jitter)
            x = math.cos(lat) * math.cos(lon) * rx * k
            z = math.cos(lat) * math.sin(lon) * rz * k
            y = math.sin(lat) * ry * k
            row.append(m.add((x, y, z)))
        rows.append(row)
    top = m.add((rng.uniform(-0.1, 0.1) * rx, ry * (1 + rng.uniform(-jitter, jitter) * 0.5), rng.uniform(-0.1, 0.1) * rz))
    if flat_bottom:
        base = [m.add((math.cos(TAU * b / n_lon) * rx * 1.04, 0, math.sin(TAU * b / n_lon) * rz * 1.04))
                for b in range(n_lon)]
        rows = [base] + rows[::-1]
    else:
        bot = m.add((0, -ry, 0))
        rows = rows[::-1]
    # rows: снизу вверх
    for i in range(len(rows) - 1):
        lo, hi = rows[i], rows[i + 1]
        for b in range(n_lon):
            c = (b + 1) % n_lon
            m.quad(lo[b], hi[b], hi[c], lo[c])
    last = rows[-1]
    for b in range(n_lon):
        c = (b + 1) % n_lon
        m.tri(last[b], top, last[c])
    if flat_bottom:
        cb = m.add((0, 0, 0))
        for b in range(n_lon):
            c = (b + 1) % n_lon
            m.tri(rows[0][b], rows[0][c], cb)
    else:
        first = rows[0]
        for b in range(n_lon):
            c = (b + 1) % n_lon
            m.tri(first[b], first[c], bot)
    if sink:
        m.v = [(x, y - sink, z) for x, y, z in m.v]
    return m


def rock(seed, size):
    rng = random.Random(seed)
    r = blob(rng, size, size * 0.62, size * 0.8, 4, 7, 0.22, False, sink=size * 0.08)
    # снег на гранях, смотрящих вверх
    sn = Mesh()
    for a, b, c in r.t:
        pa, pb, pc = r.v[a], r.v[b], r.v[c]
        n = glb._normal(pa, pb, pc)
        if n[1] > 0.55:
            ids = [sn.add((p[0] * 1.03, p[1] + 0.08 + size * 0.02, p[2] * 1.03)) for p in (pa, pb, pc)]
            sn.tri(*ids)
    return {"Stone": r.out(), "Snow": sn.out()}


def drift(seed, length, height, depth):
    rng = random.Random(seed)
    m = blob(rng, length / 2, height, depth / 2, 5, 14, 0.1, True)
    # гребень смещён назад, как надуло ветром
    m.v = [(x, y, z - (y / height) * depth * 0.12) for x, y, z in m.v]
    return {"Snow": m.out(True)}


def bush(seed, size):
    rng = random.Random(seed)
    leaves, sn = Mesh(), Mesh()
    for k in range(3):
        cx, cz = rng.uniform(-0.35, 0.35) * size, rng.uniform(-0.35, 0.35) * size
        s = size * rng.uniform(0.55, 0.75)
        b = blob(rng, s, s * 0.8, s, 4, 8, 0.18, True)
        off = len(leaves.v)
        leaves.v += [(x + cx, y, z + cz) for x, y, z in b.v]
        leaves.t += [(a + off, bb + off, c + off) for a, bb, c in b.t]
        for a, bb, c in b.t:
            pa, pb, pc = b.v[a], b.v[bb], b.v[c]
            if glb._normal(pa, pb, pc)[1] > 0.6:
                ids = [sn.add((p[0] * 1.04 + cx, p[1] + 0.1, p[2] * 1.04 + cz)) for p in (pa, pb, pc)]
                sn.tri(*ids)
    return {"Leaves": leaves.out(), "Snow": sn.out()}


def build():
    models = {
        "PineA": pine(11, 4, 16, 9),
        "PineB": pine(23, 5, 22, 10),
        "PineC": pine(37, 3, 11, 7),
        "RockA": rock(5, 3.2),
        "RockB": rock(9, 2.2),
        "DriftA": drift(3, 14, 2.4, 6),
        "DriftB": drift(8, 9, 1.8, 5),
        "DriftC": drift(15, 20, 3.2, 8),
        "Bush": bush(4, 3.2),
    }
    meshes = {}
    for name, parts in models.items():
        for pname, mesh in parts.items():
            if mesh[1]:
                meshes[f"{name}_{pname}"] = mesh
    return meshes


if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "props.glb")
    meshes = build()
    glb.write(out, meshes)
    print(out, len(meshes), "мешей", sum(len(m[1]) for m in meshes.values()), "треугольников")
