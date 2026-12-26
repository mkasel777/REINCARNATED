"""Second HD pass: ceiling glass, furniture, sacks, tools, water, map dressing, coloured light leaks."""
import kit as K, math, os, numpy as np, bpy
from kit import *
H_ = {}; T = K.Geo; cur = lambda: H_['CUR'][0]
RA = {'g_roof': (14., 5.4), 'g_sky': (17., 4.6)}; ARC = {}

def g_ceiling(name, W, H, seed):
    """one bay of barrel glass, mirrored about the crown: sun at the top, irises climbing from both walls"""
    g = K.Glass(W, H, seed); A = g.asp; r = g.rng; g.shatter(g.all(), 330 if A < 2.6 else 420, grad(['f8d890', 'f4c088', 'dce4ec', '9cc0e8', '5c90d0', '3460ac'], .35, lambda x, y: min(1, abs(x)/A)))
    P = [('5c34c8', '8458e8', 'b490fc', '40209c'), ('2c55d0', '4f86f0', '9cc0fc', '2038a8'), ('e07c34', 'f4a04c', 'f8cc80', 'b85424')]
    rows = [(.60, 0, .30, 0), (.76, .60, .20, 1), (.76, -.60, .20, 1)] if A < 2.6 else [(.46, 0, .28, 0), (.62, .60, .20, 1), (.62, -.60, .20, 1), (.80, 0, .20, 2)]
    for fx, y0, k, c in rows:
        x0 = -fx*A; n = 12; pts = [(-A+(x0+A)*i/n, y0*(.55+.45*i/n)+math.sin(i/n*PI)*.07*(1 if y0 >= 0 else -1)) for i in range(n+1)]; g.add(g.stroke(pts, .026, .016), '35703c')
        for sg in (-1, 1):
            g.add(g.petal(-A, y0*.55, sg*(.38+.1*abs(y0)), (x0+A)*.80, .055, .6), '4f9a4a' if sg > 0 else '2f7a4a')
            q = pts[n//2]; g.add(g.petal(q[0], q[1], sg*.75, .24, .045, .7), '7cae4c')
    for fx, y0, k, c in rows: g.iris(-fx*A, y0, k, -PI/2, P[c])
    D = np.hypot(g.x, g.y); g.add(D < .60, 'fbe6b0') if False else None
    for i in range(20): a = (i+.5)*PI/10; L = .52 if i % 2 else .34; g.add(g.petal(math.cos(a)*.27, math.sin(a)*.27, a, L, .058, .7), 'f08c34' if i % 2 else 'f8c050')
    for i in range(20): m = (D > .24) & (D < .31) & (((np.arctan2(g.y, g.x)/(2*PI)*20) % 20).astype(int) == i); g.add(m, ['3c68b8', 'f4c468'][i % 2])
    g.add(D < .24, 'fcd468')
    for i in range(12): a = i*PI/6; g.add(g.petal(math.cos(a)*.05, math.sin(a)*.05, a, .17, .035), 'f4a040')
    g.add(D < .07, 'fff4d0'); g.border(.05, ['f4c468', '3460b0', 'f09450', '88b4e4'], 22)
    k = len(g.cols); half = g.lab.shape[1]//2; g.lab = g.lab.copy(); g.lab[:, -half:] = g.lab[:, :half][:, ::-1]; return g.image(name, 2)

def rbox(s, mat, c, sz, rz=0., r=.05, bulge=(0, 0, 0), taper=1.):
    """rounded, slightly stuffed box; same placement rules as Geo.box"""
    c = Vector(c); h = np.array(sz)/2; r = min(r, min(h)*.98); Rm = Matrix.Rotation(rz, 3, 'Z'); ax = [np.array([-e, -e+r*.28, -e+r, -e*.4+0, e*.4, e-r, e-r*.28, e]) if e > r*1.7 else np.array([-e, -e+r*.28, -e+r, e-r, e-r*.28, e]) for e in h]
    def pt(p, a):
        q = np.clip(p, -(h-r), h-r); d = p-q; L = np.linalg.norm(d); o = q+d/L*r if L > 1e-9 else p; b, c_ = [(1, 2), (0, 2), (0, 1)][a]; o = o.copy(); o[a] += np.sign(p[a])*bulge[a]*(1-(p[b]/h[b])**2)*(1-(p[c_]/h[c_])**2); t = 1+(taper-1)*(o[2]/h[2]*.5+.5); return c+Rm @ Vector((o[0]*t, o[1]*t, o[2]+h[2]))
    for a in range(3):
        b, d = [(1, 2), (0, 2), (0, 1)][a]
        for sg in (-1, 1):
            g = []
            for u in ax[b]:
                row = []
                for v in ax[d]: p = np.zeros(3); p[a] = sg*h[a]; p[b] = u; p[d] = v; row.append(pt(p, a))
                g.append(row)
            for i in range(len(g)-1):
                for j in range(len(g[0])-1): s.poly(mat, [g[i][j], g[i+1][j], g[i+1][j+1], g[i][j+1]])
def slab(s, mat, c, R, pts, y0, y1, ch=.012):
    """upright outline (x,z), extruded y0 -> y1, softened on both faces"""
    c = Vector(c); m = np.mean(pts, 0); inn = [tuple(np.array(p)+(m-np.array(p))/max(1e-6, np.linalg.norm(m-np.array(p)))*ch) for p in pts]; e = ch*(1 if y1 > y0 else -1); L = [(inn, y0), (pts, y0+e), (pts, y1-e), (inn, y1)]; V = [[c+R @ Vector((x, y, z)) for x, z in q] for q, y in L]; s.poly(mat, V[0]); s.poly(mat, V[3][::-1])
    for A, B in zip(V, V[1:]):
        for i in range(len(A)): j = (i+1) % len(A); s.poly(mat, [A[i], A[j], B[j], B[i]])
def oval(w, h, z, p=2.6, n=26): return [(w/2*math.copysign(abs(math.cos(a))**(2/p), math.cos(a)), z+h/2*math.copysign(abs(math.sin(a))**(2/p), math.sin(a))) for a in np.arange(n)*2*PI/n]
def archtop(w, h, rise, n=12): return [(-w/2, 0), (w/2, 0)]+[(w/2*math.cos(a), h-rise+rise*math.sin(a)) for a in np.linspace(0, PI, n)]

def chair(G, c, rz, mat='dark', seat='fabric'):
    c = Vector(c); R = Matrix.Rotation(rz, 3, 'Z'); q = lambda x, y, z: c+R @ Vector((x, y, z))
    for x in (-1, 1):
        G.sweep(mat, [q(x*.20, -.20, .44), q(x*.215, -.225, .30), q(x*.20, -.205, .12), q(x*.215, -.23, 0)], .026, 8, .014)
        G.sweep(mat, [q(x*.215, .27, 0), q(x*.20, .215, .22), q(x*.195, .20, .45), q(x*.20, .225, .70), q(x*.185, .27, .92)], .022, 8, .017); G.lathe(mat, q(x*.185, .272, .91), [(.018, 0), (.027, .02), (.02, .045), (0, .055)], 10)
        G.sweep(mat, [q(x*.205, -.20, .20), q(x*.20, .20, .20)], .011, 6)
    G.sweep(mat, [q(-.205, 0, .20), q(.205, 0, .20)], .011, 6); rbox(G, mat, q(0, 0, .39), (.46, .45, .055), rz, .02); rbox(G, seat, q(0, -.005, .435), (.45, .44, .075), rz, .037, (0, 0, .022))
    Rb = R @ Matrix.Rotation(-.13, 3, 'X'); o = q(0, .195, .52); slab(G, mat, o, Rb, oval(.37, .44, .22), .0, .035); slab(G, seat, o, Rb, oval(.30, .36, .22), -.022, .055, .018)
    G.sweep(mat, [q(x*.19, .262+.03*(1-(x)**2), .90+.045*(1-x*x)) for x in np.linspace(-1, 1, 9)], .021, 8)
def armchair(G, c, rz, m='fabric2'):
    c = Vector(c); R = Matrix.Rotation(rz, 3, 'Z'); q = lambda x, y, z: c+R @ Vector((x, y, z))
    for x in (-.4, .4):
        for y in (-.34, .36): G.lathe('dark', q(x, y, 0), [(.025, 0), (.04, .07), (.045, .13)], 10)
    rbox(G, m, q(0, .02, .12), (.86, .82, .20), rz, .05); rbox(G, m, q(0, -.06, .31), (.66, .68, .17), rz, .08, (0, 0, .035)); Rb = R @ Matrix.Rotation(-.12, 3, 'X'); slab(G, m, q(0, .27, .28), Rb, archtop(.90, .80, .26), 0, .20, .06); slab(G, m, q(0, .27, .42), Rb, archtop(.60, .56, .20), -.07, .02, .05)
    for x in (-1, 1): rbox(G, m, q(x*.42, -.04, .14), (.17, .78, .40), rz, .07); G.sweep(m, [q(x*.42, -.44, .55), q(x*.42, .28, .57)], .10, 16); G.lathe(m, q(x*.42, -.44, .46), [(0, 0), (.0, 0)], 3) if False else slab(G, 'dark', q(x*.42, -.44, .55), R, [(math.cos(a)*.085, math.sin(a)*.085) for a in np.arange(18)*PI/9], -.012, .02, .008)

def furniture(S1, S2):
    S1.chair = chair; S1.armchair = armchair; S2.armchair = armchair if hasattr(S2, 'armchair') else None; base = S2.plate
    def plate(G, m, f, pts, d=-.05, th=.025, a0=0., b0=0., rot=0.):
        co, si = math.cos(rot), math.sin(rot); P = [np.array((a0+x*co-y*si, b0+x*si+y*co)) for x, y in pts]
        if m in ('label', 'black', 'peg'): return base(G, m, f, pts, d, th, a0, b0, rot)
        X = np.array(pts); w, h = np.ptp(X[:, 0]), np.ptp(X[:, 1])
        if m in ('handle', 'red') and len(pts) == 4 and max(w, h) > 4.5*min(w, h):      # turned wooden handle
            i = 0 if w < h else 1; e0, e1 = ((P[0]+P[1])/2, (P[2]+P[3])/2) if i == 0 else ((P[0]+P[3])/2, (P[1]+P[2])/2); r = min(w, h)*.5; dd = d-th/2; t = np.linspace(0, 1, 9); sw = [1.22, 1.3, 1.12, .98, .94, .92, .92, .94, .9]
            for k in range(8): A, B = e0+(e1-e0)*t[k], e0+(e1-e0)*t[k+1]; G.sweep(m, [f(*A, dd), f(*B, dd)], r*sw[k], 12, r*sw[k+1])
            return
        if m == 'steel' and len(pts) == 4 and w > .6 and h < .4:      # saw blade: cut teeth on the lower edge
            n = 34; lo = []
            for k in range(n): A, B = P[0]+(P[1]-P[0])*k/n, P[0]+(P[1]-P[0])*(k+1)/n; lo += [A, A+(B-A)*.75-np.array((0, .017))]
            P = lo+P[1:]; ch = 0
        else: ch = min(.010, .10*min(w, h)+.001, th*.45)
        n = len(P); ar = sum(P[i][0]*P[(i+1) % n][1]-P[(i+1) % n][0]*P[i][1] for i in range(n)); inn = []
        for i in range(n):
            a = P[i]-P[i-1]; b = P[(i+1) % n]-P[i]; a = a/(np.linalg.norm(a)+1e-9); b = b/(np.linalg.norm(b)+1e-9); v = np.array((-(a+b)[1], (a+b)[0])); v = v/(np.linalg.norm(v)+1e-9)*(1 if ar > 0 else -1); inn.append(P[i]+v*ch)
        L = [[f(*p, d) for p in P], [f(*p, d-th+ch*.7) for p in P], [f(*p, d-th) for p in inn]]; G.poly(m, L[0]); G.poly(m, L[2][::-1])
        for A, B in ((L[0], L[1]), (L[1], L[2])):
            for i in range(n): j = (i+1) % n; G.poly(m, [A[i], A[j], B[j], B[i]])
    S2.plate = plate; mf = S2.memory_frame
    def film():
        p = os.path.join(K.HERE, 'tex', 'iris_film.png'); return bpy.data.images.load(p) if os.path.exists(p) else mf()
    S2.memory_frame = film

def x_map(G):
    r = G.rng; U = r.uniform; import scenes2 as S2; M = G.M; M.sheer('foam', 'ffffff', .5); M.pbr('sand', K.tex_plain('c8b088', 'ecdcb8', seed=171), 12, .95, .2)
    def rad(a, k): q = S2.RIM(a); w = 1+.05*math.sin(3*a+1)+.035*math.sin(7*a); return q[0]*k*w, q[1]*k*w
    P = lambda a, k, z: Vector((math.cos(a)*rad(a, k)[0], math.sin(a)*rad(a, k)[1], z)); n = 360; tw = 2*PI/n
    for i in range(n):
        a, b = i*tw, (i+1)*tw; G.poly('sand', [P(a, .945+.012*math.sin(9*a), .10), P(b, .945+.012*math.sin(9*b), .10), P(b, .992, .10), P(a, .992, .10)])
        for k0, wd, ph in ((1.068, .014, 0), (1.10, .006, 2), (1.135, .004, 4)): f = lambda t: k0+.010*math.sin(17*t+ph)+.006*math.sin(41*t+ph*2); g = lambda t: wd*(.35+.65*abs(math.sin(23*t+ph))); G.poly('foam', [P(a, f(a), -4.85), P(b, f(b), -4.85), P(b, f(b)+g(b), -4.85), P(a, f(a)+g(a), -4.85)])
    for i in range(520): a = U(0, 2*PI); k = U(.995, 1.075); z = -6+(1.075-k)*62; s_ = U(.8, 2.6); G.lathe('stone', P(a, k, z), [(s_, 0), (s_*U(.8, 1.1), s_*.5), (s_*.55, s_*1.05), (0, s_*1.2)], 7, sx=U(.7, 1.3), sy=U(.7, 1.3), rz=U(0, 3))
    bad = [(-64, 0, 14, 31), (0, -46, 18, 26), (0, 54, 24, 26), (58, 0, 24, 29), (-128, 0, 25, 31), (-88, 84, 18, 22), (80, 82, 19, 15), (93, -20, 14, 12)]
    def free(x, y): return math.hypot(x, y) > 31.5 and not any(abs(x-u) < w and abs(y-v) < h for u, v, w, h in bad) and not (abs(y) < 4 or (abs(x) < 4 and y < 0)) and abs(math.hypot((x-130)/20, (y+4)/28)-1) > .17
    put = H_['put']; pt = []
    while len(pt) < 5200:
        a = U(0, 2*PI); k = .93*math.sqrt(r.random()); q = P(a, k, 0)
        if free(q.x, q.y): pt.append(q)
    for i, q in enumerate(pt): put('grass', q, U(2.2, 3.8))
    for i in range(150):
        q = pt[r.integers(len(pt))]; k = ['iris', 'lav', 'poppy', 'daisy', 'hyd', 'rose', 'delph'][i % 7]
        for j in range(7): p = q+Vector((U(-4, 4), U(-3, 3), .9 if k == 'rose' else 0)); put(k, p, U(2.4, 3.6)) if free(p.x, p.y) else None
    for sx, sy, a in ((-60, -118, .5), (74, -122, -.3), (150, 96, 2.2)):      # sail boats
        R = Matrix.Rotation(a, 3, 'Z'); c = Vector((sx, sy, -5)); q = lambda x, y, z: c+R @ Vector((x, y, z)); sec = [(-7, .3, 2.6), (-4, 1.7, 2.1), (0, 2.1, 1.9), (4, 1.5, 2.2), (7.5, .1, 3.0)]
        for (x0, w0, h0), (x1, w1, h1) in zip(sec, sec[1:]):
            for sg in (-1, 1): G.poly('wood', [q(x0, 0, -.3), q(x1, 0, -.3), q(x1, sg*w1, h1), q(x0, sg*w0, h0)])
            G.poly('path', [q(x0, -w0, h0-.3), q(x1, -w1, h1-.3), q(x1, w1, h1-.3), q(x0, w0, h0-.3)])
        G.sweep('wood', [q(.5, 0, 1), q(.5, 0, 17)], .2, 6); G.poly('linen' if 'linen' in M.m else 'foam', [q(.2, 0, 3.4), q(-6.4, .8, 3.6), q(-2.6, 1.0, 9), q(.2, 0, 16)]); G.poly('linen' if 'linen' in M.m else 'foam', [q(.8, 0, 3.8), q(7, .5, 3.6), q(.8, 0, 14)])

def p_foam(s):
    for i in range(130): v = Vector(s.r.normal(size=3)); p = s.rv()*s.r.uniform(0, .5)+Vector((0, 0, abs(s.r.normal())*.13)); s.blade(p, v, Vector(s.r.normal(size=3)), s.r.uniform(.012, .05), s.r.uniform(.006, .02), 'white', .8, 2, .3)

def install(h):
    H_.update(h); gv = K.g_vines; K.g_vines = lambda name, W=768, H=768, seed=7, *a, **k: g_ceiling(name, 1024, 512, seed) if name == 'roof' else g_ceiling(name, 1400, 420, seed) if name == 'v3' else gv(name, W, H, seed, *a, **k)
    h['PR']['foam'] = p_foam; put = h['put']; _poly, _box, _lathe, _sweep, _quad, _vault = T.poly, T.box, T.lathe, T.sweep, T.quad, T.vault
    def poly(s, mat, pts, uv=None, off=0.):
        if mat in RA and len(pts) == 4:
            if mat not in ARC:
                A = K.arch(RA[mat][0], RA[mat][1], 8, True); L = np.concatenate([[0], np.cumsum([math.dist(a, b) for a, b in zip(A, A[1:])])]); X = np.array([a[0] for a in A]); o = np.argsort(X); ARC[mat] = (X[o], (L/L[-1])[o])
            y0 = min(p[1] for p in pts); uv = [(float(np.interp(p[0], *ARC[mat])), .0 if p[1] <= y0+1e-6 else 1.) for p in pts]
        return _poly(s, mat, pts, uv, off)
    def box(s, mat, c, sz, rz=0., taper=1.):
        if cur() == 'theatre' and mat == 'seat':
            if sz[2] < .5: return rbox(s, mat, c, sz, rz, .06, (0, 0, .03))
            R = Matrix.Rotation(-0., 3, 'X'); c = Vector(c); slab(s, 'wood', c, R, archtop(.74, .88, .20, 14), -.075, -.025, .012); slab(s, mat, c+Vector((0, 0, .10)), R, archtop(.60, .68, .16, 14), -.098, -.05, .022); slab(s, mat, c+Vector((0, 0, .05)), R, archtop(.66, .78, .18, 14), -.03, .085, .035)
            return slab(s, 'gold', c+Vector((0, 0, .815)), R, oval(.10, .045, 0, 2, 14), -.086, -.07, .004)
        if cur() == 'theatre' and mat == 'wood' and sz[0] < .1 and sz[1] == .6: return rbox(s, mat, c, (.085, .6, .62), rz, .035)
        if mat in ('fabric', 'fabric2') and cur() not in ('map', 'mapbig') and min(sz) > .1: return rbox(s, mat, c, sz, rz, min(.09, .32*min(sz)), (0, 0, .02) if sz[2] < .6 else (0, .015, 0), taper)
        return _box(s, mat, c, sz, rz, taper)
    def lathe(s, mat, c, prof, n=12, flute=0., sx=1., sy=1., fold=None, rz=0.):
        if mat == 'sack' and fold:
            k = prof[0][0]/.26; c = Vector(c); ph = s.rng.uniform(0, 6); q = np.array([(.02, 0), (.24, 0), (.34, .045), (.385, .15), (.385, .29), (.33, .41), (.21, .49), (.105, .54), (.088, .565), (.115, .60), (.175, .67), (.18, .69), (.15, .68), (.08, .60)]); i = np.arange(len(q)); t = np.linspace(0, len(q)-1, 60); sm = lambda v: np.convolve(np.pad(np.interp(t, i, v), 3, 'edge'), np.ones(7)/7, 'valid'); R_, Z_ = sm(q[:, 0]), sm(q[:, 1]); rings = []
            for r_, z in zip(R_, Z_):
                nk = math.exp(-((z-.56)/.10)**2); row = []
                for a in np.arange(72)*2*PI/72:
                    f = 1+.05*math.sin(2*a+ph)+.035*math.sin(3*a-ph+z*6)*(1-nk)+.15*nk*math.sin(13*a+ph)+.022*math.sin(9*a+z*22+ph)*(1-nk)+.02*math.sin(17*a-z*30); row.append(c+Vector((math.cos(a)*r_*f*k, math.sin(a)*r_*f*k, (z+.012*math.sin(4*a+ph)*(z > .1)-.03*(z > .5)*math.sin(a+ph))*k)))
                rings.append(row)
            for A, B in zip(rings, rings[1:]):
                for j in range(72): _poly(s, mat, [A[j], A[(j+1) % 72], B[(j+1) % 72], B[j]], [(j/16, 0), ((j+1)/16, 0), ((j+1)/16, .1), (j/16, .1)])
            for dz in (0, .022): _sweep(s, 'handle', [c+Vector((math.cos(a)*.108*k, math.sin(a)*.108*k, (.548+dz)*k)) for a in np.arange(20)*PI/10], .013*k, 8, closed=True)
            return
        return _lathe(s, mat, c, prof, n, flute, sx, sy, fold, rz)
    def sweep(s, mat, pts, r, n=6, r1=None, closed=False):
        if cur() == 'fountain' and mat == 'water' and r == .035:           # fine parabolic jets
            if 'jet' not in s.M.m: s.M.sheer('jet', 'eaf8fc', .62)
            a, b = Vector(pts[0]), Vector(pts[-1]); u = Vector((-(b-a).y, (b-a).x, 0)).normalized()
            for k in range(6): h = s.rng.uniform(1.35, 1.75); e = b+u*s.rng.uniform(-.14, .14)+(b-a).normalized()*s.rng.uniform(-.2, .2); _sweep(s, 'jet', [a.lerp(e, t)+Vector((0, 0, h*4*t*(1-t))) for t in np.linspace(0, 1, 18)], .011, 5, .020)
            for k in range(3): put('foam', b+Vector((s.rng.uniform(-.2, .2), s.rng.uniform(-.2, .2), 0)), s.rng.uniform(.5, .9))
            return
        return _sweep(s, mat, pts, r, n, r1, closed)
    def quad(s, mat, c, w, h, yaw, tilt=0., u=(0, 1)):
        if mat != 'c_fall': return _quad(s, mat, c, w, h, yaw, tilt, u)
        c = Vector(c); flat = abs(yaw) < 1e-6
        if flat and cur() == 'fountain': n = w/1.05; k = c.x/n; c.y += .03 if False else 0; w = n; c.y = c.y+(.03 if (round((c.x+99)/n) % 2) else 0)*0
        elif flat: k = 0
        else: a = yaw-PI/2; w = w/.8*1.004; k = a/(w/3.3) if False else a*22/(2*PI)*(1 if c.z < 2 else 14/22)
        for j in range(int(5*w)+1): x = s.rng.uniform(-.5, .5)*w; put('foam', c+Vector((math.cos(yaw)*x, math.sin(yaw)*x, .06)), s.rng.uniform(.5, 1.0))
        return H_['K_quad'](s, mat, c, w, h, yaw, tilt, (k*.5-.25, k*.5+.25))
    def vault(s, mat, rib, x0, x1, ys, z, rise, r=.16, n=8, rnd=False): return _vault(s, mat, rib, x0, x1, list(ys)+[34.1] if cur() == 'dorm' else ys, 10.9 if cur() == 'dorm' else z, rise, r, n, rnd)
    H_['K_quad'] = h['_quad']; T.poly, T.box, T.lathe, T.sweep, T.quad, T.vault = poly, box, lathe, sweep, quad, vault
    # falling water: one continuous sheet with foam streaks
    cd = K.card
    def card(name, S, paint, W=None):
        if name != 'fall': return cd(name, S, paint, W)
        S = 768; r = np.random.default_rng(11); y = np.linspace(0, 1, S)[:, None]; a = vnoise(S, S, 2, 30, r)*.45+vnoise(S, S, 4, 90, r)*.35+vnoise(S, S, 9, 200, r)*.2; st = np.clip((a-.46)*4.2, 0, 1); foam = np.clip(1-y/.14, 0, 1)**1.5+np.clip((y-.93)/.07, 0, 1); C = rgb('6cb4cc')*(1-st)[..., None]+rgb('f4fcff')*st[..., None]; C = C+(1-C)*np.clip(foam*.8, 0, 1)[..., None]
        return to_image(name, C.astype(np.float32), np.clip(.34+.55*st+foam*.5-.25*np.clip(.42-a, 0, 1), .12, .95).astype(np.float32))
    K.card = card
    # richer colour in the light that passes through glass
    gl = K.Mats.glass
    def glass(s, n, im, k=2.5, through=1.5, gamma=1.25):
        gl(s, n, im, k, through, gamma); t = s.m[n].node_tree; mu = next(q for q in t.nodes if q.type == 'VECT_MATH'); src = mu.inputs[0].links[0].from_socket; hs = t.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value = 1.7; hs.inputs['Value'].default_value = 1.12; t.links.new(src, hs.inputs['Color']); t.links.new(hs.outputs[0], mu.inputs[0])
    K.Mats.glass = glass; pb = K.Mats.pbr
    def pbr(s, n, img, tile=2., rough=.8, bump=.35, metal=0., tint=None, sheen=0):
        if n == 'steel': metal, rough = .55, .26
        pb(s, n, img, tile, rough, bump, metal, tint, sheen)
        if n in ('seat', 'sack'):
            t = s.m[n].node_tree; b = next(q for q in t.nodes if q.type == 'BSDF_PRINCIPLED'); g = h['N'](t); o = b.inputs['Base Color'].links[0].from_socket
            if n == 'seat': g.l(g.scale(o, g.rng(g.noise(3, 2), .3, .7, .50, .66)), b.inputs['Base Color'])
            else:
                uv = g.n('TexCoord').outputs['UV']; w = []
                for ax in (0, 1): q = g.n('TexWave', bands_direction='XY'[ax]); q.inputs['Scale'].default_value = 9 if ax == 0 else 20; q.inputs['Distortion'].default_value = 1.2; g.l(uv, q.inputs['Vector']); w.append(q.outputs[1])
                m = g.m('MULTIPLY', w[0], w[1]); g.l(g.scale(o, g.rng(m, 0, 1, .52, .98)), b.inputs['Base Color']); u = g.n('Bump'); u.inputs['Strength'].default_value = .8; u.inputs['Distance'].default_value = .006; g.l(m, u.inputs['Height']); g.l(b.inputs['Normal'].links[0].from_socket, u.inputs['Normal']); g.l(u.outputs[0], b.inputs['Normal'])
    K.Mats.pbr = pbr
    # soft coloured lens leaks (amber, rose, violet-blue)
    ti = K.to_image; LK = [(1.02, .95, .50, 'ffa850', .24), (.80, 1.08, .34, 'ff7898', .15), (-.03, .80, .42, '6c80ff', .15), (.02, .10, .30, 'ff9860', .08), (1.03, .30, .30, 'a878ff', .09)]
    def to_image_(name, C, *a):
        if name.endswith('_o') and cur() not in ('map', 'mapbig'):
            H, W = C.shape[:2]; y, x = np.mgrid[0:H, 0:W]; u, v = x/W, y/H; C = C.copy(); f = -1 if cur() in ('hall', 'dorm', 'fountain', 'shack', 'maze') else 1
            for cx, cy, R, col, k in LK: cx = 1-cx if f < 0 else cx; C = 1-(1-C)*(1-rgb(col)*(k*np.exp(-(((u-cx)*1.5)**2+(v-cy)**2)/R**2))[..., None])
            C = np.clip(C, 0, 1).astype(np.float32)
        return ti(name, C, *a)
    K.to_image = to_image_; h['XTRA']['mapbig'] = x_map
    gt = K.Mats.glowtex
    def glowtex(s, n, im, k=1.): return gt(s, n, im, .62 if n == 'g_screen' else k)
    K.Mats.glowtex = glowtex
    def x_dorm(G): [G.box('stone', (q*7.7, 33.4, 0), (.6, 1.7, 17)) for q in (-1, 1)]
    h['XTRA']['dorm'] = x_dorm
    xf = h['XTRA']['fountain']
    def x_f(G): xf(G); K.fog((0, 8, 1.4), (9, 9, 2.2), .05); K.fog((0, 22, 2.5), (18, 6, 5), .03)
    h['XTRA']['fountain'] = x_f
