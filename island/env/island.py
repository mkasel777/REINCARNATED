"""The whole island outdoors, in parts that bake one at a time. Run: Blender -b --factory-startup -P env/island.py -- ground hall ...
Garden, fountain and pool are the approved scenes themselves, moved into place; the rest uses the same parts on the sizes in game/map.js."""
import sys, os, json, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy
from mathutils import Vector, Matrix
import bake as B, scenes3 as S3
H, K, S, S2, T = B.H, B.K, B.S, B.S2, B.T; F, PI = K.F, math.pi; LAY = json.load(open(os.path.join(K.HERE, 'layout.json')))
SUN = (-.52, .66, -.54); PARTS = {}; ARGS = sys.argv[sys.argv.index('--')+1:]; INFO, MAT = {}, {}
gx, gy, gw, gh = LAY['grid']; BITS = np.frombuffer(LAY['bits'].encode(), np.uint8).reshape(gh, gw) == 49
def free(x, y): i, j = int(round((x-gx)*2)), int(round((y-gy)*2)); return 0 <= i < gw and 0 <= j < gh and not BITS[j, i]
SEG = [(np.array(a), np.array(b), w) for k, w in (('old', 4.4), ('loop', 3.)) for R in LAY['roads'][k] for a, b in zip(R, R[1:])]
SA = np.array([s[0] for s in SEG], float); SD = np.array([s[1] for s in SEG], float)-SA; SW = np.array([s[2] for s in SEG])/2; SL = (SD**2).sum(1)
def road(x, y): p = np.array((x, y))-SA; t = np.clip((p*SD).sum(1)/SL, 0, 1); return float((np.hypot(*(p-SD*t[:, None]).T)-SW).min())     # metres from the nearest path edge
SHORE = np.array(LAY['shore']); SR = np.hypot(*SHORE.T); SAN = np.arctan2(SHORE[:, 1], SHORE[:, 0]) % (2*PI); so = np.argsort(SAN)
def edge(x, y): return math.hypot(x, y)/float(np.interp(math.atan2(y, x) % (2*PI), SAN[so], SR[so], period=2*PI))
def on_plan(x, y):
    """flat things grass must not cover"""
    if math.hypot(x, y) < 28.3 or math.hypot(x, y-44) < 17.2 or (-151 < x < -105 and -29 < y < 29) or (63 < x < 97 and 69 < y < 95): return True
    a = math.atan2((y+4)/28, (x-130)/20); d = 1+.05*math.sin(3*a); q = math.hypot((x-130)/20, (y+4)/28)/d; return abs(q-1) < .088 or math.hypot((x-130)/9.4, (y+2)/6) < 1

# ---------- collecting ----------
SMALL = ('grass', 'petal', 'moss', 'fly', 'foam')
def spawn(r):
    col = bpy.data.collections.get('plants') or bpy.data.collections.new('plants')
    if col.name not in bpy.context.scene.collection.children: bpy.context.scene.collection.children.link(col)
    for k, c, sc, rz, tl in H.INST: v = int(r.integers(3)); rr = r.uniform(0, 2*PI) if rz is None else rz; B.PLANTS.append([k, v, Vector(c), tuple(sc), rr, tl, rz is not None, float(r.random()), None])
    H.INST.clear()
B.spawn = spawn
def begin(cur): H.CUR[0] = cur; H.INST.clear(); B.GEO.clear(); B.PLANTS.clear(); B.PANES.clear(); B.INFO.clear()
SHARED = set()
def collect(name, prefix='', move=(0, 0, 0), rot=0., keep=None, area=300):
    """take what was just built, move it to its place on the island and file it under a part"""
    R = Matrix.Rotation(rot, 3, 'Z'); t = Vector(move); f = lambda v: R @ Vector(v)+t; P = PARTS.setdefault(name, dict(geo={}, plants=[], panes=[], lamps=[])); same = {}
    for m, (V, Fc, U) in B.GEO.items():
        q = m if m in SHARED and m in INFO else prefix+m
        if q not in INFO: INFO[q] = dict(B.INFO[m]); MAT[q] = B.MATS.m[m]; B.MATS.m[m].name = q
        if m in B.WATER: INFO[q]['img'] = next(t.image for t in MAT[q].node_tree.nodes if t.type == 'TEX_IMAGE' and t.image)     # the pool swaps in its mosaic after the material is made
        W = [f(v) for v in V]; g = P['geo'].setdefault(q, ([], [], [])); k0 = len(g[0]); used = {}; i = 0
        for fc in Fc:
            p = [W[a] for a in fc]; uv = U[i:i+len(fc)]; i += len(fc); c = sum(p, Vector())/len(p)
            if keep and not keep(c): continue
            if max(abs(a.z-t.z) for a in p) < .03 and K_area(p) > area: continue
            for a in fc:
                if a not in used: used[a] = len(g[0]); g[0].append(W[a])
            g[1].append(tuple(used[a] for a in fc)); g[2].extend(uv)
        same[m] = q
    for q in B.PLANTS:
        c = f(q[2])
        if keep and not keep(c): continue
        if prefix and q[0] not in ('petal', 'moss', 'fly', 'foam') and c.z < 1.5 and road(c.x, c.y) < .1: continue
        P['plants'].append([q[0], q[1], c, q[3], q[4]+rot, q[5], q[6], q[7], None])
    for m, a, uu, vv, ar in B.PANES:
        a = f(a)
        if keep is None or keep(a): P['panes'].append((same.get(m, m), list(a), list(R @ Vector(uu)), vv, ar))
def K_area(p): n = Vector((0, 0, 0)); [n.__iadd__((p[i]-p[0]).cross(p[i+1]-p[0])) for i in range(1, len(p)-1)]; return n.length/2
def scene(fn, cur, *a, **k):
    begin(cur)
    try: fn()
    except B.Stop: pass
    collect(*a, **k)

# ---------- materials shared by all parts ----------
def mats():
    M = S.out_mats(); r = K.tex_plain
    M.pbr('hedge', r('16300f', '2c5220', base=24, seed=130), 1, 1.); M.pbr('track', r('a8583c', 'c47c54', base=48, seed=141), 2, .95, .3); M.flat('line', 'ece4d4', .8); M.pbr('sand', r('c8b088', 'ecdcb8', seed=171), 6, .95, .2); M.pbr('plank', K.tex_wood('5a4430', '94744e', 5, seed=120), 1.6, .85, .5)
    M.pbr('bark', r('33241a', '6a4e38', base=20, seed=77), 1.2, .95, .6); M.glowtex('g_iw', K.g_iris_window('iw', 512, 1024, 3), 1.25); M.glowtex('g_vv', K.g_vines('vv', 1024, 1024, 9, ('3460b0', '78a8e0', 'f0b080', 'f4c070')), 1.0); M.glass('g_dome', K.g_dome('dome', 1024), 1.35); M.glowtex('g_su', K.g_sun('isu', 9), 1.2)
    for i, h in enumerate(S.HUES): M.glowtex('g_d%d' % i, K.g_emblem('d%d' % i, h, i), 1.15)
    for i, sh in enumerate(S.SHOPS):
        n = 128; y, x = np.mgrid[0:n, 0:n]; k = ((x//16) % 2)[..., None]; M.pbr('aw%d' % i, (K.rgb(sh[0])*k+K.rgb('e8dcf0')*(1-k)).astype(np.float32)*(.8+.3*K.fbm(n, base=8, octv=3)[..., None]), 2.2, .9, 0.); M.glowtex('g_s%d' % i, K.g_vines('s%d' % i, 768, 512, 94+i, sh[1], (sh[0], 'ffffff', '8a5cff')), 1.2)
    S.water_mat(M, 'sea', '2c6484', '4c88a0', .10); M.tile['sea'] = 40; S.water_mat(M, 'pond', '2c7484', 'b4e4e0', .12); M.glass('g_a', K.g_iris_window('ka', 512, 1024, 142, 5), 1.5); M.glass('g_b', K.g_sun('kb', 143), 1.5); return M
def fresh(M, cur='isl'): begin(cur); G = K.Geo(M); B.MATS = M; B.INFO.update(BASEINFO); return G
def finish(G, name, **k): B.done(G); collect(name, **k)
wframe = lambda x, y, a: F((x, y, 0), (-math.sin(a), math.cos(a), 0), (-math.cos(a), -math.sin(a), 0))     # wall seen from outside; a = way it faces
def gable(G, cx, cy, w, d, z, rise, disc=True):
    """pitched roof over a w x d plan, ridge along y"""
    V = lambda x, y, q: (cx+x, cy+y, z+q); W, D = w/2, d/2
    for y in (-D+.5, D-.5): G.poly('trim', [V(-W, y, 0), V(W, y, 0), V(0, y, rise)]); 
    for s in (-1, 1):
        G.poly('roof', [V(s*W, -D, 0), V(s*W, D, 0), V(0, D, rise+.05), V(0, -D, rise+.05)]); G.sweep('trim', [V(s*W, -D+.3, .05), V(0, -D+.3, rise+.1)], .28, 6); G.sweep('trim', [V(s*W, D-.3, .05), V(0, D-.3, rise+.1)], .28, 6)
        if disc: y = s*(D-.42); q = [V(math.cos(t*PI/10)*rise*.26, y, rise*.4+math.sin(t*PI/10)*rise*.26) for t in range(20)]; G.poly('g_su', q, [(.5+.5*math.cos(t*PI/10), .5+.5*math.sin(t*PI/10)) for t in range(20)]); G.sweep('gold', q, .1, 6, closed=True)
def shell(G, cx, cy, w, d, h, plinth=.5): G.box('stone', (cx, cy, 0), (w, d, h)); G.box('trim', (cx, cy, 0), (w+.24, d+.24, plinth)); G.box('trim', (cx, cy, h-.9), (w+.5, d+.5, .5)); G.box('trim', (cx, cy, h-.4), (w+1.3, d+1.3, .4))
def climb(G, f, a0, a1, z, n, L=2.4): G.ivy(f, a0, a1, z, n, -.2, L)
def portal(G, f, w, h, glass='g_su'): S3.door(G, f, w, h, d=-.2); G.pane(glass, f, 0, w*1.02, h+.2, h+.3, w*.5, -.12, mull=2, r=.06); [G.column('trim', f(q*(w/2+.75), 0, -.42), .27, h+.9) for q in (-1, 1)]; G.box('trim', f(0, h+w*.5+.35, -.2), (w+2.4, .7, .3), math.atan2(f.u.y, f.u.x))
def pots(G, *p): [S.pot(G, (x, y, 0), l, k) for x, y, l, k in p]

def p_hall(M):
    G = fresh(M); R = 20.; Rc = R/math.cos(PI/8); r = G.rng
    for i in range(8):
        a = i*PI/4; f = wframe(math.cos(a)*R, math.sin(a)*R, a); hs = R*math.tan(PI/8); G.poly('stone', [f(-hs, 0), f(hs, 0), f(hs, 22), f(-hs, 22)]); G.pane('g_iw', f, 0, 8, 7, 13, 5.5, -.12, mull=2, r=.14, bars=1); G.box('trim', f(0, 6.5, -.1), (9.4, .5, .4), a+PI/2)
        if i % 2 == 0: portal(G, f, 2.6, 3.6)
        else: G.pane('g_su', f, 0, 4, .7, 3.4, 2, -.1, mull=1, r=.12)
        for q in range(3): b = PI/8+a+q*PI/12; G.column('trim', (math.cos(b)*24, math.sin(b)*24, 0), .84, 17)
        climb(G, f, -hs, hs, 6.4, 8, 2.6)
        for s in (-1, 1): p = f(s*5.4, 0, -.9); S.pot(G, p, 'c_leaf', 1.8); [H.put(k, f(s*q, 0, -.6), z) for k, q, z in (('hyd', 3.4, 1.2), ('iris', 4.2, .9), ('fern', 6.6, 1.2), ('rose', 7.3, 1.0))]
        dm = [(1, 0), (.93, 3.6), (.8, 7), (.62, 10), (.41, 12.2), (.17, 13.4), (0, 13.6)]; V = lambda j, k: Vector((math.cos(PI/8+j*PI/4)*21*dm[k][0], math.sin(PI/8+j*PI/4)*21*dm[k][0], 22.9+dm[k][1])); UV = lambda p: (.5+p.x/42, .5+p.y/42)
        for k in range(6): q = [V(i, k), V(i+1, k), V(i+1, k+1), V(i, k+1)][:3 if k == 5 else 4]; G.poly('g_dome', q, [UV(p) for p in q]); G.sweep('gold', [V(i, k), V(i+1, k)], .12, 6)
        G.sweep('trim', [V(i, k) for k in range(7)], .36, 8, .2)
        o = lambda q, z, j: (math.cos(PI/8+j*PI/4)*q, math.sin(PI/8+j*PI/4)*q, z); U_ = a+PI/8
        for (q0, z0), (q1, z1), m in (((25.6, 17), (25.6, 18.2), 'trim'), ((25.6, 18.2), (26.6, 18.5), 'trim'), ((26.6, 18.5), (26.6, 19), 'trim'), ((26.8, 19), (20, 22.4), 'roof'), ((22.6, 17), (25.6, 17), 'trim'), ((21.65, 21.9), (21.65, 23), 'trim'), ((20.3, 17.05), (22.6, 17), 'vault')): G.poly(m, [o(q0*1.0824/1.0824, z0, i), o(q0, z0, i+1), o(q1, z1, i+1), o(q1, z1, i)])
    G.lathe('gold', (0, 0, 36.2), [(1.2, 0), (.4, 1), (.6, 1.8), (0, 5)], 10); finish(G, 'hall')
def p_west(M):
    G = fresh(M); r = G.rng; X = -64
    shell(G, X, 0, 20, 54, 12); gable(G, X, 0, 22.4, 56, 12, 5)
    for s in (-1, 1):
        f = lambda y: wframe(X+s*10, y, 0 if s > 0 else PI)
        for k in range(5):
            for q in (-1, 1): G.column('trim', (X+s*10.35, q*(2.5+k*5), 0), .5, 11.1)
        for j, y in enumerate(range(-20, 21, 5)):
            G.pane('g_d%d' % ((j+(5 if s < 0 else 0)) % 10), f(y), 0, 2.6, 6.3, 8.6, 1.3, -.1, mull=1, r=.06, bars=1); G.box('trim', f(y)(0, 6.0, -.1), (3.2, .4, .25), PI/2)
            if y: G.pane('g_iw', f(y), 0, 2.4, 1.1, 3.4, 1.2, -.1, mull=1, r=.06, bars=1); G.box('trim', f(y)(0, .85, -.1), (3.0, .4, .22), PI/2); climb(G, f(y), -1.8, 1.8, 6.0, 3, 1.6); H.put('hyd', f(y)(0, 0, -.7), 1.2); H.put('iris', f(y)(1.1, 0, -.7), .9); H.put('fern', f(y)(-1.1, 0, -.7), 1.1)
        portal(G, f(0), 2.4, 3.2); g = wframe(X, s*27, s*PI/2); [G.column('trim', g(q, 0, -.35), .5, 11.1) for q in (-9, -4.5, 4.5, 9)]; G.pane('g_iw', g, 0, 5, 1.6, 7, 2.5, -.1, mull=2, r=.1, bars=1); climb(G, g, -9, 9, 11, 12, 3)
    # theatre
    cx, cy = -88, 84; shell(G, cx, cy, 30, 34, 15); gable(G, cx, cy-1.4, 32.6, 38.4, 15.9, 6.4); G.box('trim', (cx, 65.8, 15), (31.4, 2.6, .9)); [G.column('trim', (-101+i*5.2, 65.6, 0), .74, 15) for i in range(6) if i not in (2, 3)]
    f = wframe(cx, 67, -PI/2); portal(G, f, 3, 4); [G.pane('g_su' if abs(q) < 8 else 'g_iw', f, q, 3.2, 1.4, 5.4, 1.6, -.1, mull=1, r=.08, bars=1) for q in (-11.6, -6.4, 6.4, 11.6)]; G.pane('g_iw', f, 0, 6, 7.6, 10.4, 3, -.1, mull=3, r=.09, bars=1); [S3.banner(G, f, q, 13.4, 1.6, 5.4, 'fabric' if q > 0 else 'fabric2') for q in (-6.4, 6.4)]
    for s in (-1, 1):
        g = wframe(cx+s*15, cy, 0 if s > 0 else PI)
        for y in (-12, -4, 4, 12): G.pane('g_su', g, y, 2.6, 7.4, 10.4, 1.3, -.1, mull=1, r=.07, bars=1); G.box('trim', g(y, 7.0, -.1), (3.4, .4, .3), PI/2); climb(G, g, y-3, y+3, 14, 4, 3.4); climb(G, g, y-3, y+3, 6.9, 4, 2.6); [H.put(['hyd', 'fern', 'fox', 'rose'][q % 4], g(y-3+q*.9, 0, -.6), 1.1) for q in range(8) if not (s > 0 and 6 < y-3+q*.9 < 10)]
        pots(G, (cx+s*3.2, 66.1, 'c_leaf', 1.7))
    S3.door(G, wframe(-73, 92, 0), 1.2, 2.3, d=-.2); finish(G, 'west')
def p_south(M):
    G = fresh(M); r = G.rng; cy = -48; G.box('stone', (0, cy, 0), (24, 36, 7)); G.box('trim', (0, cy, 0), (24.24, 36.24, .5)); [G.box('trim', (s*12.1, cy, 6.5), (1.0, 36.8, .6)) for s in (-1, 1)]; [G.box('trim', (0, y, 6.5), (25.2, 1.0, .6)) for y in (-30, -66)]
    A = K.arch(24, 5.4, 14); ys = np.linspace(-66, -30, 7)
    for y0, y1 in zip(ys, ys[1:]):
        for (a, b), (c, d) in zip(A, A[1:]): G.poly('g_vv', [(a, y0, 7.1+b), (a, y1, 7.1+b), (c, y1, 7.1+d), (c, y0, 7.1+d)], [(a/24+.5, 0), (a/24+.5, .5), (c/24+.5, .5), (c/24+.5, 0)])
    for y in np.linspace(-66, -30, 13): G.sweep('iron', [(a, y, 7.15+b) for a, b in A], .12, 6)
    for a, b in A[2:-2:3]: G.sweep('iron', [(a, -66, 7.15+b), (a, -30, 7.15+b)], .07, 5)
    for y, s in ((-30, 1), (-66, -1)):
        f = wframe(0, y, s*PI/2); q = [f(a, 7.1+b, -.02) for a, b in A]; G.poly('g_vv', q, [(a/24+.5, b/8) for a, b in A]); G.sweep('trim', q, .32, 8); [G.sweep('iron', [f(0, 7.1, -.06), f(a*.98, 7.1+b*.98, -.06)], .07, 5) for a, b in A[3:-3:3]]; portal(G, f, 3, 4, 'g_s0')
        for k in (-1, 1): G.pane('g_s%d' % (1 if k > 0 else 2), f, k*7.5, 3, .9, 3.4, 1.3, -.1, frame='gold', mull=2, r=.05, bars=1); [G.column('trim', (x*k, y+s*.3, 0), .4, 6.5) for x in (5.5, 9.5)]; S.pot(G, f(k*3.6, 0, -.9), 'c_leaf', 1.6); S3.banner(G, f, k*3.95, 6.2, .9, 2.6, 'fabric' if k > 0 else 'fabric2')
    for s in (-1, 1):
        for k in range(4):
            y = -61.5+k*9; f = wframe(s*12, y, 0 if s > 0 else PI); G.pane('g_s%d' % k, f, 0, 5, .9, 3.2, 1.8, -.1, frame='gold', mull=3, r=.05, bars=1); a0, a1 = -3.2, 3.2
            G.poly('aw%d' % k, [f(a0, 5.6, -.1), f(a1, 5.6, -.1), f(a1, 4.6, -2.4), f(a0, 4.6, -2.4)], [(0, 0), (2.9, 0), (2.9, 1), (0, 1)]); G.poly('aw%d' % k, [f(a0, 4.6, -2.4), f(a1, 4.6, -2.4), f(a1, 4.25, -2.4), f(a0, 4.25, -2.4)], [(0, 0), (2.9, 0), (2.9, .2), (0, .2)]); [G.sweep('iron', [f(a, 4.5, -2.35), f(a, 3.8, -.1)], .035, 5) for a in (a0, a1)]; climb(G, f, -4.4, 4.4, 6.5, 6, 1.4)
            [H.put(['rose', 'iris', 'hyd', 'lav'][(q+k) % 4], f(-2.6+q*.75, 0, -.55), .85) for q in range(8)]
        for k in range(5): G.column('trim', (s*12.3, -66+k*9, 0), .4, 6.5)
    # pier
    for i in range(105): G.box('plank', (r.uniform(-.03, .03), -106.8+.2+i*.4, .12), (11, .37, .08+r.uniform(-.008, .008)))
    G.box('wood', (0, -86, -.5), (10.6, 41.6, .5))
    for s in (-1, 1):
        G.sweep('wood', [(s*5.3, -107, 1.1), (s*5.3, -72, 1.1)], .07, 8); G.sweep('wood', [(s*5.3, -107, .65), (s*5.3, -72, .65)], .045, 6)
        for y in np.arange(-107, -71, 2.5): G.box('wood', (s*5.3, y, -.2), (.16, .16, 1.38))
        for y in range(-106, -70, 7): G.lathe('bark', (s*4.8, y, -9), [(.42, 0), (.36, 9.2)], 10)
        for y in range(-105, -72, 11): S2.lamp(G, (s*5.0, y, .2), 3.0); PARTS.setdefault('south', dict(geo={}, plants=[], panes=[], lamps=[]))['lamps'].append(dict(p=[s*5.0, y, 3.5], c=[1, .7, .4], e=60))
    G.sweep('wood', [(-5.3, -107, 1.1), (5.3, -107, 1.1)], .07, 8); G.sweep('wood', [(-5.3, -107, .65), (5.3, -107, .65)], .045, 6)
    for x, y in ((-3.9, -80), (-4.3, -79), (4.0, -90)): S3.barrel(G, (x, y, .2), .42)
    # garden shack, outside
    cx, cy = 93, -20; G.box('plank', (cx, cy, 0), (10, 9, 5)); [G.box('wood', (cx+a*5, cy+b*4.5, 0), (.3, .3, 5)) for a in (-1, 1) for b in (-1, 1)]; [G.poly('plank', [(cx-5, cy+b*4.5, 5), (cx+5, cy+b*4.5, 5), (cx, cy+b*4.5, 8.4)]) for b in (-1, 1)]
    for s in (-1, 1): G.poly('roof', [(cx+s*5.9, cy-5.3, 4.5), (cx+s*5.9, cy+5.3, 4.5), (cx, cy+5.3, 8.55), (cx, cy-5.3, 8.55)]); [G.sweep('wood', [(cx+s*5.9, cy+b*5.2, 4.45), (cx, cy+b*5.2, 8.5)], .1, 6) for b in (-1, 1)]
    f = wframe(92, -15.5, PI/2); S3.door(G, f, 1.5, 2.3, 'wood'); G.pane('g_su', f, 3, 1.6, 1.3, 2.3, .8, -.08, frame='wood', mull=1, r=.05, bars=1); G.pane('g_su', wframe(98, -20, 0), 0, 2, 1.3, 2.4, 1, -.08, frame='wood', mull=1, r=.05, bars=1); climb(G, f, -4, 5, 4.8, 9, 2.2); climb(G, wframe(98, -20, 0), -4, 4, 4.6, 9, 2.6); climb(G, wframe(88, -20, PI), -4, 4, 4.6, 9, 2.6)
    S3.barrel(G, (95.6, -14.9, 0), .45); [H.put(k, (x, y, 0), z) for k, x, y, z in (('fox', 90.2, -15, 1.2), ('hyd', 89.4, -15.1, 1.1), ('lav', 96.6, -15, .9), ('fern', 97.4, -15.1, 1.1), ('rose', 88.6, -15.2, 1.))]
    finish(G, 'south')

def p_garden(M):
    k = lambda p: 27.2 < p.x < 74 and abs(p.y) < 23
    scene(H.ALL['garden'], 'garden', 'garden', 'gd:', (33, 0, 0), -PI/2, k)
    G = fresh(M); 
    for s in (-1, 1): x, y = 33, -s*7; G.sweep('bark', [(x, y, 0), (x+.2, y+s*.1, 1.6), (x, y+s*.4, 3.2), (x+.6, y+s*1.2, 4.6)], .34, 10, .16); [G.sweep('bark', [(x, y+s*.4, 3.1), (x+math.cos(a)*1.4, y+s*1.2+math.sin(a)*1.4, 4.4), (x+math.cos(a)*2.6, y+s*1.2+math.sin(a)*2.6, 4.5)], .13, 7, .04) for a in np.arange(6)*PI/3]; [G.clump('c_leaf', (x+math.cos(a)*2, y+s*1.2+math.sin(a)*2, 4.7), 1.3, 9, 1.7, .6) for a in np.arange(6)*PI/3]; [G.quad('c_will', (x+math.cos(a)*q, y+s*1.2+math.sin(a)*q, 1.6), 1.3, 2.9, a+PI/2) for a, q in [(i*2*PI/16, 2.7+.3*(i % 2)) for i in range(16)]]
    # lavender closes up between the rows and runs round the temple, up to the glass walls and the hedge of trees
    q = np.random.default_rng(77)
    for s in (-1, 1):
        for row in range(23):
            for x in np.arange(27.8, 73, .5):
                u, v = x+q.uniform(-.2, .2), s*(2.75+row*.725+q.uniform(-.22, .22))
                if row % 2 == 0 and q.random() < .45: continue
                if abs(v) < 3.6 and q.random() < .35 or math.hypot(u-60, v) < 6.9 or road(u, v) < .3 or not free(u, v): continue
                w = q.uniform(.85, 1.15); H.put('lav', (u, v, -.02), (w, w, q.uniform(.85, 1.1)))
    finish(G, 'garden')
def vary(P, garden):
    """flowers grow in drifts: tall and short patches, and no two neighbours the same height"""
    for p in P['plants']:
        if p[0] not in ('iris', 'lav', 'fox', 'delph', 'poppy', 'daisy', 'hyd'): continue
        x, y = p[2].x, p[2].y; g = garden or (27 < x < 74 and abs(y) < 23); d = .5+.25*math.sin(x*.85+1.8*math.sin(y*.6))+.25*math.sin(y*1.1+1.3*math.sin(x*.45)); h = math.modf(abs(math.sin(x*127.1+y*311.7)*43758.5))[0]
        z = (.62+.62*d+.42*h) if g else (.76+.32*d+.28*h); z *= {'lav': .96, 'delph': 1.08, 'fox': 1.05}.get(p[0], 1.); w = z**.45; p[3] = (p[3][0]*w, p[3][1]*w, p[3][2]*z)
def p_fountain(M):
    box = T.box      # each step of the cascade ends where the next begins, so no two walls share the same place
    def box_(s, mat, c, sz, *a, **k): return box(s, mat, (0, c[1]-1.4, 0), (60, 3.2, sz[2]), *a, **k) if mat == 'stone' and tuple(sz[:2]) == (60, 6) and c[1] < 40 else box(s, mat, c, sz, *a, **k)
    T.box = box_
    try: scene(H.ALL['fountain'], 'fountain', 'fountain', 'fo:', (0, 36, 0), 0, lambda p: abs(p.x) < 31 and 27.5 < p.y < 100)
    finally: T.box = box
    # behind it: the temple and towers stand on a terrace carried by two rows of pillars
    G = fresh(M); r = G.rng; xs = [-27+k*6.75 for k in range(9)]; G.box('trim', (0, 86, 11.2), (61, 12.6, .8)); G.box('trim', (0, 92.2, 11.65), (61.4, .5, .4))
    for y in (85.5, 91): G.box('trim', (0, y, 10.4), (60, 1.2, .8)); [G.column('trim', (x, y, 0), .62, 10.4) for x in xs]
    for x in np.arange(-30, 30.1, .8): G.lathe('trim', (x, 92, 12), [(.12, 0), (.07, .18), (.14, .42), (.07, .7), (.12, .8)], 6)
    G.box('trim', (0, 92, 12.8), (60.6, .3, .14))
    for k, (a, b) in enumerate(zip(xs, xs[1:])): f = wframe((a+b)/2, 80, PI/2); G.pane('g_su' if k % 2 else 'g_iw', f, 0, 3.4, 1.6, 5.8, 1.7, -.12, mull=1, r=.08, bars=2); G.box('trim', f(0, 1.25, -.12), (4.0, .4, .3), 0); climb(G, f, -2.8, 2.8, 9.8, 3, 2.6)
    for i in range(120): H.put(['fern', 'hyd', 'iris', 'fox', 'lav'][i % 5], (r.uniform(-29, 29), 80.6+r.uniform(0, .7), 0), r.uniform(.8, 1.25))
    climb(G, wframe(0, 92.45, PI/2), -29, 29, 11.4, 30, 2.6); [S.pot(G, (s*x, 92.2, 0), 'c_leaf', 1.6) for s in (-1, 1) for x in (3.4, 16.9)]
    finish(G, 'fountain')
def p_pool(M):
    bay, pane, box = T.bay, T.pane, T.box
    gap = lambda f: f.o.x > 11 and abs(f.o.y-11.3) < .1
    def bay_(s, mat, f, a0, a1, z0, z1, ac, w, sill, spring, rise, *a, **k): return bay(s, mat, f, a0, a1, z0, z1, ac, *((2.9, 0, 2.2, 1.45) if gap(f) else (w, sill, spring, rise)), *a, **k)
    def pane_(s, mat, f, *a, **k): return None if gap(f) else pane(s, mat, f, *a, **k)
    def box_(s, mat, c, sz, *a, **k):
        if mat == 'stone' and tuple(c) == (0, 29.6, 0):
            for x0, x1, z0, z1 in ((-12, 3.8, 0, 6.4), (6.2, 12, 0, 6.4), (3.8, 6.2, 3.4, 6.4)): box(s, mat, ((x0+x1)/2, 29.6, z0), (x1-x0, .5, z1-z0))
            box(s, 'trim', (0, -9.7, 0), (24, .6, .4)); box(s, mat, (0, -9.7, .4), (23.8, .5, 2.4)); return box(s, 'trim', (0, -9.7, 2.8), (24, .8, .25))
        return box(s, mat, c, sz, *a, **k)
    T.bay, T.pane, T.box = bay_, pane_, box_
    try: scene(H.ALL['pool'], 'pool', 'pool', 'po:', (-128, -11, 0), 0, lambda p: abs(p.x+128) < 12.6 and -21.2 < p.y < 19.6)
    finally: T.bay, T.pane, T.box = bay, pane, box
def flowers(r, x, y, k=1., kinds=('iris', 'fern', 'fox', 'poppy', 'daisy', 'hyd', 'lav', 'delph')): q = kinds[r.integers(len(kinds))]; H.put(q, (x, y, 0), k*dict(iris=.8, fern=.7, fox=1.1, poppy=.7, daisy=.55, hyd=.8, lav=.85, delph=1.15, rose=.8).get(q, .7)*r.uniform(.8, 1.2))
def hedgeline(G, a, b, h, w, feet=True, dens=11):
    S2.hedge.__globals__['T']; K_hedge(G, a, b, h, w, 'c_leaf', dens)
    if feet:
        a, b = Vector((*a, 0)), Vector((*b, 0)); d = (b-a); L = d.length; d /= L; n = Vector((-d.y, d.x, 0))
        for i in range(int(L/.5)):
            for s in (-1, 1): p = a+d*(i*.5+G.rng.uniform(0, .4))+n*s*(w*.5+.16); G.rng.random() < .72 and flowers(G.rng, p.x, p.y, .62)
def p_maze(M):
    G = fresh(M); r = G.rng; X, Y = 80, 82; t = lambda p: (X+p[0], Y+p[1])
    for a, b in (((-17, -13), (-3.2, -13)), ((3.2, -13), (17, -13)), ((-17, 13), (17, 13)), ((-17, -13), (-17, 13)), ((17, -13), (17, -4)), ((17, 0), (17, 13)), ((-12, -8), (8, -8)), ((-12, -8), (-12, 4)), ((-12, 8), (12, 8)), ((12, -13), (12, 3)), ((-7, -3), (-7, 8)), ((-2, -3), (7, -3)), ((7, -3), (7, 3)), ((-2, -3), (-2, 3))): hedgeline(G, t(a), t(b), 3.0, 1.0)
    f = F((X, Y-13.3, 0), (1, 0, 0), (0, 1, 0)); G.bay('stone', f, -2.7, 2.7, 0, 5.4, 0, 2.7, 0, 2.3, 1.35, .7); q = [f(math.cos(i*PI/12)*1.35, 2.3+math.sin(i*PI/12)*1.35, .3) for i in range(13)]; G.poly('g_b', q, [(.5+.5*math.cos(i*PI/12), .61+.35*math.sin(i*PI/12)) for i in range(13)]); G.box('trim', f(0, 2.2, .3), (2.7, .2, .13)); [G.column('trim', f(x, 0, -.3), .28, 5.3) for x in (-2.3, 2.3)]
    G.box('trim', f(0, 5.4, .2), (6.0, 1.5, .4)); [G.poly('trim', [f(-3, 5.8, d), f(3, 5.8, d), f(0, 7.1, d)]) for d in (-.4, .8)]; [G.poly('roof', [f(s*3.2, 5.75, -.5), f(s*3.2, 5.75, .9), f(0, 7.2, .9), f(0, 7.2, -.5)]) for s in (-1, 1)]; G.ivy(f, -2.5, 2.5, 5.5, 9, -.6, 1.5)
    G.box('trim', (X+2, Y+2, 0), (1.4, 1.4, .9)); G.statue('statue', (X+2, Y+2, .9), 3.6)
    for i in range(700): H.put('petal' if i % 2 else 'moss', (X+r.uniform(-16, 16), Y+r.uniform(-12, 12), 0), r.uniform(.4, .9))
    finish(G, 'maze')
def p_park(M):
    G = fresh(M); r = G.rng; X, Y, n = 130, -4, 56
    def P(t, k, z=0): a = 2*PI*t/n; d = 1+.05*math.sin(3*a); return Vector((X+math.cos(a)*(20+k)*d, Y+math.sin(a)*(28+k)*d, z))
    rim = [(X+math.cos(i*PI/16)*9, Y+2+math.sin(i*PI/16)*5.6, -.005) for i in range(32)]; G.poly('pond', rim); [G.lathe('stone', (p[0]+r.uniform(-.1, .1), p[1], -.12), [(r.uniform(.35, .6), 0), (.35, .3), (0, .42)], 7) for p in rim]
    m = 16; Bq = lambda t, y, z=0: Vector((X-9.6+19.2*t/m, Y+2+y, .1+1.9*math.sin(PI*t/m)+z))
    for t in range(m):
        G.poly('path', [Bq(t, -1.3), Bq(t+1, -1.3), Bq(t+1, 1.3), Bq(t, 1.3)]); G.poly('stone', [Bq(t, -1.3, -.45), Bq(t+1, -1.3, -.45), Bq(t+1, 1.3, -.45), Bq(t, 1.3, -.45)][::-1])
        for y in (-1.3, 1.3): G.poly('stone', [Bq(t, y, -.5), Bq(t+1, y, -.5), Bq(t+1, y, .12), Bq(t, y, .12)]); G.lathe('trim', Bq(t+.5, y), [(.1, 0), (.06, .2), (.1, .45), (.06, .7), (.1, .8)], 8); G.sweep('trim', [Bq(t, y, .85), Bq(t+1, y, .85)], .11, 6)
    for i in range(90): a = r.uniform(0, 2*PI); x, y = X+math.cos(a)*10.1, Y+2+math.sin(a)*6.6; abs(y-Y-2) > 1.7 and H.put(['iris', 'fern', 'lav', 'grass'][i % 4], (x, y, 0), r.uniform(.7, 1.1))
    for t, mt in ((4, 'g_b'), (18, 'g_a'), (32, 'g_b'), (46, 'g_a')):
        c = P(t, 0); a = 2*PI*t/n; u = Vector((math.cos(a), math.sin(a), 0)); f = F(c-Vector((-u.y, u.x, 0))*.35, u, (-u.y, u.x, 0)); G.bay('stone', f, -3.3, 3.3, 0, 6.6, 0, 4.4, 0, 2.6, 2.2, .7); q = [f(math.cos(i*PI/12)*2.2, 2.6+math.sin(i*PI/12)*2.2, .35) for i in range(13)]; G.poly(mt, q, [(.5+.5*math.cos(i*PI/12), .55+.45*math.sin(i*PI/12)) for i in range(13)]); G.box('trim', f(0, 2.5, .35), (4.4, .25, .16), a)
        [G.column('trim', f(x, 0, -.35), .3, 6.4) for x in (-3.0, 3.0)]; G.box('trim', f(0, 6.6, .3), (7.4, 1.6, .5), a); [G.poly('trim', [f(-3.7, 7.1, d), f(3.7, 7.1, d), f(0, 8.6, d)]) for d in (-.4, 1.0)]; [G.poly('roof', [f(s*3.9, 7.05, -.5), f(s*3.9, 7.05, 1.1), f(0, 8.7, 1.1), f(0, 8.7, -.5)]) for s in (-1, 1)]; G.ivy(f, -3, 3, 6.7, 8, -.65, 1.5)
    for t in range(2, 56, 7): p = P(t, 3.1); a = 2*PI*t/n; S2.bench(G, p, a-PI/2); q = P(t+1.6, 2.9); S2.lamp(G, q)
    for t0 in (34, 44, 22, 10): a, b = P(t0, 4.6), P(t0+3, 4.6); hedgeline(G, (a.x, a.y), (b.x, b.y), 1.9, 1.1)
    for a, b in (((-9, -12), (-4, -12)), ((3, 14), (9, 15))): hedgeline(G, (X+a[0], Y+a[1]), (X+b[0], Y+b[1]), 1.6, 1.1)
    for i, (x, y) in enumerate(((-10, -16), (9, -17), (-9, 19), (10, 18), (0, -20))): G.tree('bark', 'c_blos' if i in (1, 2) else 'c_leaf', (X+x, Y+y, 0), 6.5, 4, 120, 2.4)
    for i in range(520): a, q = r.uniform(0, 2*PI), math.sqrt(r.random())*.9; x, y = X+math.cos(a)*20*q, Y+math.sin(a)*28*q; not on_plan(x, y) and free(x, y) and flowers(r, x, y, .85, ('iris', 'poppy', 'daisy', 'lav', 'delph', 'daisy'))
    for i in range(150): t = r.uniform(0, 56); p = P(t, (-2.4 if i % 2 else 2.4)+r.uniform(-.3, .3)); free(p.x, p.y) and flowers(r, p.x, p.y, .9)
    for i in range(160): p = P(r.uniform(0, 56), r.uniform(-1.6, 1.6)); H.put('petal', (p.x, p.y, 0), r.uniform(.7, 1.2))
    finish(G, 'park')
def plantone(G, x, y, h, R, k):
    n, d = len(H.INST), {m: tuple(len(q) for q in v) for m, v in G.d.items()}
    G.cypress((x, y, 0), h, 1.15) if k == 2 else G.tree('bark', 'c_blos' if k else 'c_leaf', (x, y, 0), h, R*1.15, 64, 2.7)
    if abs(x) < 33 and 79 < y < 97:     # the fountain terrace stands here now; built and dropped so every other plant stays where it was
        del H.INST[n:]
        for m, v in G.d.items(): [q.__delitem__(slice(l, None)) for q, l in zip(v, d.get(m, (0, 0, 0)))]
def p_ground(M):
    G = fresh(M); r = G.rng; U = r.uniform; sh = [Vector((x, y, 0)) for x, y in LAY['shore']]; n = len(sh); GZ, RZ, PZ, TZ = -.04, -.025, -.015, -.008
    G.poly('grass', [(p.x*.955, p.y*.955, GZ) for p in sh])
    for i in range(n):
        a, b = sh[i], sh[(i+1) % n]; G.poly('sand', [(a.x*.955, a.y*.955, GZ), (a.x, a.y, GZ), (b.x, b.y, GZ), (b.x*.955, b.y*.955, GZ)]); G.poly('stone', [(a.x, a.y, GZ), (a.x*1.03, a.y*1.03, -4), (b.x*1.03, b.y*1.03, -4), (b.x, b.y, GZ)])
    for k, w, z, m in (('loop', 3., RZ, 'sand'), ('old', 4.4, PZ, 'path')):
        for R in LAY['roads'][k]:
            P = [np.array(p, float) for p in R]; L = [np.linalg.norm(b-a) for a, b in zip(P, P[1:])]; dn = [np.array((-(b-a)[1], (b-a)[0]))/l*w/2 for a, b, l in zip(P, P[1:], L)]
            for a, b, q in zip(P, P[1:], dn): G.poly(m, [(*(a-q), z), (*(b-q), z), (*(b+q), z), (*(a+q), z)])
            for p in P[1:-1]: G.poly(m, [(p[0]+math.cos(t*PI/10)*w/2, p[1]+math.sin(t*PI/10)*w/2, z+.002) for t in range(20)])
    disc = lambda m, x, y, q, z, k=48: G.poly(m, [(x+math.cos(t*2*PI/k)*q, y+math.sin(t*2*PI/k)*q, z) for t in range(k)])
    disc('path', 0, 0, 28, TZ); disc('path', 0, 44, 17, TZ); G.poly('path', [(-151, -29, TZ), (-105, -29, TZ), (-105, 29, TZ), (-151, 29, TZ)]); G.poly('path', [(63, 69, PZ), (97, 69, PZ), (97, 95, PZ), (63, 95, PZ)]); G.poly('path', [(-104, 63.5, TZ), (-72, 63.5, TZ), (-72, 67.2, TZ), (-104, 67.2, TZ)])
    TP = lambda t, k, z: (130+math.cos(2*PI*t/56)*(20+k)*(1+.05*math.sin(6*PI*t/56)), -4+math.sin(2*PI*t/56)*(28+k)*(1+.05*math.sin(6*PI*t/56)), z)
    for q in range(112):
        t, u = q/2, (q+1)/2; G.poly('track', [TP(t, -1.7, TZ), TP(t, 1.7, TZ), TP(u, 1.7, TZ), TP(u, -1.7, TZ)][::-1]); [G.poly('line', [TP(t, k-.045, 0), TP(u, k-.045, 0), TP(u, k+.045, 0), TP(t, k+.045, 0)]) for k in (-1.62, -.54, .54, 1.62)]
    for i in range(330): a = U(0, 2*PI); k = U(.985, 1.05); R_ = float(np.interp(a, SAN[so], SR[so], period=2*PI)); s = U(.5, 1.7); x, y = math.cos(a)*R_*k, math.sin(a)*R_*k; (abs(x) < 7 and y < -60) or G.lathe('stone', (x, y, -.6-(k-.985)*55), [(s, 0), (s*U(.8, 1.1), s*.5), (s*.55, s*1.05), (0, s*1.2)], 7, sx=U(.7, 1.3), sy=U(.7, 1.3), rz=U(0, 3))
    # woods, grass, flowers along the paths
    for x, y, h, R, k in LAY['woods']: plantone(G, x, y, h, R, k)
    m = 0
    while m < 42000:
        x, y = U(-168, 168), U(-112, 120)
        if edge(x, y) > .95 or not free(x, y) or on_plan(x, y): continue
        d = road(x, y)
        if d < .15 or r.random() > (1 if d < 7 else .6 if d < 16 else .42): continue
        m += 1; H.put('grass', (x, y, GZ), (.62, .62, U(.26, .5)) if d < 7 else (.95, .95, U(.35, .62)))
    kinds = ('iris', 'lav', 'poppy', 'daisy', 'hyd', 'fox', 'delph', 'fern')
    for a, b, w in SEG:
        L = np.linalg.norm(b-a); d = (b-a)/L; q = np.array((-d[1], d[0]))
        for i in range(int(L/.42)):
            for s in (-1, 1):
                p = a+d*(i*.42+U(0, .4))+q*s*(w/2+.35+abs(r.normal())*.6); k = kinds[int((math.sin(p[0]*.13+s)+math.sin(p[1]*.17)+2)*2.2) % 8]
                if r.random() < .8 and road(*p) > .2 and free(*p) and not on_plan(*p) and edge(*p) < .94: flowers(r, p[0], p[1], 1., (k, k, kinds[r.integers(8)]))
    for i in range(2600):
        a, q = U(0, 2*PI), math.sqrt(r.random())*.94; R_ = float(np.interp(a, SAN[so], SR[so], period=2*PI)); x, y = math.cos(a)*R_*q, math.sin(a)*R_*q; k = kinds[r.integers(8)]
        if road(x, y) > 1.5: [flowers(r, u, v, 1.15, (k,)) for u, v in [(x+U(-1.6, 1.6), y+U(-1.6, 1.6)) for _ in range(3)] if free(u, v) and not on_plan(u, v) and road(u, v) > .3]
    for x, y in ((3.2, -26), (-3.2, -26), (26, 3.2), (-26, 3.2), (-32, 3.1), (-50, -3.1), (-90, 3.1), (-100, -3.1), (84, 3), (100, -3), (-18, 35.6), (18, 35.6), (-34, 60), (34, 60), (-66, 67), (62, 69.6)): S2.lamp(G, (x, y, 0), 3.2)
    finish(G, 'ground', area=1e9); PARTS['ground']['plants'] = [p for p in PARTS['ground']['plants'] if not (abs(p[2].x) < 30 and (abs(p[2].y-85.5) < .9 or abs(p[2].y-91) < .9) and abs((p[2].x+27+3.375) % 6.75-3.375) < .9)]
def p_far(M):
    G = fresh(M, 'map'); G.poly('sea', [(-1500, -1500, -3), (1500, -1500, -3), (1500, 1500, -3), (-1500, 1500, -3)]); finish(G, 'far', area=1e9)
    for p, a, k in (((0, 560, -4), 0, 3.4), ((610, 40, -4), -PI/2, 3.), ((-60, -610, -4), PI, 3.), ((-640, 120, -4), PI/2, 2.4)): G = fresh(M, 'map'); S.palace(G, (0, 0, 0), k, 'g_iw'); G.d = {m: v for m, v in G.d.items()}; H.INST.clear(); finish(G, 'far', move=p, rot=a, area=1e9)
BUILD = dict(hall=p_hall, west=p_west, south=p_south, garden=p_garden, fountain=p_fountain, pool=p_pool, maze=p_maze, park=p_park, ground=p_ground, far=p_far)
SIZE = dict(hall=2048, west=2048, south=2048, garden=2048, fountain=2048, pool=2048, maze=1024, park=1024, ground=4096, far=1024)

def around(n, P):
    """places a walker can look from, near this part"""
    if n == 'far': return [(0, 0, 10)]
    V = np.array([v for g in P['geo'].values() for v in g[0]]); lo, hi = V.min(0)-7, V.max(0)+7; r = np.random.default_rng(5); out = [(float((lo[0]+hi[0])/2+a), float((lo[1]+hi[1])/2+b), float(hi[2]+20)) for a in (-60, 60) for b in (-60, 60)]
    for _ in range(4000):
        x, y = r.uniform(max(lo[0], -165), min(hi[0], 165)), r.uniform(max(lo[1], -108), min(hi[1], 118))
        if free(x, y): out.append((x, y, 1.7))
        if len(out) > 74: break
    return out
def lm_target(m, d, im): B.simple(m, d); t = m.node_tree; i = t.nodes.get('LMT') or t.nodes.new('ShaderNodeTexImage'); i.name = 'LMT'; i.image = im; t.nodes.active = i
def obj(name, geo):
    out = []
    for m, (V, Fc, U) in geo.items():
        if not Fc: continue
        me = bpy.data.meshes.new(m); me.from_pydata(V, [], Fc); me.uv_layers.new(name='UV').data.foreach_set('uv', np.array(U, np.float32).ravel()); me.materials.append(MAT[m]); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); out.append(o)
    return out
def main():
    global K_hedge, BASEINFO
    K.reset(); B.INFO.clear(); H.CUR[0] = 'park'; M = mats(); BASEINFO = dict(B.INFO); SHARED.update(BASEINFO); K_hedge = H._hedge
    for m, d in BASEINFO.items(): INFO[m] = d; MAT[m] = M.m[m]
    want = ARGS or list(BUILD); reset = K.reset; K.reset = lambda: None
    for n in BUILD:
        if n in want or n != 'far': BUILD[n](M); P = PARTS[n]; vary(P, n == 'garden'); print('PART', n, 'faces', sum(len(g[1]) for g in P['geo'].values()), 'plants', len(P['plants']), 'panes', len(P['panes']), flush=True)
    for o in list(bpy.context.scene.objects): bpy.data.objects.remove(o)     # each scene's own lights and haze
    if 'dry' in want: return
    OB = {n: obj(n, P['geo']) for n, P in PARTS.items()}; col = bpy.data.collections.get('plants') or bpy.data.collections.new('plants')
    if col.name not in bpy.context.scene.collection.children: bpy.context.scene.collection.children.link(col)
    small = lambda q: q[0] in SMALL or max(q[3]) < .9
    for P in PARTS.values():
        for q in P['plants']:
            if small(q): continue
            k = (q[0], q[1])
            if k not in H.MESH: b = H.PM(k[1]*31+len(k[0])*7+ord(k[0][0])); H.PR[k[0]](b); H.MESH[k] = b.mesh('%s%d' % k)
            o = bpy.data.objects.new(q[0], H.MESH[k]); o.location = q[2]; o.scale = q[3]; o.rotation_euler = (q[5][0], q[5][1], q[4]); col.objects.link(o); q[8] = o
    H.CUR[0] = 'park'; K.world(image=K.sky('sk', ['f0e4d0', 'c4d8ec', '8cb4e0', '5c90d0', '3c70b8'], clouds=('ffffff', .6), seed=40), k=1.35); B.SUNS.clear(); S.sun(SUN, 5.2, 'fff0da')
    for m in INFO:
        if INFO[m]['kind'] in ('pbr', 'flat'): B.simple(MAT[m], INFO[m])
    class MM: m = MAT
    def bake_part(n):
        P = PARTS[n]; [setattr(o, 'hide_render', True) for o in OB[n]]; B.GEO.clear(); P['geo'] = {m: g for m, g in P['geo'].items() if g[1]}; B.GEO.update(P['geo']); B.INFO.clear(); B.INFO.update({m: INFO[m] for m in P['geo']}); B.PLANTS[:] = [tuple(q) for q in P['plants']]; B.PANES[:] = P['panes']; B.MATS = MM; B.PROBE[n] = around(n, P); size = SIZE[n]
        flat = None
        if n in ('ground',):   # one light map laid over the ground plan
            keep = {}; flat = []
            for m, (V, Fc, U) in list(B.GEO.items()):
                a, u, i = [], [], 0
                for f_ in Fc:
                    up = max(abs(V[q].z) for q in f_) < .05
                    if up: flat.append((m, [V[q] for q in f_], U[i:i+len(f_)]))
                    else: a.append(f_); u += U[i:i+len(f_)]
                    i += len(f_)
                keep[m] = (V, a, u)
            B.GEO.clear(); B.GEO.update({m: v for m, v in keep.items() if v[1]})
        mats_, L, C = B.build(n, size, big=1e9 if flat is not None or n == 'far' else .3)
        others = [o for m in B.GEO if m not in mats_ for o in obj('_g', {m: B.GEO[m]})]; im = bpy.data.images.new('LMI', size, size, float_buffer=True); im.colorspace_settings.name = 'Non-Color'
        if flat is not None:   # the whole shore (x -171 to 184) must fall between 0 and 1, or its light wraps round from the far side
            assert all(0 <= (q.x+173)/360 <= 1 and 0 <= (q.y+175)/360 <= 1 for _, p, _ in flat for q in p)
            uvp = lambda p: ((p.x+173)/360, (p.y+175)/360); me = bpy.data.meshes.new('gp'); q = next(p for m, p, u in flat if m == 'grass'); full = [Vector((p.x*1.05, p.y*1.05, -.04)) for p in q]; me.from_pydata(full, [], [tuple(range(len(full)))]); me.uv_layers.new(name='UV').data.foreach_set('uv', np.array([(p.x/2.5, p.y/2.5) for p in full], np.float32).ravel()); me.uv_layers.new(name='LM').data.foreach_set('uv', np.array([uvp(p) for p in full], np.float32).ravel()); me.materials.append(MAT['grass']); L = bpy.data.objects.new('LM', me); bpy.context.scene.collection.objects.link(L); mats_ = list(dict.fromkeys(mats_+[m for m, _, _ in flat])); [B.GEO.setdefault(m, P['geo'][m]) for m in mats_]
        for m in mats_: lm_target(MAT[m], INFO[m], im)
        B.log(n, 'plants', len(P['plants']), 'baking'); lm = None
        if L: B.bake(L, 'IMAGE_TEXTURES', size, 64 if size > 2048 else B.SPP); lm = B.pixels(im)[..., :3].copy()
        if C: B.bake(C, 'VERTEX_COLORS', size, B.SPP)
        rng = float(np.clip(np.percentile(lm.max(-1), 99.7), 1.5, 14)) if lm is not None else 4.; lm = B.denoise(np.minimum(lm, rng*1.2), n) if lm is not None else None; B.log(n, 'light range %.1f' % rng)
        if flat is not None:
            bpy.data.objects.remove(L); me = bpy.data.meshes.new('fl'); V, Fc, U, U2, mi = [], [], [], [], []
            for m, p, u in flat: k = len(V); V += p; Fc.append(tuple(range(k, k+len(p)))); U += u; U2 += [uvp(q) for q in p]; mi.append(mats_.index(m))
            me.from_pydata(V, [], Fc); me.uv_layers.new(name='UV').data.foreach_set('uv', np.array(U, np.float32).ravel()); me.uv_layers.new(name='LM').data.foreach_set('uv', np.array(U2, np.float32).ravel()); [me.materials.append(MAT[m]) for m in mats_]; me.polygons.foreach_set('material_index', mi); L = bpy.data.objects.new('LM', me); bpy.context.scene.collection.objects.link(L)
            if sum(bpy.data.meshes['fl'].polygons[0].normal) < 0: me.flip_normals()
        light(P, rng); B.write('isl_'+n, mats_, L, C, lm, rng, dict(lamps=P['lamps'], panes=[q for q in P['panes'] if q[0] in B.GEO], expo=.3))
        for o in (L, C): o and bpy.data.objects.remove(o)
        for o in others: bpy.data.objects.remove(o)
        [setattr(o, 'hide_render', False) for o in OB[n]]; bpy.data.images.remove(im)
    import traceback
    for n in want:
        try: bake_part(n)
        except Exception: traceback.print_exc(); [setattr(o, 'hide_render', False) for o in OB[n]]; [bpy.data.objects.remove(o) for o in list(bpy.context.scene.objects) if o.name.startswith(('LM', 'VC', '_g', 'probe'))]
def light(P, rng):
    B.LIT = None; pl = B.PLANTS
    if not pl: return
    keep = [q[8] for q in pl if q[8] and (q[0] == 'ivy' or max(q[3]) < 1.5)]; sd = -Vector(SUN).normalized(); V, Fc = [], []
    for o in keep: o.hide_render = True
    for q in pl:
        c = Vector(q[2])+Vector((0, 0, -q[3][2]*.5 if q[0] in ('ivy', 'will', 'wist') else 0 if q[0] in ('leaf', 'blos', 'rose') else q[3][2]*.6+.05))
        for n in (Vector((0, 0, 1)), sd): x = n.orthogonal().normalized(); y = n.cross(x); b = len(V); V += [c+x*.02, c+y*.02-x*.01, c-y*.02-x*.01]; Fc.append((b, b+1, b+2))
    me = bpy.data.meshes.new('probe'); me.from_pydata(V, [], Fc); m = bpy.data.materials.new('pm'); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); o = t.nodes.new('ShaderNodeOutputMaterial'); b = t.nodes.new('ShaderNodeBsdfDiffuse'); t.links.new(b.outputs[0], o.inputs[0]); me.materials.append(m); me.color_attributes.new('BAKE', 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color_index = 0; p = bpy.data.objects.new('probe', me); bpy.context.scene.collection.objects.link(p); p.visible_shadow = p.visible_diffuse = False
    B.bake(p, 'VERTEX_COLORS', 0, 48); a = np.empty(len(Fc)*12, np.float32); me.color_attributes['BAKE'].data.foreach_get('color', a); B.LIT = B.enc(a.reshape(-1, 2, 3, 4)[..., :3].mean((1, 2)), rng); bpy.data.objects.remove(p)
    for o in keep: o.hide_render = False
main()
