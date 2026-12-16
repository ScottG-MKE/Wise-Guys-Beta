"""Procedural, tileable PBR textures for Wise Guys (albedo + normal + roughness packed).
Writes res://textures/<name>_albedo.png and <name>_nrm.png (RGB normal, A roughness)."""
import numpy as np
from PIL import Image
OUT = "/home/user/mib/textures"
rng = np.random.default_rng(1967)
N = 1024

def tile_noise(n, freq, octaves=4, seed=0):
    """Tileable value noise via FFT-filtered white noise."""
    r = np.random.default_rng(seed)
    out = np.zeros((n, n))
    amp = 1.0
    for o in range(octaves):
        w = r.standard_normal((n, n))
        f = np.fft.fft2(w)
        ky = np.fft.fftfreq(n)[:, None]; kx = np.fft.fftfreq(n)[None, :]
        k = np.sqrt(kx ** 2 + ky ** 2)
        fc = freq * (2 ** o) / n
        f *= np.exp(-(k / fc) ** 2)
        layer = np.real(np.fft.ifft2(f))
        layer = (layer - layer.mean()) / (layer.std() + 1e-9)
        out += layer * amp
        amp *= 0.5
    out = (out - out.min()) / (out.max() - out.min())
    return out

def normal_from_height(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nrm = np.stack([-gx, gy, np.ones_like(h)], -1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    return nrm

def save(name, albedo, height, rough, strength=4.0):
    a = np.clip(albedo * 255, 0, 255).astype(np.uint8)
    Image.fromarray(a).save(f"{OUT}/{name}_albedo.png")
    nrm = normal_from_height(height, strength)
    nr = np.concatenate([(nrm * 0.5 + 0.5), rough[..., None]], -1)
    Image.fromarray(np.clip(nr * 255, 0, 255).astype(np.uint8), "RGBA").save(f"{OUT}/{name}_nrm.png")
    print(name)

yy, xx = np.mgrid[0:N, 0:N] / N

# ---------------------------------------------------------------- brick (0.8 m tile, 10 courses, 4 bricks)
def brick(name, base, mortar_col, var=0.12, seed=1):
    courses, per = 12, 4
    row = np.floor(yy * courses)
    off = (row % 2) * 0.5
    bx = (xx * per + off)
    col_id = np.floor(bx) % per
    fy = (yy * courses) % 1.0; fx = bx % 1.0
    mort_y = 0.13; mort_x = 0.035
    edge = np.minimum(np.minimum(fy, 1 - fy) / mort_y, np.minimum(fx, 1 - fx) / mort_x)
    is_brick = np.clip((edge - 0.5) * 4, 0, 1)
    r = np.random.default_rng(seed)
    tint = r.normal(0, var, (courses, per, 3)); lum = r.normal(0, var * 0.9, (courses, per))
    burnt = (r.random((courses, per)) < 0.12) * 0.35
    ri = row.astype(int) % courses; ci = col_id.astype(int)
    bcol = np.array(base)[None, None, :] * (1 + tint[ri, ci] * 0.5 + lum[ri, ci][..., None] - burnt[ri, ci][..., None])
    n1 = tile_noise(N, 40, 4, seed + 1); n2 = tile_noise(N, 6, 3, seed + 2)
    bcol *= (0.85 + 0.3 * n1)[..., None]
    mort = np.array(mortar_col)[None, None, :] * (0.8 + 0.4 * tile_noise(N, 60, 2, seed + 3))[..., None]
    alb = bcol * is_brick[..., None] + mort * (1 - is_brick[..., None])
    grime = np.clip(n2 * 1.4 - 0.4, 0, 1)
    alb *= (1 - grime * 0.25)[..., None]
    height = is_brick * 0.8 + n1 * 0.15 * is_brick + tile_noise(N, 90, 2, seed + 4) * 0.05
    rough = 0.82 + 0.1 * n1 - (1 - is_brick) * -0.05
    save(name, alb, height, rough, 3.0)

brick("brick_red", [0.55, 0.24, 0.17], [0.62, 0.6, 0.55], seed=1)
brick("brick_brown", [0.42, 0.27, 0.2], [0.55, 0.52, 0.48], seed=5)
brick("brick_tan", [0.66, 0.52, 0.38], [0.6, 0.58, 0.54], 0.08, seed=9)

# ---------------------------------------------------------------- brownstone ashlar (2.4 m tile, 8 courses)
def ashlar(name, base, seed=3):
    courses, per = 8, 4
    row = np.floor(yy * courses); off = (row % 2) * 0.5
    bx = xx * per + off
    fy = (yy * courses) % 1.0; fx = bx % 1.0
    edge = np.minimum(np.minimum(fy, 1 - fy) / 0.03, np.minimum(fx, 1 - fx) / 0.012)
    stone = np.clip((edge - 0.5) * 3, 0, 1)
    n1 = tile_noise(N, 12, 5, seed); n2 = tile_noise(N, 70, 3, seed + 1)
    r = np.random.default_rng(seed)
    lum = r.normal(0, 0.06, (courses, per))
    ri = row.astype(int) % courses; ci = (np.floor(bx) % per).astype(int)
    alb = np.array(base)[None, None, :] * (0.8 + 0.35 * n1 + 0.1 * n2 + lum[ri, ci])[..., None]
    alb *= (0.75 + 0.25 * stone)[..., None]
    height = stone * 0.6 + n1 * 0.3 + n2 * 0.1
    save(name, alb, height, 0.88 + 0.08 * n2, 2.5)

ashlar("brownstone", [0.4, 0.28, 0.21])
ashlar("limestone", [0.72, 0.68, 0.6], seed=7)

# ---------------------------------------------------------------- concrete sidewalk (3 m tile, 2x2 slabs)
n1 = tile_noise(N, 20, 5, 11); n2 = tile_noise(N, 120, 2, 12); n3 = tile_noise(N, 4, 3, 13)
fx = (xx * 2) % 1.0; fy = (yy * 2) % 1.0
joint = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
j = np.clip(joint / 0.006, 0, 1)
alb = np.array([0.56, 0.55, 0.52])[None, None, :] * (0.8 + 0.25 * n1 + 0.1 * n2 - 0.15 * np.clip(n3 * 1.5 - 0.6, 0, 1))[..., None]
gum = (np.random.default_rng(3).random((N, N)) < 0.0004).astype(float)
from scipy.ndimage import maximum_filter, gaussian_filter
gum = maximum_filter(gum, 5)
alb = alb * (1 - gum[..., None] * 0.5)
alb *= (0.6 + 0.4 * j)[..., None]
save("sidewalk", alb, j * 0.5 + n2 * 0.2 + n1 * 0.1 + gum * 0.1, 0.9 - 0.15 * np.clip(n3 - 0.5, 0, 1), 2.5)

# ---------------------------------------------------------------- asphalt (8 m tile) with cracks and patches
n1 = tile_noise(N, 200, 2, 21); n2 = tile_noise(N, 10, 4, 22); n3 = tile_noise(N, 3, 3, 23)
agg = (np.random.default_rng(5).random((N, N)) < 0.08) * np.random.default_rng(6).random((N, N))
alb = np.array([0.17, 0.17, 0.175])[None, None, :] * (0.75 + 0.35 * n1 + 0.25 * n2 + agg * 0.5)[..., None]
patch = np.clip((n3 - 0.62) * 12, 0, 1)
alb = alb * (1 - patch[..., None] * 0.35)
crack = np.zeros((N, N))
r = np.random.default_rng(9)
for c in range(28):
    p = r.random(2) * N; ang = r.random() * 6.28
    for s in range(r.integers(40, 160)):
        ang += r.normal(0, 0.35)
        p = (p + [np.cos(ang) * 2.2, np.sin(ang) * 2.2]) % N
        crack[int(p[1]), int(p[0])] = 1
crack = gaussian_filter(maximum_filter(crack, 2), 0.7); crack = np.clip(crack * 3, 0, 1)
alb = alb * (1 - crack[..., None] * 0.6)
rough = 0.9 - patch * 0.1 - n2 * 0.08
save("asphalt", alb, n1 * 0.3 + agg * 0.3 - crack * 0.8 + n2 * 0.2, rough, 3.0)

# ---------------------------------------------------------------- tarmac / concrete apron (airport, lots)
alb = np.array([0.42, 0.41, 0.39])[None, None, :] * (0.8 + 0.2 * n2 + 0.08 * n1)[..., None]
fx = (xx * 1) % 1.0
alb *= (0.7 + 0.3 * np.clip(np.minimum(fx, 1 - fx) / 0.004, 0, 1))[..., None]
save("concrete", alb, n1 * 0.2 + n2 * 0.2, 0.85 + 0.05 * n1, 2.0)
