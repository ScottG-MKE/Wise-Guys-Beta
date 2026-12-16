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

