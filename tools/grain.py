"""Paints the small repeating surface textures: leather grain, woven wool, skin pores, and soft blotches.
Red and green are the slope, blue the height. python grain.py <folder>"""
import sys, zlib, struct
from multiprocessing import Pool
import numpy as np
N = 1024
def save(path, a):
    px = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); raw = np.concatenate([np.zeros((N, 1), np.uint8), px.reshape(N, -1)], 1).tobytes()
    chunk = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
def cells(n, seed, jitter=.9):
    r = np.random.default_rng(seed); pts = r.random((n, n, 2)) * jitter + (1 - jitter) / 2
    g = (np.arange(N) + .5) / N * n; X, Y = np.meshgrid(g, g); I, K = X.astype(int), Y.astype(int); a = np.full((N, N), 9.); b = a.copy()
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            q = pts[(K + dy) % n, (I + dx) % n]; d = np.hypot(I + dx + q[..., 0] - X, K + dy + q[..., 1] - Y); b = np.where(d < a, a, np.minimum(b, d)); a = np.minimum(a, d)
    return a, b
def fbm(seed, base, octaves=5, fall=.55, stretch=(1, 1)):
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N) * N; fx, fy = np.meshgrid(f * stretch[0], f * stretch[1]); k = np.hypot(fx, fy); out = np.zeros((N, N))
    for o in range(octaves):
        c = base * 2 ** o; s = np.fft.ifft2(np.fft.fft2(r.normal(size=(N, N))) * np.exp(-((k - c) / (c * .45)) ** 2)).real; out += s / s.std() * fall ** o
    out /= out.std(); return np.clip(.5 + out * .2, 0, 1)
def pack(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    return np.stack([.5 - gx * .5, .5 - gy * .5, h], -1)
def make(what):
    folder = sys.argv[1]
    if what == "leather":
        a, b = cells(56, 1); c, d = cells(23, 2); h = np.clip((b - a) * 2.6, 0, 1) ** .6 * .6 + np.clip((d - c) * 3.5, 0, 1) ** .5 * .28 + fbm(3, 30, 4) * .2; save(folder + "/grain_leather.png", pack(h / h.max(), 3.2))
    if what == "wool":
        y, x = np.mgrid[0:N, 0:N] / N * 2 * np.pi; w = .5 + .5 * np.sin((x + y) * 30 + (fbm(5, 40, 3) - .5) * 2.2); t = .5 + .5 * np.sin((x - y) * 60); h = w * .6 + w * t * .25 + fbm(6, 90, 3) * .35; save(folder + "/grain_wool.png", pack(h / h.max(), 1.6))
    if what == "pores":
        a, b = cells(64, 7); c, d = cells(30, 8, .95); pit = np.exp(-(a / .20) ** 2) * (np.random.default_rng(1).random((64, 64)).repeat(16, 0).repeat(16, 1) * .7 + .3); lines = np.clip((d - c) * 5, 0, 1) ** .5; h = 1 - pit * .45 - (1 - lines) * .20 - fbm(9, 60, 3) * .15; save(folder + "/skin_pores.png", pack(np.clip(h, 0, 1), 2.4))
    if what == "blotch":
        a, b, c = fbm(11, 3, 6), fbm(12, 9, 5), fbm(13, 4, 5, stretch=(1, .3)); save(folder + "/skin_blotch.png", np.stack([a, b, c], -1))
if __name__ == "__main__":
    with Pool(4) as p: p.map(make, ["leather", "wool", "pores", "blotch"])
