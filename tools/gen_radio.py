"""Wise Guys radio: original period-style songs, DJ breaks and a talk show, rendered offline.

Every station becomes one long ogg (several songs plus DJ breaks) and a manifest of what plays
when. The game plays the station from a shared clock, so tuning away and back picks up where
the broadcast is "now" instead of restarting a song.

Usage: python3 gen_radio.py [station ...]      (default: all)
"""
import numpy as np, subprocess, os, sys, json, hashlib
from scipy.signal import butter, sosfilt
import musiclib as ml
from musiclib import SR, f, lp, hp, T, env, add, saw, reverb

OUT = "/home/user/mib/audio/radio"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11)

def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def phase(freq): return 2 * np.pi * np.cumsum(freq) / SR

# ------------------------------------------------------------------ instruments
def vib(t, rate=5.5, depth=0.005, delay=0.15):
    return 1 + depth * np.sin(2 * np.pi * rate * t) * np.clip((t - delay) / 0.25, 0, 1)

def steel(m, d, vol=0.12, slide=None):
    """Pedal steel / lap steel: pure tone, slow swell, wide vibrato, slides into notes."""
    t = T(d); fr = np.full(len(t), f(m))
    if slide is not None:
        k = min(len(t), int(0.14 * SR)); fr[:k] = np.linspace(f(slide), f(m), k)
    fr = fr * vib(t, 5.0, 0.007, 0.2)
    p = phase(fr)
    y = np.sin(p) + 0.35 * np.sin(2 * p) + 0.12 * np.sin(3 * p) + 0.05 * np.sin(5 * p)
    return lp(y, 3200) * env(len(t), 0.05, 0.25) * vol

def fiddle(m, d, vol=0.08, slide=None):
    t = T(d); fr = np.full(len(t), f(m))
    if slide is not None:
        k = min(len(t), int(0.08 * SR)); fr[:k] = np.linspace(f(slide), f(m), k)
    fr = fr * vib(t, 6.0, 0.006, 0.1)
    p = phase(fr)
    y = sum(np.sin(h * p) / h * (1 if h % 2 else 0.8) for h in range(1, 16) if f(m) * h < SR / 2.2)
    y = bp(y, 350, 3800) + 0.04 * hp(rng.standard_normal(len(t)), 3000) * env(len(t), 0.01, 0.1)
    return y * env(len(t), 0.06, 0.12) * vol

def twang(m, d=0.5, vol=0.12):
    """Bright single-coil electric guitar."""
    t = T(d); fr = f(m) * (1 + 0.004 * np.exp(-t * 30))
    p = phase(np.full(len(t), 1.0) * fr)
    y = sum(np.sin(h * p) * np.exp(-t * (3 + h * 2.2)) / h ** 0.9 for h in range(1, 14) if f(m) * h < SR / 2.2)
    return np.tanh(y * 1.6) * vol * env(len(t), 0.002, 0.04)

def acoustic(m, d=0.6, vol=0.08):
    t = T(d)
    y = sum(np.sin(2 * np.pi * f(m) * h * t) * np.exp(-t * (4 + h * 4)) / h ** 1.2 for h in range(1, 12) if f(m) * h < SR / 2.2)
    y += 0.3 * hp(rng.standard_normal(len(t)), 2000) * np.exp(-t * 60)
    return y * vol * env(len(t), 0.002, 0.05)

def strum(notes, d, vol=0.06, inst=None, up=False):
    inst = inst or acoustic
    out = np.zeros(int((d + 0.2) * SR))
    for i, n in enumerate(sorted(notes, reverse=up)):
        add(out, inst(n, d, vol * (0.85 if up else 1)), i * 0.011)
    return out

def hpiano(m, d=1.0, vol=0.1):
    """Honky-tonk upright: two slightly detuned strings."""
    return ml.piano(m, d, vol * 0.6) + ml.piano(m + 0.12, d, vol * 0.5)

def sax(m, d, vol=0.1, slide=None):
    t = T(d); fr = np.full(len(t), f(m))
    if slide is not None:
        k = min(len(t), int(0.06 * SR)); fr[:k] = np.linspace(f(slide), f(m), k)
    fr = fr * vib(t, 5.2, 0.006, 0.18)
    p = phase(fr)
    y = sum(np.sin(h * p) / h ** 0.8 for h in range(1, 18) if f(m) * h < SR / 2.2)
    bright = env(len(t), 0.04, 0.2)
    y = lp(y, 1400) * 0.7 + lp(y, 3200) * 0.3 * bright
    y += 0.05 * bp(rng.standard_normal(len(t)), 1500, 5000) * env(len(t), 0.02, 0.1)
    return np.tanh(y * 1.3) * env(len(t), 0.04, 0.1) * vol

def organ(m, d, vol=0.05):
    t = T(d); y = 0
    for h, a in [(0.5, 0.6), (1, 1), (2, 0.6), (3, 0.35), (4, 0.25), (6, 0.12)]:
        if f(m) * h < SR / 2.2: y = y + a * np.sin(2 * np.pi * f(m) * h * t)
    y = y * (1 + 0.18 * np.sin(2 * np.pi * 6.5 * t))  # leslie
    return y * env(len(t), 0.01, 0.06) * vol

def epiano(m, d=1.2, vol=0.09):
    t = T(d); I = 1.6 * np.exp(-t * 5)
    y = np.sin(2 * np.pi * f(m) * t + I * np.sin(2 * np.pi * f(m) * t)) * np.exp(-t * 1.5)
    return y * env(len(t), 0.003, 0.08) * vol

def choir(m, d, vol=0.05, vowel="oo"):
    t = T(d); p = phase(np.full(len(t), f(m)) * vib(t, 5.0, 0.007, 0.1))
    y = sum(np.sin(h * p) / h for h in range(1, 20) if f(m) * h < SR / 2.2)
    if vowel == "oo":
        y = bp(y, 250, 900) + 0.3 * bp(y, 700, 1100)
    else:  # "ah"
        y = bp(y, 600, 1300) + 0.5 * bp(y, 1000, 1500)
    return y * env(len(t), 0.12, 0.2) * vol

def brass(m, d, vol=0.08):
    t = T(d); p = phase(np.full(len(t), f(m)) * vib(t, 5.5, 0.004, 0.25))
    y = sum(np.sin(h * p) / h for h in range(1, 14) if f(m) * h < SR / 2.2)
    bright = np.clip(t / 0.05, 0, 1)
    y = lp(y, 900) * (1 - 0.5 * bright) + lp(y, 3000) * 0.6 * bright * np.exp(-t * 2)
    return y * env(len(t), 0.025, 0.08) * vol

def clav(m, d=0.25, vol=0.06):
    t = T(d); p = 2 * np.pi * f(m) * t
    y = np.sign(np.sin(p)) * 0.5 + np.sign(np.sin(p * 2 + 0.3)) * 0.3
    return hp(lp(y, 3000), 300) * np.exp(-t * 9) * vol * env(len(t), 0.001, 0.03)

def dist_gtr(notes, d, vol=0.06, palm=False):
    t = T(d); y = 0
    for n in notes:
        for det in (0, 0.003):
            y = y + saw(f(n) * (1 + det), t, 20)
    y = np.tanh(y * 3.5)
    y = lp(y, 1500 if palm else 3600)
    return y * (np.exp(-t * 9) if palm else env(len(t), 0.005, 0.06)) * vol

def lead_gtr(m, d, vol=0.06, bend=0):
    t = T(d); fr = np.full(len(t), f(m))
    if bend:
        k = min(len(t), int(0.12 * SR)); fr[:k] = np.linspace(f(m - bend), f(m), k)
    fr = fr * vib(t, 6.0, 0.008, 0.25)
    y = np.tanh(3.0 * sum(np.sin(h * phase(fr)) / h for h in range(1, 10) if f(m) * h < SR / 2.2))
    return lp(y, 3400) * env(len(t), 0.005, 0.1) * vol

def ubass(m, d, vol=0.3):
    """Upright bass: thumpy, short."""
    t = T(d)
    y = np.sin(2 * np.pi * f(m) * t) + 0.35 * np.sin(4 * np.pi * f(m) * t) + 0.1 * np.sin(6 * np.pi * f(m) * t)
    return y * np.exp(-t * 4.5) * vol * env(len(t), 0.004, 0.04)

def ebass(m, d, vol=0.3):
    t = T(d)
    y = np.sin(2 * np.pi * f(m) * t) + 0.5 * np.sin(4 * np.pi * f(m) * t) + 0.2 * np.sin(6 * np.pi * f(m) * t)
    return lp(np.tanh(y * 1.2), 1200) * np.exp(-t * 1.2) * vol * env(len(t), 0.004, 0.04)

def strings_sec(m, d, vol=0.06):
    return ml.strings(m, d, vol)

# drums
def kick(vol=0.5, tight=False):
    t = T(0.35); fr = 45 + 90 * np.exp(-t * (40 if tight else 25))
    return np.sin(phase(fr)) * np.exp(-t * (14 if tight else 8)) * vol

def snare(vol=0.3, tone=190):
    t = T(0.25)
    y = bp(rng.standard_normal(len(t)), 1500, 8000) * np.exp(-t * 18) + 0.6 * np.sin(2 * np.pi * tone * t) * np.exp(-t * 25)
    return y * vol

def hat(vol=0.08, open_=False):
    t = T(0.3 if open_ else 0.06)
    return hp(rng.standard_normal(len(t)), 7000) * np.exp(-t * (12 if open_ else 70)) * vol * 0.7

def ride(vol=0.06):
    t = T(0.8); y = sum(np.sin(2 * np.pi * fr * t) for fr in (3170, 4410, 5230, 6870)) * 0.15
    y += hp(rng.standard_normal(len(t)), 5000) * 0.6
    return y * np.exp(-t * 6) * vol

def brush(vol=0.12, d=0.18):
    t = T(d); return bp(rng.standard_normal(len(t)), 2000, 6000) * env(len(t), d * 0.4, d * 0.6) * vol * 0.5

def clap(vol=0.2):
    out = np.zeros(int(0.3 * SR))
    for k in range(3):
        t = T(0.2); add(out, bp(rng.standard_normal(len(t)), 900, 5000) * np.exp(-t * 30) * vol, k * 0.011)
    return out

def tamb(vol=0.06):
    t = T(0.12); return hp(rng.standard_normal(len(t)), 6000) * np.exp(-t * 35) * vol

# ------------------------------------------------------------------ theory
QUAL = {"maj": [0, 4, 7], "min": [0, 3, 7], "7": [0, 4, 7, 10], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10],
        "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "5": [0, 7], "dim": [0, 3, 6, 9]}
MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]

def chord_notes(root, q, base=60):
    r = base + (root - base) % 12
    return [r + i for i in QUAL[q]]

def snap(p, pcs):
    best = None
    for d in range(0, 7):
        for s in (1, -1):
            if (p + s * d) % 12 in pcs:
                return p + s * d
    return p

class Melody:
    """Motif-based melody writer: a 2-bar idea, repeated and bent to the chords, with a cadence."""
    def __init__(self, r, key, scale, lo, hi, rhythms):
        self.r, self.key, self.scale, self.lo, self.hi, self.rhythms = r, key, scale, lo, hi, rhythms

    def motif(self, bars=2, busy=0.6):
        pool = self.rhythms
        rh = []
        for b in range(bars):
            pat = pool[self.r.integers(len(pool))]
            rh += [(b * 4 + s, d) for s, d in pat if self.r.random() < 0.6 + busy * 0.4 or s == 0]
        # contour: random walk in scale degrees
        deg = [0]
        for _ in range(len(rh) - 1):
            step = self.r.choice([-2, -1, -1, 0, 1, 1, 2, 3, -3], p=[0.08, 0.22, 0.12, 0.08, 0.22, 0.12, 0.08, 0.04, 0.04])
            deg.append(deg[-1] + int(step))
        return rh, deg

    def realize(self, motif, chords_per_bar, start_bar_t, beat, center, cadence=False):
        rh, deg = motif
        out = []
        pcs_scale = [(self.key + s) % 12 for s in self.scale]
        for i, ((s, d), dg) in enumerate(zip(rh, deg)):
            bar = int(s // 4)
            root, q = chords_per_bar[min(bar, len(chords_per_bar) - 1)]
            ch_pcs = [(root + x) % 12 for x in QUAL[q]]
            oct_, idx = divmod(dg, 7)
            p = center + 12 * oct_ + self.scale[idx]
            p = self.key + 12 * ((p - self.key) // 12) + self.scale[idx] if False else p
            strong = abs(s - round(s)) < 1e-6 and int(round(s)) % 2 == 0
            p = snap(p, ch_pcs if strong else pcs_scale)
            while p < self.lo: p += 12
            while p > self.hi: p -= 12
            out.append([start_bar_t + s * beat, d * beat, p])
        if cadence and out:
            root, q = chords_per_bar[-1]
            out[-1][2] = snap(out[-1][2], [root % 12])
            out[-1][1] = max(out[-1][1], 2 * beat)
        return out

# ------------------------------------------------------------------ songs
GENRES = {
    # key choices, bpm range, progressions (verse, chorus, bridge) as (degree semitones, quality)
    "doowop": dict(bpm=(72, 82), feel="12/8", verse=[(0, "maj"), (9, "min"), (5, "maj"), (7, "7")],
                   chorus=[(5, "maj"), (7, "7"), (0, "maj"), (9, "min"), (5, "maj"), (7, "7"), (0, "maj"), (0, "maj")],
                   bridge=[(4, "7"), (4, "7"), (9, "min"), (9, "min"), (2, "7"), (2, "7"), (7, "7"), (7, "7")], scale=MAJOR),
    "crooner": dict(bpm=(96, 120), feel="swing", verse=[(2, "m7"), (7, "7"), (0, "maj7"), (9, "7")],
                    chorus=[(5, "maj7"), (5, "m6"), (0, "maj7"), (9, "7"), (2, "m7"), (7, "7"), (0, "6"), (0, "6")],
                    bridge=[(4, "m7"), (9, "7"), (2, "m7"), (7, "7"), (0, "maj7"), (9, "7"), (2, "m7"), (7, "7")], scale=MAJOR),
    "soul": dict(bpm=(100, 112), feel="straight", verse=[(0, "7"), (0, "7"), (5, "7"), (5, "7")],
                 chorus=[(5, "7"), (7, "7"), (0, "7"), (9, "m7"), (5, "7"), (7, "7"), (0, "7"), (0, "7")],
                 bridge=[(9, "m7"), (2, "7"), (9, "m7"), (2, "7"), (5, "maj7"), (4, "m7"), (2, "m7"), (7, "7")], scale=MAJOR),
    "disco": dict(bpm=(118, 126), feel="straight", verse=[(9, "m7"), (2, "m7"), (9, "m7"), (2, "m7")],
                  chorus=[(5, "maj7"), (7, "7"), (4, "m7"), (9, "m7"), (5, "maj7"), (7, "7"), (9, "m7"), (9, "m7")],
                  bridge=[(2, "m7"), (7, "7"), (0, "maj7"), (5, "maj7"), (2, "m7"), (4, "7"), (9, "m7"), (9, "m7")], scale=MAJOR),
    "rock": dict(bpm=(126, 140), feel="straight", verse=[(0, "5"), (10, "5"), (5, "5"), (0, "5")],
                 chorus=[(5, "5"), (7, "5"), (0, "5"), (10, "5"), (5, "5"), (7, "5"), (0, "5"), (0, "5")],
                 bridge=[(9, "5"), (7, "5"), (5, "5"), (7, "5"), (9, "5"), (7, "5"), (5, "5"), (7, "5")], scale=MINOR),
    "country": dict(bpm=(150, 172), feel="two-step", verse=[(0, "maj"), (0, "maj"), (0, "7"), (0, "7"), (5, "maj"), (5, "maj"), (0, "maj"), (0, "maj"),
                                                            (0, "maj"), (0, "maj"), (7, "7"), (7, "7"), (0, "maj"), (0, "maj"), (0, "maj"), (0, "maj")],
                    chorus=[(5, "maj"), (5, "maj"), (0, "maj"), (0, "maj"), (2, "7"), (2, "7"), (7, "7"), (7, "7"),
                            (5, "maj"), (5, "maj"), (0, "maj"), (0, "maj"), (7, "7"), (7, "7"), (0, "maj"), (0, "maj")],
                    bridge=None, scale=MAJOR),
}

RHYTHMS = {
    "doowop": [[(0, 1.5), (1.5, 0.5), (2, 2)], [(0, 1), (1, 1), (2, 1.5), (3.5, 0.5)], [(0, 3), (3, 1)], [(0.5, 1), (1.5, 0.5), (2, 1), (3, 1)]],
    "crooner": [[(0, 1.5), (1.67, 0.33), (2, 2)], [(0, 1), (1, 0.67), (1.67, 1.33), (3, 1)], [(0, 2), (2, 1), (3, 1)], [(0.67, 1.33), (2, 2)]],
    "soul": [[(0, 0.5), (0.5, 0.5), (1, 1), (2.5, 1.5)], [(0, 1.5), (1.5, 0.5), (2, 0.5), (2.75, 1.25)], [(0.5, 0.5), (1, 1), (2, 2)]],
    "disco": [[(0, 0.5), (0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 2)], [(0, 1), (1.5, 0.5), (2, 1), (3, 1)], [(0.5, 1.5), (2, 1.5), (3.5, 0.5)]],
    "rock": [[(0, 0.5), (0.5, 0.5), (1, 1), (2, 0.5), (2.5, 1.5)], [(0, 1.5), (1.5, 0.5), (2, 2)], [(0, 0.25), (0.25, 0.25), (0.5, 1.5), (2, 2)]],
    "country": [[(0, 1), (1, 1), (2, 2)], [(0, 0.5), (0.5, 0.5), (1, 1), (2, 1), (3, 1)], [(0, 2), (2, 1), (3, 1)], [(0.5, 0.5), (1, 1.5), (2.5, 1.5)]],
}

def song(genre, seed):
    r = np.random.default_rng(seed)
    G = GENRES[genre]
    bpm = r.uniform(*G["bpm"])
    key = int(r.choice([0, 2, 3, 5, 7, 8, 10])) + 48  # C3-ish base
    if genre == "rock": key = int(r.choice([4, 9, 7, 2])) + 48
    if genre == "country": key = int(r.choice([7, 2, 9, 0, 5])) + 48
    beat = 60.0 / bpm
    bar = 4 * beat
    scale = G["scale"]
    verse, chorus = G["verse"], G["chorus"]
    bridge = G["bridge"] or chorus
    if len(verse) < 8: verse = verse * (8 // len(verse))
    sections = [("intro", verse[:4]), ("verse", verse), ("chorus", chorus), ("verse", verse), ("chorus", chorus),
                ("solo", bridge), ("chorus", chorus), ("outro", chorus[-4:])]
    if genre == "country":
        sections = [("intro", verse[-4:]), ("verse", verse), ("chorus", chorus), ("solo", verse), ("verse", verse), ("chorus", chorus), ("outro", chorus[-4:])]
    total_bars = sum(len(c) for _, c in sections)
    L = total_bars * bar + 4.0
    n = int(L * SR) + SR
    parts = {k: np.zeros(n) for k in ("drums", "bass", "comp", "lead", "pad")}
    leadlo, leadhi = key + 12, key + 31
    M = Melody(r, key % 12, scale, leadlo, leadhi, RHYTHMS[genre])
    motifs = {"verse": M.motif(2, 0.5), "chorus": M.motif(2, 0.8), "solo": M.motif(2, 1.0)}
    alt = {"verse": M.motif(2, 0.6), "chorus": M.motif(2, 0.7), "solo": M.motif(2, 1.0)}
    lead_inst = {"doowop": "sax", "crooner": "brass", "soul": "sax", "disco": "strings", "rock": "lead", "country": "steel"}[genre]
    solo_inst = {"doowop": "sax", "crooner": "sax", "soul": "organ", "disco": "sax", "rock": "lead", "country": "fiddle"}[genre]
    swing = genre in ("crooner", "country", "doowop")
    t0 = 1.0
    for si, (name, prog) in enumerate(sections):
        cbars = [((key + d), q) for d, q in prog]
        for b, (root, q) in enumerate(cbars):
            bt = t0 + b * bar
            ch = chord_notes(root, q, key + 12)
            last = (name == "outro" and b == len(cbars) - 1)
            arrange(genre, parts, r, bt, beat, root, q, ch, name, b, last, key)
        # melody, 2 bars at a time
        if name in ("verse", "chorus", "solo"):
            for b in range(0, len(cbars), 2):
                mo = motifs[name] if (b // 2) % 2 == 0 else alt[name]
                if b >= len(cbars) - 2 and name != "solo":
                    mo = motifs[name]
                center = key + (24 if name == "chorus" else 19)
                notes = M.realize(mo, cbars[b:b + 2], t0 + b * bar, beat, center, cadence=(b >= len(cbars) - 2))
                inst = solo_inst if name == "solo" else lead_inst
                prev = None
                for at, d, p in notes:
                    if swing and abs((at - t0) / beat % 1 - 0.5) < 1e-3:
                        at += beat / 6
                    sl = prev if (prev is not None and r.random() < 0.3 and abs(prev - p) <= 4) else None
                    add(parts["lead"], play(inst, p, d * 0.95, sl), at)
                    if genre == "doowop" and name == "chorus":
                        add(parts["pad"], choir(p - 12, d, 0.03, "ah"), at)
                    prev = p
        t0 += len(cbars) * bar
    # ending: hold the tonic
    tonic = chord_notes(key, "maj" if scale is MAJOR else "min", key + 12)
    for p in tonic:
        add(parts["pad"], ml.strings(p, 2.5 * beat * 2, 0.04), t0)
    add(parts["bass"], ubass(key - 12, 2.0, 0.3), t0)
    mix = (parts["drums"] * 0.5 + parts["bass"] * 1.0 + parts["comp"] * 0.8 + parts["lead"] * 1.0 + parts["pad"] * 0.8)
    mix = mix[:int((t0 + 3.0) * SR)]
    wet = {"doowop": 0.32, "crooner": 0.28, "soul": 0.2, "disco": 0.22, "rock": 0.15, "country": 0.25}[genre]
    mix = reverb(mix, 1.8, wet, 5000)
    fade = int(1.2 * SR); mix[-fade:] *= np.linspace(1, 0, fade)
    return master(mix)

def play(inst, p, d, slide=None):
    if inst == "sax": return sax(p, d, 0.11, slide)
    if inst == "brass": return brass(p, d, 0.1) + brass(p - 12, d, 0.04)
    if inst == "strings": return ml.strings(p, d + 0.15, 0.09) + ml.strings(p + 12, d + 0.15, 0.04)
    if inst == "lead": return lead_gtr(p, d, 0.06, 2 if slide is not None else 0)
    if inst == "steel": return steel(p, d + 0.1, 0.12, (p - 2) if slide is not None else None)
    if inst == "fiddle": return fiddle(p, d, 0.09, (p - 1) if slide is not None else None)
    if inst == "organ": return organ(p, d, 0.07)
    return ml.pluck(p, d, 0.1)

def arrange(genre, P, r, bt, beat, root, q, ch, sec, b, last, key):
    D, B, C, PAD = P["drums"], P["bass"], P["comp"], P["pad"]
    quiet = sec in ("intro", "outro") or (sec == "verse" and b < 2)
    br = key - 12 + (root - key) % 12
    if genre == "doowop":
        # 12/8: piano triplets, upright bass, brushes, "ooh" backing
        for k in range(12):
            if k % 3 == 0 and k: pass
            for p in ch[:3]:
                add(C, ml.piano(p, beat / 3 * 0.9, 0.035 if k % 3 == 0 else 0.022), bt + k * beat / 3)
        for k, iv in enumerate([0, 4 if "maj" in q or q == "7" else 3, 7, 9 if k else 7]):
            add(B, ubass(br + iv, beat * 0.9, 0.3), bt + k * beat)
        for k in (1, 3):
            add(D, brush(0.18), bt + k * beat); add(D, snare(0.06), bt + k * beat)
        add(D, kick(0.25), bt)
        if not quiet:
            for p in ch[:3]:
                add(PAD, choir(p, 4 * beat, 0.022), bt)
    elif genre == "crooner":
        # walking bass, ride + brushes, piano comping on the "and", brass pads on choruses
        walk = [br, br + QUAL[q][1], br + 7, br + (r.choice([5, 10, 9]))]
        for k in range(4):
            add(B, ubass(walk[k], beat * 0.95, 0.32), bt + k * beat)
        for h in (0, 1, 1 + 2 / 3, 2, 3, 3 + 2 / 3):
            add(D, ride(0.05), bt + h * beat)
        for k in (1, 3):
            add(D, brush(0.12), bt + k * beat)
        for h in ([1 + 2 / 3, 3] if b % 2 else [0, 2 + 2 / 3]):
            for p in ch: add(C, ml.piano(p, beat * 0.6, 0.03), bt + h * beat)
        if sec in ("chorus", "solo", "outro"):
            for p in ch: add(PAD, ml.strings(p, 4 * beat, 0.025), bt)
            if b % 2 == 1:
                for p in ch: add(C, brass(p, beat * 0.5, 0.035), bt + 3.5 * beat)
    elif genre == "soul":
        for p in ch: add(PAD, organ(p, 4 * beat, 0.02), bt)
        pat = [(0, 0), (0.75, 0), (1.5, 12), (2, 7), (2.75, 10), (3.5, 0)]
        for at, iv in pat:
            add(B, ebass(br + iv, beat * 0.45, 0.3), bt + at * beat)
        for h in (0, 1.75, 2.5):
            add(D, kick(0.5, True), bt + h * beat)
        for k in (1, 3): add(D, snare(0.32), bt + k * beat)
        for k in range(8): add(D, hat(0.06), bt + k * beat / 2)
        if not quiet:
            for k in (1, 3): add(D, tamb(0.05), bt + k * beat)
        for k in range(4):
            add(C, twang(ch[1] + 12, 0.12, 0.04), bt + (k + 0.5) * beat)
        if sec == "chorus" and b % 2 == 1:
            for p in ch[:3]: add(C, brass(p + 12, beat * 0.4, 0.04), bt + 3.5 * beat)
    elif genre == "disco":
        for k in range(4):
            add(D, kick(0.55, True), bt + k * beat)
            add(D, hat(0.07, True), bt + (k + 0.5) * beat)
        for k in (1, 3): add(D, clap(0.22), bt + k * beat); add(D, snare(0.12), bt + k * beat)
        for k in range(16): add(D, hat(0.03), bt + k * beat / 4)
        for k in range(8):
            add(B, ebass(br + (12 if k % 2 else 0), beat * 0.42, 0.28), bt + k * beat / 2)
        for k in range(8):
            if k % 2 == 1 or r.random() < 0.3:
                for p in ch: add(C, clav(p, beat * 0.3, 0.025), bt + k * beat / 2)
        if not quiet:
            for p in ch: add(PAD, ml.strings(p, 4 * beat, 0.03), bt)
            if sec == "chorus":
                for k in (0, 2):
                    for p in ch: add(PAD, ml.strings(p + 12, 0.4, 0.04), bt + (k + 1.5) * beat)
    elif genre == "rock":
        palm = sec == "verse"
        for k in range(8):
            add(C, dist_gtr([br + 12, br + 19], beat * 0.48 if palm else beat * 0.5, 0.05, palm), bt + k * beat / 2)
            add(B, ebass(br, beat * 0.45, 0.25), bt + k * beat / 2)
        for h in (0, 2, 2.5):
            add(D, kick(0.55, True), bt + h * beat)
        for k in (1, 3): add(D, snare(0.42, 210), bt + k * beat)
        for k in range(8): add(D, hat(0.08, sec == "chorus"), bt + k * beat / 2)
        if b == 0 and sec in ("chorus", "solo"):
            add(D, hat(0.2, True), bt)
    elif genre == "country":
        # boom-chick: bass on 1 and 3 (root, fifth), snare brush + strum on 2 and 4
        fifth = br + 7 if br + 7 < key + 2 else br - 5
        add(B, ubass(br, beat * 0.9, 0.34), bt)
        add(B, ubass(fifth, beat * 0.9, 0.3), bt + 2 * beat)
        if b % 2 == 1:  # walk-up into the next bar
            add(B, ubass(fifth + 2 if fifth < br else br + 4, beat * 0.45, 0.22), bt + 3.5 * beat)
        for k in (1, 3):
            add(C, strum(ch, beat * 0.5, 0.045), bt + k * beat)
            add(D, brush(0.14, 0.12), bt + k * beat)
            add(D, snare(0.05, 220), bt + k * beat)
        for k in (0, 2):
            add(C, strum(ch, beat * 0.4, 0.025, up=True), bt + (k + 0.5) * beat)
        if not quiet and r.random() < 0.5:
            # honky-tonk piano fills
            for k in (1.5, 2.5, 3.5):
                add(C, hpiano(ch[r.integers(len(ch))] + 12, beat * 0.4, 0.05), bt + k * beat)
        if sec in ("chorus", "solo") and b % 4 == 3:
            add(C, twang(ch[-1] + 12, 0.25, 0.05), bt + 3 * beat); add(C, twang(ch[0] + 12, 0.4, 0.05), bt + 3.5 * beat)
    if last:
        add(D, ride(0.08) if genre in ("crooner", "doowop", "country") else hat(0.15, True), bt + 4 * beat)

def master(x):
    x = hp(x, 35)
    x = x / (np.percentile(np.abs(x), 99.7) + 1e-9) * 0.7
    return np.tanh(x * 1.1) * 0.85

# ------------------------------------------------------------------ voice
_k = None
def voice(text, v="am_adam", spd=1.0, semi=0.0, strength=1):
    global _k
    from kokoro_onnx import Kokoro
    import accent
    if _k is None:
        _k = Kokoro("/tmp/tts/kokoro-v1.0.onnx", "/tmp/tts/voices-v1.0.bin")
    t = accent.slang(text, strength)
    ph = _k.tokenizer.phonemize(t.replace("...", ", "), "en-us")
    if strength >= 0:
        ph = accent.ny_accent(ph, strength)
    s, sr = _k.create(ph, voice=v, speed=spd, is_phonemes=True)
    rate = 2 ** (semi / 12.0)
    # resample to SR with the pitch shift
    n = int(len(s) * SR / sr / rate)
    y = np.interp(np.linspace(0, len(s) - 1, n), np.arange(len(s)), s)
    y = bp(y, 200, 5000)  # AM-radio voice
    return y / (np.abs(y).max() + 1e-9) * 0.8

def sil(d): return np.zeros(int(d * SR))

# ------------------------------------------------------------------ stations
STATIONS = {
    "doowop": {"call": "WDOO", "dj": ("am_echo", 1.05, 0.0, 1), "songs": [
        ("Fire Escape Serenade", "The Velvetones"), ("Stoop Light Romance", "Little Vinnie & The Corsairs"), ("Coney Island Moon", "The Starlettes")],
        "breaks": ["W-D-O-O, eighty-eight point nine, Stoop Sounds. That was {prev}. Here comes {next}.",
                   "You're listening to Stoop Sounds. Harmony on every corner, baby. Next up, {next}.",
                   "Eighty-eight nine, W-D-O-O. If you're on a stoop tonight, turn it up. This is {next}."]},
    "crooner": {"call": "WCRN", "dj": ("am_onyx", 0.92, -1.0, 1), "songs": [
        ("Last Call at the Copper Room", "Tommy Bellanova & His Orchestra"), ("Moonlight on Mulberry", "Dean Carroway"), ("You Never Called Me Back", "Lou Marchetti")],
        "breaks": ["Ninety-two seven, The Lounge. That was {prev}. Pour yourself something nice. Here's {next}.",
                   "W-C-R-N, the music your father danced to, and he was a hell of a dancer. Next, {next}.",
                   "The Lounge, ninety-two seven. Dim the lights. This is {next}."]},
    "soul": {"call": "WSOL", "dj": ("am_michael", 1.08, 0.5, 0), "songs": [
        ("Flatbush Avenue Strut", "The Gravesend Revue"), ("Don't Make Me Wait", "Gloria Haynes & The Velvet Band"), ("Saturday at the Savoy", "The Kingsland Five")],
        "breaks": ["Soul Express, ninety-six three! That was {prev}. Keep it moving, here's {next}!",
                   "W-S-O-L, the hottest sound in the five boroughs. Here comes {next}.",
                   "Ninety-six three, Soul Express. All aboard. This one's {next}."]},
    "disco": {"call": "WGLT", "dj": ("af_nicole", 1.05, 0.0, 1), "songs": [
        ("Mirror Ball Mama", "The Sequin Sisters"), ("Night Shift Lover", "Donna Day"), ("Platform Shoes", "The Bensonhurst Disco Orchestra")],
        "breaks": ["Glitter one-oh-one! That was {prev}. Don't you dare sit down. Here's {next}.",
                   "W-G-L-T, Glitter one-oh-one, keeping the dance floor hot. Next up, {next}.",
                   "It's Saturday night somewhere, Brooklyn. Glitter one-oh-one. This is {next}."]},
    "rock": {"call": "WRCK", "dj": ("am_puck", 1.0, -0.5, 2), "songs": [
        ("Brooklyn Bridge Burning", "Iron Canarsie"), ("Subway Rat", "The Gowanus Kings"), ("Midnight on the BQE", "Steel Pier")],
        "breaks": ["One-oh-four three, The Rock. That was {prev}. Loud enough? No? Here's {next}.",
                   "W-R-C-K. If your mother hates it, we play it. This is {next}.",
                   "The Rock, one-oh-four three. Crank it. {next}."]},
    "country": {"call": "WTWG", "dj": ("am_adam", 0.95, -1.0, -1), "songs": [
        ("Jukebox in the Rain", "Hank Delaney & The Drifting Rangers"), ("Lonesome Interstate", "Wade Colter"), ("Two Steps From Heartache", "Luanne Pritchett"),
        ("Honky-Tonk Saturday Night", "Hank Delaney & The Drifting Rangers")],
        "breaks": ["You're tuned to W-T-W-G, ninety-nine one, Twang Country, the only country station east of the Hudson. That was {prev}. Here's {next}.",
                   "Ninety-nine one, Twang Country. Pour one for the truckers on the Turnpike tonight. This is {next}.",
                   "W-T-W-G. Yes, Brooklyn, there's a country station. Y'all hush now. Here's {next}."]},
}

TALK = [
    ("SID", "You're on Brooklyn After Dark, go ahead caller."),
    ("CALLER1", "Sid, the garbage strike. I got bags up to my second-floor window. Who do I call?"),
    ("SID", "Call your councilman. Then call his mother. She's the one who'll get it done."),
    ("SID", "Next caller, Bay Ridge, you're on the air."),
    ("CALLER2", "Sid, I gotta say, the Mets bullpen, it's a crime. A crime!"),
    ("SID", "Sir, I've seen crimes. Believe me, a bullpen is not a crime."),
    ("AD", "Kowal Brothers Auto Salvage, on Kingsland Avenue. We crush it, you forget it. Cash paid, no questions asked."),
    ("SID", "Lines are open. Brooklyn, what's eating you tonight?"),
    ("CALLER3", "Sid, my neighbor's kid. Sharp suit, new car every month, and he's twenty-two. What does he do?"),
    ("SID", "Ma'am, in this borough? Don't ask. I'm serious. Don't ask."),
    ("SID", "Canarsie, you're on Brooklyn After Dark."),
    ("CALLER4", "Yeah, Sid, the El train over Pike Avenue. Every four minutes my dishes are dancing. My wife says it's like living in a maraca."),
    ("SID", "Buy plastic dishes. Next."),
    ("AD", "Rocco's Pizzeria, on Crescent Avenue. Best slice on the avenue. Don't let nobody tell you different."),
    ("CALLER2", "Sid, it's me again. About the bullpen."),
    ("SID", "Sir, you get one call a night. Like in jail. Goodnight."),
]
TALK_CAST = {"SID": ("am_echo", 0.98, -1.5, 2), "CALLER1": ("af_sarah", 1.05, 0.5, 2), "CALLER2": ("am_puck", 1.1, 0.0, 2),
             "CALLER3": ("af_bella", 1.0, 0.0, 1), "CALLER4": ("am_fenrir", 0.95, -1.0, 2), "AD": ("am_michael", 1.1, 0.0, 1)}

def save_station(name, x, segs):
    x = x / (np.abs(x).max() + 1e-9) * 0.89
    (x * 32767).astype(np.int16).tofile("/tmp/r.raw")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "/tmp/r.raw",
                    "-c:a", "libvorbis", "-q:a", "3", f"{OUT}/{name}.ogg"], check=True)
    print(name, round(len(x) / SR, 1), "s", len(segs), "segments", flush=True)

def build_station(sid):
    S = STATIONS[sid]
    seed = int(hashlib.md5(sid.encode()).hexdigest()[:6], 16)
    v = S["dj"]
    chunks, segs, t = [], [], 0.0
    songs = S["songs"]
    for i, (title, artist) in enumerate(songs):
        prev = songs[i - 1] if i else songs[-1]
        line = S["breaks"][i % len(S["breaks"])].format(prev=f"{prev[0]} by {prev[1]}", next=f"{title} by {artist}")
        dj = np.concatenate([sil(0.4), voice(line, *v), sil(0.5)])
        chunks.append(dj); segs.append({"t": round(t, 2), "title": S["call"] + " - DJ"}); t += len(dj) / SR
        s = song(sid, seed + i * 101) * 0.95
        chunks.append(s); segs.append({"t": round(t, 2), "title": f"\"{title}\" - {artist}"}); t += len(s) / SR
    x = np.concatenate(chunks)
    save_station(sid, x, segs)
    return {"file": f"res://audio/radio/{sid}.ogg", "length": round(len(x) / SR, 2), "segments": segs}

def build_talk():
    chunks, segs, t = [], [], 0.0
    chunks.append(np.concatenate([voice("W-B-R-K, one-oh-seven five, Brooklyn News Talk. This is Brooklyn After Dark, with Sid Pomeranz.", "am_michael", 1.1, 0.0, 1), sil(0.6)]))
    for who, line in TALK:
        y = voice(line, *TALK_CAST[who])
        if who.startswith("CALLER"):
            y = bp(y, 400, 3000) * 1.2  # telephone
        chunks.append(np.concatenate([y, sil(0.45 if who != "AD" else 0.9)]))
    x = np.concatenate(chunks)
    segs = [{"t": 0.0, "title": "\"Brooklyn After Dark\" with Sid Pomeranz"}]
    save_station("talk", x, segs)
    return {"file": "res://audio/radio/talk.ogg", "length": round(len(x) / SR, 2), "segments": segs}

if __name__ == "__main__":
    want = sys.argv[1:] or list(STATIONS) + ["talk"]
    man_p = f"{OUT}/stations.json"
    man = json.load(open(man_p)) if os.path.exists(man_p) else {}
    for sid in want:
        man[sid] = build_talk() if sid == "talk" else build_station(sid)
        json.dump(man, open(man_p, "w"), indent=1)
