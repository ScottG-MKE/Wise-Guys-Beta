"""More v0.4 textures: aluminum/asbestos siding, asphalt shingles, roll-down gate, painted wood."""
import numpy as np
exec(open("/home/user/tools/gen_textures.py").read().split("# ---------------------------------------------------------------- brick")[0])
n1 = tile_noise(N, 6, 5, 11); n2 = tile_noise(N, 40, 3, 12); n3 = tile_noise(N, 3, 3, 13)

# siding: 12 clapboards per 2.4 m tile, each board shadows the one below
boards = 12
fy = (yy * boards) % 1.0
lip = np.clip(fy / 0.08, 0, 1)
height = fy * 0.6 + (1 - lip) * 0.4
grime = 0.85 + 0.15 * n1 - 0.08 * np.clip(n3 - 0.6, 0, 1)
alb = np.ones((N, N, 3)) * (0.9 * grime)[..., None]
alb *= (0.72 + 0.28 * lip)[..., None]
alb *= (0.97 + 0.03 * n2)[..., None]
save("siding", alb, height + n2 * 0.05, 0.55 + 0.2 * n1, 3.0)

# asphalt shingles: staggered tabs, gritty
rows = 16
ry = np.floor(yy * rows); fy = (yy * rows) % 1.0
fx = (xx * 6 + (ry % 2) * 0.5) % 1.0
gap = (np.minimum(fx, 1 - fx) < 0.02) & (fy > 0.45)
grit = tile_noise(N, 300, 1, 14)
alb = np.array([0.24, 0.22, 0.21])[None, None, :] * (0.75 + 0.35 * grit + 0.15 * n1)[..., None]
alb *= np.where(gap, 0.5, 1.0)[..., None] * (0.8 + 0.2 * fy)[..., None]
save("shingle", alb, fy * 0.5 + grit * 0.3 - gap * 0.4, 0.9 + 0.05 * grit, 3.0)

# corrugated roll-down security gate
fy = (yy * 40) % 1.0
prof = np.sin(fy * 2 * np.pi) * 0.5 + 0.5
rust = np.clip(n1 * 1.6 - 0.9, 0, 1) * np.clip(yy * 1.2, 0, 1)
alb = np.array([0.55, 0.56, 0.57])[None, None, :] * (0.6 + 0.4 * prof)[..., None]
alb = alb * (1 - rust[..., None]) + np.array([0.35, 0.2, 0.1]) * rust[..., None]
save("gate", alb, prof, 0.45 + 0.4 * rust, 2.0)
