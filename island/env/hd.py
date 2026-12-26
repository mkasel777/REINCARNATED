"""HD layer: patches the original kit in memory (files untouched) with 3D plants, detailed
surfaces, stronger light and higher resolution, then runs the same scenes into renders_hd/."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit as K
from kit import *
K.OUT = os.path.join(K.HERE, 'renders_hd'); CUR = ['']; T = K.Geo

# ------------------------------------------------------------ textures: 3x resolution, sharper structure
S_ = 768
def _n(base, seed, o=8): return fbm(S_, base=base, octv=o, seed=seed)
def tex_blocks(c1, c2, mortar, rows=4, cols=2, S=0, seed=1, jitter=.10):
    S = S_; rng = np.random.default_rng(seed); n = _n(4, seed); n2 = _n(24, seed+9, 6); wx, wy = (_n(12, seed+3, 5)-.5)*.022, (_n(12, seed+4, 5)-.5)*.022
    y, x = np.mgrid[0:S, 0:S]/S; y = (y+wy) % 1; x = (x+wx) % 1; r = np.minimum((y*rows).astype(int), rows-1); xs = x*cols+(r % 2)*.5; c = xs.astype(int) % cols; v = rng.random((rows, cols))[r, c]; t = rng.random((rows, cols))[r, c]
    img = lerp(rgb(c1), rgb(c2), np.clip((n-.5)*1.5+.35+v*.3, 0, 1))*(1+(v-.5)*2*jitter+(n2-.5)*.5)[..., None]; img = img*(1+(t-.5)[..., None]*np.array([.10, 0, -.10]))
    fy = (y*rows) % 1; fx = xs % 1; ey = np.minimum(fy, 1-fy)/rows; ex = np.minimum(fx, 1-fx)/cols; R = .012; e = np.where((ex < R) & (ey < R), R-np.hypot(R-ex, R-ey), np.minimum(ex, ey))
    m = np.clip((e-.0035)/.004, 0, 1); edge = np.exp(-((e-.010)/.004)**2); pits = np.clip((_n(48, seed+7, 4)-.68)*9, 0, 1)
    return lerp(rgb(mortar)*(.55+.6*n2)[..., None], img*(1+.16*edge-.38*pits)[..., None], m).astype(np.float32)
def tex_plain(c1, c2, S=0, seed=1, base=4, streak=0):
    n = _n(base, seed); n2 = _n(32, seed+5, 5)
    if streak: n = n*(1-streak)+streak*np.repeat(_n(24, seed+3, 5)[:1], S_, 0)
    k = 1. if base < 24 else .28; return (lerp(rgb(c1), rgb(c2), np.clip((n-.5)*2.1*k+.46, 0, 1))*(1+(n2-.5)*.48*k)[..., None]).astype(np.float32)
def tex_checker(cols, k=2, S=0, seed=2, diag=False):
    S = S_; y, x = np.mgrid[0:S, 0:S]/S*k
    if diag: x, y = (x+y), (x-y)+k
    i = (np.floor(x)+np.floor(y)).astype(int); C = np.stack([rgb(c) for c in cols]); sh = np.random.default_rng(seed).random(64)[(np.floor(x)*7+np.floor(y)*13).astype(int) % 64]
    n = _n(4, seed); w = _n(8, seed+1); v = np.exp(-(np.abs(n-.5)*34)); v2 = np.exp(-(np.abs(w-.48)*52)); f = _n(32, seed+2, 5); img = C[i % len(cols)]*(.74+.18*sh+.36*f+.25*(n-.5))[..., None]; L = img.mean(-1, keepdims=True)
    img = img+np.where(L > .5, -.15, .17)*v[..., None]+np.where(L > .5, -.09, .10)*v2[..., None]; fx, fy = x % 1, y % 1; e = np.minimum(np.minimum(fx, 1-fx), np.minimum(fy, 1-fy))
    return (img*np.clip(.28+(e-.004)*90, .28, 1)[..., None]).astype(np.float32)
def tex_wood(c1, c2, planks=4, S=0, seed=3):
    S = S_; rng = np.random.default_rng(seed); y, x = np.mgrid[0:S, 0:S]/S; p = (x*planks).astype(int); v = rng.random(planks)[p]; w = (_n(4, seed+1)-.5)*.09; off = rng.random(planks)[p]
    yy = ((y*.9+off) % 1*S).astype(int) % S; xx = ((x+w) % 1*S).astype(int); g = (vnoise(S, S, 6, 160, rng)*.4+vnoise(S, S, 10, 330, rng)*.35+vnoise(S, S, 3, 40, rng)*.25)[yy, xx]
    ring = .5+.5*np.sin((x*planks % 1+w*7+.22*vnoise(S, S, 5, 5, rng))*26+off*20); img = lerp(rgb(c1), rgb(c2), np.clip(g*.85+ring*.28-.08, 0, 1))*(.68+.46*v)[..., None]
    for _ in range(planks*2):
        kx, ky = rng.random(2); d = np.hypot((x-kx)*2.4, y-ky)*18; img = img*(1-.6*np.exp(-d*d))[..., None]
    f = (x*planks) % 1; gap = np.minimum(f, 1-f); return (img*np.clip(.12+(gap-.004)*36, .1, 1)[..., None]).astype(np.float32)
for f in (tex_blocks, tex_plain, tex_checker, tex_wood): setattr(K, f.__name__, f)

# ------------------------------------------------------------ surface detail, resolution independent
STONE = ('stone', 'trim', 'vault', 'statue', 'path', 'wallp', 'front', 'clay', 'roof'); POLISH = ('marble', 'inlay', 'wet'); CLOTH = ('fabric', 'fabric2', 'linen', 'runner', 'rug', 'velvet', 'seat', 'sack'); WATER = ('water', 'pool', 'sea', 'pw', 'pond')
class N:
    def __init__(s, t): s.t = t; s.p = s.n('NewGeometry').outputs['Position']
    def n(s, k, **a):
        q = s.t.nodes.new('ShaderNode'+k); [setattr(q, x, y) for x, y in a.items()]; return q
    def l(s, a, b): s.t.links.new(a, b)
    def m(s, op, a, b=0., c=0.):
        q = s.n('Math', operation=op)
        for i, v in enumerate((a, b, c)): s.l(v, q.inputs[i]) if hasattr(v, 'is_output') else setattr(q.inputs[i], 'default_value', v)
        return q.outputs[0]
    def noise(s, sc, d=6., v=None, dist=0., st=None):
        q = s.n('TexNoise'); q.inputs['Scale'].default_value = sc; q.inputs['Detail'].default_value = d; q.inputs['Distortion'].default_value = dist; v = v or s.p
        if st: z = s.n('VectorMath', operation='MULTIPLY'); s.l(v, z.inputs[0]); z.inputs[1].default_value = st; v = z.outputs[0]
        s.l(v, q.inputs['Vector']); return q.outputs[0]
    def rng(s, v, a, b, c, d): q = s.n('MapRange'); s.l(v, q.inputs[0]); [setattr(q.inputs[i+1], 'default_value', x) for i, x in enumerate((a, b, c, d))]; return q.outputs[0]
    def scale(s, c, f): q = s.n('VectorMath', operation='SCALE'); s.l(c, q.inputs[0]); s.l(f, q.inputs[3]); return q.outputs[0]
    def mix(s, f, a, col): q = s.n('Mix', data_type='RGBA'); s.l(f, q.inputs[0]); s.l(a, q.inputs[6]); q.inputs[7].default_value = (*[float(v)**2.2 for v in rgb(col)], 1); return q.outputs[2]
_pbr = K.Mats.pbr
def pbr(s, n, img, tile=2., rough=.8, bump=.35, metal=0., tint=None, sheen=0):
    _pbr(s, n, img, tile, rough, bump, metal); t = s.m[n].node_tree; b = next(q for q in t.nodes if q.type == 'BSDF_PRINCIPLED'); im = next(q for q in t.nodes if q.type == 'TEX_IMAGE'); im.interpolation = 'Linear'; g = N(t); bp = next((q for q in t.nodes if q.type == 'BUMP'), None); col = im.outputs[0]
    if bp: bp.inputs['Distance'].default_value = .022; bp.inputs['Strength'].default_value = min(1, bump*1.6)
    def addbump(h, st, dist):
        u = g.n('Bump'); u.inputs['Strength'].default_value = st; u.inputs['Distance'].default_value = dist; g.l(h, u.inputs['Height'])
        if b.inputs['Normal'].links: g.l(b.inputs['Normal'].links[0].from_socket, u.inputs['Normal'])
        g.l(u.outputs[0], b.inputs['Normal'])
    if n in WATER:
        k = 6. if n in ('sea',) else 1.; addbump(g.noise(1.9/k, 3, dist=1.2), .32, .10*k); addbump(g.noise(7/k, 2, dist=.6), .18, .03*k); b.inputs['Specular IOR Level'].default_value = .8; return
    big = g.noise(.55, 7); fine = g.noise(26, 6); f = g.m('MULTIPLY', g.rng(big, .3, .7, .88, 1.22), g.rng(fine, .3, .7, .88, 1.13))
    if n in STONE:
        st = g.noise(2.6, 6, st=(1, 1, .13)); f = g.m('MULTIPLY', f, g.rng(st, .36, .62, .80, 1.06)); w = g.n('VectorMath', operation='ADD'); wn = g.n('TexNoise'); wn.inputs['Scale'].default_value = 1.7; wn.inputs['Detail'].default_value = 5; g.l(g.p, wn.inputs['Vector']); g.l(g.p, w.inputs[0]); g.l(wn.outputs[1], w.inputs[1])
        vo = g.n('TexVoronoi', feature='DISTANCE_TO_EDGE'); vo.inputs['Scale'].default_value = .75; g.l(w.outputs[0], vo.inputs['Vector']); cr = g.m('MULTIPLY', g.rng(vo.outputs[0], .0, .011, 1, 0), g.rng(g.noise(.8, 3), .50, .58, 0, 1)); f = g.m('MULTIPLY', f, g.rng(cr, 0, 1, 1, .34))
        ao = g.n('AmbientOcclusion', samples=4); ao.inputs['Distance'].default_value = .32; occ = ao.outputs['AO']; f = g.m('MULTIPLY', f, g.rng(occ, .25, .95, .5, 1.03)); col = g.scale(col, f)
        if n in ('stone', 'path', 'trim', 'roof') and CUR[0] in ('garden', 'fountain', 'pool', 'park', 'maze', 'map', 'mapbig'):
            mo = g.m('MULTIPLY', g.rng(g.noise(1.5, 8), .50, .60, 0, 1), g.rng(occ, .45, .95, 1, .16 if n != 'path' else .42)); col = g.mix(g.m('MULTIPLY', mo, .8), col, '5c7434')
        addbump(g.m('SUBTRACT', g.noise(9, 9), g.m('MULTIPLY', cr, .9)), .55, .035); addbump(fine, .35, .006)
    elif n in POLISH:
        col = g.scale(col, f); g.l(g.rng(g.noise(2.4, 8), .32, .68, max(.05, rough*.45), rough*2.4), b.inputs['Roughness']); addbump(g.noise(1.3, 2), .10, .02); b.inputs['Coat Weight'].default_value = .35; b.inputs['Coat Roughness'].default_value = .06
    elif n in CLOTH:
        col = g.scale(col, f); wv = g.m('ADD', g.noise(130, 2, st=(1, .12, 1)), g.noise(130, 2, st=(.12, 1, .4))); addbump(wv, .5, .004); addbump(g.noise(5, 3, dist=.8), .35, .05); b.inputs['Sheen Weight'].default_value = .35
    else:
        ao = g.n('AmbientOcclusion', samples=4); ao.inputs['Distance'].default_value = .2; f = g.m('MULTIPLY', f, g.rng(ao.outputs['AO'], .3, .95, .55, 1.03)); col = g.scale(col, f); addbump(fine, .3, .005); g.l(g.rng(g.noise(6, 6), .3, .7, max(.12, rough*.65), min(1, rough*1.3)), b.inputs['Roughness'])
    if n in ('trim', 'wood', 'fabric', 'fabric2', 'seat', 'linen', 'handle') and CUR[0] not in ('map', 'mapbig'):   # rounded edges
        bv = g.n('Bevel', samples=3); bv.inputs['Radius'].default_value = .05 if n in ('fabric', 'fabric2', 'seat') else .018
        q = b.inputs['Normal'].links[0].from_node
        while q.inputs['Normal'].links: q = q.inputs['Normal'].links[0].from_node
        g.l(bv.outputs[0], q.inputs['Normal'])
    g.l(col, b.inputs['Base Color'])
K.Mats.pbr = pbr
_flat = K.Mats.flat
def flat(s, n, c, rough=.6, metal=0.):
    _flat(s, n, c, rough, metal); t = s.m[n].node_tree; b = next(q for q in t.nodes if q.type == 'BSDF_PRINCIPLED'); g = N(t)
    if n not in ('text', 'plate', 'line', 'black') and n[:2] not in ('bA', 'bB', 'bC', 'bD'):
        q = g.n('RGB'); q.outputs[0].default_value = b.inputs['Base Color'].default_value; g.l(g.scale(q.outputs[0], g.rng(g.noise(7, 8), .3, .7, .55, 1.15)), b.inputs['Base Color']); g.l(g.rng(g.noise(11, 6), .3, .7, max(.08, rough*.6), min(1, rough*1.5)), b.inputs['Roughness'])
K.Mats.flat = flat

# ------------------------------------------------------------ stained glass: finer, hand-blown
_gi = K.Glass.__init__
def ginit(s, W, H, seed=0): k = 1.5 if 300 <= max(W, H) < 1500 and seed != 131 else 1.; s.k = k; _gi(s, int(W*k), int(H*k), seed)
def gimage(s, name, lead=2, boost=1.):
    L = s.lab; e = np.zeros_like(L, bool); lead = max(2, round(lead*s.k))
    for ax in (0, 1): e |= L != np.roll(L, 1, ax)
    ln = e.copy()
    for _ in range(lead-1): e = e | np.roll(e, 1, 0) | np.roll(e, 1, 1)
    M_ = max(s.H, s.W); n = fbm(M_, base=6, octv=8, seed=s.seed)[:s.H, :s.W]; f2 = fbm(M_, base=48, octv=5, seed=s.seed+2)[:s.H, :s.W]; r = np.random.default_rng(s.seed); k = len(s.cols); C = np.stack(s.cols)[L]; C = C*.92+.08*C.mean(-1, keepdims=True)
    a = r.uniform(0, 6.28, k)[L]; g = np.sin((s.x*np.cos(a)+s.y*np.sin(a))*9+a*3); st = np.abs(n-.5)*2; soft = K.blur(e.astype(np.float32)[..., None], 3.2*s.k)[..., 0]
    C = C*(.60+.62*n+.13*g+.34*(f2-.5)-.55*np.clip(soft-.12, 0, 1))[..., None]+(np.clip((f2-.70)*5, 0, 1)*.18)[..., None]
    C[e] = .014; C[np.roll(ln, 1, 0) & e] = .05; return to_image(name, C.astype(np.float32))
K.Glass.__init__ = ginit; K.Glass.image = gimage

def c_fall(dab, r):
    for i in range(230): dab(r.uniform(-.5, .5), r.uniform(-.05, 1.05), r.uniform(.0012, .0045), r.uniform(.05, .30), r.uniform(-.02, .02), ['d8f0fc', 'b4dcf0', 'ffffff', '94c4e0'][r.integers(4)])
K.c_fall = c_fall; _card = K.card; K.card = lambda name, S, paint, W=None: _card(name, 512 if name == 'fall' else S, paint, W)
_mc = K.Mats.card
def mcard(s, n, im, k=0., trans=.35):
    _mc(s, n, im, k*.5, trans)
    for q in s.m[n].node_tree.nodes:
        if q.type == 'TEX_IMAGE': q.interpolation = 'Linear'
K.Mats.card = mcard
# ------------------------------------------------------------ geometry smoothing
_arch, _lathe, _sweep, _col, _bay = K.arch, T.lathe, T.sweep, T.column, T.bay
K.arch = lambda w, rise, n=8, round_=True: _arch(w, rise, max(n, 14) if n >= 8 else n)
def lathe(s, mat, c, prof, n=12, flute=0., sx=1., sy=1., fold=None, rz=0.):
    if CUR[0] in ('map', 'mapbig'): return _lathe(s, mat, c, prof, n, flute, sx, sy, fold, rz)
    if flute: return _lathe(s, mat, c, prof, 100, 0., sx, sy, lambda a, z: -flute*abs(math.sin(10*a))**.55, rz)
    if fold and len(prof) > 7:
        z = np.array([p[1] for p in prof]); q = np.array([p[0] for p in prof]); t = np.linspace(0, len(prof)-1, len(prof)*4); i = np.arange(len(prof)); prof = [(float(np.interp(v, i, q)), float(np.interp(v, i, z))) for v in t]; n *= 3; f0 = fold; H_ = prof[-1][1]; fold = lambda a, z: f0(a, z)+.018*math.sin(23*a+3*z/H_*6)*max(0, 1-z/H_)
    return _lathe(s, mat, c, prof, n*2 if n >= 9 else n, 0., sx, sy, fold, rz)
def sweep(s, mat, pts, r, n=6, r1=None, closed=False): return _sweep(s, mat, pts, r, 8 if 4 <= n < 8 and r > .035 and CUR[0] not in ('map', 'mapbig') else n, r1, closed)
def column(s, mat, c, r, h, n=16, flute=.10, cap=True):
    if CUR[0] in ('map', 'mapbig'): return _col(s, mat, c, r, h, n, flute, cap)
    c = Vector(c); s.box(mat, c, (r*3.1, r*3.1, r*.34)); tor = lambda z, R, k: [(R+k*math.cos(a), z+k*math.sin(a)) for a in np.linspace(-PI/2, PI/2, 7)]
    s.lathe(mat, c, [(r*1.2, r*.34)]+tor(r*.52, r*1.25, r*.18)+[(r*1.16, r*.72), (r*1.12, r*.80)]+tor(r*.92, r*1.12, r*.11)+[(r*1.05, r*1.06), (r, r*1.14)], 20); s.lathe(mat, c, [(r, r*1.1), (r*1.0, h*.33), (r*.96, h*.6), (r*.86, h-r*1.9)], 24, .10)
    if not cap: return
    z = h-r*1.9; s.lathe(mat, c, [(r*.86, z), (r*.98, z+.05*r), (r*.98, z+.14*r), (r*.84, z+.2*r), (r*.86, z+r*1.0), (r*1.05, z+r*1.5), (r*1.2, z+r*1.62)], 20)
    for ring, (k, z0, L, o) in enumerate(((8, .16, .85, .42), (8, .75, .95, .55))):      # acanthus leaves
        for i in range(k):
            a = (i+.5*ring)*2*PI/k; d = Vector((math.cos(a), math.sin(a), 0)); u = Vector((-d.y, d.x, 0)); P = []
            for t in np.linspace(0, 1, 6): P.append((c+d*r*(.9+o*t**2.6+.03)+Vector((0, 0, z+r*(z0+L*(t-.55*max(0, t-.72)**1.0*2.2)))), r*.34*(math.sin(PI*(.18+.74*t))**.8)))
            for (p, w), (q, w2) in zip(P, P[1:]): s.poly(mat, [p-u*w, p+d*r*.06, q+d*r*.06, q-u*w2]); s.poly(mat, [p+d*r*.06, p+u*w, q+u*w2, q+d*r*.06])
    s.box(mat, c+Vector((0, 0, h-r*.3)), (r*2.9, r*2.9, r*.30)); s.box(mat, c+Vector((0, 0, h-r*.42)), (r*2.6, r*2.6, r*.14))
def bay(s, mat, f, a0, a1, z0, z1, ac, w, sill, spring, rise, th=.8, rnd=False):
    _bay(s, mat, f, a0, a1, z0, z1, ac, w, sill, spring, rise, th, rnd)
    if mat not in ('stone', 'front', 'wallp') or CUR[0] in ('map', 'mapbig'): return
    if not rnd: q = spring+rise; rise = min(w/2, rise); spring = q-rise
    A = K.arch(w+.16, rise+.08, 14)
    for k, (o, rr) in enumerate(((.05, .055), (.19, .04))): O = [(-w/2-o, max(sill, z0+.02)), (-w/2-o, spring)]+[(x*(w/2+o)/(w/2+.08), spring+y*(rise+o)/(rise+.08)) for x, y in A[1:-1]]+[(w/2+o, spring), (w/2+o, max(sill, z0+.02))]; s.sweep('trim', [f(ac+x, y, -.02) for x, y in O], rr, 8)
    yaw = math.atan2(f.u.y, f.u.x); k = min(.5, w*.13); s.box('trim', f(ac, spring+rise-.04, -.06), (k, .22, k*1.5), yaw, 1.25)
    if sill > z0+.3: s.box('trim', f(ac, sill-.16, -.08), (w+.5, .34, .15), yaw); s.box('trim', f(ac, sill-.24, -.04), (w+.3, .2, .09), yaw)
    if z0 < .1 and sill > .3: s.box('trim', f((a0+a1)/2, 0, -.05), (a1-a0, .16, .34), yaw)
T.lathe, T.sweep, T.column, T.bay = lathe, sweep, column, bay

# ------------------------------------------------------------ modelled plants (instanced)
class PM:
    def __init__(s, seed): s.V, s.F, s.I, s.M = [], [], [], []; s.r = np.random.default_rng(seed)
    def mi(s, m):
        if m not in s.M: s.M.append(m)
        return s.M.index(m)
    def add(s, vs, fs, m): k = len(s.V); s.V += [tuple(v) for v in vs]; i = s.mi(m); s.F += [tuple(k+j for j in f) for f in fs]; s.I += [i]*len(fs)
    def tube(s, P, r, m, n=4, r1=None):
        P = [Vector(p) for p in P]; vs = []; L = len(P)
        for i, p in enumerate(P):
            t = (P[min(i+1, L-1)]-P[max(i-1, 0)]).normalized(); x = t.orthogonal().normalized(); y = t.cross(x); q = r+((r1 if r1 is not None else r)-r)*i/(L-1); vs += [p+(x*math.cos(a)+y*math.sin(a))*q for a in np.arange(n)*2*PI/n]
        s.add(vs, [(i*n+k, i*n+(k+1) % n, (i+1)*n+(k+1) % n, (i+1)*n+k) for i in range(L-1) for k in range(n)], m)
    def blade(s, p, d, up, L, w, m, bend=.5, seg=4, fold=.25, shape=None):
        """curved leaf or petal: d = direction, up = face normal, bend > 0 droops"""
        p, d, up = Vector(p), Vector(d).normalized(), Vector(up); u = d.cross(up); u = (u if u.length > 1e-4 else d.orthogonal()).normalized(); up = u.cross(d).normalized(); vs = []; c = p.copy(); sh = shape or (lambda t: math.sin(PI*min(1, .08+t*.92))**.75)
        for i in range(seg+1):
            t = i/seg; a = -bend*t; dd = d*math.cos(a)+up*math.sin(a); nn = up*math.cos(a)-d*math.sin(a); W = w*sh(t)
            vs += [c-u*W+nn*W*fold, c, c+u*W+nn*W*fold]; c = c+dd*(L/seg)
        s.add(vs, [q for i in range(seg) for q in ((i*3, i*3+1, i*3+4, i*3+3), (i*3+1, i*3+2, i*3+5, i*3+4))], m)
    def rv(s, z=0.): a = s.r.uniform(0, 2*PI); return Vector((math.cos(a), math.sin(a), z))
    def rose(s, c, k, up, mats):
        c, up = Vector(c), Vector(up).normalized(); x = up.orthogonal().normalized(); y = up.cross(x)
        for ring, (n, tilt, L, m) in enumerate(((6, .35, 1, 0), (5, .75, .86, 0), (5, 1.1, .68, 1), (3, 1.35, .5, 1))):
            for i in range(n): a = i*2*PI/n+ring*.6+s.r.uniform(-.1, .1); o = x*math.cos(a)+y*math.sin(a); s.blade(c+o*k*.06, o*math.cos(tilt)+up*math.sin(tilt), up*math.cos(tilt)-o*math.sin(tilt), k*L, k*.42*L, mats[m], -.5+.9*(ring == 0), 3, .3, lambda t: .35+.65*math.sin(PI*min(1, .1+t*.72)))
    def mesh(s, name):
        me = bpy.data.meshes.new(name); me.from_pydata(s.V, [], s.F); [me.materials.append(leafmat(m)) for m in s.M]; me.polygons.foreach_set('material_index', s.I); me.shade_smooth(); return me
LM = dict(leaf=(['2c5c20', '4a8430', '76a840', '3a7028'], .38, .42), ivy=(['24501e', '3c7430', '629444', '2f6030'], .3, .36), will=(['5c8c30', '86b044', 'a4c458'], .5, .5), stem=(['4c7434', '6a8c40'], .2, .6), lavs=(['7c9468', '93a87c'], .2, .8), lav=(['5c3cb0', '7c58d4', '9c7ce4', '6a48c4'], .4, .7), irisA=(['5830b4', '7c4cd4', '4458c8', 'c4a8f0', 'f0e8f4', 'e89c5c'], .5, .45), irisB=(['8c68dc', 'a47ce8', '7c94e4', 'e0d0f8', 'fcf8f4', 'f8c890'], .5, .45), beard=(['f4b428', 'f89c20'], .2, .6),
 roseA=(['e87848', 'f0a878', 'd8485c', 'f8e4d4', 'f0b84c'], .45, .5), roseB=(['f09c60', 'f8c8a0', 'e87080', 'fff4e8', 'f8d47c'], .45, .5), wist=(['7c5cd0', 'a084e8', 'c8b0f4', '8c74dc'], .5, .6), blos=(['8c6cdc', 'b094f0', 'd4c0f8', 'a07ce4'], .5, .6), poppy=(['e8642c', 'f08838', 'dc4c30'], .55, .5), dark=(['241c28', '30203c'], .1, .6), white=(['fcf8f0', 'f4ecf8'], .4, .6), blue=(['4870d8', '6c94ec', '3858bc'], .45, .6), pink=(['d8689c', 'f0a0c0', 'b04c94'], .45, .55), fern=(['3c7828', '5c9c38', '80b84c'], .45, .5), grass=(['4a7c2c', '6c9c3c', '8cb44c', '3c6c28'], .4, .55), dry=(['a88048', 'c89c58', '8c6034'], .3, .8), wing=(['f08c2c', '5c8cec', 'f8dc78'], .5, .4), moss=(['5c7c30', '789840'], .2, .9), twig=(['4c3c2c', '64503c'], 0, .9))
def leafmat(n):
    m = bpy.data.materials.get('p_'+n)
    if m: return m
    cs, tr, ro = LM[n]; m = bpy.data.materials.new('p_'+n); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); g = N(t); o = g.n('OutputMaterial'); oi = g.n('ObjectInfo'); rp = g.n('ValToRGB'); e = rp.color_ramp.elements
    while len(e) < len(cs): e.new(.5)
    for i, c in enumerate(cs): e[i].position = i/(len(cs)-1); e[i].color = (*[float(v)**2.2 for v in rgb(c)], 1)
    g.l(g.m('ADD', g.m('MULTIPLY', oi.outputs['Random'], .82), g.m('MULTIPLY', g.noise(14, 3), .22)), rp.inputs[0]); c = g.scale(rp.outputs[0], g.rng(g.noise(45, 3), .3, .7, .78, 1.18)); b = g.n('BsdfPrincipled'); b.inputs['Roughness'].default_value = ro; g.l(c, b.inputs['Base Color'])
    tl = g.n('BsdfTranslucent'); g.l(c, tl.inputs[0]); mx = g.n('MixShader'); mx.inputs[0].default_value = tr; g.l(b.outputs[0], mx.inputs[1]); g.l(tl.outputs[0], mx.inputs[2]); g.l(mx.outputs[0], o.inputs[0]); return m
UP = Vector((0, 0, 1))
def p_lav(s):
    for i in range(20):
        b = s.rv()*s.r.uniform(0, .13); d = s.rv()*s.r.uniform(.05, .34); H = s.r.uniform(.72, 1.0); P = [b+d*(t*t)+UP*H*t for t in (0, .35, .7, 1)]; s.tube(P, .0045, 'lavs', 3); D = (P[3]-P[2]).normalized()
        for k in range(11):
            t = k/10; q = P[3]-D*(.36*(1-t)); rr = .024*(1-.55*t)*(1 if k > 1 else .7)
            for j in range(5): a = j*2*PI/5+k*.7; o = Vector((math.cos(a), math.sin(a), .75)).normalized(); s.blade(q, o, UP, .034*(1.1-.4*t), .0115, 'lav', -.5, 2, .4)
    for i in range(26): o = s.rv(s.r.uniform(.7, 2.4)); s.blade(s.rv()*.06, o, s.rv(.2), s.r.uniform(.22, .42), .008, 'lavs', .5, 3)
def irisflower(s, c, k):
    for i in range(3):
        a = i*2*PI/3+s.r.uniform(-.2, .2); o = Vector((math.cos(a), math.sin(a), 0)); s.blade(c, o+UP*.45, UP-o*.4, k*1.15, k*.42, 'irisA', 2.0, 6, .10, lambda t: .22+.95*math.sin(PI*min(1, t*.86+.06))**1.4); s.blade(c+o*k*.10+UP*k*.09, o+UP*.4, UP, k*.42, k*.055, 'beard', 1.1, 3)
        a += PI/3; o = Vector((math.cos(a), math.sin(a), 0)); s.blade(c, o*.55+UP, -o, k*1.05, k*.36, 'irisB', -1.0, 6, .28, lambda t: .2+.95*math.sin(PI*min(1, t*.84+.08))**1.3); s.blade(c+UP*k*.1, o*.9+UP*.35, UP, k*.5, k*.10, 'irisB', .5, 3)
def p_iris(s):
    for i in range(3): b = s.rv()*.08; d = s.rv()*s.r.uniform(.03, .2); H = s.r.uniform(.66, .9); P = [b+d*t*t+UP*H*t for t in (0, .3, .6, 1)]; s.tube(P, .010, 'stem', 5, .007); irisflower(s, P[3], .155); s.blade(P[2], s.rv(1.6), s.rv(), .2, .018, 'stem', .3, 3)
    for i in range(13): o = s.rv(s.r.uniform(2.2, 5)); s.blade(s.rv()*.10, o, o.cross(UP).cross(o), s.r.uniform(.5, .85), .024, 'leaf', s.r.uniform(.3, 1.0), 6, .2, lambda t: 1-t**2.2)
def spray(s, n, L, w, m, fl=None):
    for i in range(7): d = s.rv(s.r.uniform(-.6, 1)); s.tube([(0, 0, 0), d*.22, d*.42], .007, 'twig', 3, .002)
    for i in range(n): v = Vector(s.r.normal(size=3)); v.normalize(); p = v*.5*s.r.random()**.42; o = (v+Vector(s.r.normal(size=3))*.55); s.blade(p, o, UP+Vector(s.r.normal(size=3))*.45, L*s.r.uniform(.7, 1.25), w, m, s.r.uniform(.1, .7), 4, .22)
def p_leaf(s): spray(s, 120, .125, .031, 'leaf')
def p_blos(s):
    spray(s, 26, .11, .026, 'leaf')
    for i in range(130):
        v = Vector(s.r.normal(size=3)); v.normalize(); p = v*.5*s.r.random()**.35; a0 = s.r.uniform(0, 3); x = v.orthogonal().normalized(); y = v.cross(x)
        for j in range(4): a = a0+j*PI/2; s.blade(p, x*math.cos(a)+y*math.sin(a)+v*.35, v, .036, .015, 'blos', .3, 1)
def p_rose(s):
    spray(s, 85, .11, .034, 'leaf')
    for i in range(8): v = Vector(s.r.normal(size=3)); v.z = abs(v.z)*.7; v.normalize(); s.rose(v*s.r.uniform(.36, .5), s.r.uniform(.07, .115), v+UP*.3, ('roseA', 'roseB'))
def strand(s, n, k, L, w, m, spread=.4, sway=.05):
    for i in range(n):
        x0 = Vector((s.r.uniform(-spread, spread), s.r.uniform(-.06, .06), 0)); H = s.r.uniform(.55, 1.); ph = s.r.uniform(0, 6); P = [x0+Vector((math.sin(t*5+ph)*sway*t, math.cos(t*4+ph)*sway*.6*t, -H*t)) for t in np.linspace(0, 1, 9)]; s.tube(P, .005, 'twig' if m == 'ivy' else 'stem', 3, .002)
        for j in range(k): t = (j+s.r.random())/k*8; q = min(7, int(t)); p = P[q].lerp(P[q+1], t-q); o = s.rv(-.75); s.blade(p, o, UP*.5+Vector((o.x, o.y, 0)), L*s.r.uniform(.65, 1.2), w, m, .4, 3, .16, (lambda t: (1-t)**.6*(.5+1.1*min(1, t*4))*.8) if m == 'ivy' else None)
def p_ivy(s): strand(s, 7, 26, .085, .042, 'ivy', .42)
def p_will(s): strand(s, 8, 46, .10, .011, 'will', .4, .07)
def p_wist(s):
    for i in range(4):
        x0 = Vector((s.r.uniform(-.36, .36), s.r.uniform(-.1, .1), 0)); H = s.r.uniform(.6, 1.); s.tube([x0, x0-UP*H], .005, 'stem', 3, .002)
        for j in range(120): t = s.r.random()**.8; R_ = .085*(1-t)**.7+.012; o = s.rv(-.2); s.blade(x0-UP*H*(.06+.94*t)+o*R_*s.r.uniform(.5, 1), o, UP, .042, .020, 'wist', .8, 2, .4)
        for j in range(9): s.blade(x0+s.rv()*.05, s.rv(.1), UP, .16, .030, 'leaf', .7, 3)
def p_grass(s):
    for i in range(46): o = s.rv(s.r.uniform(1.1, 4)); s.blade(s.rv()*s.r.uniform(0, .32), o, s.rv(.1), s.r.uniform(.45, 1.05), .011, 'grass', s.r.uniform(.3, 1.3), 4, .1, lambda t: 1-t**1.6)
def p_fern(s):
    for i in range(11):
        a = i*2*PI/11+s.r.uniform(-.2, .2); o = Vector((math.cos(a), math.sin(a), 0)); u = Vector((-o.y, o.x, 0)); L = s.r.uniform(.75, 1); P = [o*L*t*.95+UP*L*(1.15*t-1.0*t*t*1.02)*.9 for t in np.linspace(0, 1, 15)]; s.tube(P, .006, 'stem', 3, .002)
        for k in range(1, 15):
            w = .23*math.sin(PI*min(1, .12+k/15*.86)); f = (P[k]-P[k-1]).normalized()
            for sg in (-1, 1): s.blade(P[k], u*sg+f*.45, UP, w, .018, 'fern', .45, 3, .12)
def p_fox(s, m='pink'):
    for i in range(3):
        b = s.rv()*.09; H = s.r.uniform(.75, 1.05); P = [b+UP*H*t+s.rv()*.01 for t in (0, .3, .6, 1)]; s.tube(P, .009, 'stem', 4, .004)
        for k in range(26):
            t = k/26; z = H*(.36+.62*t); a = k*2.4; o = Vector((math.cos(a), math.sin(a), -.55)); q = .072*(1-.68*t)
            for j in range(4): e = o.normalized(); x = e.orthogonal().normalized(); y = e.cross(x); A = j*PI/2; s.blade(b+UP*z, e+(x*math.cos(A)+y*math.sin(A))*.33, x*math.cos(A)+y*math.sin(A), q, q*.34, m, -.35, 3, .2, lambda t: .5+.6*t)
    for i in range(12): s.blade(s.rv()*.06, s.rv(.7), UP, s.r.uniform(.22, .36), .05, 'leaf', .9, 4)
def p_delph(s): p_fox(s, 'blue')
def p_poppy(s):
    for i in range(6):
        b = s.rv()*s.r.uniform(.02, .24); d = s.rv()*.09; H = s.r.uniform(.6, 1); P = [b+d*math.sin(t*3)*.6+UP*H*t for t in (0, .3, .6, 1)]; s.tube(P, .006, 'stem', 4, .004); c = P[3]
        for j in range(5): a = j*2*PI/5; o = Vector((math.cos(a), math.sin(a), .55)); s.blade(c, o, UP, .115, .066, 'poppy', -.35, 4, .28, lambda t: .3+.75*math.sin(PI*min(1, t*.7+.08)))
        s.tube([c, c+UP*.022], .015, 'dark', 6, .012)
    for i in range(16): s.blade(s.rv()*.1, s.rv(.9), UP, s.r.uniform(.2, .38), .022, 'leaf', .8, 3)
def p_daisy(s):
    for i in range(9):
        b = s.rv()*s.r.uniform(.02, .3); H = s.r.uniform(.55, 1); P = [b, b+UP*H*.5+s.rv()*.03, b+UP*H+s.rv()*.05]; s.tube(P, .005, 'stem', 3)
        for j in range(13): a = j*2*PI/13; s.blade(P[2], Vector((math.cos(a), math.sin(a), .12)), UP, .082, .013, 'white', .25, 2, .1)
        s.tube([P[2], P[2]+UP*.018], .022, 'beard', 7, .012)
    for i in range(22): s.blade(s.rv()*.14, s.rv(1), UP, s.r.uniform(.16, .32), .018, 'leaf', .7, 3)
def p_hyd(s):
    for i in range(44): v = s.rv(s.r.uniform(.1, 1)); s.blade(v*s.r.uniform(.05, .3)+UP*s.r.uniform(.05, .5), v, UP, .22, .064, 'leaf', .6, 4, .16)
    for i in range(6):
        c = s.rv()*s.r.uniform(.05, .34)+UP*s.r.uniform(.55, .82); s.tube([c*.3, c], .008, 'stem', 4)
        for j in range(64):
            v = Vector(s.r.normal(size=3)); v.z = abs(v.z)*.9-.15; v.normalize(); x = v.orthogonal().normalized(); y = v.cross(x)
            for q in range(4): a = q*PI/2; s.blade(c+v*.13, x*math.cos(a)+y*math.sin(a), v, .031, .017, 'blue' if i % 2 else 'pink', .1, 1)
def p_fly(s):
    for sg in (-1, 1): s.blade((0, 0, 0), (sg, .5, .9), (-sg*.9, 0, 1), .06, .026, 'wing', .2, 3, .05); s.blade((0, 0, 0), (sg, -.6, .7), (-sg*.9, 0, 1), .042, .022, 'wing', .2, 3, .05)
    s.tube([(0, -.025, 0), (0, .03, .005)], .003, 'dark', 4)
def p_petal(s):
    for i in range(7): s.blade(s.rv()*s.r.uniform(0, .5)+UP*.006, s.rv(.12), UP, .06, .024, ('roseB', 'wist', 'dry')[i % 3], s.r.uniform(-.6, .6), 2, .15)
def p_moss(s):
    for i in range(60): s.blade(s.rv()*s.r.uniform(0, .5), s.rv(1.2), UP, .05, .008, 'moss', .4, 2)
PR = dict(lav=p_lav, iris=p_iris, leaf=p_leaf, blos=p_blos, rose=p_rose, ivy=p_ivy, will=p_will, wist=p_wist, grass=p_grass, fern=p_fern, fox=p_fox, delph=p_delph, poppy=p_poppy, daisy=p_daisy, hyd=p_hyd, fly=p_fly, petal=p_petal, moss=p_moss); INST = []; MESH = {}
def put(k, c, sc, rz=None, tilt=(0, 0)): INST.append((k, Vector(c), sc if hasattr(sc, '__len__') else (sc, sc, sc), rz, tilt))
def spawn(r):
    col = bpy.data.collections.new('plants'); bpy.context.scene.collection.children.link(col); nv = 2 if CUR[0] in ('map', 'mapbig') else 5
    for k, c, sc, rz, tl in INST:
        v = int(r.integers(nv)); q = (k, v)
        if q not in MESH: b = PM(v*31+len(k)*7+ord(k[0])); PR[k](b); MESH[q] = b.mesh('%s%d' % q)
        o = bpy.data.objects.new(k, MESH[q]); o.location = c; o.scale = sc; o.rotation_euler = (tl[0], tl[1], r.uniform(0, 2*PI) if rz is None else rz); col.objects.link(o)
    print('plants', len(INST), flush=True); INST.clear()
_cross, _quad = T.cross, T.quad
def cross(s, mat, c, w, h, k=2):
    n = mat[2:]
    if n == 'fall': return _cross(s, mat, c, w, h, k)
    if n in ('leaf', 'blos', 'rose'): c = Vector(c); z = max(w, .3)*.95; put(n, c+Vector((0, 0, h*.42)), (z, z, max(h, .2)*1.0))
    else: put(n, c, (w*1.05, w*1.05, h*1.08), None, (s.rng.uniform(-.06, .06), s.rng.uniform(-.06, .06)))
def quad(s, mat, c, w, h, yaw, tilt=0., u=(0, 1)):
    n = mat[2:]
    if n == 'fall': a = s.rng.random(); return _quad(s, mat, c, w*1.15, h, yaw, tilt, (a, a+.7))
    if not mat.startswith('c_'): return _quad(s, mat, c, w, h, yaw, tilt, u)
    if n in ('ivy', 'will', 'wist'): put(n, Vector(c)+Vector((0, 0, h)), (w*1.25, w*1.1, h), yaw)
    elif n in ('leaf', 'blos', 'rose'): put(n, Vector(c)+Vector((0, 0, h/2)), w*1.02, None, (s.rng.uniform(-.5, .5), s.rng.uniform(-.5, .5)))
    else: put(n, c, (w, w, h), None)
T.cross, T.quad = cross, quad

# ------------------------------------------------------------ per-scene planting
def x_garden(G):
    r = G.rng; U = r.uniform
    for i in range(5200):   # lawn between and beyond the beds
        x, y = U(-15, 15), U(-5, 34)
        if abs(x) < 1.55 or math.hypot(x, y-27) < 6.6: continue
        put('grass', (x, y, 0), U(.28, .55))
    for sg in (-1, 1):
        for y in np.arange(-4.6, 21, .27):
            k = ['daisy', 'iris', 'poppy', 'iris', 'fern', 'grass'][r.integers(6)]; put(k, (sg*(1.72+U(-.1, .12)), y, 0), dict(daisy=.42, iris=.72, poppy=.55, fern=.42, grass=.42)[k]*U(.85, 1.2))
            if r.random() < .62: k = ['fox', 'delph', 'hyd', 'rose', 'iris'][r.integers(5)]; put(k, (sg*(2.55+U(-.25, .3)), y, .32 if k == 'rose' else 0), dict(fox=1.35, delph=1.45, hyd=1.0, rose=.95, iris=1.1)[k]*U(.85, 1.15))
        for y in np.arange(-3, 21, .8):       # wall feet: ferns, hydrangea, climbing roses
            put('fern', (sg*(7.0+U(-.25, .1)), y, 0), U(.9, 1.4)); put(['hyd', 'rose', 'fox'][r.integers(3)], (sg*(6.5+U(-.3, .2)), y+.4, .4 if False else 0), U(1.0, 1.4))
        for y0 in ((5.5, 12.5, 19) if sg > 0 else (9, 16.5)):
            for s2 in (-1, 1):
                for z in np.arange(.3, 8.6, .27): a = z*1.7; put('rose' if r.random() < .42 else 'leaf', (sg*7.35+math.cos(a)*.42, y0+s2*2.35+math.sin(a)*.42, z), U(.42, .72), None, (U(-.6, .6), U(-.6, .6)))
            for k in range(16): put(['wist', 'ivy', 'rose'][k % 3], (sg*7.05, y0+U(-2.6, 2.6), 8.3+U(-.2, .5)), (1.0, 1.0, U(1.2, 2.5)) if k % 3 < 2 else .9, PI/2)
    for i in range(8):                        # roses round the temple columns
        a = (i+.5)*PI/4
        for z in np.arange(.7, 5.8, .3): put('rose' if r.random() < .5 else 'ivy', (math.cos(a)*4.6+math.cos(z*2.2)*.4, 27+math.sin(a)*4.6+math.sin(z*2.2)*.4, z+.2), U(.45, .75))
        for k in range(5): b = a+U(-.35, .35); put('hyd' if k % 2 else 'fern', (math.cos(b)*6.5, 27+math.sin(b)*6.5, 0), U(.9, 1.3)) if abs(math.cos(b)*6.5) > 1.8 else None
    for i in range(420): put('moss' if i % 3 else 'petal', (U(-1.5, 1.5), U(-4.5, 20), .065), U(.25, .6) if i % 3 else U(.6, 1.1))
    for i in range(34): put('fly', (U(-3.2, 3.2), U(-1.5, 12), U(.9, 3.2)), U(1.0, 1.7), None, (U(-.4, .4), U(-.4, .4)))
    for sg, k, y, z in ((-1, 'fox', -3.0, 1.35), (-1, 'iris', -3.35, .95), (1, 'delph', -2.9, 1.4), (1, 'rose', -3.2, .8), (1, 'iris', -3.5, .9), (-1, 'rose', -2.4, .8), (1, 'poppy', -2.5, .8), (-1, 'daisy', -3.3, .55)): put(k, (sg*(1.95 if z > .9 else 1.7)-.1, y, .3 if k == 'rose' else 0), z)
    for x, y in ((-1.95, 1.2), (1.95, 1.2), (-1.95, 6.8), (1.95, 6.8)):   # urns
        G.box('trim', (x, y, 0), (.62, .62, .7)); G.lathe('trim', (x, y, .7), [(.12, 0), (.10, .12), (.26, .3), (.34, .55), (.42, .62), (.40, .66), (.3, .6), (0, .55)], 16); put('rose', (x, y, 1.62), .85); put('fern', (x, y, 1.28), .62); put('ivy', (x, y-.28, 1.35), (.7, .5, .6)); put('iris', (x, y, 1.3), .7)
    K.fog((0, 14, 5.5), (30, 40, 11), .012); 
def x_park(G):
    r = G.rng; U = r.uniform
    def tr(x, y): a = math.atan2(y-26, x); return math.hypot(x, y-26)-22*(1+.06*math.sin(3*a+.6))
    for i in range(24000):
        x, y = U(-26, 28), 1+42*r.random()**1.5
        if abs(tr(x, y)) < 1.95 or math.hypot(x/10.2, (y-27)/6.6) < 1: continue
        put('grass', (x, y, 0), (.62, .62, U(.26, .5)))
        if i % 13 == 0: k = ['daisy', 'poppy', 'iris', 'lav', 'delph'][r.integers(5)]; put(k, (x, y, 0), U(.4, .75))
    for i in range(170): t = U(0, 2*PI); d = 22*(1+.06*math.sin(3*t+.6))+(-2.6 if i % 2 else 2.7)+U(-.3, .3); put(['hyd', 'fern', 'rose', 'fox', 'iris'][i % 5], (math.cos(t)*d, 26+math.sin(t)*d, .3 if i % 5 == 2 else 0), U(.7, 1.15))
    for i in range(120): put('petal', ((lambda a: (math.cos(a)*(22*(1+.06*math.sin(3*a+.6))+U(-1.6, 1.6)), 26+math.sin(a)*(22*(1+.06*math.sin(3*a+.6))+U(-1.6, 1.6)), .05))(U(-2.6, .3))), U(.7, 1.2))
    for i in range(16): put('fly', (U(-6, 6), U(3, 14), U(.6, 2.4)), U(1, 1.7))
    K.fog((0, 22, 7), (64, 60, 14), .005)
def x_maze(G):
    r = G.rng; U = r.uniform
    for sg in (-1, 1):
        for y in np.arange(-3, 14, .24):
            if (sg < 0 and 3.5 < y < 7) or (sg > 0 and 8.3 < y < 11.7): continue
            k = ['fern', 'iris', 'fox', 'poppy', 'daisy', 'hyd', 'grass'][r.integers(7)]; put(k, (sg*(1.42+U(-.1, .14)), y, 0), U(.42, .75))
        for i in range(60): put('rose' if i % 2 else 'wist', (sg*1.62, U(-2.5, 14), U(1.3, 2.9)), U(.4, .62))
    for i in range(200): put('petal' if i % 2 else 'moss', (U(-1.3, 1.3), U(-3, 14), .03), U(.4, .9))
    for i in range(1500): (lambda x: put('grass', (x, U(15.6, 24), 0), U(.25, .45)))(U(-9, 9))
    for i in range(12): put('fly', (U(-1.2, 1.2), U(0, 10), U(.8, 2.4)), U(.9, 1.4))
    K.light('AREA', (-.9, 1.5, 3.4), 800, 'f0ece4', 3, to=(1.8, 6, 1.2)); K.fog((0, 8, 4), (20, 30, 8), .016)
def x_fountain(G):
    r = G.rng; U = r.uniform
    for sg in (-1, 1):
        for i in range(120): a = PI/2-sg*U(.55, 2.7); k = ['iris', 'fern', 'hyd', 'fox', 'delph', 'rose', 'lav'][i % 7]; R_ = U(11.9, 13.4); put(k, (math.cos(a)*R_, 8+math.sin(a)*R_, .3 if k == 'rose' else 0), U(.75, 1.25))
        for k in range(6):
            for i in range(16): z = k*2.0+1.95; w = 8.6-k*.75; put(['fern', 'iris', 'hyd', 'rose', 'delph', 'lav'][r.integers(6)], (sg*(w+.5+U(0, 11)), 22+k*3.2+U(.3, 1.6), z+.05), U(1.0, 1.6))
    for i in range(46): x, y = U(-9, 4), U(-7.6, -3.4); put(['iris', 'lav', 'poppy', 'fern', 'daisy', 'grass'][i % 6], (x, y, 0), U(.55, 1.0)) if x < -6.4+(-3.4-y)*.2 or x > 0 else None
    for i in range(300): a, q = U(0, 6.28), U(8.4, 14); put('moss' if i % 3 else 'petal', (math.cos(a)*q, 8+math.sin(a)*q, .02), U(.4, .9))
    for i in range(20): put('fly', (U(-8, 8), U(-4, 8), U(1, 4)), U(1.1, 1.8))
    K.fog((0, 10, 7), (44, 36, 14), .004)
def x_inside(n):
    def f(G):
        r = G.rng; U = r.uniform
        if n == 'hall':
            for i in range(8):
                a = i*PI/4+PI/8
                for z in np.arange(.5, 12, .34): q = 19.6; put('ivy' if z % 1 > .3 else 'rose', (math.cos(a+math.sin(z*2.1)*.045)*q, math.sin(a+math.sin(z*2.1)*.045)*q, z+.6), U(.8, 1.3))
            for i in range(60): a = U(0, 6.28); put(['fern', 'iris', 'hyd'][i % 3], (math.cos(a)*18.6, math.sin(a)*18.6, 0), U(.9, 1.4)) if abs((a+PI/8) % (PI/4)-PI/8) > .12 else None
            for i in range(120): a, q = U(0, 6.28), U(2, 16); put('petal', (math.cos(a)*q, math.sin(a)*q, .02), U(.8, 1.4))
        if n == 'shack':
            for x in (-2.7, 2.65): put('ivy', (x, 4.5, 2.5), (.35, .3, .45), 0)
            for i in range(26): put('petal', (U(-2.4, 2.4), U(0, 4), .02), U(.3, .6))
            for x, y, k in ((-2.35, 4.05, 'lav'), (-1.9, 3.3, 'fern')): put(k, (x, y, .74 if k == 'lav' else 0), .7)
    return f
XTRA = dict(garden=x_garden, park=x_park, maze=x_maze, fountain=x_fountain, hall=x_inside('hall'), shack=x_inside('shack'))
_done = T.done
def done(s, smooth=40):
    if CUR[0] in XTRA: XTRA[CUR[0]](s)
    _done(s, smooth); spawn(s.rng)
T.done = done

# ------------------------------------------------------------ light, camera finish
_light, _fog, _render = K.light, K.fog, K.render
LK = dict(sun=1.75, area=.62, point=1.25); FOGK = dict(hall=.85, fountain=.5, garden=.7, bed=1.5, dorm=1.4, inside=.9, row=2.0, theatre=.7, shack=1.1)
AK = dict(shack=2.3, theatre=2.1, hall=2.4, pool=1.8)
def light(kind, loc, energy, col, size=.1, to=None, spot=None): return _light(kind, loc, energy*(AK.get(CUR[0], 1.) if kind == 'AREA' else .22 if kind == 'SPOT' and CUR[0] == 'theatre' else 1.)*{'SUN': LK['sun'], 'AREA': LK['area'], 'POINT': LK['point']}.get(kind, 1), col, size, to, spot)
def fog(c, sz, dens, col='b9a8ff', an=.45): return _fog(c, [q*.985 for q in sz], dens*FOGK.get(CUR[0], 1.), col, max(an, .4))
EX = dict(garden=-.25, fountain=-.30, pool=-.3, park=-.25, maze=-.2, hall=-.15, bed=-.1, dorm=0, row=-.38, inside=-.1, shack=0, theatre=0, map=-.3, mapbig=-.3)
def render(name, expo=0., spp=None, W=960, H=540, up=2, bloom=.35, leak=None, sat=1.12, look='AgX - Medium High Contrast'):
    leak = [(x, y, r, c, a*3.0) for x, y, r, c, a in (leak or [(1, .92, .5, 'ffc890', .13)])]; bpy.context.scene.cycles.tile_size = 640
    if CUR[0] == 'hall': v = bpy.context.scene.view_settings; v.use_white_balance = True; v.white_balance_whitepoint = (1.10, .90, 1.02)
    _render(name, expo+EX.get(CUR[0], 0), spp or 110, 1280, 720, 2, .5, leak, 1.04, look)
_cam = K.camera
def camera(loc, to, lens):
    if CUR[0] == 'maze': loc, to, lens = (.25, -3.2, 1.65), (-.25, 10, 1.95), 22
    return _cam(loc, to, lens)
K.light, K.fog, K.render, K.camera = light, fog, render, camera

from hd_fix import install
install(globals())
import scenes, scenes2
_hedge = scenes2.hedge
def hedge(G, a, b, h=2.6, w=.9, leaf='c_leaf', dens=2.2): 
    _hedge(G, a, b, h, w, leaf, max(dens, 8)); r = G.rng; d = (Vector((*b, 0))-Vector((*a, 0))).normalized(); n = Vector((-d.y, d.x, 0))
    for e, sg in ((a, -1), (b, 1)):
        for i in range(int(h*w*16)): G.quad(leaf, Vector((*e, 0))+d*sg*w*.42+n*r.uniform(-w*.45, w*.45)+Vector((0, 0, r.uniform(-.25, h-.55))), .75, .75, 0)
scenes2.hedge = hedge
from hd_fix import furniture
furniture(scenes, scenes2)
ALL = {**scenes.SC, **scenes2.SC2}
if __name__ == '__main__':
    for n in sys.argv[sys.argv.index('--')+1:]: CUR[0] = n; INST.clear(); MESH.clear(); K.reset(); ALL[n]()
