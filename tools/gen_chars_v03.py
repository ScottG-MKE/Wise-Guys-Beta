"""Builds the Wise Guys character bodies from the CC0 MakeHuman base mesh.
Output: res://models/chars/<body>.glb (skinned mesh + game skeleton + hair shells + eyes)
        res://models/chars/<body>_mask.png (clothing region mask for the outfit shader)."""
import numpy as np, json, os, sys, math
from PIL import Image
import pygltflib as G

MH = "/home/user/ext/mh/makehuman/data"
OUT = "/home/user/mib/models/chars"
os.makedirs(OUT, exist_ok=True)
TEX = 2048

# ---------------------------------------------------------------- load base mesh
V0 = []; VT = []; faces = []; grp = None
for line in open(f"{MH}/3dobjs/base.obj"):
    if line.startswith("v "): V0.append([float(x) for x in line.split()[1:4]])
    elif line.startswith("vt "): VT.append([float(x) for x in line.split()[1:3]])
    elif line.startswith("g "): grp = line.split()[1]
    elif line.startswith("f "):
        cs = [c.split("/") for c in line.split()[1:]]
        faces.append((grp, [int(c[0]) - 1 for c in cs], [int(c[1]) - 1 for c in cs]))
V0 = np.array(V0); VT = np.array(VT)
NV = len(V0)

def load_target(path):
    d = np.zeros((NV, 3))
    for line in open(path):
        if line[0] == "#" or not line.strip(): continue
        p = line.split(); d[int(p[0])] = [float(p[1]), float(p[2]), float(p[3])]
    return d
_tc = {}
def T(rel):
    if rel not in _tc: _tc[rel] = load_target(f"{MH}/targets/{rel}.target")
    return _tc[rel]

def macro(gender, age, muscle, weight, height=0.5, prop=0.5):
    """MakeHuman-style macro blend. gender 0 female..1 male, age 0..1 (0.5 = 25 yrs), others 0..1."""
    gw = {"female": 1 - gender, "male": gender}
    aw = {"young": 1.0, "old": 0.0, "child": 0.0}
    if age > 0.5: aw = {"young": 1 - (age - 0.5) * 2, "old": (age - 0.5) * 2, "child": 0}
    mw = {"minmuscle": max(0, 0.5 - muscle) * 2, "averagemuscle": 1 - abs(muscle - 0.5) * 2, "maxmuscle": max(0, muscle - 0.5) * 2}
    ww = {"minweight": max(0, 0.5 - weight) * 2, "averageweight": 1 - abs(weight - 0.5) * 2, "maxweight": max(0, weight - 0.5) * 2}
    d = np.zeros((NV, 3))
    for g, a in gw.items():
        for ag, b in aw.items():
            if a * b <= 0: continue
            d += T(f"macrodetails/caucasian-{g}-{ag}") * a * b
            for m, c in mw.items():
                for w, e in ww.items():
                    k = a * b * c * e
                    if k > 0: d += T(f"macrodetails/universal-{g}-{ag}-{m}-{w}") * k
                    hk = k * abs(height - 0.5) * 2
                    if hk > 0:
                        d += T(f"macrodetails/height/{g}-{ag}-{m}-{w}-{'max' if height > 0.5 else 'min'}height") * hk
    return d

# ---------------------------------------------------------------- skeleton
SK = json.load(open(f"{MH}/rigs/default.mhskel"))
MW = json.load(open(f"{MH}/rigs/default_weights.mhw"))["weights"]
KEEP = ["root", "spine05", "spine04", "spine03", "spine02", "spine01", "neck01", "neck02", "neck03", "head", "jaw"]
for s in ("L", "R"):
    KEEP += [f"{b}.{s}" for b in ("clavicle", "shoulder01", "upperarm01", "upperarm02", "lowerarm01", "lowerarm02", "wrist",
                                   "pelvis", "upperleg01", "upperleg02", "lowerleg01", "lowerleg02", "foot")]
PARENT = {n: b["parent"] for n, b in SK["bones"].items()}
def kept_of(b):
    while b not in KEEP: b = PARENT[b]
    return b

# ---------------------------------------------------------------- faces we use
body_faces = [f for f in faces if f[0] == "body"]
eye_faces = [f for f in faces if f[0] in ("helper-l-eye", "helper-r-eye")]

def tri_list(fl):
    out = []
    for g, vi, ti in fl:
        for k in range(1, len(vi) - 1):
            out.append(((vi[0], ti[0]), (vi[k], ti[k]), (vi[k + 1], ti[k + 1])))
    return out

def vnormals(V, tris):
    n = np.zeros_like(V)
    a = np.array([[t[0][0], t[1][0], t[2][0]] for t in tris])
    fn = np.cross(V[a[:, 1]] - V[a[:, 0]], V[a[:, 2]] - V[a[:, 0]])
    for k in range(3): np.add.at(n, a[:, k], fn)
    l = np.linalg.norm(n, axis=1, keepdims=True); l[l == 0] = 1
    return n / l

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# ---------------------------------------------------------------- build one body
def build(name, gender, age, muscle, weight, height, face_mods, hair_styles, female=False):
    V = (V0 + macro(gender, age, muscle, weight, height)) 
    for t, w in face_mods.items(): V = V + T(t) * w
    V = V * 0.1                     # decimeters -> meters
    V[:, 1] -= V[:, 1][[f[1][0] for f in body_faces]].min() if False else 0
    joints = {j: V[idx].mean(0) for j, idx in SK["joints"].items()}
    heads = {b: joints[SK["bones"][b]["head"]] for b in KEEP}
    floor = min(V[np.array(sum([f[1] for f in body_faces], []))][:, 1])
    V[:, 1] -= floor
    for b in heads: heads[b] = heads[b] - np.array([0, floor, 0])

    # merged weights (vertex -> {kept bone: w})
    W = np.zeros((NV, len(KEEP)))
    for b, lst in MW.items():
        kb = KEEP.index(kept_of(b))
        for vi, w in lst: W[vi, kb] += w
    s = W.sum(1, keepdims=True); s[s == 0] = 1; W = W / s
    bi = {b: i for i, b in enumerate(KEEP)}
    def wsum(*names): return sum(W[:, bi[n]] for n in names if n in bi)

    tris = tri_list(body_faces)
    N = vnormals(V, tris)
    used = np.unique([c[0] for t in tris for c in t])
    # per-vertex fields used to paint the clothing mask
    w_head = wsum("head", "jaw", "neck03", "neck02")
    w_hand = wsum("wrist.L", "wrist.R")
    w_foot = wsum("foot.L", "foot.R")
    w_leg = wsum("pelvis.L", "pelvis.R", "upperleg01.L", "upperleg01.R", "upperleg02.L", "upperleg02.R", "lowerleg01.L", "lowerleg01.R", "lowerleg02.L", "lowerleg02.R")
    eyeL = joints["eye.L____head"] - [0, floor, 0]; eyeR = joints["eye.R____head"] - [0, floor, 0]
    eye_y = (eyeL[1] + eyeR[1]) / 2; eye_z = (eyeL[2] + eyeR[2]) / 2
    hc = heads["head"]
    head_c = np.array([0, eye_y + 0.01, eye_z - 0.085])   # rough center of the skull
    neck_y = heads["neck01"][1]
    chin = joints["special04____head"] - [0, floor, 0] if "special04____head" in joints else hc
    mouth_y = eye_y - 0.075
    knee_y = heads["lowerleg01.L"][1]
    # shoes: smooth the toes away and puff the foot a little
    footmask = w_foot > 0.5
    adj = [set() for _ in range(NV)]
    for t in tris:
        for a in range(3):
            for b in range(3):
                if a != b: adj[t[a][0]].add(t[b][0])
    fidx = np.where(footmask)[0]
    for it in range(14):
        Vn = V.copy()
        for i in fidx:
            if adj[i]: Vn[i] = V[i] * 0.4 + V[list(adj[i])].mean(0) * 0.6
        V = Vn
    N = vnormals(V, tris)
    # fabric hides muscle definition: relax clothed vertices a little (trousers more than the jacket)
    is_skin0 = (w_head > 0.4) | (w_hand > 0.4)
    cl = np.where(~is_skin0 & ~footmask & np.isin(np.arange(NV), used))[0]
    nb = [np.array(sorted(adj[i])) for i in range(NV)]
    strength = np.where(w_leg > 0.5, 0.55, 0.5)
    for it in range(12):
        Vn = V.copy()
        for i in cl:
            if len(nb[i]): Vn[i] = V[i] + (V[nb[i]].mean(0) - V[i]) * strength[i]
        V = Vn
    N = vnormals(V, tris)
    # clothing thickness: jacket over torso/arms, trousers on legs, shoe leather
    is_skin = (w_head > 0.5) | (w_hand > 0.5)
    belt_y0 = heads["pelvis.L"][1] + 0.06
    off = np.where(w_leg > 0.5, 0.016, 0.013)
    off = np.where((w_leg > 0.5) & (V[:, 1] > belt_y0 - 0.2), 0.016, off)   # jacket skirt over the hips
    off = np.where(footmask, 0.012, off)
    off = np.where(is_skin, 0.0, off)
    # blend at the boundaries so there's no crack
    off = off * (1 - np.clip(w_head + w_hand, 0, 1))
    if female:
        off = np.where(w_leg > 0.5, 0.0, off * 0.5)
    V = V + N * off[:, None]
    N = vnormals(V, tris)

    # -------------------------------------------- paint region mask in UV space
    # regions: 0 skin, 1 jacket, 2 shirt, 3 tie, 4 pants, 5 shoes, 6 hair, 7 lips, 8 belt, 9 brows, 10 buttons, 11 stubble
    mask = np.zeros((TEX, TEX), np.uint8)
    aomap = np.zeros((TEX, TEX), np.uint8)
    stmap = np.zeros((TEX, TEX), np.uint8)
    lap = np.zeros(NV)
    for i in used:
        if len(nb[i]): lap[i] = np.dot(V[nb[i]].mean(0) - V[i], N[i])
    lap_s = lap.copy()
    for it in range(3):
        lap_s = np.array([lap_s[nb[i]].mean() if len(nb[i]) else 0 for i in range(NV)])
    ao = np.clip(1.0 - np.clip(lap_s, 0, None) * 220.0, 0.35, 1.0)
    # armpits and crotch
    w_arm = wsum("upperarm01.L", "upperarm01.R", "upperarm02.L", "upperarm02.R", "shoulder01.L", "shoulder01.R")
    ao *= 1.0 - 0.35 * np.clip(1 - np.abs(w_arm - 0.5) * 2, 0, 1) * (V[:, 1] < heads["clavicle.L"][1])
    fields = np.stack([V[:, 0], V[:, 1], V[:, 2], w_head, w_hand, w_foot, w_leg, N[:, 2], ao], 1)
    belt_y = heads["pelvis.L"][1] + 0.06
    sh_top = heads["neck01"][1]
    for t in tris:
        uv = np.array([VT[c[1]] for c in t]) * (TEX - 1)
        uv[:, 1] = (TEX - 1) - uv[:, 1]
        F = np.array([fields[c[0]] for c in t])
        x0, y0 = np.floor(uv.min(0)).astype(int); x1, y1 = np.ceil(uv.max(0)).astype(int)
        x0 = max(x0 - 1, 0); y0 = max(y0 - 1, 0); x1 = min(x1 + 1, TEX - 1); y1 = min(y1 + 1, TEX - 1)
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        d = (uv[1, 1] - uv[2, 1]) * (uv[0, 0] - uv[2, 0]) + (uv[2, 0] - uv[1, 0]) * (uv[0, 1] - uv[2, 1])
        if abs(d) < 1e-9: continue
        l0 = ((uv[1, 1] - uv[2, 1]) * (xs - uv[2, 0]) + (uv[2, 0] - uv[1, 0]) * (ys - uv[2, 1])) / d
        l1 = ((uv[2, 1] - uv[0, 1]) * (xs - uv[2, 0]) + (uv[0, 0] - uv[2, 0]) * (ys - uv[2, 1])) / d
        l2 = 1 - l0 - l1
        inside = (l0 >= -0.02) & (l1 >= -0.02) & (l2 >= -0.02)
        if not inside.any(): continue
        P = l0[..., None] * F[0] + l1[..., None] * F[1] + l2[..., None] * F[2]
        x, y, z, wh, wd, wf, wl, nz, aov = [P[..., k] for k in range(9)]
        r = np.ones_like(x, dtype=np.uint8)          # jacket
        # shirt V and tie on the chest front
        front = (z > 0.0) & (y > belt_y + 0.12) & (y < sh_top + 0.03)
        vw = 0.014 + (sh_top + 0.02 - y) * 0.15
        vw = np.where(y < sh_top - 0.24, 0.0, vw)       # jacket buttons closed below the chest
        lap_w = np.where(y > sh_top - 0.26, vw + 0.03 + (sh_top - y) * 0.05, 0.0)
        r = np.where(front & (np.abs(x) < lap_w) & (y > sh_top - 0.26), 12, r)
        r = np.where(front & (np.abs(x) < vw), 2, r)
        r = np.where(front & (np.abs(x) < 0.022 + (sh_top - y) * 0.03) & (y < sh_top - 0.02), 3, r)
        r = np.where((z > 0.0) & (np.abs(x) < 0.006) & (y < sh_top - 0.27) & (y > belt_y), 10, r)
        hip = belt_y - 0.2
        r = np.where((wl > 0.5) & (y < hip), 4, r)
        r = np.where((wl > 0.5) & (y >= hip) & (wd <= 0.5), 1, r)
        r = np.where((wl > 0.3) & (np.abs(y - belt_y) < 0.022) & (wl < 0.98), 8, r) if False else r
        r = np.where(wf > 0.5, 5, r)
        r = np.where(wd > 0.5, 0, r)
        # shirt cuffs and collar
        r = np.where((wd > 0.12) & (wd <= 0.5), 2, r)
        r = np.where((y > sh_top - 0.03) & (wd < 0.2) & (wl < 0.2) & (np.hypot(x, z - heads["neck01"][2]) < 0.085), 2, r)
        skin = (wh > 0.2) & (y >= sh_top + 0.012)
        r = np.where(skin, 0, r)
        # face details
        rel = np.stack([x - head_c[0], y - head_c[1], z - head_c[2]], -1)
        ang = np.arctan2(rel[..., 0], rel[..., 2])          # 0 = facing forward
        hair_line = eye_y + 0.072 + 0.0 * ang
        side = np.abs(ang)
        hair_line = np.where(side > 0.6, eye_y + 0.072 - (side - 0.6) * 0.09, hair_line)
        hair_line = np.where(side > 1.4, eye_y + 0.0 - (side - 1.4) * 0.07, hair_line)
        hair_line = np.where(side > 2.3, eye_y - 0.06, hair_line)
        is_hair = skin & (y > hair_line) & (wh > 0.6)
        r = np.where(is_hair, 6, r)
        # sideburns
        r = np.where(skin & (side > 1.15) & (side < 1.45) & (y > eye_y - 0.035) & (y < eye_y + 0.02), 6, r)
        ax = np.abs(x)
        brow_c = eye_y + 0.022 + 0.006 * np.sin(np.clip((ax - 0.01) / 0.05, 0, 1) * 3.1) - (ax > 0.045) * (ax - 0.045) * 0.3
        brow_h = 0.0065 - np.clip(ax - 0.012, 0, 0.05) * 0.07
        brow = skin & (side < 0.55) & (ax > 0.009) & (ax < 0.06) & (np.abs(y - brow_c) < brow_h)
        r = np.where(brow, 9, r)
        lips = skin & (side < 0.35) & (np.abs(x) < 0.024 - np.abs(y - mouth_y) * 0.5) & (np.abs(y - mouth_y) < 0.0085)
        stv = np.zeros_like(x)
        if not female:
            beard = skin & (side < 1.5) & (z > head_c[2] - 0.03) & ~lips & (y > neck_y + 0.02)
            amt = smoothstep(mouth_y + 0.035, mouth_y + 0.005, y)
            amt = np.maximum(amt, ((ax < 0.026) & (y > mouth_y + 0.004) & (y < mouth_y + 0.022)) * 0.9)
            amt = amt * smoothstep(1.5, 1.2, side)
            stv = np.where(beard, amt, 0.0)
        r = np.where(lips, 7, r)
        if female:
            r = np.where(r == 3, 2, r)
            r = np.where((r == 10) | (r == 12), 1, r)
        if female:
            r = np.where((wl > 0.5) & (y < knee_y + 0.02), 0, r)
        sub = mask[y0:y1 + 1, x0:x1 + 1]
        sub[inside] = (r[inside] * 20 + 10).astype(np.uint8)
        sa = aomap[y0:y1 + 1, x0:x1 + 1]
        sa[inside] = (np.clip(aov[inside], 0, 1) * 255).astype(np.uint8)
        ss = stmap[y0:y1 + 1, x0:x1 + 1]
        ss[inside] = (np.clip(stv[inside], 0, 1) * 255).astype(np.uint8)
    # grow islands so UV seams don't show black
    m = mask.copy(); a = aomap.copy(); b = stmap.copy()
    for it in range(4):
        empty = m == 0
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh = np.roll(np.roll(m, dy, 0), dx, 1); sa = np.roll(np.roll(a, dy, 0), dx, 1); sb = np.roll(np.roll(b, dy, 0), dx, 1)
            fill = empty & (sh > 0)
            m = np.where(fill, sh, m); a = np.where(fill, sa, a); b = np.where(fill, sb, b); empty = m == 0
    Image.fromarray(np.stack([m, a, b], -1)).save(f"{OUT}/{name}_mask.png")

    # -------------------------------------------- hair shells (one per style)
    hair_meshes = {}
    hv = np.where((w_head > 0.6))[0]
    rel = V - head_c
    ang = np.arctan2(rel[:, 0], rel[:, 2]); side = np.abs(ang)
    hl = np.full(NV, eye_y + 0.072)
    hl = np.where(side > 0.6, eye_y + 0.072 - (side - 0.6) * 0.09, hl)
    hl = np.where(side > 1.4, eye_y - (side - 1.4) * 0.07, hl)
    hl = np.where(side > 2.3, eye_y - 0.06, hl)
    above = V[:, 1] - hl
    for style in hair_styles:
        sel = (w_head > 0.6) & (above > -0.004)
        thick = smoothstep(-0.004, 0.03, above)
        top = V[:, 1] - (eye_y + 0.06)
        if style == "slick":
            t = 0.006 + 0.008 * thick
        elif style == "pompadour":
            fr = np.clip(np.cos(ang), 0, 1)
            t = 0.007 + 0.012 * thick + 0.035 * fr ** 3 * smoothstep(0.0, 0.05, top) * smoothstep(0.13, 0.06, top)
        elif style == "curly":
            t = 0.012 + 0.028 * thick
        elif style == "long":
            t = 0.01 + 0.015 * thick
        elif style == "balding":
            sel = sel & ~((top > 0.03) & (np.cos(ang) > -0.2))
            t = 0.004 + 0.005 * thick
        else:
            continue
        hf = [f for f in body_faces if all(sel[i] for i in f[1])]
        htris = tri_list(hf)
        HV = V + N * t[:, None]
        # close the rim of the shell down to the scalp so you never see inside it
        ecount = {}
        for g_, vi, ti in hf:
            for k in range(len(vi)):
                a, b = vi[k], vi[(k + 1) % len(vi)]
                key = (min(a, b), max(a, b))
                ecount.setdefault(key, []).append((a, b, ti[k], ti[(k + 1) % len(vi)]))
        HV = np.concatenate([HV, V + N * 0.0005])
        for key, lst in ecount.items():
            if len(lst) != 1: continue
            a, b, ta, tb = lst[0]
            htris.append(((a, ta), (b + NV, tb), (b, tb)))
            htris.append(((a, ta), (a + NV, ta), (b + NV, tb)))
        if style == "long":
            # hang the back and sides down past the shoulders
            drop = smoothstep(eye_y + 0.02, eye_y - 0.06, V[:, 1]) * 0
        hair_meshes[style] = (HV, htris)

    # -------------------------------------------- assemble glTF
    gl = G.GLTF2(); gl.scenes = [G.Scene(nodes=[0])]; gl.scene = 0
    blob = bytearray()
    def add_buf(arr, target=None, comp=G.FLOAT, typ="VEC3", minmax=False):
        nonlocal blob
        while len(blob) % 4: blob.append(0)
        data = arr.tobytes(); off = len(blob); blob += data
        gl.bufferViews.append(G.BufferView(buffer=0, byteOffset=off, byteLength=len(data), target=target))
        acc = G.Accessor(bufferView=len(gl.bufferViews) - 1, componentType=comp, count=len(arr), type=typ)
        if minmax: acc.min = arr.min(0).tolist(); acc.max = arr.max(0).tolist()
        gl.accessors.append(acc); return len(gl.accessors) - 1
    # nodes: 0 = root, 1..nb = joints, then meshes
    gl.nodes.append(G.Node(name=name, children=[]))
    jn = {}
    for i, b in enumerate(KEEP):
        p = PARENT[b] if b != "root" else None
        while p is not None and p not in KEEP: p = PARENT[p]
        tr = heads[b] - (heads[p] if p else 0)
        gl.nodes.append(G.Node(name=b, translation=[float(v) for v in tr], children=[]))
        jn[b] = len(gl.nodes) - 1
    for b in KEEP:
        p = PARENT[b] if b != "root" else None
        while p is not None and p not in KEEP: p = PARENT[p]
        if p: gl.nodes[jn[p]].children.append(jn[b])
        else: gl.nodes[0].children.append(jn[b])
    ibm = np.array([np.array([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [-heads[b][0], -heads[b][1], -heads[b][2], 1]], np.float32).flatten() for b in KEEP], np.float32)
    gl.skins.append(G.Skin(joints=[jn[b] for b in KEEP], inverseBindMatrices=add_buf(ibm, typ="MAT4"), skeleton=jn["root"]))

    def mesh_from(Vx, Nx, trs, mat_name, uvs=True, rigid_head=False):
        key = {}; pos = []; nor = []; tex = []; jj = []; ww = []; idx = []
        for t in trs:
            for (vi, ti) in t:
                k = (vi, ti if uvs else 0)
                if k not in key:
                    key[k] = len(pos); pos.append(Vx[vi]); nor.append(Nx[vi])
                    tex.append(VT[ti] * [1, -1] + [0, 1] if uvs else [0, 0])
                    if rigid_head:
                        jj.append([bi["head"], 0, 0, 0]); ww.append([1, 0, 0, 0])
                    else:
                        order = np.argsort(-W[vi])[:4]; wv = W[vi][order]; wv = wv / wv.sum()
                        jj.append(order); ww.append(wv)
                idx.append(key[k])
        pos = np.array(pos, np.float32); nor = np.array(nor, np.float32); tex = np.array(tex, np.float32)
        attrs = G.Attributes(POSITION=add_buf(pos, G.ARRAY_BUFFER, minmax=True), NORMAL=add_buf(nor, G.ARRAY_BUFFER),
                             TEXCOORD_0=add_buf(tex, G.ARRAY_BUFFER, typ="VEC2"),
                             JOINTS_0=add_buf(np.array(jj, np.uint16), G.ARRAY_BUFFER, comp=G.UNSIGNED_SHORT, typ="VEC4"),
                             WEIGHTS_0=add_buf(np.array(ww, np.float32), G.ARRAY_BUFFER, typ="VEC4"))
        gl.materials.append(G.Material(name=mat_name, pbrMetallicRoughness=G.PbrMetallicRoughness(baseColorFactor=[0.8, 0.7, 0.6, 1], metallicFactor=0, roughnessFactor=0.8)))
        prim = G.Primitive(attributes=attrs, indices=add_buf(np.array(idx, np.uint32), G.ELEMENT_ARRAY_BUFFER, comp=G.UNSIGNED_INT, typ="SCALAR"), material=len(gl.materials) - 1)
        gl.meshes.append(G.Mesh(name=mat_name, primitives=[prim]))
        gl.nodes.append(G.Node(name=mat_name, mesh=len(gl.meshes) - 1, skin=0))
        gl.nodes[0].children.append(len(gl.nodes) - 1)
    mesh_from(V, N, tris, "body")
    if female:
        # A-line skirt from the waist to just below the knee, rigged to hips and thighs
        top_y = heads["pelvis.L"][1] + 0.1; bot_y = knee_y - 0.08
        rings, seg = 8, 28
        bodyv = V[used]
        cz = bodyv[np.abs(bodyv[:, 1] - top_y) < 0.03][:, 2].mean()
        SV = []; SW = []; SJ = []
        for ri in range(rings + 1):
            yy = top_y + (bot_y - top_y) * ri / rings
            band = bodyv[(np.abs(bodyv[:, 1] - yy) < 0.02) & (np.abs(bodyv[:, 0]) < 0.24)]
            rx = np.abs(band[:, 0]).max() + 0.025 + ri * 0.012
            rz = np.abs(band[:, 2] - cz).max() + 0.025 + ri * 0.012
            for k in range(seg):
                a = 2 * math.pi * k / seg
                SV.append([math.sin(a) * rx, yy, cz + math.cos(a) * rz])
                legw = 0.55 * ri / rings
                side = "L" if math.sin(a) > 0 else "R"
                SJ.append([bi["root"], bi["upperleg01." + side], 0, 0]); SW.append([1 - legw, legw, 0, 0])
        SV = np.array(SV)
        st = []
        for ri in range(rings):
            for k in range(seg):
                a0 = ri * seg + k; a1 = ri * seg + (k + 1) % seg; b0 = a0 + seg; b1 = a1 + seg
                st += [(a0, b0, a1), (a1, b0, b1)]
        st = np.array(st)
        SN = np.zeros_like(SV)
        fn = np.cross(SV[st[:, 1]] - SV[st[:, 0]], SV[st[:, 2]] - SV[st[:, 0]])
        for k in range(3): np.add.at(SN, st[:, k], fn)
        SN /= np.linalg.norm(SN, axis=1, keepdims=True)
        SUV = np.array([[k / seg, ri / rings] for ri in range(rings + 1) for k in range(seg)], np.float32)
        attrs = G.Attributes(POSITION=add_buf(SV.astype(np.float32), G.ARRAY_BUFFER, minmax=True), NORMAL=add_buf(SN.astype(np.float32), G.ARRAY_BUFFER),
                             TEXCOORD_0=add_buf(SUV, G.ARRAY_BUFFER, typ="VEC2"),
                             JOINTS_0=add_buf(np.array(SJ, np.uint16), G.ARRAY_BUFFER, comp=G.UNSIGNED_SHORT, typ="VEC4"),
                             WEIGHTS_0=add_buf(np.array(SW, np.float32), G.ARRAY_BUFFER, typ="VEC4"))
        gl.materials.append(G.Material(name="skirt", doubleSided=True))
        prim = G.Primitive(attributes=attrs, indices=add_buf(st.astype(np.uint32).flatten(), G.ELEMENT_ARRAY_BUFFER, comp=G.UNSIGNED_INT, typ="SCALAR"), material=len(gl.materials) - 1)
        gl.meshes.append(G.Mesh(name="skirt", primitives=[prim]))
        gl.nodes.append(G.Node(name="skirt", mesh=len(gl.meshes) - 1, skin=0))
        gl.nodes[0].children.append(len(gl.nodes) - 1)
    for st, (HV, ht) in hair_meshes.items():
        mesh_from(HV, vnormals(HV, ht), ht, "hair_" + st, rigid_head=True)
    # eyes from the base mesh helper geometry
    et = tri_list(eye_faces)
    mesh_from(V, vnormals(V, et), et, "eyes", rigid_head=True)
    gl.buffers.append(G.Buffer(byteLength=len(blob)))
    gl.set_binary_blob(bytes(blob))
    gl.save_binary(f"{OUT}/{name}.glb")
    print(name, "verts", len(used), "height %.2f" % V[used][:, 1].max())

FACE_A = {}
if __name__ == "__main__":
    which = sys.argv[1:] or ["male_a"]
    BODIES = {
        "male_a": dict(gender=1.0, age=0.5, muscle=0.55, weight=0.45, height=0.55, face_mods={"chin/chin-prominent-incr": 0.4, "nose/nose-scale-vert-incr": 0.3}, hair_styles=["slick", "pompadour", "curly", "balding"]),
        "male_b": dict(gender=1.0, age=0.62, muscle=0.6, weight=0.6, height=0.6, face_mods={"head/head-square": 0.6, "nose/nose-scale-horiz-incr": 0.4, "chin/chin-width-incr": 0.5}, hair_styles=["slick", "curly", "balding"]),
        "male_c": dict(gender=1.0, age=0.48, muscle=0.6, weight=0.5, height=0.4, face_mods={"head/head-round": 0.4, "mouth/mouth-scale-horiz-incr": 0.3, "nose/nose-scale-vert-incr": 0.5}, hair_styles=["slick", "pompadour", "curly"]),
        "male_heavy": dict(gender=1.0, age=0.75, muscle=0.5, weight=0.95, height=0.55, face_mods={"head/head-fat-incr": 0.7, "chin/chin-width-incr": 0.6}, hair_styles=["balding", "slick"]),
        "female_a": dict(gender=0.0, age=0.48, muscle=0.4, weight=0.45, height=0.5, face_mods={}, hair_styles=["long", "curly"], female=True),
    }
    for w in which:
        build(w, **BODIES[w])
