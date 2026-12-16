"""v0.6 interior textures: checker vinyl, oak planks, linoleum, 70s wallpaper, wood paneling, subway tile, carpet."""
import numpy as np
exec(open("/home/user/tools/gen_textures.py").read().split("# ---------------------------------------------------------------- brick")[0])
n1 = tile_noise(N, 6, 5, 21); n2 = tile_noise(N, 40, 3, 22); n3 = tile_noise(N, 3, 3, 23); grit = tile_noise(N, 300, 1, 24)

# red/white checker vinyl, 4x4 tiles per tile, scuffed and waxed
cx = np.floor(xx * 4); cy = np.floor(yy * 4)
chk = ((cx + cy) % 2)[..., None]
alb = chk * np.array([0.86, 0.83, 0.76]) + (1 - chk) * np.array([0.62, 0.1, 0.08])
fx = (xx * 4) % 1; fy = (yy * 4) % 1
seam = (np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) < 0.012)
alb *= (0.85 + 0.12 * n1 + 0.05 * grit)[..., None]
alb *= np.where(seam, 0.55, 1.0)[..., None]
save("floor_checker", alb, 0.5 - seam * 0.5 + grit * 0.05, 0.25 + 0.3 * n1 + 0.2 * grit, 1.5)

# oak planks
rows = 8
ry = np.floor(yy * rows); fy = (yy * rows) % 1
off = (np.sin(ry * 12.9898) * 43758.5453) % 1
fx = (xx * 1.5 + off) % 1
gap = (fy < 0.03) | (fx < 0.006)
grain = np.sin((xx * 60 + n2 * 4 + ry * 3.1) * 2 * np.pi) * 0.5 + 0.5
tone = 0.75 + 0.25 * ((np.sin(ry * 7.3 + np.floor(xx * 1.5 + off) * 3.7) * 0.5 + 0.5))
alb = np.array([0.42, 0.26, 0.14])[None, None, :] * (tone * (0.8 + 0.2 * grain) * (0.85 + 0.15 * n1))[..., None]
alb *= np.where(gap, 0.35, 1.0)[..., None]
save("floor_wood", alb, 0.6 - gap * 0.6 + grain * 0.1, 0.45 + 0.2 * n1, 2.0)

# beige linoleum with flecks
fl = (grit > 0.82)[..., None]
alb = np.array([0.72, 0.68, 0.58]) * (0.88 + 0.1 * n1)[..., None]
alb = alb * (1 - fl * 0.5) + fl * np.array([0.35, 0.3, 0.25]) * 0.5
save("floor_lino", alb, 0.5 + grit * 0.05, 0.4 + 0.2 * n1, 1.0)

# 70s wallpaper: mustard/brown vertical stripes with a repeating flower motif
fx = (xx * 6) % 1
stripe = (np.abs(fx - 0.5) < 0.18)[..., None]
px = (xx * 6) % 1 - 0.5; py = (yy * 6) % 1 - 0.5
r = np.sqrt(px ** 2 + py ** 2); a = np.arctan2(py, px)
petal = (r < 0.22 + 0.08 * np.cos(a * 5)) & (r > 0.05)
alb = np.where(stripe, np.array([0.72, 0.55, 0.22]), np.array([0.5, 0.33, 0.16]))
alb = np.where(petal[..., None], np.array([0.85, 0.7, 0.42]), alb)
alb *= (0.9 + 0.08 * n1 - 0.1 * np.clip(n3 - 0.7, 0, 1))[..., None]
save("wall_paper", alb, 0.5 + petal * 0.05, 0.8 + 0 * n1, 1.0)

# dark wood paneling with V grooves
fx = (xx * 5) % 1
groove = (np.abs(fx - 0.5) > 0.47)
grain = np.sin((yy * 30 + n2 * 3 + np.floor(xx * 5) * 2.3) * 2 * np.pi) * 0.5 + 0.5
alb = np.array([0.3, 0.18, 0.1])[None, None, :] * (0.75 + 0.25 * grain)[..., None] * (0.85 + 0.15 * n1)[..., None]
alb *= np.where(groove, 0.4, 1.0)[..., None]
save("wall_panel", alb, 0.6 - groove * 0.6 + grain * 0.05, 0.4 + 0.1 * n1, 2.0)

# white subway tile, running bond, grubby grout
rows = 12
ry = np.floor(yy * rows); fy = (yy * rows) % 1
fx = (xx * 6 + (ry % 2) * 0.5) % 1
grout = (fy < 0.07) | (fx < 0.035)
alb = np.where(grout[..., None], np.array([0.55, 0.53, 0.48]), np.array([0.9, 0.9, 0.86]) * (0.93 + 0.07 * n1)[..., None])
save("wall_tile", alb, np.where(grout, 0.0, 0.7 + 0.3 * np.sin(fy * np.pi)), np.where(grout, 0.9, 0.15), 2.0)

# burgundy carpet
alb = np.array([0.38, 0.08, 0.08]) * (0.7 + 0.3 * grit + 0.12 * n1)[..., None]
save("carpet", alb, grit * 0.4, 0.95 + 0 * grit, 1.5)
print("ok")
