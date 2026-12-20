#!/usr/bin/env python3
"""Berenin Adası: gerçekçi çocuk karakter modelini üretir (assets/karakter/).

Kaynak: MakeHuman temel insan modeli, şekil hedefleri, iskeleti, ağırlıkları ve göz modeli.
Bunların hepsi CC0 lisanslıdır (2020'de açıkça kamu malı yapıldı): ticari oyunda serbestçe
kullanılabilir. MakeHuman programının kendisi (AGPL) kullanılmaz; yalnızca veri dosyaları okunur.

Ne yapar:
  1. Temel modeli ~11 yaş çocuk oranlarına getirir (üç kökenin ortalaması, kız/erkek ortası).
  2. Kız ve erkek yüz/beden farkını iki "blend shape" olarak ekler (oyunda kaydırılarak seçilir).
  3. Gövdenin üstüne kıyafet katmanlarını üretir: tişört, uzun kollu, kolsuz; pantolon, şort,
     etek, elbise eteği; ayakkabı. Hep örtülü kalan teni siler (içinden ten görünmez, telefon
     daha az üçgen çizer); yalnız bazı kıyafetlerde görünen teni (kol, bacak) ayrı mesh yapar.
  4. Dört saç modeli (kısa, uzun, at kuyruğu, topuz), kirpik ve gözleri üretir.
  5. Hepsini tek bir iskelete bağlı .glb dosyası olarak yazar; yüz ayrıntıları (kaş, dudak,
     yanak) için bir maske dokusu ve göz dokusu üretir.

Kullanım:  python3 tools/karakter/build_character.py [--cache KLASÖR]
Gerekenler: python3, numpy, Pillow. MakeHuman verisi ilk çalıştırmada GitHub'dan indirilir.
"""

import argparse
import json
import math
import os
import struct
import sys
import urllib.request

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "karakter")
MH_URL = "https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data/"
MH_FILES = [
    "3dobjs/base.obj",
    "rigs/default.mhskel",
    "rigs/default_weights.mhw",
    "eyes/high-poly/high-poly.mhclo",
    "eyes/high-poly/high-poly.obj",
    "eyes/materials/brown_eye.png",
] + [f"targets/macrodetails/{r}-{g}-{a}.target"
     for r in ("african", "asian", "caucasian") for g in ("female", "male") for a in ("child", "young")]

TARGET_HEIGHT = 2.3  # oyundaki boy (oyuncu kapsülü 2.4)
AGE = {"child": 0.85, "young": 0.15}  # ~12 yaş

# ---------------------------------------------------------------- veri


def fetch(cache):
    for rel in MH_FILES:
        path = os.path.join(cache, rel)
        if os.path.exists(path):
            continue
        os.makedirs(os.path.dirname(path), exist_ok=True)
        print("indiriliyor:", rel)
        with urllib.request.urlopen(MH_URL + rel) as r, open(path, "wb") as f:
            f.write(r.read())


def load_obj(path):
    verts, uvs, faces = [], [], []
    group = None
    for line in open(path, encoding="utf-8", errors="ignore"):
        if line.startswith("v "):
            verts.append([float(x) for x in line.split()[1:4]])
        elif line.startswith("vt "):
            uvs.append([float(x) for x in line.split()[1:3]])
        elif line.startswith("g "):
            group = line.split()[1]
        elif line.startswith("f "):
            vi, ti = [], []
            for tok in line.split()[1:]:
                parts = tok.split("/")
                vi.append(int(parts[0]) - 1)
                ti.append(int(parts[1]) - 1 if len(parts) > 1 and parts[1] else -1)
            faces.append((group, vi, ti))
    return np.array(verts), np.array(uvs) if uvs else np.zeros((0, 2)), faces


def load_target(path, n):
    d = np.zeros((n, 3))
    for line in open(path):
        if line.startswith("#") or not line.strip():
            continue
        p = line.split()
        d[int(p[0])] = [float(p[1]), float(p[2]), float(p[3])]
    return d


def morph(cache, base, gender):
    """gender: 0 kız, 1 erkek."""
    out = base.copy()
    for race in ("african", "asian", "caucasian"):
        for g, gw in (("female", 1.0 - gender), ("male", gender)):
            for age, aw in AGE.items():
                w = gw * aw / 3.0
                if w > 0:
                    out += w * load_target(os.path.join(cache, f"targets/macrodetails/{race}-{g}-{age}.target"), len(base))
    return out


# ---------------------------------------------------------------- iskelet

SIDES = (".L", ".R")
KEEP = ["root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "neck02", "neck03", "head"]
for s in SIDES:
    KEEP += [n + s for n in ("clavicle", "shoulder01", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02",
                             "wrist", "pelvis", "upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot")]
    KEEP += [n + s for n in ("eye", "orbicularis03", "orbicularis04")]  # göz ve göz kapakları (kırpma)
    KEEP += [f"metacarpal{i}{s}" for i in range(1, 5)]
    KEEP += [f"finger{i}-{j}{s}" for i in range(1, 6) for j in range(1, 4)]


class Skeleton:
    def __init__(self, cache):
        sk = json.load(open(os.path.join(cache, "rigs/default.mhskel")))
        self.bones = sk["bones"]
        self.joints = sk["joints"]
        self.weights = json.load(open(os.path.join(cache, "rigs/default_weights.mhw")))["weights"]
        # Sıra: ebeveyn her zaman çocuğundan önce gelsin.
        order = []

        def visit(name):
            if name in order:
                return
            parent = self.bones[name]["parent"]
            if parent:
                visit(parent)
            order.append(name)

        for name in KEEP:
            visit(name)
        self.names = [n for n in order if n in KEEP]
        self.index = {n: i for i, n in enumerate(self.names)}
        self.parent = []
        for n in self.names:
            p = self.bones[n]["parent"]
            while p and p not in self.index:
                p = self.bones[p]["parent"]
            self.parent.append(self.index[p] if p else -1)

    def kept(self, name):
        while name not in self.index:
            name = self.bones[name]["parent"]
        return self.index[name]

    def heads(self, V):
        return np.array([V[self.joints[n + "____head"]].mean(0) for n in self.names])

    def tail(self, V, name):
        return V[self.joints[name + "____tail"]].mean(0)

    def head(self, V, name):
        return V[self.joints[name + "____head"]].mean(0)

    def vertex_weights(self, n):
        """Her köşe için en güçlü 4 kemik ve ağırlıkları."""
        W = np.zeros((n, len(self.names)))
        for bone, lst in self.weights.items():
            k = self.kept(bone)
            for v, w in lst:
                W[v, k] += w
        return W


def top4(W):
    idx = np.argsort(-W, axis=1)[:, :4]
    w = np.take_along_axis(W, idx, axis=1)
    s = w.sum(1, keepdims=True)
    s[s == 0] = 1
    w = w / s
    idx[w == 0] = 0
    return idx.astype(np.uint16), w.astype(np.float32)


# ---------------------------------------------------------------- geometri yardımcıları


def vertex_normals(P, tris):
    N = np.zeros_like(P)
    a, b, c = P[tris[:, 0]], P[tris[:, 1]], P[tris[:, 2]]
    fn = np.cross(b - a, c - a)
    for i in range(3):
        np.add.at(N, tris[:, i], fn)
    ln = np.linalg.norm(N, axis=1, keepdims=True)
    ln[ln == 0] = 1
    return N / ln


def flatten_borders(part):
    """Her açık kenar halkasını (etek ucu, kol ağzı, paça) kendi düzlemine yatırır: düz kesik."""
    edges = _edge_count(part.tris.tolist())
    nbr = {}
    for (a, b), c in edges.items():
        if c == 1:
            nbr.setdefault(a, []).append(b)
            nbr.setdefault(b, []).append(a)
    seen = set()
    for start in nbr:
        if start in seen:
            continue
        comp, stack = [], [start]
        while stack:
            v = stack.pop()
            if v in seen:
                continue
            seen.add(v)
            comp.append(v)
            stack.extend(nbr[v])
        if len(comp) < 8:
            continue
        comp = np.array(comp)
        for k in part.pos:
            P = part.pos[k]
            c = P[comp].mean(0)
            _, _, vt = np.linalg.svd(P[comp] - c)
            n = vt[2]
            P[comp] -= np.outer((P[comp] - c) @ n, n)


def smooth_border(part, iters):
    """Açık kenarlardaki tırtıkları düzeltir: kenar köşeleri kenar komşularının ortasına çekilir."""
    edges = {}
    for t in part.tris.tolist():
        for i in range(3):
            e = tuple(sorted((t[i], t[(i + 1) % 3])))
            edges[e] = edges.get(e, 0) + 1
    nbr = {}
    for (a, b), c in edges.items():
        if c == 1:
            nbr.setdefault(a, []).append(b)
            nbr.setdefault(b, []).append(a)
    ids = [v for v, l in nbr.items() if len(l) == 2]
    if not ids:
        return
    ids = np.array(ids)
    na = np.array([nbr[v][0] for v in ids])
    nb_ = np.array([nbr[v][1] for v in ids])
    for k in part.pos:
        P = part.pos[k]
        for _ in range(iters):
            P[ids] = P[ids] * 0.5 + (P[na] + P[nb_]) * 0.25


def _edge_count(loops):
    out = {}
    for f in loops:
        for i in range(len(f)):
            e = tuple(sorted((f[i], f[(i + 1) % len(f)])))
            out[e] = out.get(e, 0) + 1
    return out


def quads_to_tris(face_list):
    tris = []
    for f in face_list:
        for i in range(1, len(f) - 1):
            tris.append([f[0], f[i], f[i + 1]])
    return np.array(tris, dtype=np.int64)


def boundary_verts(faces):
    edges = {}
    for f in faces:
        for i in range(len(f)):
            e = tuple(sorted((f[i], f[(i + 1) % len(f)])))
            edges[e] = edges.get(e, 0) + 1
    out = set()
    for e, c in edges.items():
        if c == 1:
            out.update(e)
    return out


def hop_distance(faces, sources, n, max_hops=6):
    adj = [set() for _ in range(n)]
    for f in faces:
        for i in range(len(f)):
            a, b = f[i], f[(i + 1) % len(f)]
            adj[a].add(b)
            adj[b].add(a)
    dist = np.full(n, 99)
    frontier = list(sources)
    for s in frontier:
        dist[s] = 0
    for h in range(1, max_hops + 1):
        nxt = []
        for v in frontier:
            for u in adj[v]:
                if dist[u] > h:
                    dist[u] = h
                    nxt.append(u)
        frontier = nxt
    return dist


def nearest(src, dst, chunk=2000):
    out = np.zeros(len(src), dtype=np.int64)
    dd = np.zeros(len(src))
    for i in range(0, len(src), chunk):
        d = ((src[i:i + chunk, None, :] - dst[None, :, :]) ** 2).sum(-1)
        out[i:i + chunk] = d.argmin(1)
        dd[i:i + chunk] = np.sqrt(d.min(1))
    return out, dd


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- parça: mesh sınıfı


class Part:
    """Tek bir mesh: üç değişkende (orta, kız, erkek) aynı topoloji."""

    def __init__(self, name):
        self.name = name
        self.pos = {}  # değişken -> (n,3)
        self.uv = None
        self.tris = None
        self.joints = None
        self.weights = None
        self.color = None  # (n,4) köşe rengi, isteğe bağlı


# ---------------------------------------------------------------- glb yazıcı


class GLB:
    def __init__(self):
        self.bin = bytearray()
        self.views = []
        self.accessors = []

    def add(self, arr, comp, typ, target=None, minmax=False):
        arr = np.ascontiguousarray(arr)
        while len(self.bin) % 4:
            self.bin.append(0)
        off = len(self.bin)
        self.bin += arr.tobytes()
        view = {"buffer": 0, "byteOffset": off, "byteLength": arr.nbytes}
        if target:
            view["target"] = target
        self.views.append(view)
        acc = {"bufferView": len(self.views) - 1, "componentType": comp, "count": len(arr), "type": typ}
        if minmax:
            acc["min"] = arr.min(0).tolist()
            acc["max"] = arr.max(0).tolist()
        self.accessors.append(acc)
        return len(self.accessors) - 1


def write_glb(path, skel, rest, parts):
    g = GLB()
    nodes = []
    nb = len(skel.names)
    for i, name in enumerate(skel.names):
        p = skel.parent[i]
        t = rest[i] - (rest[p] if p >= 0 else 0)
        nodes.append({"name": name.replace(".", "_"), "translation": t.tolist(), "children": []})
    for i, p in enumerate(skel.parent):
        if p >= 0:
            nodes[p]["children"].append(i)
    for n in nodes:
        if not n["children"]:
            del n["children"]
    ibm = np.zeros((nb, 4, 4), dtype=np.float32)
    for i in range(nb):
        m = np.eye(4, dtype=np.float32)
        m[:3, 3] = -rest[i]
        ibm[i] = m.T  # glTF: sütun öncelikli
    ibm_acc = g.add(ibm.reshape(nb, 16), 5126, "MAT4")
    skins = [{"joints": list(range(nb)), "inverseBindMatrices": ibm_acc, "skeleton": 0}]
    meshes = []
    mesh_nodes = []
    for part in parts:
        P = part.pos["orta"].astype(np.float32)
        N = vertex_normals(part.pos["orta"], part.tris).astype(np.float32)
        attrs = {
            "POSITION": g.add(P, 5126, "VEC3", 34962, True),
            "NORMAL": g.add(N, 5126, "VEC3", 34962),
            "JOINTS_0": g.add(part.joints.astype(np.uint16), 5123, "VEC4", 34962),
            "WEIGHTS_0": g.add(part.weights.astype(np.float32), 5126, "VEC4", 34962),
        }
        if part.uv is not None:
            attrs["TEXCOORD_0"] = g.add(part.uv.astype(np.float32), 5126, "VEC2", 34962)
        if part.color is not None:
            attrs["COLOR_0"] = g.add(part.color.astype(np.float32), 5126, "VEC4", 34962)
        targets = []
        for key in ("kiz", "erkek"):
            d = (part.pos[key] - part.pos["orta"]).astype(np.float32)
            dn = (vertex_normals(part.pos[key], part.tris) - N).astype(np.float32)
            targets.append({"POSITION": g.add(d, 5126, "VEC3", 34962, True), "NORMAL": g.add(dn, 5126, "VEC3", 34962)})
        idx = g.add(part.tris.astype(np.uint32).reshape(-1), 5125, "SCALAR", 34963)
        meshes.append({
            "name": part.name,
            "primitives": [{"attributes": attrs, "indices": idx, "targets": targets}],
            "weights": [0.0, 0.0],
            "extras": {"targetNames": ["kiz", "erkek"]},
        })
        nodes.append({"name": part.name, "mesh": len(meshes) - 1, "skin": 0})
        mesh_nodes.append(len(nodes) - 1)
    nodes.append({"name": "Karakter", "children": [0] + mesh_nodes})
    gltf = {
        "asset": {"version": "2.0", "generator": "berenin-adasi build_character.py",
                  "copyright": "MakeHuman verisi CC0; bu dosya CC0"},
        "scene": 0,
        "scenes": [{"nodes": [len(nodes) - 1]}],
        "nodes": nodes,
        "meshes": meshes,
        "skins": skins,
        "accessors": g.accessors,
        "bufferViews": g.views,
        "buffers": [{"byteLength": len(g.bin)}],
    }
    js = json.dumps(gltf, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    while len(g.bin) % 4:
        g.bin.append(0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(g.bin)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A))
        f.write(js)
        f.write(struct.pack("<II", len(g.bin), 0x004E4942))
        f.write(g.bin)


# ---------------------------------------------------------------- ana akış


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default=os.path.join(ROOT, ".cache", "makehuman"))
    args = ap.parse_args()
    fetch(args.cache)
    os.makedirs(OUT_DIR, exist_ok=True)

    base, uvs, faces = load_obj(os.path.join(args.cache, "3dobjs/base.obj"))
    n = len(base)
    print("temel model:", n, "köşe")
    variants = {"orta": morph(args.cache, base, 0.5), "kiz": morph(args.cache, base, 0.0), "erkek": morph(args.cache, base, 1.0)}

    # Ölçek ve zemin: orta değişkende gövdenin boyu TARGET_HEIGHT olsun, ayak tabanı y=0.
    # Her değişken ayrı ölçeklenir: kız ve erkek aynı boyda olur, böylece iskelet ikisine de oturur.
    body_ids = sorted({v for g, f, _ in faces if g == "body" for v in f})
    for k in ("kiz", "erkek", "orta"):
        Vb = variants[k][body_ids]
        scale = TARGET_HEIGHT / (Vb[:, 1].max() - Vb[:, 1].min())
        floor = Vb[:, 1].min()
        variants[k] = (variants[k] - [0, floor, 0]) * scale
    V = variants["orta"]

    skel = Skeleton(args.cache)
    rest = skel.heads(V)
    W = skel.vertex_weights(n)
    bi = skel.index

    def bone_world(name):
        return skel.head(V, name)

    # Her köşenin baskın kemiği ve uzuv zinciri
    dom = W.argmax(1)
    chain = np.array(["govde"] * len(skel.names), dtype=object)
    for name, i in bi.items():
        base_name = name.split(".")[0]
        if base_name in ("shoulder01", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist") or base_name.startswith(("metacarpal", "finger")):
            chain[i] = "kol" + name[-2:]
        elif base_name in ("upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot"):
            chain[i] = "bacak" + name[-2:]
        elif base_name == "head":
            chain[i] = "bas"
        elif base_name.startswith("neck"):
            chain[i] = "boyun"
    vchain = chain[dom]

    def along(P, a, b):
        d = b - a
        return ((P - a) @ d) / (d @ d)

    def limb_t(P, ch):
        """Kol için omuz->dirsek->bilek, bacak için kalça->diz->bilek boyunca 0..2 değeri."""
        s = ch[-2:]
        if ch.startswith("kol"):
            a, b, c = bone_world("upperarm01" + s), bone_world("lowerarm01" + s), bone_world("wrist" + s)
        else:
            a, b, c = bone_world("upperleg01" + s), bone_world("lowerleg01" + s), bone_world("foot" + s)
        t1 = along(P, a, b)
        t2 = along(P, b, c)
        return np.where(t1 < 1.0, t1, 1.0 + np.clip(t2, 0, 2))

    groups = {}
    for gname, f, t in faces:
        groups.setdefault(gname, []).append((f, t))

    waist_y = bone_world("spine04")[1]
    neck_y = bone_world("neck01")[1]
    parts = []

    # ---------- kıyafet katmanları (tayt yardımcı yüzeyinden)
    # Üstler: tişört (kısa kol), uzun kollu, kolsuz. Altlar: pantolon, şort, etek, elbise eteği.
    # Hepsi aynı iskelete bağlı ayrı mesh'ler; oyunda seçilen görünür olur.
    tights = [f for f, _ in groups["helper-tights"]]
    tv = sorted({v for f in tights for v in f})
    HEM_Y = waist_y - 0.11  # üstlerin etek ucu
    TOP_Y = waist_y + 0.01  # altların bel çizgisi (üstün altında kalır: arada ten görünmez)
    SLEEVE = {"tisort": 0.42, "uzunkol": 1.9, "kolsuz": 0.06}  # kolsuzda omuzda ince bir kenar kalır

    def classify(ids, kind):
        P = V[ids]
        ok = np.zeros(len(ids), dtype=bool)
        for j, v in enumerate(ids):
            ch = vchain[v]
            y = P[j, 1]
            if kind in SLEEVE:
                if ch in ("govde",):
                    ok[j] = HEM_Y < y < neck_y - 0.02 - max(0.0, P[j, 2] - rest[bi["neck01"]][2]) * 0.6
                elif ch.startswith("bacak"):
                    ok[j] = y > HEM_Y  # kalça yanları bacak kemiğine bağlı; üst giysi bunları da örter
                elif ch.startswith("kol"):
                    ok[j] = limb_t(P[j:j + 1], ch)[0] < SLEEVE[kind]
            elif kind in ("pantolon", "sort"):
                if ch == "govde":
                    ok[j] = y < TOP_Y
                elif ch.startswith("bacak"):
                    ok[j] = limb_t(P[j:j + 1], ch)[0] < (1.86 if kind == "pantolon" else 0.42)
        return ok

    tv_arr = np.array(tv)

    def shell(name, faces_sel, offset, smooth=True):
        ids = sorted({v for f in faces_sel for v in f})
        remap = {v: i for i, v in enumerate(ids)}
        tri = quads_to_tris([[remap[v] for v in f] for f in faces_sel])
        part = Part(name)
        for k, Vk in variants.items():
            P = Vk[ids]
            Nn = vertex_normals(P, tri)
            part.pos[k] = P + Nn * offset
        part.tris = tri
        part.joints, part.weights = top4(W[ids])
        part.src_ids = ids
        P0 = V[ids]
        part.uv = np.stack([np.arctan2(P0[:, 0], P0[:, 2]) * 2.0, P0[:, 1] * 4.0], 1)
        if smooth:
            flatten_borders(part)
            smooth_border(part, 10)
        return part

    def garment(name, offset, lift):
        okd = dict(zip(tv, classify(tv_arr, name)))
        top = name in SLEEVE
        # Gövdedeki kesik (üstün etek ucu, altın beli) yüz yüz seçilince tırtıklı olur. Bunun yerine
        # kesiğe değen yüzler de alınır ve köşeleri tam kesik yüksekliğine çekilir: dümdüz bir çizgi.
        cut = HEM_Y if top else TOP_Y

        def near_cut(f):
            if any(str(vchain[v]).startswith("kol") for v in f):
                return False
            ys = V[f, 1]
            return ys.min() < cut < ys.max() or (top and abs(ys.max() - cut) < 0.03) or (not top and abs(ys.min() - cut) < 0.03)

        sel = [f for f in tights if all(okd[v] for v in f) or (any(okd[v] for v in f) and near_cut(f))]
        part = shell(name, sel, offset, smooth=False)
        govde = np.array([not str(vchain[v]).startswith("kol") for v in part.src_ids])
        for k in part.pos:
            P = part.pos[k]
            if top:
                P[govde, 1] = np.maximum(P[govde, 1], cut)
            else:
                P[govde, 1] = np.minimum(P[govde, 1], cut)
        # etek ucu, kol ağzı ve paça biraz dışa açılsın (kumaş kalınlığı hissi); sonra kenarlar
        # düz bir kesik olsun diye düzlemine yatırılıp tırtıkları iyice yumuşatılır
        border = boundary_verts(part.tris.tolist())
        for k in part.pos:
            Nn = vertex_normals(part.pos[k], part.tris)
            for v in border:
                part.pos[k][v] += Nn[v] * lift
        flatten_borders(part)
        smooth_border(part, 40)
        if top:
            # Etek ucu kalçaya iner; kalça yanları bacak kemiklerine bağlı olduğu için yürürken
            # uç tırtıklanıyordu. Belden aşağısının ağırlıkları komşularıyla yumuşatılır: uç
            # bütün olarak gövdeyle hareket eder.
            Wp = W[part.src_ids].copy()
            low = V[part.src_ids, 1] < waist_y + 0.04
            nbr = [[] for _ in range(len(Wp))]
            for t in part.tris.tolist():
                for i in range(3):
                    nbr[t[i]].append(t[(i + 1) % 3])
                    nbr[t[i]].append(t[(i + 2) % 3])
            for _ in range(25):
                avg = np.array([Wp[l].mean(0) if l else Wp[i] for i, l in enumerate(nbr)])
                Wp[low] = avg[low]
            part.joints, part.weights = top4(Wp)
        return part

    shirt = garment("tisort", 0.011, 0.004)
    longsleeve = garment("uzunkol", 0.012, 0.004)
    tank = garment("kolsuz", 0.011, 0.004)
    pants = garment("pantolon", 0.006, 0.003)
    shorts = garment("sort", 0.007, 0.004)
    parts += [shirt, longsleeve, tank, pants, shorts]

    # ---------- etekler: belden aşağı açılan, bacakları saran döner yüzey
    lower_ids = np.array([v for v in body_ids if not vchain[v].startswith("kol")])

    def skirt(name, y_bot, flare):
        rings, seg = 14, 48
        y_top = HEM_Y + 0.015  # üst giysinin ucunun hemen altında başlar, içinde kalır
        ys = np.linspace(y_top, y_bot, rings)
        ang = np.linspace(0, 2 * np.pi, seg, endpoint=False)
        part = Part(name)
        for k, Vk in variants.items():
            P = Vk[lower_ids]
            cz = P[np.abs(P[:, 1] - y_top) < 0.03, 2].mean()
            R = np.zeros((rings, seg))
            for i, y in enumerate(ys):
                band = P[np.abs(P[:, 1] - y) < 0.025]
                d = band[:, [0, 2]] - [0.0, cz]
                r = np.hypot(d[:, 0], d[:, 1])
                a = np.arctan2(d[:, 0], d[:, 1])
                for j, t in enumerate(ang):
                    diff = np.abs((a - t + np.pi) % (2 * np.pi) - np.pi)
                    m = r[diff < 0.25]
                    R[i, j] = m.max() if len(m) else 0.0
            # açılı kenarları yumuşat, aşağı doğru hiç daralmasın, biraz da dışa açılsın
            for _ in range(6):
                R = (R + np.roll(R, 1, 1) + np.roll(R, -1, 1)) / 3.0
            R = np.maximum.accumulate(R, axis=0)
            t = (y_top - ys) / (y_top - y_bot)
            R = R + 0.006 + 0.012 * t[:, None] + flare * t[:, None] ** 1.3
            X = np.sin(ang)[None, :] * R
            Z = cz + np.cos(ang)[None, :] * R
            Y = np.repeat(ys[:, None], seg, 1)
            part.pos[k] = np.stack([X, Y, Z], -1).reshape(-1, 3)
        tris = []
        for i in range(rings - 1):
            for j in range(seg):
                a, b = i * seg + j, i * seg + (j + 1) % seg
                c, d = a + seg, b + seg
                tris += [[a, c, b], [b, c, d]]
        part.tris = np.array(tris, dtype=np.int64)
        part.uv = np.stack([np.tile(ang / (2 * np.pi), rings) * 4.0, np.repeat(ys, seg) * 4.0], 1)
        # ağırlık: üst halka bedenin en yakın köşesinin ağırlığı; aşağı indikçe uyluk kemiklerine geçer
        # (sağdaki köşe sağ bacağı, soldaki sol bacağı izler; ortadakiler ikisinin ortası).
        Pm = part.pos["orta"]
        near, _ = nearest(Pm, V[lower_ids])
        Wt = W[lower_ids[near]].copy()
        legL, legR = bi["upperleg01.L"], bi["upperleg01.R"]
        t = np.repeat((y_top - ys) / (y_top - y_bot), seg)
        follow = 0.85 * smoothstep(0.0, 0.7, t)
        side = smoothstep(-0.09, 0.09, Pm[:, 0])
        top_w = W[lower_ids[nearest(np.stack([Pm[:, 0], np.full(len(Pm), y_top), Pm[:, 2]], 1), V[lower_ids])[0]]]
        Wn = top_w * (1 - follow)[:, None]
        Wn[:, legL] += follow * side
        Wn[:, legR] += follow * (1 - side)
        part.joints, part.weights = top4(Wn)
        part.src_ids = []
        return part

    knee_y = bone_world("lowerleg01.L")[1]
    skirt_short = skirt("etek", knee_y + 0.13, 0.07)
    skirt_long = skirt("elbise_etek", knee_y - 0.07, 0.11)
    parts += [skirt_short, skirt_long]

    # ---------- ayakkabı: ayak bileğinin altındaki deri, dışa şişirilmiş ve tabanı düz
    body_faces = [f for f, _ in groups["body"]]
    foot_ok = {}
    for v in body_ids:
        ch = vchain[v]
        foot_ok[v] = ch.startswith("bacak") and limb_t(V[v:v + 1], ch)[0] > 1.8
    shoe_faces = [f for f in body_faces if all(foot_ok[v] for v in f)]
    shoe = shell("ayakkabi", shoe_faces, 0.026)
    sole_h = 0.05
    for k in shoe.pos:
        P = shoe.pos[k]
        P[:, 1] = np.maximum(P[:, 1], -0.004)
    Ps = shoe.pos["orta"]
    col = np.ones((len(Ps), 4))
    col[Ps[:, 1] < sole_h, :3] = 0.35  # koyu taban
    lace = (Ps[:, 1] > 0.09) & (Ps[:, 2] > bone_world("foot.L")[2] + 0.06)
    col[lace & (Ps[:, 1] >= sole_h), :3] = 0.92
    shoe.color = col
    parts.append(shoe)

    # ---------- ten: kıyafetin altında kalan yüzler
    # Her ten köşesi bir sınıfa girer: 0 hep görünür, 1 tişört kolunun altı (kolsuzda görünür),
    # 2 pantolonun altı ama şortun altı değil (şort/etekte görünür), 3 hep örtülü (silinir).
    def covered_by(part, margin):
        out = np.zeros(n, dtype=bool)
        src = np.array(part.src_ids)
        faces_src = [[part.src_ids[i] for i in t] for t in part.tris.tolist()]
        border = boundary_verts(faces_src)
        hd = hop_distance(faces_src, border, n, margin + 1)
        inner = src[hd[src] > margin]
        if part is shoe:
            out[inner] = True
            return out
        idx, dist = nearest(V[body_ids], V[inner])
        out[np.array(body_ids)[dist < 0.035]] = True
        return out

    cov_shirt = covered_by(shirt, 3)
    cov_pants = covered_by(pants, 3)
    cov_shorts = covered_by(shorts, 1)
    cov_shoe = covered_by(shoe, 2)
    is_kol = np.array([str(c).startswith("kol") for c in vchain])
    Vy = V[:, 1]
    torso = (vchain == "govde")
    cls = np.zeros(n, dtype=np.int8)
    cls[cov_shirt & is_kol] = 1
    cls[cov_pants & ~cov_shorts] = 2
    cls[(cov_shirt & ~is_kol) | cov_shorts | cov_shoe] = 3
    # bel: üstün ucu ile altın beli arasındaki şerit her kıyafette örtülü; burada ten hiç kalmasın
    cls[(torso | np.array([str(c).startswith("bacak") for c in vchain])) & (Vy > HEM_Y - 0.03) & (Vy < TOP_Y + 0.02)] = 3
    skin_groups = {"ten": [], "ten_kol": [], "ten_bacak": []}
    for f, t in groups["body"]:
        c = [cls[v] for v in f]
        if min(c) == 0:
            skin_groups["ten"].append((f, t))
        elif 1 in c:
            skin_groups["ten_kol"].append((f, t))
        elif 2 in c:
            skin_groups["ten_bacak"].append((f, t))

    def skin_part(name, face_list):
        # Ten mesh'i: köşe+UV çiftleri ayrı köşe olur (UV dikişleri için)
        key_index = {}
        pos_src, uv_list, tri_faces = [], [], []
        for f, t in face_list:
            loop = []
            for v, ti in zip(f, t):
                key = (v, ti)
                if key not in key_index:
                    key_index[key] = len(pos_src)
                    pos_src.append(v)
                    uv_list.append(uvs[ti])
                loop.append(key_index[key])
            tri_faces.append(loop)
        sp = Part(name)
        pos_src = np.array(pos_src)
        sp.tris = quads_to_tris(tri_faces)
        for k, Vk in variants.items():
            sp.pos[k] = Vk[pos_src].copy()
        sp.src_ids = pos_src
        uv_arr = np.array(uv_list)
        uv_arr[:, 1] = 1.0 - uv_arr[:, 1]
        sp.uv = uv_arr
        sp.joints, sp.weights = top4(W[pos_src])
        return sp

    skin = skin_part("ten", skin_groups["ten"])
    parts.insert(0, skin)
    parts.insert(1, skin_part("ten_kol", skin_groups["ten_kol"]))
    parts.insert(2, skin_part("ten_bacak", skin_groups["ten_bacak"]))
    print("ten üçgen:", len(skin.tris), "/ tişört:", len(shirt.tris), "/ pantolon:", len(pants.tris), "/ etek:", len(skirt_long.tris), "/ ayakkabı:", len(shoe.tris))

    # ---------- kirpikler
    lash_faces = [f for g, f, _ in faces if g and "eyelashes-2" in g]  # yalnız üst kirpikler
    lashes = shell("kirpik", lash_faces, 0.0, smooth=False)
    parts.append(lashes)

    # ---------- gözler (MakeHuman göz modeli, yardımcı göz yüzeyine oturtulur)
    eyes = fit_proxy(args.cache, variants, W)
    parts.append(eyes)

    # ---------- saçlar
    head_ids = np.array([v for v in body_ids if vchain[v] == "bas"])
    for part in build_hair(variants, V, W, skel, body_faces, vchain, bone_world):
        parts.append(part)

    write_glb(os.path.join(OUT_DIR, "cocuk.glb"), skel, rest, parts, )
    print("yazıldı:", os.path.join(OUT_DIR, "cocuk.glb"), os.path.getsize(os.path.join(OUT_DIR, "cocuk.glb")) // 1024, "KB")

    face_mask(V, faces, uvs, skel, bone_world)
    eye_texture(args.cache)
    hair_texture()
    hb = rest[bi["head"]]
    head_pts = V[[v for v in body_ids if vchain[v] == "bas"]]
    eyes_mid = (bone_world("eye.L") + bone_world("eye.R")) / 2
    info = {
        "olcek": scale,
        "kemikler": skel.names,
        # Baş kemiğine göre noktalar (aksesuarlar için), metre
        "goz_orta": (eyes_mid - hb).tolist(),
        "goz_arasi": float(bone_world("eye.L")[0] - bone_world("eye.R")[0]),
        "kafa_tepe": [0.0, float(head_pts[:, 1].max() - hb[1]), float(eyes_mid[2] - hb[2] - 0.09)],
        "kafa_genislik": float(head_pts[:, 0].max() - head_pts[:, 0].min()),
        "kafa_on": float(head_pts[:, 2].max() - hb[2]),
        "kafa_arka": float(head_pts[:, 2].min() - hb[2]),
    }
    json.dump(info, open(os.path.join(OUT_DIR, "bilgi.json"), "w"), indent=1)


def fit_proxy(cache, variants, W):
    lines = open(os.path.join(cache, "eyes/high-poly/high-poly.mhclo")).read().splitlines()
    scales = {}
    refs = []
    in_verts = False
    for ln in lines:
        p = ln.split()
        if not p or p[0].startswith("#"):
            continue
        if p[0] in ("x_scale", "y_scale", "z_scale"):
            scales[p[0][0]] = (int(p[1]), int(p[2]), float(p[3]))
        elif p[0] == "verts":
            in_verts = True
        elif in_verts:
            if len(p) == 9:
                refs.append(([int(x) for x in p[:3]], [float(x) for x in p[3:6]], [float(x) for x in p[6:9]]))
            elif len(p) == 1 and p[0].isdigit():
                refs.append(([int(p[0])] * 3, [1.0, 0.0, 0.0], [0.0, 0.0, 0.0]))
            else:
                in_verts = False
    obj_v, obj_uv, obj_f = load_obj(os.path.join(cache, "eyes/high-poly/high-poly.obj"))
    assert len(refs) == len(obj_v), (len(refs), len(obj_v))
    part = Part("gozler")
    ref_idx = np.array([r[0] for r in refs])
    ref_w = np.array([r[1] for r in refs])
    ref_o = np.array([r[2] for r in refs])
    for k, Vk in variants.items():
        # Not: Vk burada metre cinsinden (ölçeklenmiş); ölçek oranları da aynı ölçekten hesaplanır.
        sc = []
        for ax, i in (("x", 0), ("y", 1), ("z", 2)):
            a, b, ref = scales[ax]
            sc.append(abs(Vk[a, i] - Vk[b, i]) / ref)
        part.pos[k] = (Vk[ref_idx] * ref_w[:, :, None]).sum(1) + ref_o * np.array(sc)
    # Yüzleri UV ile birlikte aç
    key_index, pos_src, uv_list, loops = {}, [], [], []
    for _, f, t in obj_f:
        # Saydam kornea kabuğu (dokunun sağ alt köşesine eşlenir) atlanır.
        if all(obj_uv[ti][0] > 0.85 and obj_uv[ti][1] < 0.16 for ti in t):
            continue
        loop = []
        for v, ti in zip(f, t):
            key = (v, ti)
            if key not in key_index:
                key_index[key] = len(pos_src)
                pos_src.append(v)
                uv_list.append(obj_uv[ti])
            loop.append(key_index[key])
        loops.append(loop)
    pos_src = np.array(pos_src)
    for k in part.pos:
        part.pos[k] = part.pos[k][pos_src]
    part.tris = quads_to_tris(loops)
    uv = np.array(uv_list)
    uv[:, 1] = 1.0 - uv[:, 1]
    part.uv = uv
    wv = (W[ref_idx] * ref_w[:, :, None]).sum(1)[pos_src]
    part.joints, part.weights = top4(wv)
    return part


# ---------------------------------------------------------------- saç


def build_hair(variants, V, W, skel, body_faces, vchain, bone_world):
    """Kafa derisinin üstüne kalınlığı olan bir kabuk + stile göre ek parçalar."""
    head_c = bone_world("head")
    eyeL = bone_world("eye.L") if "eye.L" in skel.index else skel.head(V, "eye.L")
    eye_y = eyeL[1]
    eye_z = eyeL[2]
    head_idx = skel.index["head"]
    neck_idx = skel.index["neck01"]
    spine_idx = skel.index["spine01"]
    out = []

    # Kafa merkezi ve yarıçapı (kafatası)
    head_verts = np.array([i for i in range(len(V)) if vchain[i] == "bas"])

    hp0 = V[head_verts]
    H = hp0[:, 1].max() - eye_y  # göz hizasından kafa tepesine
    F = eye_z - head_c[2]  # baş kemiğinden göze (öne doğru)
    xmax = np.abs(hp0[:, 0] - head_c[0]).max()

    def hairline(P, style):
        """Saç bölgesi: alın çizgisinin üstü, şakaklar, ense. Ölçüler kafa boyuna oranlı."""
        rel = P - head_c
        front = P[:, 2] - head_c[2]  # + öne
        forehead = eye_y + (0.52 if style in ("kisa", "uzun") else 0.56) * H
        # öne doğru 0, arkaya doğru 1
        back = np.clip((F * 0.55 - front) / (F * 1.1), 0, 1)
        lim = forehead - back ** 0.8 * (0.95 if style == "kisa" else 1.05) * H
        # alnın kenarları (şakaklar) biraz daha aşağı
        lim -= 0.12 * H * smoothstep(0.35, 0.75, np.abs(rel[:, 0]) / xmax) * (1 - back)
        # Kulak: kulak hizasında yanlarda saç kulağın üstünde biter.
        ear = (np.abs(rel[:, 0]) > 0.72 * xmax) & (front > -0.1 * F) & (front < 0.75 * F)
        lim = np.where(ear, np.maximum(lim, eye_y + 0.2 * H), lim)
        return P[:, 1] > lim

    def scalp_shell(style, thick_top, thick_side):
        sel = hairline(V, style)
        okv = np.zeros(len(V), dtype=bool)
        okv[head_verts] = True
        okv &= sel
        fsel = [f for f in body_faces if all(okv[v] for v in f)]
        ids = sorted({v for f in fsel for v in f})
        remap = {v: i for i, v in enumerate(ids)}
        loops = [[remap[v] for v in f] for f in fsel]
        tris = quads_to_tris(loops)
        border = sorted(boundary_verts(loops))
        part = Part("sac_" + style)
        # Kabuk: dış yüz + saç çizgisinde içe dönen kenar (aradaki boşluk görünmesin)
        nb = len(ids)
        border_map = {v: i for i, v in enumerate(border)}
        # Saç çizgisinin tırtıklarını düzelt: kenar köşeleri kenar komşularına doğru kaydırılır,
        # sonra kafa merkezine olan uzaklıkları korunur (deri yüzeyinde kalsınlar).
        bn = {}
        for key_e, cnt in _edge_count(loops).items():
            if cnt == 1:
                bn.setdefault(key_e[0], []).append(key_e[1])
                bn.setdefault(key_e[1], []).append(key_e[0])
        bl = np.array([v for v in border if len(bn.get(v, [])) == 2])
        ba = np.array([bn[v][0] for v in bl]) if len(bl) else bl
        bb = np.array([bn[v][1] for v in bl]) if len(bl) else bl
        for k, Vk in variants.items():
            P = Vk[ids].copy()
            Nn = vertex_normals(P, tris)
            if len(bl):
                C = Vk[head_verts].mean(0)
                r0 = np.linalg.norm(P[bl] - C, axis=1, keepdims=True)
                for _ in range(16):
                    P[bl] = P[bl] * 0.4 + (P[ba] + P[bb]) * 0.3
                d = P[bl] - C
                P[bl] = C + d / np.linalg.norm(d, axis=1, keepdims=True) * r0
            up = np.clip((P[:, 1] - eye_y) / H, 0, 1)
            th = thick_side + (thick_top - thick_side) * up
            outer = P + Nn * th[:, None]
            inner = P[border] + Nn[border] * 0.002
            part.pos[k] = np.vstack([outer, inner])
        # kenar şeridi
        edge_loops = []
        edges = {}
        for loop in loops:
            for i in range(len(loop)):
                e = (loop[i], loop[(i + 1) % len(loop)])
                key = tuple(sorted(e))
                edges.setdefault(key, []).append(e)
        for key, lst in edges.items():
            if len(lst) == 1:
                a, b = lst[0]
                ia, ib = nb + border_map[a], nb + border_map[b]
                edge_loops.append([b, a, ia, ib])
        part.tris = np.vstack([tris, quads_to_tris(edge_loops)]) if edge_loops else tris
        # UV: tepe merkezli kutupsal; v saç telinin yönünde (tepeden aşağı)
        Pm = part.pos["orta"] - head_c
        ang = np.arctan2(Pm[:, 0], Pm[:, 2])
        pol = np.arccos(np.clip(Pm[:, 1] / np.linalg.norm(Pm, axis=1), -1, 1))
        part.uv = np.stack([(ang / (2 * np.pi) + 0.5) * 6.0, pol * 1.2], 1)
        wv = np.vstack([W[ids], W[ids][border]])
        wv = np.zeros_like(wv)
        wv[:, head_idx] = 1.0
        part.joints, part.weights = top4(wv)
        return part

    def merge(a, b):
        out = Part(a.name)
        off = len(a.pos["orta"])
        for k in a.pos:
            out.pos[k] = np.vstack([a.pos[k], b.pos[k]])
        out.tris = np.vstack([a.tris, b.tris + off])
        out.uv = np.vstack([a.uv, b.uv])
        out.joints = np.vstack([a.joints, b.joints])
        out.weights = np.vstack([a.weights, b.weights])
        return out

    def lathe_part(name, centers, radii_fn, ring, weights_fn, uv_scale=(4.0, 1.0)):
        """Bir eğri boyunca halkalar: tüp (at kuyruğu, topuz)."""
        rings = len(centers)
        Pl = []
        for i, c in enumerate(centers):
            if i < rings - 1:
                t = centers[i + 1] - c
            else:
                t = c - centers[i - 1]
            t = t / np.linalg.norm(t)
            a = np.cross(t, [1, 0, 0])
            if np.linalg.norm(a) < 1e-3:
                a = np.cross(t, [0, 0, 1])
            a /= np.linalg.norm(a)
            b = np.cross(t, a)
            r = radii_fn(i / (rings - 1))
            for j in range(ring):
                th = 2 * np.pi * j / ring
                Pl.append(c + r[0] * np.cos(th) * a + r[1] * np.sin(th) * b)
        Pl = np.array(Pl)
        loops = []
        for i in range(rings - 1):
            for j in range(ring):
                j2 = (j + 1) % ring
                loops.append([i * ring + j, i * ring + j2, (i + 1) * ring + j2, (i + 1) * ring + j])
        # uçları kapat
        Pl = np.vstack([Pl, centers[0], centers[-1]])
        c0, c1 = len(Pl) - 2, len(Pl) - 1
        tris = quads_to_tris(loops).tolist()
        for j in range(ring):
            j2 = (j + 1) % ring
            tris.append([c0, j2, j])
            tris.append([c1, (rings - 1) * ring + j, (rings - 1) * ring + j2])
        part = Part(name)
        part.tris = np.array(tris)
        # Dışa bakan yön kontrolü
        Nn = vertex_normals(Pl, part.tris)
        cen = np.repeat(np.array(centers), ring, axis=0)
        cen = np.vstack([cen, centers[0], centers[-1]])
        if (((Pl - cen) * Nn).sum(1)[:-2] < 0).mean() > 0.5:
            part.tris = part.tris[:, [0, 2, 1]]
        for k in variants:
            part.pos[k] = Pl.copy()
        u = np.tile(np.arange(ring) / ring, rings) * uv_scale[0]
        v = np.repeat(np.arange(rings) / (rings - 1), ring) * uv_scale[1]
        part.uv = np.vstack([np.stack([u, v], 1), [[0, 0], [0, 1]]])
        wv = np.array([weights_fn(i // ring / (rings - 1)) for i in range(rings * ring)] + [weights_fn(0), weights_fn(1)])
        part.joints, part.weights = top4(wv)
        return part

    nb = len(skel.names)

    def w_head(_t):
        w = np.zeros(nb)
        w[head_idx] = 1
        return w

    # kafatası ölçüleri
    hp = V[head_verts]
    top_y = hp[:, 1].max()
    back_z = hp[:, 2].min()

    # --- kısa
    out.append(scalp_shell("kisa", 0.016, 0.006))

    # --- uzun: kabuk + omuzlara inen perde
    cap = scalp_shell("uzun", 0.016, 0.008)
    curtain = hair_curtain(variants, V, W, skel, head_c, eye_y, eye_z, top_y, nb, vchain, H)
    out.append(merge(cap, curtain))

    # --- at kuyruğu: sıkı kabuk + toka + kuyruk
    cap = scalp_shell("atkuyrugu", 0.009, 0.004)
    anchor = np.array([0.0, top_y - 0.1, back_z - 0.005])
    pts = []
    for i in range(9):
        t = i / 8
        pts.append(anchor + np.array([0, -0.36 * t ** 1.3 + 0.03 * math.sin(t * 3), -0.05 - 0.07 * math.sin(t * 2.2)]))
    tail = lathe_part("kuyruk", np.array(pts), lambda t: (0.035 + 0.035 * math.sin(min(1, t * 1.6) * math.pi * 0.9) * (1 - 0.6 * t), 0.03 + 0.03 * math.sin(min(1, t * 1.6) * math.pi * 0.9) * (1 - 0.6 * t)), 12, w_head)
    out.append(merge(cap, tail))

    # --- topuz
    cap = scalp_shell("topuz", 0.009, 0.004)
    bc = np.array([0.0, top_y - 0.015, head_c[2] - 0.11])
    pts = [bc + np.array([0, 0.06 * (t - 0.5), -0.03 * (t - 0.5)]) for t in np.linspace(0, 1, 9)]
    bun = lathe_part("topuz_top", np.array(pts), lambda t: (0.055 * math.sin(math.pi * (0.06 + 0.88 * t)) ** 0.7, 0.055 * math.sin(math.pi * (0.06 + 0.88 * t)) ** 0.7), 16, w_head, (6.0, 1.0))
    out.append(merge(cap, bun))
    return out


def hair_curtain(variants, V, W, skel, head_c, eye_y, eye_z, top_y, nb, vchain, H):
    """Başın arkasından omuz altına inen saç perdesi. Her yükseklikte gövdenin dışında kalır."""
    head_idx = skel.index["head"]
    neck_idx = skel.index["neck02"]
    sp_idx = skel.index["spine02"]
    y0 = eye_y + 0.25 * H
    no_arm = np.array([not str(c).startswith("kol") for c in vchain])
    y1 = skel.head(V, "spine02")[1] - 0.02
    rows = 14
    cols = 25
    angs01 = np.linspace(-1, 1, cols)  # 0 = tam arka
    part = Part("perde")
    allP = {}
    for k, Vk in variants.items():
        P = np.zeros((rows, cols, 3))
        hc = head_c.copy()
        for i in range(rows):
            t = i / (rows - 1)
            y = y0 + (y1 - y0) * t
            for j, a01 in enumerate(angs01):
                a = a01 * (0.5 - 0.22 * t) * np.pi
                d = np.array([math.sin(a), 0, -math.cos(a)])  # yatay yön (arka = -z)
                # Bu yükseklikteki gövde/kafa noktalarının bu yöndeki en uzak mesafesi
                band = (np.abs(Vk[:, 1] - y) < 0.04) & no_arm
                rel = Vk[band] - [hc[0], 0, hc[2]]
                rel[:, 1] = 0
                ln = np.linalg.norm(rel, axis=1) + 1e-9
                cosang = (rel @ d) / ln
                cone = cosang > math.cos(0.3)
                r = (ln[cone]).max() if cone.any() else 0.15
                r = r + 0.012 + 0.025 * t
                # yanlarda (öne doğru) saç omuzun üstünde biraz daha dışarıda
                # alt uçta perçemler farklı boyda olsun (düz kesik görünmesin)
                yy = y - t ** 3 * (0.05 + 0.04 * math.sin(j * 2.3) ** 2) * (1 - 0.5 * abs(a01))
                P[i, j] = [hc[0] + d[0] * r, yy, hc[2] + d[2] * r]
        allP[k] = P.reshape(-1, 3)
    # Komşu satırlarda sertlik olmasın: yumuşat
    for k in allP:
        P = allP[k].reshape(rows, cols, 3)
        for _ in range(3):
            Q = P.copy()
            Q[1:-1, 1:-1] = (P[1:-1, 1:-1] * 2 + P[:-2, 1:-1] + P[2:, 1:-1] + P[1:-1, :-2] + P[1:-1, 2:]) / 6
            P = Q
        allP[k] = P.reshape(-1, 3)
    # İki yüzlü: dış ve iç (kalınlık)
    thick = 0.012
    loops_out = []
    for i in range(rows - 1):
        for j in range(cols - 1):
            a, b, c, d = i * cols + j, i * cols + j + 1, (i + 1) * cols + j + 1, (i + 1) * cols + j
            loops_out.append([a, d, c, b])
    tris = quads_to_tris(loops_out)
    n = rows * cols
    for k, P in allP.items():
        Nn = vertex_normals(P, tris)
        # Normaller dışa bakmalı
        out_dir = P - np.array([head_c[0], 0, head_c[2]])
        out_dir[:, 1] = 0
        if ((Nn * out_dir).sum(1) < 0).mean() > 0.5:
            Nn = -Nn
        tt = np.repeat(np.linspace(0, 1, rows), cols)[:, None]
        inner = P - Nn * thick * (1 - 0.7 * tt)
        part.pos[k] = np.vstack([P, inner])
    t_out = tris
    if ((vertex_normals(allP["orta"], tris) * (allP["orta"] - [head_c[0], 0, head_c[2]])).sum(1) < 0).mean() > 0.5:
        t_out = tris[:, [0, 2, 1]]
    t_in = t_out[:, [0, 2, 1]] + n
    # kenarları kapat (alt uç ve yan kenarlar)
    side = []
    for i in range(rows - 1):
        for j in (0, cols - 1):
            a, b = i * cols + j, (i + 1) * cols + j
            side.append([a, b, b + n, a + n] if j == 0 else [b, a, a + n, b + n])
    for j in range(cols - 1):
        a, b = (rows - 1) * cols + j, (rows - 1) * cols + j + 1
        side.append([a, b, b + n, a + n])
    part.tris = np.vstack([t_out, t_in, quads_to_tris(side)])
    u = np.tile(np.linspace(0, 1, cols), rows) * 6.0
    v = np.repeat(np.linspace(0, 1, rows), cols) * 2.0 + 0.9
    uv = np.stack([u, v], 1)
    part.uv = np.vstack([uv, uv])
    wv = np.zeros((2 * n, nb))
    tt = np.tile(np.repeat(np.linspace(0, 1, rows), cols), 2)
    wv[:, head_idx] = np.clip(1 - tt * 1.6, 0, 1)
    wv[:, neck_idx] = np.clip(1 - np.abs(tt * 1.6 - 1), 0, 1) * (tt < 0.9)
    wv[:, sp_idx] = np.clip(tt * 1.6 - 1, 0, 1)
    part.joints, part.weights = top4(wv)
    part.name = "perde"
    return part


# ---------------------------------------------------------------- dokular


def face_mask(V, faces, uvs, skel, bone_world, size=2048):
    """UV uzayında her pikselin 3B konumunu bulup kaş, dudak ve yanak maskesini çizer.
    R = kaş, G = dudak, B = yanak pembeliği, A = 1."""
    eL, eR = skel.head(V, "eye.L"), skel.head(V, "eye.R")
    d = (eL[0] - eR[0]) / 2  # göz merkezinin orta çizgiye uzaklığı
    mouth_top = skel.head(V, "oris05")
    mouth_bot = skel.head(V, "oris01")
    head_front = max(eL[2], eR[2])
    img = np.zeros((size, size, 3), dtype=np.float32)
    head_bone = skel.index["head"]
    for g, f, t in faces:
        if g != "body":
            continue
        P = V[f]
        if P[:, 1].min() < eL[1] - 3.2 * d or P[:, 2].max() < head_front - 2.2 * d:
            continue
        T = uvs[t]
        for k in range(1, len(f) - 1):
            tri = [0, k, k + 1]
            raster_tri(img, T[tri], P[tri], size, eL, eR, d, mouth_top, mouth_bot)
    # Dikişlerde boşluk kalmasın: maskeyi biraz genişlet
    out = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB")
    out = out.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
    out = out.transpose(Image.FLIP_TOP_BOTTOM)
    out.save(os.path.join(OUT_DIR, "yuz_maske.png"), optimize=True)


def mask_at(p, eL, eR, d, mt, mb):
    """3B noktalarda maske değerleri (p: (n,3)) -> (n,3)."""
    out = np.zeros((len(p), 3))
    # Kaşlar
    for e, s in ((eL, 1.0), (eR, -1.0)):
        u = (p[:, 0] - e[0]) * s / d  # dışa doğru +
        v = (p[:, 1] - e[1]) / d
        center = 0.5 + 0.09 * (1 - ((u - 0.15) / 0.75) ** 2) - 0.06 * np.clip(u - 0.6, 0, 1)
        half = 0.085 * (1 - 0.55 * smoothstep(-0.5, 0.8, u))
        inside = 1 - smoothstep(half * 0.55, half, np.abs(v - center))
        along = smoothstep(-0.62, -0.42, u) * (1 - smoothstep(0.72, 0.9, u))
        # tel dokusu: eğik ince çizgiler
        hair = 0.86 + 0.14 * np.sin((u * 1.0 + v * 0.6 * s) * 70.0)
        front = p[:, 2] > e[2] - 0.7 * d
        out[:, 0] = np.maximum(out[:, 0], inside * along * hair * front)
    # Dudaklar: ağız merkezinin çevresinde elips
    mc = (mt + mb) / 2
    mw = 0.62 * d
    mh = (mt[1] - mb[1]) * 0.4
    x = (p[:, 0] - mc[0]) / mw
    y = (p[:, 1] - (mc[1] + (mt[1] - mb[1]) * 0.14)) / mh
    shape = np.abs(x) ** 2.2 + (np.abs(y) * (1 + 0.35 * np.abs(x))) ** 2
    lips = 1 - smoothstep(0.75, 1.05, shape)
    front = p[:, 2] > mt[2] - 0.6 * d
    out[:, 1] = lips * front
    # Yanaklar
    for e in (eL, eR):
        c = e + np.array([0.15 * d * np.sign(e[0]), -0.85 * d, 0])
        r = np.sqrt(((p[:, 0] - c[0]) / (0.6 * d)) ** 2 + ((p[:, 1] - c[1]) / (0.42 * d)) ** 2)
        out[:, 2] = np.maximum(out[:, 2], (1 - smoothstep(0.2, 1.0, r)) * (p[:, 2] > e[2] - 0.9 * d))
    return out


def raster_tri(img, T, P, size, eL, eR, d, mt, mb):
    px = T * (size - 1)
    xmin, ymin = np.floor(px.min(0)).astype(int)
    xmax, ymax = np.ceil(px.max(0)).astype(int)
    xs, ys = np.meshgrid(np.arange(xmin, xmax + 1), np.arange(ymin, ymax + 1))
    pts = np.stack([xs.ravel(), ys.ravel()], 1).astype(np.float64)
    a, b, c = px
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(den) < 1e-12:
        return
    l1 = ((b[1] - c[1]) * (pts[:, 0] - c[0]) + (c[0] - b[0]) * (pts[:, 1] - c[1])) / den
    l2 = ((c[1] - a[1]) * (pts[:, 0] - c[0]) + (a[0] - c[0]) * (pts[:, 1] - c[1])) / den
    l3 = 1 - l1 - l2
    ok = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
    if not ok.any():
        return
    p3 = l1[ok, None] * P[0] + l2[ok, None] * P[1] + l3[ok, None] * P[2]
    m = mask_at(p3, eL, eR, d, mt, mb)
    ix = pts[ok].astype(int)
    ix[:, 0] = np.clip(ix[:, 0], 0, size - 1)
    ix[:, 1] = np.clip(ix[:, 1], 0, size - 1)
    img[ix[:, 1], ix[:, 0]] = np.maximum(img[ix[:, 1], ix[:, 0]], m)


def hair_texture(size=256):
    """Saç teli dokusu: v yönünde uzanan ince açık/koyu çizgiler (gri, oyunda renklendirilir)."""
    rng = np.random.default_rng(7)
    cols = rng.random(size)
    for _ in range(2):
        cols = (cols + np.roll(cols, 1) + np.roll(cols, -1)) / 3 * 0.5 + cols * 0.5
    fine = rng.random(size)
    base = 0.62 + 0.3 * cols + 0.12 * (fine - 0.5)
    y = np.arange(size)[:, None] / size
    wave = 0.04 * np.sin(2 * np.pi * (y * 2 + cols[None, :] * 3))
    img = np.clip(base[None, :] + wave, 0, 1)
    Image.fromarray((img * 255).astype(np.uint8), "L").save(os.path.join(OUT_DIR, "sac.png"), optimize=True)


def eye_texture(cache):
    """Göz dokusu: beyaz ve göz bebeği korunur, iris gri tonlu olur (oyunda renklendirilir).
    Alfa kanalı iris maskesi."""
    im = Image.open(os.path.join(cache, "eyes/materials/brown_eye.png")).convert("RGB")
    a = np.asarray(im).astype(np.float32) / 255
    h, w, _ = a.shape
    lum = a @ [0.3, 0.59, 0.11]
    sat = a.max(2) - a.min(2)
    iris = smoothstep(0.06, 0.14, sat)
    iris = np.asarray(Image.fromarray((iris * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2))).astype(np.float32) / 255
    gray = np.clip(lum * 1.6, 0, 1)
    rgb = a * (1 - iris[..., None]) + gray[..., None] * iris[..., None]
    # Maske ayrı dosyada: saydam piksellerin rengi içe aktarmada bozulmasın diye alfa kullanılmaz.
    img = Image.fromarray((rgb * 255).astype(np.uint8), "RGB").resize((512, 512), Image.LANCZOS)
    img.save(os.path.join(OUT_DIR, "goz.png"), optimize=True)
    m = Image.fromarray((iris * 255).astype(np.uint8), "L").resize((512, 512), Image.LANCZOS)
    m.save(os.path.join(OUT_DIR, "goz_iris.png"), optimize=True)


if __name__ == "__main__":
    main()
