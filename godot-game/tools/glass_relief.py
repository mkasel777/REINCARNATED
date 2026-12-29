# Reads the stained-glass pictures and works out what each window is made of: where the lead runs, which pane is which, where leads are soldered.
# Run by Blender's python: Blender -b --factory-startup -P tools/glass_relief.py -- <folder with pictures> <folder for results> <share> <of how many>
# For every picture: name.png  the panes' colours, carried on under the lead
#                    name_l.png red = distance to the lead's edge (128 = on it, 8 steps a dot, brighter = glass), green and blue = the pane's own numbers, alpha = solder at the joints
import sys, os, numpy as np, bpy
def load(p):
    im = bpy.data.images.load(p); im.colorspace_settings.name = 'Non-Color'; w, h = im.size; a = np.empty(w*h*4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(h, w, 4)[..., :3]
def save(p, a):
    h, w = a.shape[:2]; im = bpy.data.images.new('x', w, h, alpha=True); im.colorspace_settings.name = 'Non-Color'; im.alpha_mode = 'CHANNEL_PACKED'; b = np.ones((h, w, 4), np.float32); b[..., :a.shape[2]] = a; im.pixels.foreach_set(b.ravel()); im.filepath_raw = p; im.file_format = 'PNG'; im.save(); bpy.data.images.remove(im)
def shift(a, y, x, fill):
    r = np.full_like(a, fill); h, w = a.shape[:2]; r[max(0, y):h+min(0, y), max(0, x):w+min(0, x)] = a[max(0, -y):h-max(0, y), max(0, -x):w-max(0, x)]; return r
def nearest(m):                     # for every dot: the closest dot where m is true, and how far
    h, w = m.shape; yy, xx = np.mgrid[0:h, 0:w].astype(np.int32); sy = np.where(m, yy, -9999); sx = np.where(m, xx, -9999); best = np.where(m, 0, 1 << 29).astype(np.int64)
    for s in (32, 16, 8, 4, 2, 1, 1):
        for dy in (-s, 0, s):
            for dx in (-s, 0, s):
                if dy or dx:
                    ty, tx = shift(sy, dy, dx, -9999), shift(sx, dy, dx, -9999); d = (ty-yy).astype(np.int64)**2+(tx-xx).astype(np.int64)**2; d[ty < 0] = 1 << 29; k = d < best; best[k] = d[k]; sy[k] = ty[k]; sx[k] = tx[k]
    return np.sqrt(best.astype(np.float64)).astype(np.float32), np.clip(sy, 0, h-1), np.clip(sx, 0, w-1)
def grow(a):                        # twice the size, smoothly
    for ax in (0, 1):
        f = np.take(a, np.minimum(np.arange(a.shape[ax])+1, a.shape[ax]-1), ax); g = np.take(a, np.maximum(np.arange(a.shape[ax])-1, 0), ax); lo, hi = .75*a+.25*g, .75*a+.25*f
        a = np.stack([lo, hi], ax+1).reshape([d*2 if i == ax else d for i, d in enumerate(a.shape)])
    return a
def box(a, r, f):
    for ax in (0, 1):
        o = a
        for s in range(1, r+1): o = f(o, np.take(a, np.clip(np.arange(a.shape[ax])+s, 0, a.shape[ax]-1), ax)); o = f(o, np.take(a, np.clip(np.arange(a.shape[ax])-s, 0, a.shape[ax]-1), ax))
        a = o
    return a
def soft(a): 
    for ax in (0, 1): a = (np.take(a, np.minimum(np.arange(a.shape[ax])+1, a.shape[ax]-1), ax)+2*a+np.take(a, np.maximum(np.arange(a.shape[ax])-1, 0), ax))/4
    return a
LEAD, SOFT = 2.5, 3.0                # half the width of the lead, and how much corners are rounded, in dots at double size
def blur(a):
    k = np.exp(-.5*(np.arange(-8, 9)/SOFT)**2); k /= k.sum()
    for ax in (0, 1): a = sum(w*np.take(a, np.clip(np.arange(a.shape[ax])+i-8, 0, a.shape[ax]-1), ax) for i, w in enumerate(k.astype(np.float32)))
    return a
def smooth(lab):                    # panes with clean curved edges, and how far each dot is from the nearest edge
    n = lab.max()+1; pair = set()
    for ax, s in ((0, 1), (1, 1), (0, 9), (1, 9)):
        a = np.moveaxis(lab, ax, 0); q = a[:-s].astype(np.int64)*n+a[s:]; q = np.unique(q[a[:-s] != a[s:]]); pair.update((int(v//n), int(v % n)) for v in q)
    side = {}
    for x, y in pair: side.setdefault(x, set()).add(y); side.setdefault(y, set()).add(x)
    dye = np.zeros(n, np.int32)      # neighbours never share a dye, so each dye can be blurred on its own
    for x in sorted(side, key=lambda v: -len(side[v])):
        used = {dye[y] for y in side[x]}; c = 1
        while c in used: c += 1
        dye[x] = c
    one = np.zeros(lab.shape, np.float32); two = one.copy(); who = np.zeros(lab.shape, np.int32); D = dye[lab]
    for c in np.unique(D):
        v = blur((D == c).astype(np.float32)); up = v > one; two = np.where(up, one, np.maximum(two, v)); who = np.where(up, c, who); one = np.where(up, v, one)
    new = D != who; _, y, x = nearest(~new); lab = lab[y, x]       # dots that changed hands join the closest dot that did not
    e = np.zeros(lab.shape, bool)
    for ax in (0, 1): q = lab != np.roll(lab, 1, ax); q[(0,) if ax == 0 else (slice(None), 0)] = False; e |= q
    far, _, _ = nearest(e) if e.any() else (np.full(lab.shape, 99., np.float32), 0, 0)
    m = np.clip(one-two, 0, .999); near = np.sqrt(np.maximum(0, -np.pi/4*np.log(np.maximum(1-m*m, 1e-6))))*SOFT*1.4142     # how far from a straight edge gives this much difference
    k = np.clip((far-3.0)/3.0, 0, 1); return lab, (near*(1-k)+far*k).astype(np.float32)
half = lambda a: (a[::2, ::2]+a[1::2, ::2]+a[::2, 1::2]+a[1::2, 1::2])/4
def label(m):                       # joined-up areas, by rows of runs
    h, w = m.shape; up = []; lab = np.zeros((h, w), np.int32); old = []
    def root(i):
        while up[i] != i: up[i] = up[up[i]]; i = up[i]
        return i
    for y in range(h):
        d = np.flatnonzero(np.diff(np.concatenate(([0], m[y].astype(np.int8), [0])))); new = []; j = 0
        for a, b in zip(d[::2], d[1::2]):
            me_ = len(up); up.append(me_)
            while j < len(old) and old[j][1] <= a: j += 1
            q = j
            while q < len(old) and old[q][0] < b: up[root(old[q][2])] = root(me_); q += 1
            lab[y, a:b] = me_; new.append((a, b, me_))
        old = new
    return np.array([root(i) for i in range(len(up))] or [0], np.int32)[lab]
if __name__ == '__main__': src, out, me, all_ = sys.argv[sys.argv.index('--')+1:]; me, all_ = int(me), int(all_)
for n in sorted(os.listdir(src))[me::all_] if __name__ == '__main__' else []:
    if not n.endswith('.png'): continue
    c = grow(load(os.path.join(src, n))); h, w = c.shape[:2]; v = c.max(-1)
    wide = box(box(v, 5, np.maximum), 5, np.minimum); lead = (v < wide*.66) | (v < .10)      # thin and darker than what lies on both sides
    near = sum(shift(lead.astype(np.int8), y, x, 1) for y in (-1, 0, 1) for x in (-1, 0, 1)); lead = (lead & (near > 3)) | (near > 6)
    glass = ~lead; lab = label(glass); size = np.bincount(lab[glass], minlength=lab.max()+1); tiny = glass & (size[lab] < 40); lead |= tiny; glass = ~lead
    if not glass.any(): continue
    _, gy, gx = nearest(glass); lab, d = smooth(lab[gy, gx]); dist = d-LEAD; dl = d
    inner = glass & (dl > 6); _, iy, ix = nearest(inner | (glass & (size[np.where(glass, lab, 0)] < 160))); col = np.where((dl > 6)[..., None] & glass[..., None], c, c[iy, ix])
    same = lab[iy, ix] == lab; col = np.where(same[..., None], col, c[gy, gx]); r = np.random.default_rng(len(n)*7+w); a, b = r.random(lab.max()+2), r.random(lab.max()+2)
    kinds = np.zeros((h, w), np.int8); q = [shift(lab, y*7, x*7, -1) for y, x in ((0, 1), (0, -1), (1, 0), (-1, 0), (.8, .8), (-.8, .8), (.8, -.8), (-.8, -.8)) for y, x in [(round(y), round(x))]]
    s = np.sort(np.stack(q), 0); kinds = 1+(np.diff(s, axis=0) != 0).sum(0); knot = (d < LEAD) & (kinds >= 3); dk, _, _ = nearest(knot) if knot.any() else (np.full((h, w), 99., np.float32), 0, 0)
    save(os.path.join(out, n), half(col)); save(os.path.join(out, n[:-4]+'_l.png'), np.stack([half(np.clip(.5+dist*4/255, 0, 1)), a[lab][::2, ::2].astype(np.float32), b[lab][::2, ::2].astype(np.float32), half(np.clip(1-dk/9, 0, 1))], -1)); print('PANES', n, w, h, len(np.unique(lab)), 'lead %.2f' % lead.mean(), flush=True)
