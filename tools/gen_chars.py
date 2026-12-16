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
        if not female:
            # men wear real jacket meshes now: the body underneath is shirt and trousers
            r = np.where((r == 1) | (r == 12), 2, r)
            r = np.where((y < belt_y) & (r == 2), 4, r)
            r = np.where((np.abs(y - belt_y) < 0.018) & (r == 2) | (r == 4) & (np.abs(y - belt_y) < 0.018), 8, r)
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
        if not female:
            hair_line = np.where(side > 0.6, eye_y + 0.072 - np.clip(side - 0.6, 0, 0.5) * 0.07, eye_y + 0.072)
            hair_line = np.where(side > 1.1, eye_y + 0.034, hair_line)
            hair_line = np.where(side > 2.15, eye_y + 0.034 - smoothstep(2.15, 2.6, side) * 0.095, hair_line)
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
    mask_rgb = (m, a, b)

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
    # 1970s short cut: hair clears the ears, tapers to the nape
    hl_short = np.full(NV, eye_y + 0.072)
    hl_short = np.where(side > 0.6, eye_y + 0.072 - np.clip(side - 0.6, 0, 0.5) * 0.07, hl_short)
    hl_short = np.where(side > 1.1, eye_y + 0.038, hl_short)
    hl_short = np.where(side > 2.15, eye_y + 0.038 - smoothstep(2.15, 2.6, side) * 0.095, hl_short)
    for style in hair_styles:
        line_ = hl if style == "long" else hl_short
        above = V[:, 1] - line_
        sel = (w_head > 0.6) & (above > -0.004)
        thick = smoothstep(-0.004, 0.035, above)
        top = V[:, 1] - (eye_y + 0.06)
        if style == "slick":
            t = 0.003 + 0.011 * thick + 0.006 * smoothstep(0.0, 0.06, top)
        elif style == "pompadour":
            fr = np.clip(np.cos(ang), 0, 1)
            t = 0.007 + 0.012 * thick + 0.035 * fr ** 3 * smoothstep(0.0, 0.05, top) * smoothstep(0.13, 0.06, top)
        elif style == "curly":
            t = 0.006 + 0.022 * thick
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


    # -------------------------------------------- garments (men): real jacket, lapels, collars, trousers
    garments = {}      # name -> ("body", GV, tris, Wm) or ("raw", P, N, tri_idx, UV, J, Wt)
    if not female:
        used_mask = np.isin(np.arange(NV), used)
        front_c = heads["spine01"][2]
        hem_y = heads["upperleg01.L"][1] - 0.07
        waist_y = belt_y + 0.04
        button_y = sh_top - 0.31
        pcx = 0.0; pcz = heads["spine05"][2]
        def vw(y, top_w=0.072, bot=button_y):
            u = np.clip((y - bot) / (sh_top - bot), 0, 1)
            return np.where(y > bot, 0.004 + top_w * u ** 0.9, 0.0)
        Cn = np.zeros((NV, 3)); np.add.at(Cn, np.arange(NV), 0)
        def face_ok(fsel):
            return [f for f in body_faces if fsel(np.array(f[1]))]
        cent = lambda idx: V[idx].mean(0)
        def smooth_set(P, vset, iters, k=0.5):
            vset = np.array(sorted(vset)); inset = np.zeros(NV, bool); inset[vset] = True
            nbs = {i: np.array([j for j in nb[i] if inset[j]]) for i in vset}
            for it in range(iters):
                Pn = P.copy()
                for i in vset:
                    if len(nbs[i]): Pn[i] = P[i] + (P[nbs[i]].mean(0) - P[i]) * k
                P = Pn
            return P
        def vset_of(fl): return set(i for f in fl for i in f[1])

        def jacket(kind):
            hem = hem_y if kind == "suit" else belt_y - 0.03
            def sel(idx):
                c = cent(idx)
                if (w_head[idx] > 0.25).any() or (w_hand[idx] > 0.12).any() or (w_foot[idx] > 0.1).any(): return False
                if c[1] < hem: return False
                if c[1] > sh_top + 0.01: return False
                legish = (w_leg[idx] > 0.5).all() and c[1] < belt_y - 0.02
                if legish and kind != "suit": return False
                # open front
                nz = N[idx][:, 2].mean()
                if nz > 0.2 and c[2] > front_c:
                    if kind == "suit" and abs(c[0]) < float(vw(c[1])): return False
                    if kind == "leather" and abs(c[0]) < float(vw(c[1], 0.06, sh_top - 0.16)): return False
                return True
            fl = face_ok(sel)
            vs = vset_of(fl)
            GV = V.copy()
            GV = smooth_set(GV, vs, 26, 0.55)
            # fabric bridges hollows (under the pecs, the spine, the small of the back)
            idx0 = np.array(sorted(vs))
            tor = idx0[(wsum("spine05", "spine04", "spine03", "spine02", "spine01", "clavicle.L", "clavicle.R", "root")[idx0] > 0.55)]
            for sgnz in (1, -1):
                sub = tor[(GV[tor, 2] - pcz) * sgnz > 0.02]
                if len(sub) < 10: continue
                P2 = GV[sub][:, :2]
                d2 = ((P2[:, None, :] - P2[None, :, :]) ** 2).sum(-1)
                wgt = np.exp(-d2 / (2 * 0.06 ** 2))
                zb = (wgt * GV[sub, 2][None, :]).sum(1) / wgt.sum(1)
                # a jacket front is a smooth sheet: take the blurred surface, a touch proud of it
                edge = np.clip((np.abs(GV[sub, 0]) - 0.13) / 0.05, 0, 1)   # keep the sides following the body
                zt = zb + 0.008 * sgnz
                zn = np.maximum(GV[sub, 2], zt) if sgnz > 0 else np.minimum(GV[sub, 2], zt)
                zn = np.where(sgnz * (GV[sub, 2] - zt) > 0, zt, zn)
                GV[sub, 2] = zn * (1 - edge) + GV[sub, 2] * edge
            GV = smooth_set(GV, vs, 4, 0.4)
            GN = vnormals(GV, tri_list(fl))
            off = 0.02 if kind == "suit" else 0.026
            GV = GV + GN * off
            # let the skirt of the jacket hang straight instead of hugging the seat
            idx = np.array(sorted(vs))
            if kind == "suit":
                w_tor = wsum("root", "spine05", "spine04", "spine03", "pelvis.L", "pelvis.R")
                ring = idx[(np.abs(GV[idx, 1] - waist_y) < 0.03) & (w_tor[idx] > 0.5)]
                ang_r = np.arctan2(GV[ring, 0] - pcx, GV[ring, 2] - pcz)
                rad_r = np.hypot(GV[ring, 0] - pcx, GV[ring, 2] - pcz)
                bins = np.zeros(36)
                for a_, r_ in zip(ang_r, rad_r):
                    b_ = int((a_ + np.pi) / (2 * np.pi) * 36) % 36; bins[b_] = max(bins[b_], r_)
                for _ in range(3): bins = np.maximum(bins, (np.roll(bins, 1) + np.roll(bins, -1)) / 2 * 0.98)
                low = idx[(GV[idx, 1] < waist_y) & ((w_tor[idx] > 0.3) | (w_leg[idx] > 0.3))]
                for i in low:
                    dx, dz = GV[i, 0] - pcx, GV[i, 2] - pcz
                    a_ = np.arctan2(dx, dz); r_ = np.hypot(dx, dz)
                    tr = bins[int((a_ + np.pi) / (2 * np.pi) * 36) % 36] * (1.0 + (waist_y - GV[i, 1]) * 0.35)
                    if r_ < tr:
                        GV[i, 0] = pcx + dx / max(r_, 1e-4) * tr; GV[i, 2] = pcz + dz / max(r_, 1e-4) * tr
                GV = smooth_set(GV, set(low.tolist()), 3, 0.4)
            # weights: the skirt follows the hips, not the thighs
            Wm = W.copy()
            w_tor2 = wsum("root", "spine05", "spine04", "spine03", "pelvis.L", "pelvis.R") + w_leg
            low = idx[(GV[idx, 1] < belt_y) & (w_tor2[idx] > 0.6)]
            for i in low:
                k = smoothstep(belt_y, hem, GV[i, 1]) * 0.75
                w = Wm[i] * (1 - k); w[bi["root"]] += k * 0.5; w[bi["spine05"]] += k * 0.5
                Wm[i] = w / w.sum()
            return GV, fl, Wm

        def pants():
            def sel(idx):
                c = cent(idx)
                if (w_foot[idx] > 0.35).any() or (w_hand[idx] > 0.1).any(): return False
                return c[1] < belt_y + 0.015 and (w_leg[idx] > 0.3).any()
            fl = face_ok(sel)
            vs = vset_of(fl); idx = np.array(sorted(vs))
            GV = smooth_set(V.copy(), vs, 14, 0.55)
            GN = vnormals(GV, tri_list(fl))
            GV = GV + GN * 0.011
            # straight trouser legs with a little 70s flare below the knee
            for sd, sgn in (("L", 1), ("R", -1)):
                leg = idx[(GV[idx, 0] * sgn > 0.01) & (GV[idx, 1] < knee_y + 0.02)]
                kn = leg[np.abs(GV[leg, 1] - knee_y) < 0.03]
                if len(kn) == 0: continue
                kc = GV[kn].mean(0); kr = np.hypot(GV[kn, 0] - kc[0], GV[kn, 2] - kc[2]).max()
                for i in leg:
                    yy = GV[i, 1]
                    ring = leg[np.abs(GV[leg, 1] - yy) < 0.015]
                    c = GV[ring].mean(0)
                    dx, dz = GV[i, 0] - c[0], GV[i, 2] - c[2]; r_ = np.hypot(dx, dz)
                    tr = kr * 0.85 + max(0.0, knee_y - 0.2 - yy) * 0.1
                    if r_ < tr:
                        GV[i, 0] = c[0] + dx / max(r_, 1e-4) * tr; GV[i, 2] = c[2] + dz / max(r_, 1e-4) * tr
            GV = smooth_set(GV, vs, 2, 0.3)
            return GV, fl, W

        for kind in ("suit", "leather"):
            GV, fl, Wm = jacket(kind)
            garments["jacket_" + kind] = ("body", GV, tri_list(fl), Wm)
        GVp, flp, _ = pants()
        garments["pants"] = ("body", GVp, tri_list(flp), W)

        # surface lookup on the suit jacket front, for lapels and collars
        JV = garments["jacket_suit"][1]
        jidx = np.array(sorted(set(c[0] for t in garments["jacket_suit"][2] for c in t)))
        jfront = jidx[(JV[jidx, 2] > front_c)]
        allused = np.array(sorted(used))
        def surf_z(x, y, base=JV, cand=jfront):
            d = (base[cand, 0] - x) ** 2 + (base[cand, 1] - y) ** 2
            o = np.argsort(d)[:4]; w = 1 / (np.sqrt(d[o]) + 1e-3)
            return float((base[cand[o], 2] * w).sum() / w.sum())
        def near_body(p):
            d = ((V[allused] - p) ** 2).sum(1); return allused[np.argmin(d)]
        neck_c = heads["neck01"].copy()
        ring = allused[(np.abs(V[allused, 1] - (sh_top + 0.02)) < 0.012) & (w_head[allused] > 0.3)]
        neck_r = float(np.hypot(V[ring, 0] - neck_c[0], V[ring, 2] - neck_c[2]).mean()) if len(ring) else 0.06
        nz0 = float(neck_c[2])

        def raw_mesh(P, tri_idx, uvs=None):
            P = np.array(P, float); tri_idx = np.array(tri_idx, int)
            Nn = np.zeros_like(P)
            fn = np.cross(P[tri_idx[:, 1]] - P[tri_idx[:, 0]], P[tri_idx[:, 2]] - P[tri_idx[:, 0]])
            for k in range(3): np.add.at(Nn, tri_idx[:, k], fn)
            Nn /= np.linalg.norm(Nn, axis=1, keepdims=True) + 1e-9
            nbv = [near_body(p) for p in P]
            Wt = W[nbv]
            UV = np.zeros((len(P), 2)) if uvs is None else np.array(uvs)
            return ("raw", P, Nn, tri_idx, UV, Wt)

        def grid(fn_pt, nu, nv):
            P = [fn_pt(u / nu, v / nv) for u in range(nu + 1) for v in range(nv + 1)]
            T_ = []
            for u in range(nu):
                for v in range(nv):
                    a = u * (nv + 1) + v; b = a + nv + 1
                    T_ += [(a, b, a + 1), (a + 1, b, b + 1)]
            return P, T_

        def merge(*parts):
            P = []; T_ = []
            for p_, t_ in parts:
                o = len(P); P += p_; T_ += [(a + o, b + o, c + o) for a, b, c in t_]
            return P, T_

        def lapel(sgn, wide=0.092):
            top_y = sh_top - 0.005
            def pt(u, v):
                y = top_y - u * (top_y - button_y)
                ex = float(vw(y)) if u < 0.999 else 0.004
                w = max(wide * (1 - u) ** 0.75, 0.04 * (1 - u * 0.6))
                if u < 0.13: w *= 0.55 + 0.45 * u / 0.13          # the notch under the collar
                x = sgn * (ex - 0.004 + v * w)
                yy = y - v * w * 0.35
                z = surf_z(x, yy) + 0.006 + (1 - v) * 0.004 * (1 - u)
                return [x, yy, z]
            P, T_ = grid(pt, 14, 3)
            if sgn < 0: T_ = [(a, c, b) for a, b, c in T_]
            return P, T_

        def band(y0, h, r_out, a0, a1, n=16, lean=0.0):
            def pt(u, v):
                a = a0 + (a1 - a0) * u
                rr = r_out + v * lean
                return [neck_c[0] + math.sin(a) * rr, y0 + v * h, nz0 + math.cos(a) * rr]
            P, T_ = grid(pt, n, 1)
            return P, T_

        def flap(sgn, tip_x, tip_y, inner_x, z_lift):
            # pointed shirt collar laid over the jacket
            def pt(u, v):
                # u: neck->tip, v: front edge->back edge
                xa = sgn * (inner_x + (tip_x - inner_x) * u)
                ya = sh_top + 0.012 - (sh_top + 0.012 - tip_y) * u
                xb = sgn * (neck_r * 0.95 + (tip_x * 0.55) * u * (1 - u) * 2)
                yb = sh_top + 0.035 - 0.05 * u
                x = xa + (xb - xa) * v * (1 - u ** 1.5); y = ya + (yb - ya) * v * (1 - u ** 1.5)
                z = max(surf_z(x, y) + z_lift, nz0 + math.sqrt(max(neck_r ** 2 - (x - neck_c[0]) ** 2, 0)) + 0.008)
                return [x, y, z]
            P, T_ = grid(pt, 8, 2)
            if sgn < 0: T_ = [(a, c, b) for a, b, c in T_]
            return P, T_

        # suit lapels + jacket collar band behind the neck
        Pl, Tl = merge(lapel(1), lapel(-1), band(sh_top - 0.03, 0.045, neck_r + 0.022, 1.5, 2 * math.pi - 1.5, 14, 0.006))
        garments["lapels"] = raw_mesh(Pl, Tl)
        # 70s wide shirt collar (open neck, worn over the lapels)
        Pw, Tw = merge(flap(1, 0.125, sh_top - 0.13, 0.012, 0.014), flap(-1, 0.125, sh_top - 0.13, 0.012, 0.014),
                       band(sh_top - 0.005, 0.03, neck_r + 0.006, 1.1, 2 * math.pi - 1.1, 16, 0.003))
        garments["collar_wide"] = raw_mesh(Pw, Tw)
        # buttoned collar for a tie
        Pt_, Tt_ = merge(flap(1, 0.05, sh_top - 0.055, 0.008, 0.004), flap(-1, 0.05, sh_top - 0.055, 0.008, 0.004),
                         band(sh_top - 0.005, 0.04, neck_r + 0.01, 0.12, 2 * math.pi - 0.12, 20, 0.002))
        garments["collar_tie"] = raw_mesh(Pt_, Tt_)
        # leather jacket collar: big pointed collar
        Pc, Tc = merge(flap(1, 0.14, sh_top - 0.12, 0.05, 0.02), flap(-1, 0.14, sh_top - 0.12, 0.05, 0.02),
                       band(sh_top - 0.03, 0.06, neck_r + 0.03, 0.8, 2 * math.pi - 0.8, 18, 0.012))
        garments["collar_leather"] = raw_mesh(Pc, Tc)


    # -------------------------------------------- coverage: which body texels hide under which garment
    cov = np.zeros((TEX, TEX), np.uint8)
    def raster(trs, bit):
        for t in trs:
            uv = np.array([VT[c[1]] for c in t]) * (TEX - 1)
            uv[:, 1] = (TEX - 1) - uv[:, 1]
            x0, y0 = np.floor(uv.min(0)).astype(int); x1, y1 = np.ceil(uv.max(0)).astype(int)
            x0 = max(x0 - 1, 0); y0 = max(y0 - 1, 0); x1 = min(x1 + 1, TEX - 1); y1 = min(y1 + 1, TEX - 1)
            xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            d = (uv[1, 1] - uv[2, 1]) * (uv[0, 0] - uv[2, 0]) + (uv[2, 0] - uv[1, 0]) * (uv[0, 1] - uv[2, 1])
            if abs(d) < 1e-9: continue
            l0 = ((uv[1, 1] - uv[2, 1]) * (xs - uv[2, 0]) + (uv[2, 0] - uv[1, 0]) * (ys - uv[2, 1])) / d
            l1 = ((uv[2, 1] - uv[0, 1]) * (xs - uv[2, 0]) + (uv[0, 0] - uv[2, 0]) * (ys - uv[2, 1])) / d
            inside = (l0 >= -0.04) & (l1 >= -0.04) & (1 - l0 - l1 >= -0.04)
            sub = cov[y0:y1 + 1, x0:x1 + 1]
            sub[inside] |= bit
    for gname, bit in (("jacket_suit", 1), ("jacket_leather", 2), ("pants", 4)):
        if gname in garments:
            gt = garments[gname][2]
            # leave the outermost ring of faces visible so openings never show the jacket's lining
            ecnt = {}
            for t in gt:
                for k in range(3):
                    e = tuple(sorted((t[k][0], t[(k + 1) % 3][0]))); ecnt[e] = ecnt.get(e, 0) + 1
            edge_v = set(v for e, c in ecnt.items() if c == 1 for v in e)
            for _ in range(1):
                ring = [t for t in gt if any(c[0] in edge_v for c in t)]
                edge_v |= set(c[0] for t in ring for c in t)
            raster([t for t in gt if not any(c[0] in edge_v for c in t)], bit)
    m, a, b = mask_rgb
    alpha = (cov.astype(np.int32) * 20 + 15).astype(np.uint8)
    Image.fromarray(np.stack([m, a, b, alpha], -1), "RGBA").save(f"{OUT}/{name}_mask.png")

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

    def mesh_from(Vx, Nx, trs, mat_name, uvs=True, rigid_head=False, Wm=None):
        Wm = W if Wm is None else Wm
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
                        order = np.argsort(-Wm[vi])[:4]; wv = Wm[vi][order]; wv = wv / wv.sum()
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
    for gname, g in garments.items():
        if g[0] == "body":
            _, GV, gt, Wm = g
            mesh_from(GV, vnormals(GV, gt), gt, "garment_" + gname, Wm=Wm)
        else:
            _, P, Nn, ti, UV, Wt = g
            jj = []; ww = []
            for wrow in Wt:
                order = np.argsort(-wrow)[:4]; wv = wrow[order]; wv = wv / wv.sum(); jj.append(order); ww.append(wv)
            attrs = G.Attributes(POSITION=add_buf(P.astype(np.float32), G.ARRAY_BUFFER, minmax=True), NORMAL=add_buf(Nn.astype(np.float32), G.ARRAY_BUFFER),
                                 TEXCOORD_0=add_buf(UV.astype(np.float32), G.ARRAY_BUFFER, typ="VEC2"),
                                 JOINTS_0=add_buf(np.array(jj, np.uint16), G.ARRAY_BUFFER, comp=G.UNSIGNED_SHORT, typ="VEC4"),
                                 WEIGHTS_0=add_buf(np.array(ww, np.float32), G.ARRAY_BUFFER, typ="VEC4"))
            gl.materials.append(G.Material(name=gname, doubleSided=True))
            prim = G.Primitive(attributes=attrs, indices=add_buf(ti.astype(np.uint32).flatten(), G.ELEMENT_ARRAY_BUFFER, comp=G.UNSIGNED_INT, typ="SCALAR"), material=len(gl.materials) - 1)
            gl.meshes.append(G.Mesh(name="garment_" + gname, primitives=[prim]))
            gl.nodes.append(G.Node(name="garment_" + gname, mesh=len(gl.meshes) - 1, skin=0))
            gl.nodes[0].children.append(len(gl.nodes) - 1)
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
