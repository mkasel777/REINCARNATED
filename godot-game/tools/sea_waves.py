# A square of wind sea that repeats without a seam: thousands of random waves (a wind spectrum), crests sharpened as real ones are.
# Blender -b --factory-startup -P tools/sea_waves.py -- <out.raw>, then Godot -s tools/sea_waves.gd -- <out.raw>. R, G: slope; B: height; A: slope squared, for what mipmaps lose.
import sys, numpy as np
N = 512; r = np.random.default_rng(11); k = np.fft.fftfreq(N, 1 / N); kx, ky = np.meshgrid(k, k); K = np.hypot(kx, ky); K[0, 0] = 1
c = (kx * 0.8 + ky * 0.6) / K                                  # with the wind, or across it
amp = K ** -1.95 * np.exp(-(4.5 / K) ** 4) * np.exp(-(K / 95) ** 2) * (0.22 + 0.78 * np.abs(c) ** 2.2); amp[0, 0] = 0
F = amp * (r.normal(size=(N, N)) + 1j * r.normal(size=(N, N))); back = lambda f: np.real(np.fft.ifft2(f))
h = back(F); dx = back(-1j * kx / K * F); dy = back(-1j * ky / K * F); w = 2 * np.pi / N
s = np.sqrt(np.mean(back(1j * kx * F) ** 2 + back(1j * ky * F) ** 2)); h, dx, dy = (v / s for v in (h, dx, dy))      # overall slope 1 in a square 2 pi wide
def at(a, x, y):
    i, j = np.floor(x).astype(int), np.floor(y).astype(int); u, v = x - i, y - j; g = lambda p, q: a[q % N, p % N]
    return (g(i, j) * (1 - u) + g(i + 1, j) * u) * (1 - v) + (g(i, j + 1) * (1 - u) + g(i + 1, j + 1) * u) * v
X, Y = np.meshgrid(np.arange(N, dtype=float), np.arange(N, dtype=float)); x, y = X, Y; CHOP = 0.42
for _ in range(12): x, y = 0.5 * x + 0.5 * (X + CHOP * at(dx, x, y) / w), 0.5 * y + 0.5 * (Y + CHOP * at(dy, x, y) / w)
H = at(h, x, y); f = np.fft.fft2(H) * np.exp(-(K / 130) ** 4); H = back(f); sx = back(1j * kx * f); sy = back(1j * ky * f); q = np.sqrt(np.mean(sx ** 2 + sy ** 2)); sx /= q; sy /= q
np.stack([sx, sy, np.clip(0.5 + H / H.std() / 6, 0, 1), sx ** 2 + sy ** 2], -1).astype('<f2').tofile(sys.argv[sys.argv.index('--') + 1]); print('SEA', np.abs(sx).max(), H.std())
