"""Wise Guys action score: cinematic orchestral cues for fights and chases (original).
combat.ogg  - D minor, 138 bpm, driving string ostinato, brass, timpani and war drums (loops)
chase.ogg   - E minor, 150 bpm, lighter, pizzicato and snare (loops), used for heat without gunfire
"""
import numpy as np
import musiclib as ml
from musiclib import SR, f, lp, hp, T, env, add, saw, reverb, strings, horn, timp, roll, save, noise_hit
rng = np.random.default_rng(5)

def spic(m, d, vol=0.06):
    """Short, bowed spiccato string note (section of 3, detuned)."""
    t = T(d); y = sum(saw(f(m) * (1 + dd), t + 0.002 * k, 16) for k, dd in enumerate((-0.003, 0, 0.004)))
    return lp(y, 3000) * env(len(t), 0.006, d * 0.5) * vol

def pizz(m, d=0.4, vol=0.1):
    return ml.pluck(m, d, vol, 0.7)

def taiko(vol=0.6):
    t = T(1.0); fr = 55 + 40 * np.exp(-t * 18)
    y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t * 4) + lp(rng.standard_normal(len(t)), 300) * np.exp(-t * 20) * 0.5
    return y * vol

def snare_roll(d, vol=0.12):
    out = np.zeros(int((d + 0.3) * SR)); k = 0
    while k * 0.045 < d:
        add(out, noise_hit(0.08, 1800, 40, vol * (0.3 + 0.7 * k * 0.045 / d)), k * 0.045); k += 1
    return out

def brass_stab(notes, d, vol=0.1):
    out = 0
    for m in notes: out = out + horn(m, d, vol) + horn(m + 12, d, vol * 0.4)
    return out

def cue(name, key, bpm, prog, mel, bars_per=4, light=False):
    B = 60.0 / bpm; bar = 4 * B
    nbar = len(prog) * bars_per
    L = nbar * bar
    mix = np.zeros(int((L + 4) * SR))
    for i, (r, q) in enumerate(prog):
        ch = [key + r + x for x in ((0, 3, 7) if q == "m" else (0, 4, 7))]
        for bb in range(bars_per):
            at = (i * bars_per + bb) * bar
            sec = (i * bars_per + bb) // 8  # 0 build, 1 full, 2 peak
            # ostinato 16ths on low strings (accent pattern 3+3+2)
            for k in range(16):
                acc = 1.0 if k % 8 in (0, 3, 6) else 0.55
                n = ch[0] - 12 + (12 if k % 8 == 6 else 0)
                if light:
                    if k % 2 == 0: add(mix, pizz(n + 12, 0.3, 0.09 * acc), at + k * B / 4)
                else:
                    add(mix, spic(n, B / 4 * 0.9, 0.05 * acc), at + k * B / 4)
                    if sec >= 1: add(mix, spic(n + 12, B / 4 * 0.9, 0.03 * acc), at + k * B / 4)
            # drums
            for k in (0, 1.5, 3) if not light else (0, 2):
                add(mix, taiko(0.5 if k == 0 else 0.35), at + k * B)
            if sec >= 1 or light:
                for k in (1, 3): add(mix, noise_hit(0.15, 1500, 25, 0.14), at + k * B)
            if bb == bars_per - 1 and i % 2 == 1:
                add(mix, snare_roll(B * 2, 0.1), at + 2 * B)
            # timpani on the downbeat
            add(mix, timp(ch[0] - 12 if ch[0] > 45 else ch[0], 1.2, 0.35), at)
            # brass stabs and pads
            if not light and sec >= 1:
                add(mix, brass_stab(ch, B * 0.6, 0.07), at + 2.5 * B)
            for m in ch:
                add(mix, strings(m, bar + 0.2, 0.035 if sec == 0 else 0.05), at)
    # melody in horns / high strings over the second half
    pos = L / 2
    for m, beats in mel:
        if pos + beats * B > L - 0.1: break
        add(mix, horn(m, beats * B * 0.98, 0.11), pos); add(mix, strings(m + 12, beats * B, 0.06), pos)
        pos += beats * B
    mix = reverb(mix, 2.4, 0.28, 5000)
    save(name, mix, loop=True)

# D minor: i - VI - III - VII, then iv - v - VI - V
cue("combat", 50, 138, [(0, "m"), (-4, "m" if False else "M"), (3, "M"), (-2, "M"), (5, "m"), (7, "m"), (-4, "M"), (7, "M")],
    [(74, 2), (72, 1), (70, 1), (69, 3), (65, 1), (67, 2), (69, 2), (70, 4), (72, 2), (74, 2), (76, 2), (77, 2), (76, 3), (73, 1), (74, 4)])
cue("chase", 52, 150, [(0, "m"), (-4, "M"), (-2, "M"), (0, "m"), (5, "m"), (-4, "M"), (-5, "M"), (-1, "M")],
    [(71, 1), (74, 1), (76, 2), (74, 1), (71, 1), (69, 2), (67, 2), (69, 2), (71, 4)], light=True)
