import numpy as np, subprocess, os
from scipy.signal import fftconvolve, butter, sosfilt
SR = 32000; OUT = "/home/user/mib/audio/music"; os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
def f(m): return 440.0 * 2 ** ((m - 69) / 12)
def lp(x, fc, o=2): return sosfilt(butter(o, fc, 'low', fs=SR, output='sos'), x)
def hp(x, fc, o=2): return sosfilt(butter(o, fc, 'high', fs=SR, output='sos'), x)
def T(d): return np.arange(int(d * SR)) / SR
def env(n, a, r, sus=1.0):
    e = np.ones(n) * sus; ai = max(1, int(a * SR)); ri = max(1, min(n, int(r * SR)))
    e[:ai] = np.linspace(0, sus, ai)[:n] if ai <= n else np.linspace(0, sus, ai)[:n]
    e[-ri:] *= np.linspace(1, 0, ri); return e
def add(buf, x, at):
    i = int(at * SR); j = min(len(buf), i + len(x))
    if j > i: buf[i:j] += x[:j - i]
def saw(fr, t, nh=14, det=0.0):
    y = np.zeros_like(t)
    for h in range(1, nh + 1):
        if fr * h > SR / 2.2: break
        y += np.sin(2 * np.pi * fr * h * t * (1 + det)) / h
    return y
def strings(m, d, vol=0.12):
    t = T(d); y = sum(saw(f(m), t + 0.003 * k, det=dd) for k, dd in enumerate([-0.004, 0, 0.0045]))
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t)
    y = saw(f(m), t * vib) * 0.4 + y * 0.6
    return lp(y, 2600) * env(len(t), 0.35, 0.5) * vol
def pluck(m, d=0.6, vol=0.2, bright=1.0):
    t = T(d); y = np.zeros_like(t)
    for h in range(1, 12):
        y += np.sin(2 * np.pi * f(m) * h * t) * np.exp(-t * (6 + h * 3 / bright)) / h ** 1.1
    return y * vol * env(len(t), 0.002, 0.05)
def mandolin(m, d, vol=0.16):
    out = np.zeros(int(d * SR) + SR)
    step = 1 / 13.0; k = 0
    while k * step < d:
        a = 0.75 + 0.25 * (k % 2)
        add(out, pluck(m, 0.25, vol * a, 1.6) + pluck(m + 0.08, 0.25, vol * a * 0.6, 1.6), k * step); k += 1
    return out
def accordion(m, d, vol=0.07):
    t = T(d); y = 0
    for dt in (0, 0.0035):
        ph = 2 * np.pi * f(m) * (1 + dt) * t
        y = y + np.sign(np.sin(ph)) * 0.5 + saw(f(m) * (1 + dt), t, 10) * 0.6
    return lp(y, 2200) * env(len(t), 0.04, 0.08) * vol
def timp(m, d=1.4, vol=0.5):
    t = T(d); fr = f(m) * (1 + 0.08 * np.exp(-t * 20))
    y = np.sin(2 * np.pi * np.cumsum(fr) / SR) * np.exp(-t * 2.5) + 0.5 * np.sin(2 * np.pi * np.cumsum(fr * 1.5) / SR) * np.exp(-t * 4)
    y += lp(rng.standard_normal(len(t)), 600) * np.exp(-t * 30) * 0.4
    return y * vol
def roll(m, d, vol=0.3):
    out = np.zeros(int(d * SR) + 2 * SR); k = 0
    while k * 0.06 < d:
        add(out, timp(m, 0.6, vol * (0.3 + 0.7 * k * 0.06 / d)), k * 0.06); k += 1
    return out
def horn(m, d, vol=0.1):
    t = T(d); y = saw(f(m), t, 8); y = lp(y, 1100) * (0.6 + 0.4 * env(len(t), 0.2, 0.3)) + lp(y, 2400) * 0.25 * env(len(t), 0.25, 0.3)
    return y * env(len(t), 0.12, 0.4) * vol
def piano(m, d=1.6, vol=0.14):
    t = T(d); y = np.zeros_like(t)
    for h, a in enumerate([1, 0.5, 0.3, 0.18, 0.1, 0.06], 1):
        y += a * np.sin(2 * np.pi * f(m) * h * 1.0006 ** h * t) * np.exp(-t * (1.6 + h * 0.9))
    return y * vol * env(len(t), 0.003, 0.1)
def vibes(m, d=1.5, vol=0.11):
    t = T(d); y = (np.sin(2 * np.pi * f(m) * t) + 0.2 * np.sin(2 * np.pi * f(m) * 4 * t) * np.exp(-t * 6)) * np.exp(-t * 2.2)
    return y * (1 + 0.25 * np.sin(2 * np.pi * 5.5 * t)) * vol
def noise_hit(d, fc, decay, vol):
    t = T(d); return hp(rng.standard_normal(len(t)), fc) * np.exp(-t * decay) * vol
def bass(m, d, vol=0.3):
    t = T(d); y = np.sin(2 * np.pi * f(m) * t) + 0.3 * np.sin(4 * np.pi * f(m) * t)
    return y * np.exp(-t * 2.5) * vol * env(len(t), 0.005, 0.05)
def reverb(x, secs=2.2, wet=0.3, fc=4000):
    n = int(secs * SR); t = np.arange(n) / SR
    ir = lp(rng.standard_normal(n), fc) * np.exp(-t * 6.9 / secs); ir[:int(0.02 * SR)] = 0
    w = fftconvolve(x, ir)[:len(x)]; w /= (np.abs(w).max() + 1e-9)
    return x * (1 - wet) + w * wet * np.abs(x).max()
def save(name, x, loop=False):
    x = x / (np.abs(x).max() + 1e-9) * 0.89
    if loop:  # crossfade the tail into the head for a seamless loop
        n = int(1.5 * SR); x[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n); x = x[:-n]
    st = np.stack([x, np.roll(x, 240) * 0.96], 1)
    (st * 32767).astype(np.int16).tofile("/tmp/m.raw")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "/tmp/m.raw", "-c:a", "libvorbis", "-q:a", "5", f"{OUT}/{name}.ogg"], check=True)
    print(name, round(len(x) / SR, 1), "s")

# ---- 1. Act intro: "La Famiglia" A minor waltz, 3/4 at 84 bpm --------------------
B = 60 / 84; bar = 3 * B
prog = [("Am", 57, [57, 60, 64]), ("Dm", 50, [53, 57, 62]), ("E", 52, [56, 59, 64]), ("Am", 57, [57, 60, 64]),
        ("F", 53, [57, 60, 65]), ("Dm", 50, [53, 57, 62]), ("E", 52, [56, 59, 62]), ("Am", 45, [57, 60, 64])]
mel = [(76, 2), (74, 1), (72, 2), (71, 1), (69, 3), (64, 3), (65, 2), (69, 1), (74, 2), (72, 1), (71, 3), (68, 3),
       (72, 2), (71, 1), (69, 2), (64, 1), (65, 2), (74, 1), (72, 2), (71, 1), (71, 2), (68, 1), (69, 3), (69, 3)]
L = 4 * bar + len(prog) * bar * 2 + 6
mix = np.zeros(int(L * SR) + 4 * SR)
add(mix, roll(33, 3 * bar), 0)                     # timpani swell on low A
add(mix, strings(45, 4 * bar, 0.14) + strings(52, 4 * bar, 0.1), 0)
add(mix, horn(57, 2 * bar, 0.12), 2 * bar); add(mix, horn(64, 2 * bar, 0.09), 2 * bar)
t0 = 4 * bar
for rep in range(2):
    for i, (_, root, ch) in enumerate(prog):
        at = t0 + (rep * len(prog) + i) * bar
        add(mix, timp(root - 12 if root > 48 else root, 1.2, 0.35 if i % 4 == 0 else 0.22), at)
        add(mix, pluck(root - 12, 1.0, 0.3, 0.6), at)
        for b in (1, 2):
            for n in ch: add(mix, pluck(n, 0.4, 0.07, 0.9), at + b * B)
        for n in ch: add(mix, strings(n, bar + 0.2, 0.07 + 0.04 * rep), at)
    pos = t0 + rep * len(prog) * bar
    for m, beats in mel:
        add(mix, mandolin(m + 12 * (rep == 0) - 0, beats * B * 0.97, 0.13 if rep == 0 else 0.1), pos)
        if rep == 1:
            add(mix, strings(m, beats * B + 0.1, 0.1) + strings(m - 12, beats * B + 0.1, 0.06), pos)
        pos += beats * B
end = t0 + 2 * len(prog) * bar
add(mix, roll(33, 2 * B, 0.35), end - 2 * B)
for x in (timp(33, 3.5, 0.7), strings(45, 4.5, 0.16), strings(57, 4.5, 0.12), strings(64, 4.5, 0.1), horn(45, 4.5, 0.12)): add(mix, x, end)
save("act_intro", reverb(mix, 2.8, 0.35))

# ---- 2. Evergreen Lounge: slow swing, F major, 112 bpm ------------------------
B = 60 / 112; sw = B * 2 / 3
chords = [(53, [57, 60, 64]), (50, [53, 57, 60]), (55, [58, 62, 65]), (48, [52, 55, 58])] * 2 + [(53, [57, 60, 64]), (58, [62, 65, 69]), (55, [58, 62, 65]), (48, [52, 55, 58])] * 2
tune = [72, 69, 67, 65, 69, 72, 74, 72, 70, 67, 65, 62, 64, 67, 70, 69]
mix = np.zeros(int(len(chords) * 4 * B * SR) + 3 * SR)
for i, (r, ch) in enumerate(chords):
    at = i * 4 * B
    for k, bn in enumerate([r, r + 4, r + 7, r + 9 if k != 3 else r + 5][:4] if False else [r, r + 7, r + 12, r + 7]):
        add(mix, bass(bn - 12, B * 0.95, 0.32), at + k * B)
    for k in range(4):
        add(mix, noise_hit(0.12, 6000, 40, 0.05 if k % 2 else 0.03), at + k * B)
        add(mix, noise_hit(0.08, 7000, 60, 0.025), at + k * B + sw)
    for k in (1, 3):
        for n in ch: add(mix, piano(n, 0.5, 0.05), at + k * B + (0.0 if k == 1 else sw))
    m1 = tune[(i * 2) % len(tune)]; m2 = tune[(i * 2 + 1) % len(tune)]
    add(mix, vibes(m1, 1.8), at); add(mix, vibes(m2, 1.8), at + 2 * B + sw * 0.5)
save("lounge", reverb(lp(mix, 6000), 1.6, 0.22), loop=True)

# ---- 3. Rocco's: tarantella, D minor, 6/8 ---------------------------------------
B8 = 60 / 140 / 2 * 2 / 1.5  # eighth note
bar = 6 * B8
prog = [(50, [53, 57, 62]), (50, [53, 57, 62]), (45, [49, 52, 57]), (50, [53, 57, 62]), (55, [58, 62, 67]), (50, [53, 57, 62]), (45, [49, 52, 55]), (50, [53, 57, 62])] * 2
riff = [74, 73, 74, 76, 74, 72, 70, 69, 70, 72, 70, 69, 67, 69, 70, 69, 67, 65, 64, 65, 67, 69, 67, 65, 69, 70, 72, 74, 76, 77, 76, 74, 73, 74, 76, 73, 74, 69, 65, 62, 64, 65, 67, 69, 70, 69, 67, 65]
mix = np.zeros(int(len(prog) * bar * SR) + 3 * SR)
for i, (r, ch) in enumerate(prog):
    at = i * bar
    add(mix, pluck(r - 12, 0.4, 0.28, 0.6), at); add(mix, pluck(r - 5, 0.4, 0.22, 0.6), at + 3 * B8)
    for k in (1, 2, 4, 5):
        for n in ch: add(mix, accordion(n, B8 * 0.6, 0.03), at + k * B8)
    for k in range(6):
        add(mix, noise_hit(0.1, 5000, 35, 0.06 if k in (0, 3) else 0.03), at + k * B8)
    for k in range(6):
        m = riff[(i * 6 + k) % len(riff)]
        add(mix, pluck(m, 0.35, 0.12, 1.4) + pluck(m + 0.07, 0.35, 0.06, 1.4), at + k * B8)
        if i >= 8: add(mix, accordion(m, B8 * 0.9, 0.035), at + k * B8)
save("pizzeria", reverb(mix, 1.0, 0.15), loop=True)

# ---- 4. Goldstar Jewelers: soft piano + strings, Eb major, slow --------------------
B = 60 / 66
prog = [(51, [55, 58, 63, 67]), (48, [51, 55, 58, 62]), (44, [48, 51, 55, 60]), (46, [50, 53, 58, 62])] * 2
mel = [79, 77, 75, 74, 75, 72, 70, 74]
mix = np.zeros(int(len(prog) * 4 * B * SR) + 4 * SR)
for i, (r, ch) in enumerate(prog):
    at = i * 4 * B
    add(mix, piano(r - 12, 3.0, 0.16), at)
    for k, n in enumerate(ch): add(mix, piano(n, 2.5, 0.07), at + k * B * 0.5)
    for n in ch[:3]: add(mix, strings(n, 4 * B + 0.4, 0.04), at)
    add(mix, piano(mel[i % len(mel)] - 12 * (i >= 4), 3.0, 0.11), at + 2 * B)
save("jeweler", reverb(mix, 2.4, 0.3), loop=True)
