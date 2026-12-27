"""Paints the strips that haircuts are made of (tools/Strips.cs): straight locks, springy curls, and the felted rope of a
loc. Each picture holds eight, root at the top, from dense to a few stray hairs.
Red: a random value per hair. Green: how near the front of the lock it lies. Blue: which way it leans. Alpha: coverage.
Run with Blender's Python: python strips.py <folder>"""
import os, sys, zlib, struct
from multiprocessing import Pool
import numpy as np

W, H, CELLS = 2048, 2048, 8
cw = W // CELLS
t = (np.arange(H) + .5) / H
xs = np.arange(cw) + .5
# hairs, how far they gather toward the tip, waviness, how uneven the ends are
STRAIGHT = [(150, .30, .5, .16), (130, .45, .8, .22), (105, .55, 1.0, .28), (78, .50, 1.2, .34), (58, .60, 1.4, .40), (38, .45, 1.8, .45), (20, .30, 2.4, .5), (9, .10, 3.4, .5)]
# hairs, how many share a curl, how wide the curls are, how many turns
CURL = [(120, 10, .20, 6), (105, 9, .20, 7), (90, 9, .19, 7), (72, 8, .18, 8), (54, 7, .17, 8), (38, 6, .16, 9), (22, 4, .15, 9), (10, 2, .14, 10)]


class Cell:
    def __init__(self):
        self.col = np.zeros((H, cw, 4), np.float32); self.col[..., 0] = .5; self.col[..., 2] = .5

    def hair(self, x, half, end, ident, front, lean):
        """One hair along x(t), in pixels, over what is there already. front and lean may vary along it."""
        d = np.abs(xs[None, :] - x[:, None]); half = np.maximum(half, 1e-3)
        a = np.clip(half[:, None] + .5 - d, 0, 1) * np.clip((end - t) * H / 3, 0, 1)[:, None]
        round_ = np.clip((xs[None, :] - x[:, None]) / np.maximum(half[:, None], .5), -1, 1)
        for k, v in ((0, ident), (1, np.broadcast_to(front, (H,))[:, None]), (2, np.clip(.5 + lean[:, None] + round_ * .10, 0, 1))):
            self.col[..., k] += (v - self.col[..., k]) * a
        self.col[..., 3] = a + self.col[..., 3] * (1 - a)

    def done(self):
        """Bleeds colour sideways into the gaps, so smaller versions of the picture don't darken at the edges."""
        col = self.col; rgb, w = col[..., :3] * col[..., 3:4], col[..., 3:4].copy()
        for s in (1, 2, 4, 8, 16):
            rgb = rgb + .5 * (np.roll(rgb, s, 1) + np.roll(rgb, -s, 1)); w = w + .5 * (np.roll(w, s, 1) + np.roll(w, -s, 1))
        col[..., :3] = np.where(col[..., 3:4] > .02, col[..., :3], np.where(w > 1e-3, rgb / np.maximum(w, 1e-4), .5))
        return col


def straight(c):
    count, gather, wave, ragged = STRAIGHT[c]; rng = np.random.default_rng(7 + c); cell = Cell(); groups = max(3, count // 14)
    gx = rng.uniform(.14, .86, groups); gp = rng.uniform(0, 6.28, groups); ge = 1 - ragged * rng.uniform(0, .7, groups)
    for z in np.sort(rng.random(count)):                                        # back to front
        x0 = rng.uniform(.06, .94); g = int(np.argmin(np.abs(gx - x0) + rng.uniform(0, .12, groups))); end = np.clip(ge[g] - ragged * rng.uniform(-.15, .45), .35, .995)
        x = x0 + (gx[g] - x0) * gather * rng.uniform(.6, 1.2) * np.clip(t / end, 0, 1) ** 1.2
        x = .5 + (x - .5) * (1 - .30 * t)
        x += wave * (.010 * np.sin(gp[g] + t * 7.5) + .004 * np.sin(rng.uniform(0, 6.28) + t * rng.uniform(9, 19))) * np.minimum(1, t * 3)
        x = np.clip(x, .02, .98) * cw
        cell.hair(x, rng.uniform(.75, 1.35) * (1 - .65 * np.clip((t / end - .55) / .45, 0, 1)), end, rng.random(), z, np.gradient(x) * 1.4)
    return cell.done()


def curl(c):
    count, share, wide, turns = CURL[c]; rng = np.random.default_rng(70 + c); cell = Cell(); groups = max(3, count // share)
    gx = rng.uniform(.22, .78, groups); gp = rng.uniform(0, 6.28, groups); gt = turns * rng.uniform(.75, 1.25, groups); gw = wide * rng.uniform(.7, 1.15, groups); ge = 1 - .22 * rng.uniform(0, 1, groups); gz = rng.random(groups)
    for g in np.argsort(gz):
        for _ in range(count // groups):
            end = np.clip(ge[g] - rng.uniform(-.02, .16), .4, .995); loose = 1 + .25 * rng.normal(); ph = gp[g] + rng.normal() * .32; a = ph + 6.283 * gt[g] * t * (1 + .02 * rng.normal())
            x = gx[g] + rng.normal() * .028 + gw[g] * loose * np.sin(a) * np.clip(t * 9, .1, 1) + .03 * np.sin(t * 5 + gp[g] * 3)
            x = np.clip(x, .02, .98) * cw; near = np.cos(a)                     # the near side of each turn is lit, the far side is behind
            cell.hair(x, rng.uniform(.9, 1.5) * (1 - .5 * np.clip((t / end - .7) / .3, 0, 1)), end, rng.random(), np.clip(.25 + .3 * gz[g] + .4 * near, 0, 1), np.clip(np.gradient(x) * .16, -.45, .45))
    return cell.done()


def rope(c):
    rng = np.random.default_rng(700 + c); cell = Cell(); body = 760
    edge = lambda k: .5 + (.5 - .07 - .012 * np.sin(t * 40 + c * 2 + k) - .010 * np.sin(t * 97 + k * 3)) * np.where(k > 0, 1, -1)
    for i in range(body + 60):
        stray = i >= body; slope = rng.uniform(.12, .34) * (1 if rng.random() < .85 else -1); start = rng.uniform(-.1, 1); long_ = rng.uniform(.03, .09) if not stray else rng.uniform(.010, .030)
        s = (t - start) / long_; x = rng.uniform(.0, 1.0) + slope * (s - .5) * 2
        if stray: x = .5 + rng.choice([-1, 1]) * (.40 + .08 * np.sin(np.clip(s, 0, 1) * 3.14))
        inside = (s > 0) & (s < 1) & (x > (.02 if stray else .08)) & (x < (.98 if stray else .92))
        half = np.where(inside, (rng.uniform(.8, 1.5) if stray else rng.uniform(1.2, 2.8)) * np.sin(np.clip(s, 0, 1) * 3.14) ** .4, -.6)
        d = np.abs(xs[None, :] - x[:, None] * cw); a = np.clip(half[:, None] + .5 - d, 0, 1); ident = rng.random(); z = rng.uniform(.30, 1)
        for k, v in ((0, ident), (1, z), (2, np.clip(.5 + slope * 1.2, 0, 1))): cell.col[..., k] += (v - cell.col[..., k]) * a
        cell.col[..., 3] = a + cell.col[..., 3] * (1 - a)
    # Solid underneath, so no light shows through.
    lo, hi = edge(0) * cw, edge(1) * cw; solid = np.clip(np.minimum(xs[None, :] - lo[:, None], hi[:, None] - xs[None, :]) + .5, 0, 1) * np.clip((1 - t) * 60, 0, 1)[:, None]; a = cell.col[..., 3:4]
    cell.col[..., :3] = cell.col[..., :3] * a + np.array([.35, .22, .5]) * (1 - a); cell.col[..., 3] = np.maximum(cell.col[..., 3], solid)
    return cell.done()


def paint(job): return globals()[job[0]](job[1])


def save(path, cells):
    px = (np.clip(np.concatenate(cells, 1), 0, 1) * 255 + .5).astype(np.uint8); raw = np.concatenate([np.zeros((H, 1), np.uint8), px.reshape(H, -1)], 1).tobytes()
    chunk = lambda n, d: struct.pack(">I", len(d)) + n + d + struct.pack(">I", zlib.crc32(n + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    kinds = ("straight", "curl", "rope")
    with Pool(6) as pool:
        out = pool.map(paint, [(k, c) for k in kinds for c in range(CELLS)], 1)
    for i, k in enumerate(kinds):
        save(os.path.join(sys.argv[1], "strip_%s.png" % k), out[i * CELLS:(i + 1) * CELLS])
