"""Shared kit for environment concept scenes: textures, stained glass, geometry, render + pixel finish."""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, 'tex'); OUT = os.path.join(HERE, 'renders')
PI = math.pi
def rgb(h): return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)], np.float32)

# ---------------------------------------------------------------- noise / images
def vnoise(H, W, cy, cx, rng):
    g = rng.random((cy, cx)).astype(np.float32)
    y = np.arange(H)*cy/H; x = np.arange(W)*cx/W
    y0 = y.astype(int); x0 = x.astype(int)
    fy = (y-y0); fx = (x-x0); fy = (fy*fy*(3-2*fy))[:, None]; fx = (fx*fx*(3-2*fx))[None]
    y1 = (y0+1) % cy; x1 = (x0+1) % cx
    a = g[y0][:, x0]; b = g[y0][:, x1]; c = g[y1][:, x0]; d = g[y1][:, x1]
    return ((a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy).astype(np.float32)
def fbm(H, W=None, base=4, octv=5, seed=0):
    W = W or H; rng = np.random.default_rng(seed); o = 0; amp = 1; t = 0
    for i in range(octv):
        c = base*2**i
        if c > min(H, W): break
        o = o+amp*vnoise(H, W, c, c, rng); t += amp; amp *= .55
    return o/t
def to_image(name, arr, alpha=None):
    """arr: HxWx3 display colour, row 0 = bottom"""
    H, W = arr.shape[:2]; a = np.ones((H, W, 4), np.float32); a[..., :3] = np.clip(arr, 0, 1)
    if alpha is not None: a[..., 3] = alpha
    im = bpy.data.images.new(name, W, H, alpha=alpha is not None)
    im.pixels.foreach_set(a.ravel()); im.update(); im.pack(); return im
def lerp(a, b, t): return a+(b-a)*t[..., None]

def tex_blocks(c1, c2, mortar, rows=4, cols=2, S=256, seed=1, jitter=.16):
    rng = np.random.default_rng(seed); n = fbm(S, base=4, seed=seed); n2 = fbm(S, base=16, octv=4, seed=seed+9)
    y, x = np.mgrid[0:S, 0:S]/S; r = (y*rows).astype(int); xs = x*cols+(r % 2)*.5; c = xs.astype(int) % cols
    v = rng.random((rows, cols))[r, c]
    img = lerp(rgb(c1), rgb(c2), np.clip(n*1.1-.05, 0, 1))*(1+(v-.5)*2*jitter+(n2-.5)*.45)[..., None]
    fy = (y*rows) % 1; fx = xs % 1; e = np.minimum(np.minimum(fy, 1-fy)/rows, np.minimum(fx, 1-fx)/cols)*S
    m = np.clip((e-1.2)/1.6, 0, 1)
    return lerp(rgb(mortar)*(.8+.4*n2)[..., None], img, m)
def tex_plain(c1, c2, S=256, seed=1, base=4, streak=0):
    n = fbm(S, base=base, seed=seed); n2 = fbm(S, base=24, octv=3, seed=seed+5)
    if streak: n = n*(1-streak)+streak*np.repeat(fbm(S, base=16, octv=3, seed=seed+3)[:1], S, 0)
    n = np.clip((n-.25)*2, 0, 1); return lerp(rgb(c1), rgb(c2), n)*(.85+.3*n2)[..., None]
def tex_checker(cols, k=2, S=256, seed=2, diag=False):
    y, x = np.mgrid[0:S, 0:S]/S*k
    if diag: x, y = (x+y), (x-y)+k
    i = (np.floor(x)+np.floor(y)).astype(int) % len(cols); C = np.stack([rgb(c) for c in cols])
    n = fbm(S, base=4, seed=seed); vein = np.exp(-((n-.5)*28)**2); n2 = fbm(S, base=16, octv=4, seed=seed+2)
    img = C[i]*(.72+.5*n2)[..., None]+vein[..., None]*.10
    fx, fy = x % 1, y % 1; e = np.minimum(np.minimum(fx, 1-fx), np.minimum(fy, 1-fy))
    return img*np.clip(.35+e*40, 0, 1)[..., None]
def tex_wood(c1, c2, planks=4, S=256, seed=3):
    rng = np.random.default_rng(seed); y, x = np.mgrid[0:S, 0:S]/S; p = (x*planks).astype(int)
    g = vnoise(S, S, 4, 64, rng)*.6+vnoise(S, S, 8, 128, rng)*.4; v = rng.random(planks)[p]
    img = lerp(rgb(c1), rgb(c2), g)*(.8+.4*v)[..., None]; f = (x*planks) % 1
    return img*np.clip(.25+np.minimum(f, 1-f)*22, 0, 1)[..., None]

# ---------------------------------------------------------------- stained glass painter
class Glass:
    """Paint shapes as labelled panes; lead appears wherever two panes meet."""
    def __init__(s, W, H, seed=0):
        s.W, s.H = W, H; s.rng = np.random.default_rng(seed); s.seed = seed
        s.y, s.x = np.mgrid[0:H, 0:W].astype(np.float32); s.x = (s.x+.5)/W*2-1; s.x *= W/H; s.y = (s.y+.5)/H*2-1
        s.asp = W/H; s.lab = np.zeros((H, W), np.int32); s.cols = [np.zeros(3, np.float32)]
    def add(s, m, c, j=.1):
        c = rgb(c) if isinstance(c, str) else c
        s.cols.append(np.clip(c*(1+s.rng.uniform(-j, j))+s.rng.uniform(-j, j, 3)*.3, 0, 1)); s.lab[m] = len(s.cols)-1
    def shatter(s, m, n, colf, relax=True):
        """random polygon panes in mask; colf(px,py,rng)->colour"""
        best = np.full((s.H, s.W), 9e9, np.float32); idx = np.zeros((s.H, s.W), np.int32)
        for i in range(n):
            px, py = s.rng.uniform(-s.asp, s.asp), s.rng.uniform(-1, 1)
            d = (s.x-px)**2+(s.y-py)**2; k = d < best; best[k] = d[k]; idx[k] = len(s.cols)
            c = colf(px, py, s.rng); c = rgb(c) if isinstance(c, str) else c; q = s.rng.random(); c = rgb('f2eee2')*.86+c*.14 if q < .46 else (rgb(['e8607c', 'f0a03c', '3c7cd0', '48a89c', '8c5cc0', 'f0cc58'][s.rng.integers(6)]) if q < .64 else c); s.cols.append(np.clip(c*s.rng.uniform(.82, 1.08), 0, 1))
        s.lab[m] = idx[m]
    def all(s): return np.ones((s.H, s.W), bool)
    def disk(s, cx, cy, r): return (s.x-cx)**2+(s.y-cy)**2 < r*r
    def petal(s, cx, cy, a, L, w, p=.75):
        dx, dy = s.x-cx, s.y-cy; t = (dx*math.cos(a)+dy*math.sin(a))/L; q = -dx*math.sin(a)+dy*math.cos(a)
        return (t > 0) & (t < 1) & (np.abs(q) < w*np.sin(PI*np.clip(t, 0, 1)**p))
    def stroke(s, pts, r0, r1=None):
        r1 = r0 if r1 is None else r1; m = np.zeros((s.H, s.W), bool); n = len(pts)-1
        for i in range(n):
            (ax, ay), (bx, by) = pts[i], pts[i+1]; dx, dy = bx-ax, by-ay; L = dx*dx+dy*dy+1e-9
            t = np.clip(((s.x-ax)*dx+(s.y-ay)*dy)/L, 0, 1); r = r0+(r1-r0)*(i+t)/n
            m |= (s.x-ax-t*dx)**2+(s.y-ay-t*dy)**2 < r*r
        return m
    def iris(s, cx, cy, k, rot=0., pal=('6a35d8', '8f5cf0', 'b48cff', '4a22a8'), stem=None):
        A = lambda d: math.radians(d)+rot
        if stem is not None:
            n = 9; pts = [(cx+(stem[0]-cx)*(i/n)+math.sin(i/n*PI)*.10*k*3, cy+(stem[1]-cy)*i/n) for i in range(n+1)]
            s.add(s.stroke(pts, .045*k*1.6), '2f7a44')
            for sg in (-1, 1):
                bx, by = stem; top = (bx+sg*k*.95, by+(cy-by)*.62)
                a = math.atan2(top[1]-by, top[0]-bx); s.add(s.petal(bx, by, a, math.hypot(top[0]-bx, top[1]-by), k*.16, .6), '2f7a4a' if sg > 0 else '5a9a48')
        for d, c, L, w in ((62, 2, 1.0, .36), (118, 1, 1.0, .36), (90, 3, 1.12, .34), (205, 0, 1.12, .36), (-25, 0, 1.12, .36), (-90, 1, 1.2, .42)):
            s.add(s.petal(cx, cy, A(d), L*k, w*k, .9), pal[c])
        for d in (205, -25, -90): s.add(s.petal(cx, cy, A(d), .55*k, .09*k), 'ffcf4a')
    def border(s, w, cs, n=26):
        ex = s.asp-np.abs(s.x); ey = 1-np.abs(s.y); m = np.minimum(ex, ey) < w
        k = np.where(ex < ey, np.floor((s.y+1)*n/2), 100+np.floor((s.x+s.asp)*n/2)).astype(int)+np.where(s.x > 0, 1000, 0)*(ex < ey)+np.where(s.y > 0, 3000, 0)*(ex >= ey)
        for i, u in enumerate(np.unique(k[m])): s.add(m & (k == u), cs[i % len(cs)])
    def image(s, name, lead=2, boost=1.):
        L = s.lab; e = np.zeros_like(L, bool)
        for ax in (0, 1):
            d = L != np.roll(L, 1, ax); e |= d
        for _ in range(lead-1):
            e = e | np.roll(e, 1, 0) | np.roll(e, 1, 1)
        n = fbm(max(s.H, s.W), base=8, octv=6, seed=s.seed)[:s.H, :s.W]; C = np.stack(s.cols)[L]; C = C*.92+.08*C.mean(-1, keepdims=True)
        C = C*(.62+.75*n)[..., None]*boost
        C[e] = .012
        return to_image(name, C)
B_ = ['2348d8', '3a6bff', '5b8cff', '4a2fd0', '6f45f0', '8d62ff', '2a86e8', '56b6ff', 'a884ff']
def grad(cs, jit=.35, key=lambda x, y: (y+1)/2):
    def f(x, y, r):
        t = np.clip(key(x, y)+r.uniform(-jit, jit)*.5, 0, .999)*(len(cs)-1); i = int(t); return rgb(cs[i])*(1-(t-i))+rgb(cs[i+1])*(t-i)
    return f
def g_iris_window(name, W=512, H=1024, seed=0, n=5, sky=('24408c', '3f6cc4', '7fa8e0', 'f0b48c', 'f4a04c')):
    g = Glass(W, H, seed); gs = grad(sky); g.shatter(g.all(), 210, lambda x, y, q: rgb(['f09048', 'f4b868', '4f84d8', '9cc4ec'][q.integers(4)]) if q.random() < .28 else gs(x, y, q)); r = g.rng
    g.add(g.disk(0, .60, .17), 'ffe060'); g.add(g.disk(0, .60, .10), 'fff4c0')
    for i in range(18):
        a = i*2*PI/18; g.add(g.petal(math.cos(a)*.2, .60+math.sin(a)*.2, a, .27 if i % 2 else .16, .034, .6), 'ff8420' if i % 2 else 'ffb83a')
    P = [('6a35d8', '8f5cf0', 'b48cff', '4a22a8'), ('2c55e0', '4f86ff', '9cc0ff', '2038b0'), ('c04ad8', 'e07cf0', 'ffb0f0', '8a2cc0')]
    for i in range(n):
        x = (-.36+.72*i/(n-1 or 1))*g.asp/.5; y = -.05+(.28 if i % 2 else -.12)+r.uniform(-.05, .05)
        g.iris(x, y, .17, r.uniform(-.2, .2), P[i % 3], stem=(x*.75, -1))
    g.border(.045, ['f4c468', '3460b0', 'f09450', '88b4e4']); return g.image(name, 2)
def g_rose(name, S=1024, seed=0, cols=None, lead=3, k=12):
    g = Glass(S, S, seed); R = np.hypot(g.x, g.y); g.shatter(g.all(), 420, grad(cols or ['f8d078', 'f0984c', '6c9cdc', '2c4c9c'], .5, lambda x, y: min(1, math.hypot(x, y))))
    for i in range(k):
        a = i*2*PI/k
        g.add(g.petal(math.cos(a)*.42, math.sin(a)*.42, a, .53, .125, .95), 'ee8438' if i % 2 else '3460b8'); g.add(g.petal(math.cos(a)*.5, math.sin(a)*.5, a, .36, .06, .95), 'f8cc78' if i % 2 else '98c0ec')
        b = a+PI/k; g.add(g.disk(math.cos(b)*.84, math.sin(b)*.84, .085), 'ffd070'); g.add(g.disk(math.cos(b)*.84, math.sin(b)*.84, .045), 'e04890')
        g.add(g.petal(math.cos(b)*.16, math.sin(b)*.16, b, .30, .062), '7c60b8' if i % 2 else 'f0a050')
    g.add(R < .15, 'ffe9b0'); g.iris(0, .01, .11); return g.image(name, lead)
def g_dome(name, S=2048, seed=4):
    g = Glass(S, S, seed); R = np.hypot(g.x, g.y)
    g.shatter(g.all(), 1100, grad(['fff0c0', 'f8c870', 'f0a468', 'b4c4e4', '5c90d8', '2c58ac', '203c84'], .25, lambda x, y: min(1, math.hypot(x, y))))
    for i in range(8):
        a = i*PI/4+PI/8
        for d, rr, k in ((0, .60, .165), (-.27, .76, .10), (.27, .76, .10), (0, .33, .075)):
            c = a+d; P = [('6a35d8', '9a62f5', 'c49cff', '4a22a8'), ('b545d8', 'e07cf0', 'ffb8f4', '8a2cc0')][(i+(d != 0)) % 2]
            sx, sy = math.cos(a)*.98, math.sin(a)*.98
            if k > .09: g.add(g.stroke([(sx, sy), (math.cos(c)*rr, math.sin(c)*rr)], .013), '2f7a44')
            g.iris(math.cos(c)*rr, math.sin(c)*rr, k, c-PI/2+PI, P)
        for sg in (-1, 1):
            g.add(g.petal(math.cos(a)*.96, math.sin(a)*.96, a+PI+sg*.55, .34, .028, .6), '4f9a50')
    for r0, r1, n, cs in ((.185, .22, 32, ['ffc860', '7a4cf0']), (.93, .96, 96, ['f4c468', '3c68b8', 'f09450'])):
        k = np.floor((np.arctan2(g.y, g.x)+PI)/(2*PI)*n).astype(int)
        for i in range(n): g.add((R > r0) & (R < r1) & (k == i), cs[i % len(cs)])
    for i in range(24): a = i*PI/12; g.add(g.petal(math.cos(a)*.17, math.sin(a)*.17, a, .20 if i % 2 else .12, .022, .6), 'ff7a1c' if i % 2 else 'ffc040')
    g.add(R < .185, 'ffdc58')
    for i in range(16): a = i*PI/8; g.add(g.petal(math.cos(a)*.05, math.sin(a)*.05, a, .13, .02), 'ff9a2c' if i % 2 else 'ffb84a')
    g.add(R < .055, 'fffbe8'); return g.image(name, 3)
def g_moon(name, seed=5):
    g = Glass(512, 1024, seed); g.shatter(g.all(), 170, grad(['7fd0ff', '3f8cff', '2f55e8', '4a2fc8', '2a1a90'], .3))
    g.add(g.disk(.02, .28, .33), 'e8ecff'); 
    c = g.disk(-.10, .34, .27); g.shatter(c, 420, grad(['3f66f0', '4a34c8', '6a3fe0'], .5))
    for x, y, k in ((-.24, .72, .10), (.27, .74, .07), (-.12, .38, .12), (.3, -.18, .06), (-.33, .02, .07)):
        for i in range(8): g.add(g.petal(x, y, i*PI/4, k*(1 if i % 2 == 0 else .55), k*.17), 'fff2b8')
    for i, (x, y, r) in enumerate(((-.42, -.32, .15), (-.2, -.42, .17), (.05, -.36, .14), (.27, -.45, .18), (.46, -.33, .14), (-.36, -.58, .15), (-.05, -.62, .17), (.28, -.7, .16))):
        g.add(g.disk(x, y, r), ['c9b8ff', 'ffc8ee', 'a8ccff', 'e6dcff'][i % 4])
    for i in range(5): x = -.4+.2*i; g.iris(x, -.74+.05*(i % 2), .11, 0, stem=(x, -1))
    g.border(.04, ['5a2fe0', '3f7dff', '9fd0ff']); return g.image(name, 2)
def g_sun(name, seed=6, pal=None):
    g = Glass(512, 1024, seed); an = np.arctan2(g.y-.22, g.x); k = np.floor((an+PI)/(2*PI)*36).astype(int); R = np.hypot(g.x, g.y-.22)
    ring = (R/.26).astype(int); cs = pal or ['fff0b8', 'f8cc68', 'f0a058', 'b8cce8', '6498dc', '2c58ac']
    for i in range(36):
        for j in range(6): g.add((k == i) & (ring == j), cs[j])
    for i in range(24): a = i*PI/12; g.add(g.petal(math.cos(a)*.14, .22+math.sin(a)*.14, a, .34 if i % 2 else .22, .03, .6), 'ffb030' if i % 2 else 'ff7a5a')
    g.add(g.disk(0, .22, .17), 'ffd23c')
    for i in range(6): x = -.42+.168*i; g.iris(x, -.55+.12*(i % 2), .13, 0, [('c04ad8', 'e07cf0', 'ffb0f0', '8a2cc0'), ('6a35d8', '8f5cf0', 'b48cff', '4a22a8')][i % 2], stem=(x, -1))
    g.border(.04, ['ffc860', 'e58cff', '8a5cff']); return g.image(name, 2)
def g_vines(name, W=768, H=768, seed=7, sky=('3460b0', '78a8e0', 'f0b080', 'f8cc78'), fl=('b45cf0', 'ff8fd8', '6f7dff')):
    g = Glass(W, H, seed); g.shatter(g.all(), 150, grad(sky, .5)); r = g.rng
    for i in range(6):
        x = (-.85+.34*i)*g.asp; pts = [(x+math.sin(t*.55+i)*.10, -1+2*t/14) for t in range(15)]
        g.add(g.stroke(pts, .020, .010), '35703c')
        for t in range(1, 15):
            px, py = pts[t]; sg = 1 if t % 2 else -1; g.add(g.petal(px, py, PI/2-sg*(.9+r.uniform(-.2, .2)), .15, .038), ['4f9a4a', '35803f', '8ab050'][t % 3])
            if (t+i) % 4 == 0:
                fx, fy = px-sg*.08, py+.05
                for q in range(6): g.add(g.petal(fx, fy, q*PI/3, .085, .032), fl[(t+i)//4 % len(fl)])
                g.add(g.disk(fx, fy, .022), 'ffd35a')
    g.border(.04, ['f4c468', '3c68b8', 'f09450']); return g.image(name, 2)
def g_emblem(name, c, seed=0, W=192, H=384):
    g = Glass(W, H, seed); a, b, d = c; g.shatter(g.all(), 46, grad([a, b], .6))
    for r_, cc in ((.40, d), (.30, a)):
        g.add(np.abs(g.x)/.42+np.abs(g.y-.15)/.62 < r_/.40, cc)
    g.iris(0, .16, .19, 0, (b, a, 'ffffff', b)); g.border(.06, [d, b]); return g.image(name, 2)

# ---------------------------------------------------------------- alpha cards
def card(name, S, paint, W=None):
    W = W or S; C = np.zeros((S, W, 3), np.float32); A = np.zeros((S, W), np.float32); y, x = np.mgrid[0:S, 0:W].astype(np.float32); x = x/S-W/S/2; y = y/S
    def dab(cx, cy, rx, ry, a, c):
        dx, dy = x-cx, y-cy; u = (dx*math.cos(a)+dy*math.sin(a))/rx; v = (-dx*math.sin(a)+dy*math.cos(a))/ry; q = u*u+v*v; m = q < 1
        C[m] = (rgb(c)*(1.15-.5*q[m])[..., None]); A[m] = 1
    paint(dab, np.random.default_rng(3)); return to_image(name, C, A)
def c_lavender(dab, r):
    for i in range(9):
        b = r.uniform(-.12, .12); t = b*2.6+r.uniform(-.06, .06); h = r.uniform(.72, .97)
        for q in range(14): f = q/14; dab(b+(t-b)*f, h*f*.62, .006, .03, 0, '5a9a48')
        for q in range(13): f = q/12; dab(b+(t-b)*(.6+.4*f)+r.uniform(-.012, .012), h*(.55+.43*f), .024*(1.15-f*.6), .021, r.uniform(-.5, .5), ['7a4cc8', '9c6ce4', 'bc94f4', '643aac'][r.integers(4)])
def c_iris(dab, r):
    for a in (-.32, -.16, .14, .3, .02):
        for q in range(16): f = q/16; dab(a*f*.9, f*.55, .022*(1-f)+.006, .03, -a, '5aa444' if a > 0 else '3a8038')
    for q in range(16): dab(0, q/16*.72, .010, .03, 0, '5aa444')
    pal = ['6a34c0', '9458e0', 'b88cf4', 'd8bcfc']
    for a, L, c in ((2.2, .13, 1), (.94, .13, 1), (1.57, .15, 2), (3.6, .15, 0), (-.46, .15, 0), (-1.57, .16, 3)):
        dab(math.cos(a)*L*.62, .76+math.sin(a)*L*.62, L*.72, .052, a, pal[c])
    for a in (3.6, -.46, -1.57): dab(math.cos(a)*.06, .76+math.sin(a)*.06, .035, .011, a, 'ffd04a')
def c_leaves(cols, n=70, sz=.06):
    def f(dab, r):
        for i in range(n):
            a = r.uniform(0, 2*PI); d = .42*math.sqrt(r.random()); dab(math.cos(a)*d, .5+math.sin(a)*d, sz*r.uniform(.7, 1.3), sz*.45, r.uniform(0, PI), cols[r.integers(len(cols))])
    return f
def c_hang(cols, n=7):
    def f(dab, r):
        for i in range(n):
            x0 = r.uniform(-.2, .2); L = r.uniform(.6, .97)
            for q in range(34): t = q/34; dab(x0+math.sin(t*3+i)*.03+r.uniform(-.018, .018), 1-L*t, .03, .010, -1.1 if q % 2 else -2.0, cols[r.integers(len(cols))])
    return f
def c_wisteria(dab, r):
    for i in range(5):
        x0 = -.2+.1*i; L = r.uniform(.55, .95)
        for q in range(26): t = q/26; w = .05*(1-t)+.008; dab(x0+r.uniform(-w, w), 1-L*t, .022, .02, r.uniform(0, 3), ['7a5cf0', '9f86ff', 'c9b0ff', '5a48d8'][r.integers(4)])
def c_fall(dab, r):
    for i in range(80): dab(r.uniform(-.5, .5), r.uniform(0, 1), .008, r.uniform(.08, .28), 0, ['d8f4ff', 'a8e4f8', 'ffffff', '7fc8f0'][r.integers(4)])

# ---------------------------------------------------------------- materials
class Mats:
    def __init__(s): s.m = {}; s.tile = {}
    def _new(s, n, tile):
        m = bpy.data.materials.new(n); m.use_nodes = True; m.node_tree.nodes.clear(); s.m[n] = m; s.tile[n] = tile; t = m.node_tree
        o = t.nodes.new('ShaderNodeOutputMaterial'); return m, t, o
    def _img(s, t, im, interp='Closest', ext='REPEAT'):
        n = t.nodes.new('ShaderNodeTexImage'); n.image = im; n.interpolation = interp; n.extension = ext; return n
    def pbr(s, n, img, tile=2., rough=.8, bump=.35, metal=0., tint=None, sheen=0):
        im = to_image(n, img) if isinstance(img, np.ndarray) else img
        m, t, o = s._new(n, tile); b = t.nodes.new('ShaderNodeBsdfPrincipled'); i = s._img(t, im)
        t.links.new(i.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
        if bump:
            u = t.nodes.new('ShaderNodeBump'); u.inputs['Strength'].default_value = bump; u.inputs['Distance'].default_value = .04
            t.links.new(i.outputs[0], u.inputs['Height']); t.links.new(u.outputs[0], b.inputs['Normal'])
        t.links.new(b.outputs[0], o.inputs[0])
    def flat(s, n, c, rough=.6, metal=0.):
        m, t, o = s._new(n, 1); b = t.nodes.new('ShaderNodeBsdfPrincipled'); b.inputs['Base Color'].default_value = (*[float(v)**2.2 for v in rgb(c)], 1)
        b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal; t.links.new(b.outputs[0], o.inputs[0])
    def glow(s, n, c, k):
        m, t, o = s._new(n, 1); e = t.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*[float(v)**2.2 for v in rgb(c)], 1); e.inputs[1].default_value = k; t.links.new(e.outputs[0], o.inputs[0])
    def glowtex(s, n, im, k):
        m, t, o = s._new(n, 1); e = t.nodes.new('ShaderNodeEmission'); i = s._img(t, im); t.links.new(i.outputs[0], e.inputs[0]); e.inputs[1].default_value = k; t.links.new(e.outputs[0], o.inputs[0])
    def glass(s, n, im, k=2.5, through=1.5, gamma=1.25):
        """camera sees glowing pane; light passes through coloured"""
        m, t, o = s._new(n, 1); i = s._img(t, im, 'Linear', 'EXTEND'); e = t.nodes.new('ShaderNodeEmission'); e.inputs[1].default_value = k*.74
        tr = t.nodes.new('ShaderNodeBsdfTransparent'); mx = t.nodes.new('ShaderNodeMixShader'); lp = t.nodes.new('ShaderNodeLightPath')
        g = t.nodes.new('ShaderNodeGamma'); g.inputs[1].default_value = gamma; mu = t.nodes.new('ShaderNodeVectorMath'); mu.operation = 'SCALE'; mu.inputs[3].default_value = through
        ad = t.nodes.new('ShaderNodeMath'); ad.operation = 'MAXIMUM'
        g2 = t.nodes.new('ShaderNodeGamma'); g2.inputs[1].default_value = 1.45; t.links.new(i.outputs[0], g2.inputs[0]); t.links.new(g2.outputs[0], e.inputs[0]); t.links.new(i.outputs[0], g.inputs[0]); t.links.new(g.outputs[0], mu.inputs[0]); sp = t.nodes.new('ShaderNodeSeparateColor'); cb = t.nodes.new('ShaderNodeCombineColor'); mxx = t.nodes.new('ShaderNodeMath'); mxx.operation = 'MAXIMUM'; mnn = t.nodes.new('ShaderNodeMath'); mnn.operation = 'MINIMUM'
        t.links.new(mu.outputs[0], sp.inputs[0]); t.links.new(sp.outputs[0], mxx.inputs[0]); t.links.new(sp.outputs[2], mxx.inputs[1]); t.links.new(sp.outputs[1], mnn.inputs[0]); t.links.new(mxx.outputs[0], mnn.inputs[1])
        t.links.new(sp.outputs[0], cb.inputs[0]); t.links.new(mnn.outputs[0], cb.inputs[1]); t.links.new(sp.outputs[2], cb.inputs[2]); t.links.new(cb.outputs[0], tr.inputs[0])
        t.links.new(lp.outputs['Is Camera Ray'], ad.inputs[0]); t.links.new(lp.outputs['Is Glossy Ray'], ad.inputs[1])
        t.links.new(ad.outputs[0], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(e.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0])
    def card(s, n, im, k=0., trans=.35):
        m, t, o = s._new(n, 1); i = s._img(t, im); d = t.nodes.new('ShaderNodeBsdfDiffuse'); tl = t.nodes.new('ShaderNodeBsdfTranslucent'); a = t.nodes.new('ShaderNodeMixShader'); a.inputs[0].default_value = trans
        e = t.nodes.new('ShaderNodeEmission'); e.inputs[1].default_value = k; ad = t.nodes.new('ShaderNodeAddShader'); tr = t.nodes.new('ShaderNodeBsdfTransparent'); mx = t.nodes.new('ShaderNodeMixShader')
        for q in (d, tl, e): t.links.new(i.outputs[0], q.inputs[0])
        t.links.new(d.outputs[0], a.inputs[1]); t.links.new(tl.outputs[0], a.inputs[2]); t.links.new(a.outputs[0], ad.inputs[0]); t.links.new(e.outputs[0], ad.inputs[1])
        t.links.new(i.outputs[1], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(ad.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0])
    def sheer(s, n, c, op=.4):
        m, t, o = s._new(n, 1); tl = t.nodes.new('ShaderNodeBsdfTranslucent'); tl.inputs[0].default_value = (*[float(v)**2.2 for v in rgb(c)], 1); d = t.nodes.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value = tl.inputs[0].default_value
        a = t.nodes.new('ShaderNodeMixShader'); tr = t.nodes.new('ShaderNodeBsdfTransparent'); mx = t.nodes.new('ShaderNodeMixShader'); mx.inputs[0].default_value = op
        t.links.new(tl.outputs[0], a.inputs[1]); t.links.new(d.outputs[0], a.inputs[2]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(a.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0])

# ---------------------------------------------------------------- geometry
class F:
    """wall frame: a along wall, b up, d into wall (away from room)"""
    def __init__(s, o, u, n): s.o = Vector(o); s.u = Vector(u).normalized(); s.n = Vector(n).normalized()
    def __call__(s, a, b, d=0): return s.o+s.u*a+Vector((0, 0, b))+s.n*d
def arch(w, rise, n=8, round_=True):
    round_ = True
    xs = np.linspace(-w/2, w/2, 2*n+1); r = []
    for x in xs:
        q = abs(x)
        y = math.sqrt(max(0, w*w-(q+w/2)**2))/(.8660254*w) if not round_ else math.sqrt(max(0, 1-(2*q/w)**2))
        r.append((float(x), y*rise))
    return r
class Geo:
    def __init__(s, M): s.M = M; s.d = {}; s.rng = np.random.default_rng(11)
    def poly(s, mat, pts, uv=None, off=0.):
        V, Fc, U = s.d.setdefault(mat, ([], [], [])); pts = [Vector(p) for p in pts]; k = len(V); V.extend(pts); Fc.append(tuple(range(k, k+len(pts))))
        if uv is None:
            n = Vector((0, 0, 0))
            for i in range(len(pts)): a, b = pts[i], pts[(i+1) % len(pts)]; n += Vector(((a.y-b.y)*(a.z+b.z), (a.z-b.z)*(a.x+b.x), (a.x-b.x)*(a.y+b.y)))
            t = s.M.tile[mat]; an = [abs(q) for q in n]; m = max(an)
            if an[2] == m and an[2] > .75*n.length: uv = [(p.x/t, p.y/t) for p in pts]
            else:
                h = Vector((-n.y, n.x, 0)); h = h.normalized() if h.length > 1e-6 else Vector((1, 0, 0)); uv = [(p.dot(h)/t, p.z/t) for p in pts]
        U.extend(uv)
    def box(s, mat, c, sz, rz=0., taper=1.):
        c = Vector(c); hx, hy = sz[0]/2, sz[1]/2; R = Matrix.Rotation(rz, 3, 'Z'); f = lambda x, y, z: c+R @ Vector((x, y, z))
        b = [f(-hx, -hy, 0), f(hx, -hy, 0), f(hx, hy, 0), f(-hx, hy, 0)]; t = [f(p[0]*hx*taper, p[1]*hy*taper, sz[2]) for p in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        s.poly(mat, b[::-1]); s.poly(mat, t)
        for i in range(4): j = (i+1) % 4; s.poly(mat, [b[i], b[j], t[j], t[i]])
    def lathe(s, mat, c, prof, n=12, flute=0., sx=1., sy=1., fold=None, rz=0.):
        c = Vector(c); R = []
        for r, z in prof:
            ring = []
            for i in range(n):
                a = 2*PI*i/n+rz; q = r*(1-flute*(i % 2)); 
                if fold: q *= 1+fold(a, z)
                ring.append(c+Vector((math.cos(a)*q*sx, math.sin(a)*q*sy, z)))
            R.append(ring)
        for k in range(len(R)-1):
            for i in range(n):
                j = (i+1) % n; q = [R[k][i], R[k][j], R[k+1][j], R[k+1][i]]
                if prof[k][0] < 1e-4: q = q[1:]
                elif prof[k+1][0] < 1e-4: q = q[:3]
                t = s.M.tile[mat]; w = 2*PI*max(prof[k][0], .05)/n/t
                uv = [(i*w, prof[k][1]/t), ((i+1)*w, prof[k][1]/t), ((i+1)*w, prof[k+1][1]/t), (i*w, prof[k+1][1]/t)]
                uv = uv[1:] if prof[k][0] < 1e-4 else uv[:len(q)]; s.poly(mat, q, uv)
    def sweep(s, mat, pts, r, n=6, r1=None, closed=False):
        P = [Vector(p) for p in pts]; N = len(P); R = []; ref = None
        for i in range(N):
            t = (P[(i+1) % N]-P[i-1]) if closed else (P[min(i+1, N-1)]-P[max(i-1, 0)]); t.normalize()
            if ref is None: ref = Vector((0, 0, 1)) if abs(t.z) < .9 else Vector((1, 0, 0))
            x = (ref-t*ref.dot(t)).normalized(); ref = x; y = t.cross(x); q = r if r1 is None else r+(r1-r)*i/(N-1)
            R.append([P[i]+(x*math.cos(2*PI*(k+.5)/n)+y*math.sin(2*PI*(k+.5)/n))*q for k in range(n)])
        for i in range(N if closed else N-1):
            for k in range(n): s.poly(mat, [R[i][k], R[i][(k+1) % n], R[(i+1) % N][(k+1) % n], R[(i+1) % N][k]])
    def bay(s, mat, f, a0, a1, z0, z1, ac, w, sill, spring, rise, th=.8, rnd=False):
        """wall panel with one arched opening"""
        if not rnd: T_ = spring+rise; rise = min(w/2, rise); spring = T_-rise
        q = lambda *p: s.poly(mat, p); A = arch(w, rise, 8, rnd); L, R = ac-w/2, ac+w/2
        for d in (0, th):
            if L > a0: q(f(a0, z0, d), f(L, z0, d), f(L, z1, d), f(a0, z1, d))
            if a1 > R: q(f(R, z0, d), f(a1, z0, d), f(a1, z1, d), f(R, z1, d))
            if sill > z0: q(f(L, z0, d), f(R, z0, d), f(R, sill, d), f(L, sill, d))
            for (x0, y0), (x1, y1) in zip(A, A[1:]): q(f(ac+x0, spring+y0, d), f(ac+x1, spring+y1, d), f(ac+x1, z1, d), f(ac+x0, z1, d))
        O = [(L, sill), (L, spring)]+[(ac+x, spring+y) for x, y in A[1:-1]]+[(R, spring), (R, sill)]
        for (x0, y0), (x1, y1) in zip(O, O[1:]+O[:1]): q(f(x0, y0, 0), f(x1, y1, 0), f(x1, y1, th), f(x0, y0, th))
    def pane(s, mat, f, ac, w, sill, spring, rise, d=.4, rnd=False, frame='trim', mull=2, r=.10, bars=0, uvx=(0, 1)):
        if not rnd: T_ = spring+rise; rise = min(w/2, rise); spring = T_-rise
        A = arch(w, rise, 8, rnd); T = spring+rise-sill
        U = lambda x: uvx[0]+(uvx[1]-uvx[0])*(x/w+.5)
        for (x0, y0), (x1, y1) in zip(A, A[1:]):
            s.poly(mat, [f(ac+x0, sill, d), f(ac+x1, sill, d), f(ac+x1, spring+y1, d), f(ac+x0, spring+y0, d)], [(U(x0), 0), (U(x1), 0), (U(x1), (spring+y1-sill)/T), (U(x0), (spring+y0-sill)/T)])
        if not frame: return
        O = [(-w/2, sill), (-w/2, spring)]+[(x, spring+y) for x, y in A[1:-1]]+[(w/2, spring), (w/2, sill)]
        s.sweep(frame, [f(ac+x, y, d-.02) for x, y in O], r*1.7, 4, closed=True); hh = lambda x: np.interp(x, [a[0] for a in A], [a[1] for a in A])
        for i in range(1, mull+1): x = -w/2+w*i/(mull+1); s.sweep(frame, [f(ac+x, sill, d-.02), f(ac+x, spring+hh(x), d-.02)], r, 4)
        for i in range(1, bars+1): z = sill+(spring-sill)*i/(bars+1); s.sweep(frame, [f(ac-w/2, z, d-.02), f(ac+w/2, z, d-.02)], r*.6, 4)
        if False:   # small sub-arches: gothic tracery
            sw = w/(mull+1)
            for i in range(mull+1):
                cx = -w/2+sw*(i+.5); z = spring-sw*.35
                s.sweep(frame, [f(ac+cx+x, z+y, d-.02) for x, y in arch(sw, sw*.8, 4)], r*.8, 4)
    def column(s, mat, c, r, h, n=16, flute=.10, cap=True):
        s.lathe(mat, c, [(r*1.7, 0), (r*1.7, r*.5), (r*1.35, r*.6), (r*1.4, r*.9), (r*1.08, r*1.1)], 12)
        s.lathe(mat, c, [(r, r*1.05), (r*.98, h*.5), (r*.86, h-r*1.2)], n, flute)
        if cap: s.lathe(mat, c, [(r*.86, h-r*1.3), (r*1.0, h-r*1.15), (r*.95, h-r), (r*1.3, h-r*.45), (r*1.6, h-r*.35), (r*1.6, h)], 12)
    def cluster(s, mat, c, r, h):
        s.column(mat, c, r*1.05, h, 24, .09)
    def vault(s, mat, rib, x0, x1, ys, z, rise, r=.16, n=8, rnd=False):
        w = x1-x0; xc = (x0+x1)/2; A = arch(w, rise, n, rnd)
        for y0, y1 in zip(ys, ys[1:]):
            for (a, b), (c, d) in zip(A, A[1:]): s.poly(mat, [(xc+a, y0, z+b), (xc+a, y1, z+b), (xc+c, y1, z+d), (xc+c, y0, z+d)])
            for q in (1, 2): s.sweep(rib, [(xc+a, y0+(y1-y0)*q/3, z+b-.05) for a, b in A], r*.8, 4)
        for y in ys: s.sweep(rib, [(xc+a, y, z+b-.05) for a, b in A], r*1.5, 6)
        for a, b in A[1::2]: s.sweep(rib, [(xc+a, ys[0], z+b-.05), (xc+a, ys[-1], z+b-.05)], r*.8, 4)
    def quad(s, mat, c, w, h, yaw, tilt=0., u=(0, 1)):
        c = Vector(c); R = Vector((math.cos(yaw), math.sin(yaw), 0))*w/2; N = Vector((-math.sin(yaw), math.cos(yaw), 0)); U = (Vector((0, 0, 1))*math.cos(tilt)+N*math.sin(tilt))*h
        s.poly(mat, [c-R, c+R, c+R+U, c-R+U], [(u[0], 0), (u[1], 0), (u[1], 1), (u[0], 1)])
    def cross(s, mat, c, w, h, k=2):
        a = s.rng.uniform(0, PI)
        for i in range(k): s.quad(mat, c, w, h, a+i*PI/k, s.rng.uniform(-.15, .15))
    def clump(s, mat, c, R, n, size, flat=1.):
        for i in range(n):
            v = Vector(s.rng.normal(size=3)); v.normalize(); v *= R*s.rng.uniform(.55, 1); v.z *= flat; p = Vector(c)+v; k = size*s.rng.uniform(.7, 1.2)
            s.quad(mat, p-Vector((0, 0, k/2)), k, k, s.rng.uniform(0, 2*PI), s.rng.uniform(-.7, .7))
    def tree(s, bark, leaf, c, h, R, n=90, size=2.2):
        c = Vector(c); r = s.rng; p = [c+Vector((r.uniform(-.3, .3)*i, r.uniform(-.3, .3)*i, h*i/4)) for i in range(5)]; s.sweep(bark, p, .09*h/2, 7, .035*h/2)
        for i in range(6): a = i*1.05+r.uniform(0, .5); e = p[3]+Vector((math.cos(a)*R*.7, math.sin(a)*R*.7, h*.25)); s.sweep(bark, [p[3], (p[3]+e)/2+Vector((0, 0, -.2)), e], .10, 5, .03); s.clump(leaf, e, R*.55, n//8, size)
        s.clump(leaf, p[4]+Vector((0, 0, R*.2)), R*.8, n//3, size, .7)
    def cypress(s, c, h, R=.9, k=0):
        c = Vector(c); s.lathe('bark', c, [(.12*R, 0), (.08*R, h*.3)], 6); n = int(h*3)
        for i in range(n): t = i/n; q = R*(math.sin(PI*min(1, t*.9+.12))**.8); s.cross('c_leaf', c+Vector((0, 0, h*(.06+t*.88))), max(.25, q*2), h/n*3.2, 3)
    def ivy(s, f, a0, a1, z, n, d=-.12, L=2.2, mat='c_ivy'):
        yaw = math.atan2(f.u.y, f.u.x)
        for i in range(n): l = L*s.rng.uniform(.6, 1.35); s.quad(mat, f(s.rng.uniform(a0, a1), z-l, d-s.rng.uniform(0, .12)), l*.62, l, yaw+s.rng.uniform(-.25, .25))
    def statue(s, mat, c, h, halo='gold', rz=0.):
        """tall robed god: no eyes, starburst head"""
        c = Vector(c); k = h/7.; R = Matrix.Rotation(rz, 3, 'Z')
        fold = lambda a, z: .10*max(0, 1-z/(5.6*k))*math.cos(11*a+z*.5/k)+.03*math.cos(5*a)
        s.lathe(mat, c, [(a*k, b*k) for a, b in ((1.35, 0), (1.2, .5), (.98, 1.5), (.78, 3), (.66, 4), (.70, 4.6), (.78, 5.1), (.62, 5.5), (.25, 5.75), (.2, 5.95))], 33, fold=fold, sy=.72, rz=rz)
        s.lathe(mat, c+Vector((0, 0, 5.9*k)), [(0, 0), (.22*k, .08*k), (.31*k, .35*k), (.32*k, .6*k), (.22*k, .85*k), (0, .95*k)], 10, sy=1.1)
        for sg in (-1, 1):
            P = [c+R @ Vector((sg*x*k, y*k, z*k)) for x, y, z in ((.55, 0, 5.25), (1.0, -.1, 4.3), (1.45, -.55, 3.9), (1.75, -.95, 4.1))]
            s.sweep(mat, P[:3], .24*k, 8, .36*k); s.sweep(mat, P[1:], .12*k, 6, .09*k); q = P[2]; s.poly(mat, [P[1], q, q-Vector((0, 0, 1.7*k)), P[1]-Vector((0, 0, .8*k))])
        o = c+Vector((0, 0, 6.4*k)); X = R @ Vector((1, 0, 0)); Y = R @ Vector((0, .12*k, 0))
        for i in range(20):
            a = 2*PI*i/20; L = (1.35 if i % 2 == 0 else .85)*k; D = X*math.cos(a)+Vector((0, 0, math.sin(a))); T = X*-math.sin(a)+Vector((0, 0, math.cos(a)))
            b = o+D*.42*k+Y; s.poly(halo, [b-T*.06*k, o+D*L+Y, b+T*.06*k]); 
        s.sweep(halo, [o+Y+(X*math.cos(t*PI/12)+Vector((0, 0, math.sin(t*PI/12))))*.45*k for t in range(24)], .035*k, 4, closed=True)
    def done(s, smooth=35):
        for mat, (V, Fc, U) in s.d.items():
            me = bpy.data.meshes.new(mat); me.from_pydata(V, [], Fc); uv = me.uv_layers.new(name='UV'); uv.data.foreach_set('uv', np.array(U, np.float32).ravel()); me.materials.append(s.M.m[mat])
            bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005)
            if not mat.startswith('c_') and not mat.startswith('g_'): bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(me); bm.free()
            if smooth and not mat.startswith('c_'): me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(smooth))
            o = bpy.data.objects.new(mat, me); bpy.context.scene.collection.objects.link(o)
        s.d = {}

# ---------------------------------------------------------------- light, camera, render
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def light(kind, loc, energy, col, size=.1, to=None, spot=None):
    if kind == 'AREA': col = 'f0ece4'; energy *= .38
    elif kind == 'SUN': col = 'fff0da'; energy *= 1.25; size = .005
    elif kind == 'POINT': energy *= .5; col = 'ffd9ac' if col.startswith('ff') else col
    L = bpy.data.lights.new(kind, kind); L.energy = energy; L.color = [float(v)**2.2 for v in rgb(col)]
    if kind == 'SUN': L.angle = size
    elif kind == 'AREA': L.size = size
    else: L.shadow_soft_size = size
    if spot: L.spot_size = spot; L.spot_blend = .6
    o = bpy.data.objects.new(kind, L); o.location = loc; bpy.context.scene.collection.objects.link(o)
    o.visible_camera = False
    if to is not None: o.rotation_euler = (Vector(to)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    if kind == 'AREA': o.visible_camera = False; o.visible_glossy = False
    return o
def sun(d, e, col, ang=.012): return light('SUN', (0, 0, 0), e, col, ang, to=d)
def fog(c, sz, dens, col='b9a8ff', an=.45):
    col = 'fff4e6'; dens *= .42
    m = bpy.data.materials.new('fog'); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); o = t.nodes.new('ShaderNodeOutputMaterial'); v = t.nodes.new('ShaderNodeVolumeScatter')
    v.inputs['Color'].default_value = (*rgb(col).tolist(), 1); v.inputs['Density'].default_value = dens; v.inputs['Anisotropy'].default_value = an; t.links.new(v.outputs[0], o.inputs['Volume'])
    bpy.ops.mesh.primitive_cube_add(size=1, location=c); q = bpy.context.object; q.scale = sz; q.data.materials.append(m)
def world(col=None, k=1., image=None, rot=0.):
    if col: col = 'd4dce8'; k *= .8
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True; t = w.node_tree; b = t.nodes['Background']; b.inputs[1].default_value = k
    if image is None: b.inputs[0].default_value = (*[float(v)**2.2 for v in rgb(col)], 1)
    else: e = t.nodes.new('ShaderNodeTexEnvironment'); e.image = image; t.links.new(e.outputs[0], b.inputs[0])
def sky(name, stops, glow=None, stars=0, clouds=('ffffff', .3), seed=8, H=768):
    """equirect sky; stops bottom horizon->zenith; glow=(yaw deg from +y toward +x, elev deg, colour, size deg, k)"""
    W = 2*H; v = (np.arange(H)+.5)/H*180-90; u = (np.arange(W)+.5)/W*360-180   # u: 0 = -y? handled below
    t = np.clip(v/48, 0, 1)*(len(stops)-1); i = np.minimum(t.astype(int), len(stops)-2); C = np.stack([rgb(c) for c in stops]); g = C[i]*(1-(t-i))[:, None]+C[i+1]*(t-i)[:, None]; I = np.repeat(g[:, None], W, 1)
    n = np.repeat(fbm(H, base=5, octv=6, seed=seed), 2, 1); n = n[(np.arange(H)*2.2).astype(int) % H]; m = np.clip((n-.52)*5, 0, 1)*np.clip((v+4)/12, 0, 1)[:, None]*np.clip((75-v)/40, 0, 1)[:, None]; I = lerp(I, rgb(clouds[0]), m*clouds[1])
    if stars:
        r = np.random.default_rng(1); q = np.zeros((H, W)); q[r.integers(H//2+20, H, stars), r.integers(0, W, stars)] = r.uniform(.3, 1, stars); I = I+(q*(1-m))[..., None]
    if glow:
        yaw, el, c, sz, k = glow; vv, uu = np.meshgrid(np.radians(v), np.radians(u), indexing='ij')
        # Blender equirect: centre column looks to +x ... direction = (cos(phi), -sin(phi)) with u mapped; compute dir per pixel
        ph = -uu; D = np.stack([np.cos(vv)*np.cos(ph-0), np.cos(vv)*np.sin(ph-0), np.sin(vv)], -1)
        a, e = math.radians(yaw), math.radians(el); G = np.array([math.sin(a)*math.cos(e), math.cos(a)*math.cos(e), math.sin(e)]); ang = np.degrees(np.arccos(np.clip(D @ G, -1, 1)))
        I = I+rgb(c)*(np.exp(-(ang/sz)**2)*k+np.exp(-ang/(sz*3))*k*.35)[..., None]
    return to_image(name, I)
def camera(loc, to, lens):
    c = bpy.data.cameras.new('cam'); c.lens = lens; o = bpy.data.objects.new('cam', c); o.location = loc; o.rotation_euler = (Vector(to)-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.scene.collection.objects.link(o); bpy.context.scene.camera = o; return o
def blur(I, s):
    H, W = I.shape[:2]; f = np.exp(-2*(PI*s)**2*(np.fft.fftfreq(H)[:, None]**2+np.fft.rfftfreq(W)[None]**2)); return np.fft.irfft2(np.fft.rfft2(I, axes=(0, 1))*f[..., None], s=(H, W), axes=(0, 1)).astype(np.float32)
def render(name, expo=0., spp=None, W=960, H=540, up=2, bloom=.35, leak=None, sat=1.0, look='AgX - Medium High Contrast'):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; c = s.cycles
    p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'METAL'; p.get_devices()
    for d in p.devices: d.use = d.type == 'METAL'
    fast = os.environ.get('FAST'); c.device = 'GPU'; c.samples = int(os.environ.get('SPP', spp or 220)); c.use_adaptive_sampling = True; c.adaptive_threshold = .02
    c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'; c.max_bounces = 6; c.diffuse_bounces = 3; c.glossy_bounces = 3; c.volume_bounces = 0; c.transparent_max_bounces = 40; c.sample_clamp_indirect = 6; c.caustics_reflective = False; c.caustics_refractive = False
    if fast: W, H, up = W//2, H//2, 2
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = W, H, 100
    s.view_settings.view_transform = 'AgX'; s.view_settings.look = look; s.view_settings.exposure = expo; s.render.image_settings.file_format = 'PNG'
    raw = os.path.join(os.environ.get('SP', TEX), name+'_raw.png'); s.render.filepath = raw; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(raw); im.colorspace_settings.name = 'Non-Color'; A = np.empty(W*H*4, np.float32); im.pixels.foreach_get(A); I = A.reshape(H, W, 4)[..., :3].copy()
    k = W/960; hi = np.clip(I-.62, 0, 1)*2; I = 1-(1-I)*(1-np.clip(bloom*(blur(hi, 5*k)*.6+blur(hi, 22*k)*.7), 0, 1))
    y, x = np.mgrid[0:H, 0:W]; u, v = x/W, y/H
    for (cx, cy, r, col, a) in (leak or []): col = 'ffc890'; a *= .5; I = 1-(1-I)*(1-rgb(col)*(a*np.exp(-(((u-cx)*1.78)**2+(v-cy)**2)/r**2))[..., None])
    I = np.clip(I, 0, 1); I = I*.25+.75*(I*I*(3-2*I)); g = I.mean(-1, keepdims=True); I = g+(I-g)*sat; I *= (1-.35*np.clip(((u-.5)**2+(v-.5)**2)*1.6-.15, 0, 1))[..., None]
    I *= np.array([1.0, 1.0, 1.0], np.float32); I += np.random.default_rng(0).normal(0, .009, (H, W, 1))
    B = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])/16-.47; q = 40; I = np.round(I*q+B[y % 4, x % 4][..., None]*.8)/q
    I = np.clip(I, 0, 1).repeat(up, 0).repeat(up, 1); o = to_image(name+'_o', I); o.filepath_raw = os.path.join(OUT, name+'.png'); o.file_format = 'PNG'; o.save(); print('DONE', name, flush=True)

def base_mats():
    M = Mats()
    M.pbr('stone', tex_blocks('a4917a', 'd4c4a8', '6e6050', 4, 2, jitter=.07), 3.2, .85)
    M.pbr('trim', tex_plain('b4a48a', 'e6dac2', seed=4), 2.5, .7, .2)
    M.pbr('vault', tex_plain('a8967c', 'd0c0a4', seed=5), 4, .9, .2)
    M.pbr('marble', tex_checker(['7c7468', 'd8ccb6'], 2, seed=6, diag=True), 4, .16, .03)
    M.pbr('statue', tex_plain('bcb2a2', 'eee8dc', seed=7), 2.5, .6, .25)
    M.pbr('wood', tex_wood('5c3a20', '9c6838', 4), 1.6, .45, .2)
    M.pbr('dark', tex_wood('38220f', '6c4522', 4), 1.6, .4, .2)
    M.pbr('fabric', tex_plain('a05c3c', 'cc8658', base=32, seed=8), .8, .95, .2)
    M.pbr('fabric2', tex_plain('345084', '5c7cb0', base=32, seed=9), .8, .95, .2)
    M.pbr('linen', tex_plain('dccab8', 'faf0e4', base=32, seed=10), .8, .95, .15)
    M.flat('gold', 'd8a850', .32, 1.); M.flat('iron', '4c3a28', .45, .6); M.flat('lead', '16141f', .5, .5)
    M.glow('candle', 'ffc070', 30); M.glow('lamp', 'ffd9a0', 9); M.pbr('soil', tex_plain('2a2438', '453a50', seed=12), 2, 1.)
    M.pbr('grass', tex_plain('3c6430', '789a4c', base=16, seed=13), 2.5, 1., .5); M.pbr('path', tex_blocks('9c8c74', 'd0c2a8', '5c6c40', 5, 5, seed=14), 3, .7)
    M.pbr('bark', tex_plain('3a2f3c', '62505a', seed=15, streak=.7), 1.2, .95, .8)
    return M
def leaf_mats(M):
    M.card('c_lav', card('lav', 96, c_lavender), .06); M.card('c_iris', card('irisc', 128, c_iris), .06); M.card('c_leaf', card('leaf', 128, c_leaves(['3a8038', '5aa444', '86c454', '2c6434'])), .07)
    M.card('c_rose', card('rosec', 128, c_leaves(['3f8a3c', '5aa444', '77b84c', 'ff9a50', 'ffc070'], 80, .055)), .04); M.card('c_will', card('will', 160, c_hang(['5aa444', '86c454', '3f8a3c'])), .02)
    M.card('c_ivy', card('ivy', 160, c_hang(['3a8038', '5aa444', '86c454', '2c6434', '4a9440'], 9)), .16)
    M.card('c_wist', card('wist', 128, c_wisteria), .08); M.card('c_blos', card('blos', 128, c_leaves(['a98cff', '7d62f0', 'd8b8ff', '5a48c8'], 90, .05)), .05)
def _x(): pass
def main(scenes):
    a = sys.argv[sys.argv.index('--')+1:]
    for n in a: reset(); scenes[n]()
