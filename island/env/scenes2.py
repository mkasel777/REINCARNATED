"""Add-on areas. Imports the original kit and scenes and never modifies them."""
import sys, os, inspect; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenes as S
from scenes import *

def daysky(seed=40, k=.75):
    world(image=sky('sk', ['f0e4d0', 'c4d8ec', '8cb4e0', '5c90d0', '3c70b8'], clouds=('ffffff', .6), seed=seed), k=k)
def plate(G, m, f, pts, d=-.05, th=.025, a0=0., b0=0., rot=0.):
    """extruded flat shape hung on wall frame f"""
    c, s = math.cos(rot), math.sin(rot); P = [(a0+x*c-y*s, b0+x*s+y*c) for x, y in pts]; q = [f(a, b, d) for a, b in P]; w = [f(a, b, d-th) for a, b in P]
    G.poly(m, w); G.poly(m, q[::-1])
    for i in range(len(P)): j = (i+1) % len(P); G.poly(m, [q[i], q[j], w[j], w[i]])
def rect(x0, y0, x1, y1): return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
def arc(r0, r1, a0, a1, n=9, cx=0, cy=0):
    t = np.radians(np.linspace(a0, a1, n)); return [(cx+math.cos(a)*r1, cy+math.sin(a)*r1) for a in t]+[(cx+math.cos(a)*r0(i/(n-1)) if callable(r0) else cx+math.cos(a)*r0, cy+math.sin(a)*(r0(i/(n-1)) if callable(r0) else r0)) for i, a in reversed(list(enumerate(t)))]
def drape(G, m, p0, p1, z0, z1, n=22, amp=.12):
    p0, p1 = Vector(p0), Vector(p1); d = p1-p0; nn = Vector((-d.y, d.x, 0)).normalized(); P = [p0+d*(i/n)+nn*amp*math.sin(i*1.3) for i in range(n+1)]
    for a, b in zip(P, P[1:]): G.poly(m, [Vector((a.x, a.y, z0)), Vector((b.x, b.y, z0)), Vector((b.x, b.y, z1)), Vector((a.x, a.y, z1))])
def hedge(G, a, b, h=2.6, w=.9, leaf='c_leaf', dens=2.2):
    a, b = Vector((*a, 0)), Vector((*b, 0)); d = b-a; L = d.length; yaw = math.atan2(d.y, d.x); G.box('hedge', (a+b)/2, (L+w*.8, w*.8, h*.96), yaw); u = d.normalized(); n = Vector((-u.y, u.x, 0)); r = G.rng
    for i in range(int(L*h*dens)):
        for sg in (-1, 1): p = a+u*r.uniform(-.3, L+.3)+n*sg*(w*.42+r.uniform(0, .07)); G.quad(leaf, p+Vector((0, 0, r.uniform(-.25, h-.55))), .75, .75, yaw+r.uniform(-.5, .5), r.uniform(-.3, .3))
    for i in range(int(L*2.4)): G.cross(leaf, a+u*r.uniform(0, L)+n*r.uniform(-.3, .3)+Vector((0, 0, h-.45)), .8, .75, 2)
def bench(G, c, rz):
    c = Vector(c); R = Matrix.Rotation(rz, 3, 'Z')
    for x in (-.8, .8): G.box('trim', c+R @ Vector((x, 0, 0)), (.14, .5, .44), rz)
    for y in (-.17, 0, .17): G.box('wood', c+R @ Vector((0, y, .44)), (2.0, .14, .05), rz)
    for z in (.62, .82): G.box('wood', c+R @ Vector((0, .27, z)), (2.0, .05, .14), rz)
def lamp(G, c, h=3.2):
    c = Vector(c); G.lathe('iron', c, [(.2, 0), (.16, .25), (.06, .4), (.05, h)], 8); q = c+Vector((0, 0, h)); G.lathe('gold', q, [(.08, 0), (.2, .06), (.2, .1)], 6); G.lathe('lamp', q, [(.15, .1), (.2, .5)], 6); G.lathe('iron', q, [(.27, .5), (.1, .72), (0, .85)], 6)

# ================================================================= 6. GARDEN SHACK
def shack():
    base = globals()['plate']
    def plate(G, m, f, pts, d=-.05, th=.025, a0=0., b0=0., rot=0.): k = 1.4 if f.n.y > .5 and (a0 or b0) else 1.22 if a0 else 1.; ky = 1.4 if k == 1.4 else 1.08 if a0 else 1.; base(G, m, f, [(x*k, y*ky) for x, y in pts], d, th*1.3, a0, b0, rot)
    M = out_mats(); G = Geo(M); r = G.rng; X, Y, H = 2.9, 4.6, 2.5
    M.pbr('plank', tex_wood('5a4430', '94744e', 5, seed=120), 1.3, .85, .5); M.pbr('floorw', tex_wood('463220', '7a5a38', 5, seed=121), 1.4, .7, .4); M.pbr('handle', tex_wood('643818', '945c2c', 3, seed=122), .5, .6, .2)
    M.pbr('steel', tex_plain('6c7074', 'b8bcbe', base=24, seed=123), .5, .35, .1, .25); M.pbr('rust', tex_plain('6a4430', '8c7c70', base=16, seed=124), .5, .55, .2, .15); M.pbr('sack', tex_plain('8c7650', 'c0a878', base=48, seed=125), .5, 1., .4); M.pbr('clay', tex_plain('a05c3c', 'cc8a60', seed=126), .8, .85)
    for n, c in (('bA', '2c6a48'), ('bB', '5a3470'), ('bC', '8a4a1c'), ('bD', '2c5a8c')): M.flat(n, c, .08)
    M.flat('red', 'a8342c', .5); M.flat('black', '14120f', .9); M.flat('green', '4c6c44', .5, .3); M.glass('g_win', g_sun('shw'), 1.3)
    # poison label: skull on cream
    g = Glass(96, 96, 1); g.add(g.all(), 'e8d8a8', .02); K = '2a1c18'
    g.add(g.disk(0, .16, .52), K, 0); g.add((abs(g.x) < .27) & (g.y < -.1) & (g.y > -.56), K, 0); [g.add(g.disk(q, .1, .15), 'e8d8a8', 0) for q in (-.2, .2)]; g.add(g.petal(0, -.22, PI/2, .16, .07), 'e8d8a8', 0); [g.add((abs(g.x-q) < .025) & (g.y < -.32) & (g.y > -.56), 'e8d8a8', 0) for q in (-.12, 0, .12)]
    M.pbr('label', g.image('label', 1), 1, .9, 0.)
    def bottle(c, k=1., m='bA', lab=True, yaw=0.):
        c = Vector(c); G.lathe(m, c, [(.055*k, 0), (.06*k, .02*k), (.06*k, .17*k), (.022*k, .22*k), (.022*k, .27*k)], 10); G.lathe('handle', c, [(.024*k, .265*k), (.024*k, .3*k), (0, .3*k)], 8)
        if lab: d = Vector((math.sin(yaw), -math.cos(yaw), 0))*.0625*k; u = Vector((math.cos(yaw), math.sin(yaw), 0))*.05*k; p = c+d; G.poly('label', [p-u+Vector((0, 0, .04*k)), p+u+Vector((0, 0, .04*k)), p+u+Vector((0, 0, .145*k)), p-u+Vector((0, 0, .145*k))], [(0, 0), (1, 0), (1, 1), (0, 1)])
    G.poly('floorw', [(-X, -3, 0), (X, -3, 0), (X, Y, 0), (-X, Y, 0)]); bk = F((0, Y, 0), (1, 0, 0), (0, 1, 0)); L = F((-X, 0, 0), (0, 1, 0), (-1, 0, 0)); Rr = F((X, 0, 0), (0, 1, 0), (1, 0, 0))
    G.bay('plank', bk, -X, X, 0, H, 0, 1.25, 1.25, 1.75, .6, .14); G.pane('g_win', bk, 0, 1.25, 1.25, 1.75, .6, .07, frame='handle', mull=1, r=.022, bars=1); G.poly('plank', [(-X, Y, H), (X, Y, H), (0, Y, H+1.5)])
    G.poly('plank', [L(-3, 0), L(Y, 0), L(Y, H), L(-3, H)]); G.bay('plank', Rr, -3, Y, 0, H, 1.35, 1.25, 0, 1.55, .6, .14)
    for sg in (-1, 1):   # roof boards with gaps: sun leaks through
        for i in range(17): y0 = -3+i*.47; G.poly('plank', [(sg*(X+.1), y0, H-.05), (sg*(X+.1), y0+.43, H-.05), (0, y0+.43, H+1.55), (0, y0, H+1.55)])
    for y in (-.6, 1.4, 3.4): G.box('floorw', (0, y, H-.08), (2*X, .13, .16)); [G.sweep('floorw', [(sg*X, y, H), (0, y, H+1.48)], .08, 4) for sg in (-1, 1)]
    for a in (-2.85, -.95, .95, 2.85): G.box('floorw', bk(a, 0, -.03), (.1, .08, H))
    # open door + garden outside
    q = Vector((X+.1, 1.98, 0)); G.box('floorw', q+Vector((.52, .28, 0)), (1.2, .06, 2.1), .5)
    G.poly('grass', [(X, -12, -.05), (60, -12, -.05), (60, 40, -.05), (X, 40, -.05)])
    for i in range(900): x, y = X+1.6+r.uniform(0, 13)**1.0, r.uniform(-5, 18); G.cross('c_lav' if i % 4 else 'c_iris', (x, y, -.05), .9, 1.0)
    for x, y in ((14, 10), (18, 4), (20, 16)): G.tree('bark', 'c_leaf', (x, y, 0), 5, 3, 90, 2)
    # bench
    G.box('floorw', (0, Y-.42, .84), (3.7, .84, .08)); [G.box('floorw', (x, y, 0), (.12, .12, .84)) for x in (-1.75, 1.75) for y in (Y-.76, Y-.1)]; G.box('plank', (0, Y-.42, .28), (3.5, .7, .04))
    M.pbr('peg', tex_plain('cabb9a', 'e8dcc2', base=8, seed=127), 1, .95, .1); G.box('peg', bk(-1.8, 1.14, -.02), (1.95, .03, 1.24)); G.box('peg', bk(1.7, 1.14, -.02), (1.85, .03, 1.24)); G.box('peg', L(2.8, .08, -.02), (.03, 2.6, 2.2))
    # hanging tools, left of window
    def handle(a, b, L_, w=.032, rot=0., d=-.05): plate(G, 'handle', bk, rect(-w/2, 0, w/2, L_), d, .03, a, b, rot)
    handle(-2.55, 1.35, .42); plate(G, 'steel', bk, [(-.13, .40), (.05, .40), (.05, .49), (-.03, .49), (-.13, .455)], -.04, .055, -2.55, 1.35)         # claw hammer
    handle(-2.17, 1.35, .46, .036); plate(G, 'handle', bk, rect(-.13, .42, .13, .58), -.02, .1, -2.17, 1.35)                                        # mallet
    handle(-1.6, 1.32, .5); plate(G, 'rust', bk, [(.03, .38), (.03, .51), (-.03, .51), (-.09, .50), (-.2, .56), (-.2, .30), (-.09, .39)], -.04, .04, -1.6, 1.32)   # hatchet
    handle(-1.18, 1.32, .2); plate(G, 'steel', bk, arc(lambda t: .235-.075*math.sin(PI*min(1, t+.12)), .24, -88, 130, 13), -.05, .012, -1.18, 1.93)     # sickle
    # right of window
    for s_ in (-1, 1): plate(G, 'steel', bk, [(0, 0), (s_*.035, .02), (s_*.075, .34), (s_*.045, .34)][::s_], -.05-.012*s_, .012, 1.02, 1.62); plate(G, 'red', bk, rect(-.02, -.28, .02, 0), -.05, .03, 1.02, 1.62, -s_*.28)   # shears
    plate(G, 'steel', bk, [(0, 0), (.62, .09), (.62, .15), (0, .17)], -.05, .008, 1.55, 1.98); plate(G, 'handle', bk, [(-.17, -.02), (.02, -.02), (.02, .19), (-.17, .17), (-.17, .12), (-.05, .12), (-.05, .04), (-.17, .04)], -.045, .03, 1.55, 1.98)   # saw
    handle(1.62, 1.68, .14); plate(G, 'steel', bk, [(-.045, .14), (.045, .14), (.05, .26), (0, .34), (-.05, .26)], -.05, .015, 1.62, 1.26)        # trowel
    # empty peg with painted outline: something is missing
    o = [(-.05, -.17), (.05, -.17), (.035, .07), (.15, .07), (.15, .17), (-.17, .17), (-.17, .07), (-.035, .07)]; plate(G, 'black', bk, o, -.04, .006, 2.28, 1.5); G.lathe('steel', bk(2.28, 1.72, -.06), [(.012, 0), (.012, .03)], 6)
    # long tools on left wall
    def pole(a, h=1.55, m='handle'): plate(G, m, L, rect(-.02, .35, .02, .35+h), -.05, .035, a, 0)
    pole(3.75); plate(G, 'steel', L, [(-.12, .42), (.12, .42), (.12, .2), (0, .04), (-.12, .2)], -.05, .02, 3.75)       # shovel
    pole(3.3); [plate(G, 'steel', L, rect(x-.011, .06, x+.011, .42), -.05, .02, 3.3) for x in (-.13, -.045, .045, .13)]; plate(G, 'steel', L, rect(-.14, .38, .14, .42), -.05, .02, 3.3)   # pitchfork
    pole(2.85); plate(G, 'rust', L, rect(-.22, .3, .22, .35), -.05, .03, 2.85); [plate(G, 'rust', L, rect(x-.01, .19, x+.01, .3), -.05, .02, 2.85) for x in np.linspace(-.2, .2, 9)]   # rake
    pole(2.4, 1.2); plate(G, 'rust', L, [(-.02, 1.38), (.02, 1.56), (.13, 1.62), (.26, 1.68), (.26, 1.22), (.13, 1.36)], -.045, .045, 2.4)                      # felling axe
    pole(1.8, 1.65); plate(G, 'steel', L, arc(lambda t: .84-.085*math.sin(PI*min(1, .1+t*.9)), .85, 40, 100, 14, .02-0, 1.12), -.05, .012, 1.8)             # scythe
    # poison shelf, right rear
    for z in (.95, 1.32, 1.69): G.box('floorw', (X-.15, 3.45, z), (.3, 1.9, .035))
    for z in (.985, 1.355, 1.725):
        for i in range(9): bottle((X-.16+r.uniform(-.03, .03), 2.62+i*.205, z), r.uniform(.8, 1.12), ['bA', 'bB', 'bC', 'bD'][r.integers(4)], True, -PI/2+.25)
    # on the bench
    for i, (x, k, m) in enumerate(((-1.0, 1.6, 'bB'), (-.74, 1.2, 'bA'), (-.48, 1.45, 'bC'))): bottle((x, Y-.5+.06*(i % 2), .92), k, m)
    G.lathe('trim', (.05, Y-.52, .92), [(.05, 0), (.06, .02), (.11, .12), (.09, .12), (.05, .05), (0, .05)], 10); G.sweep('trim', [(.05, Y-.52, .98), (.15, Y-.55, 1.14)], .017, 6)
    G.box('handle', (.55, Y-.6, .92), (.4, .035, .03), .35); G.box('steel', (.75, Y-.525, .915), (.05, .17, .06), .35)
    for x in (1.05, 1.3, 1.55): G.lathe('clay', (x, Y-.4, .92), [(.06, 0), (.09, .14), (.08, .14), (0, .12)], 9); G.cross('c_iris', (x, Y-.4, 1.02), .25, .32)
    G.box('red', (-1.45, Y-.45, .92), (.3, .22, .17)); G.box('steel', (-1.45, Y-.45, 1.09), (.16, .03, .04))
    # floor: barrel, sacks, watering can, wheelbarrow, rope, hatch
    G.lathe('plank', (-2.35, 4.05, 0), [(.26, 0), (.33, .4), (.26, .82), (.23, .8), (0, .74)], 14); [G.lathe('rust', (-2.35, 4.05, z), [(q, 0), (q, .05)], 14) for z, q in ((.14, .30), (.6, .312))]
    for c, k in (((2.42, 3.35, 0), .95), ((2.45, 2.72, 0), .85), ((2.42, 3.0, .40), .62)): G.lathe('sack', c, [(.26*k, 0), (.36*k, .14*k), (.33*k, .42*k), (.12*k, .56*k), (.19*k, .66*k), (0, .6*k)], 11, fold=lambda a, z: .06*math.sin(5*a))
    c = Vector((-1.35, 2.9, 0)); G.lathe('green', c, [(.17, 0), (.18, .3), (.12, .34), (0, .34)], 12); G.sweep('green', [c+Vector(p) for p in ((.15, -.02, .08), (.35, -.08, .3), (.46, -.11, .42))], .028, 6); G.lathe('green', c+Vector((.46, -.11, .4)), [(.03, 0), (.07, .06), (0, .06)], 8); G.sweep('green', [c+Vector(p) for p in ((-.15, 0, .1), (-.34, 0, .25), (-.2, 0, .47), (0, 0, .4))], .016, 5)
    for i in range(4): G.sweep('sack', [(-.25+math.cos(t*PI/8)*(.24-.02*i), 3.3+math.sin(t*PI/8)*(.24-.02*i), .03+.05*i) for t in range(16)], .028, 5, closed=True)
    G.box('plank', (.15, 1.65, .0), (1.15, 1.0, .035)); [G.box('rust', (x, 1.65, .03), (.06, 1.0, .015)) for x in (-.25, .55)]; G.sweep('steel', [(.15+math.cos(t*PI/6)*.09, 1.32+math.sin(t*PI/6)*.09, .06) for t in range(12)], .013, 5, closed=True)
    # tall cupboard, door ajar: body-sized
    G.box('black', (-2.58, .72, .05), (.55, 1.1, 2.0)); [G.box('floorw', c, s_) for c, s_ in (((-2.56, .16, 0), (.64, .05, 2.1)), ((-2.56, 1.28, 0), (.64, .05, 2.1)), ((-2.56, .72, 2.1), (.7, 1.22, .06)), ((-2.56, .72, 0), (.64, 1.1, .06)))]; G.box('plank', (-2.235, .44, .06), (.04, .55, 2.02)); G.box('plank', (-2.12, 1.42, .06), (.5, .04, 2.02), -1.1)
    lantern(G, (-1.5, 1.4, H), .28, r=.12); light('POINT', (-1.5, 1.4, 1.85), 34, 'ffb060', .06); G.ivy(bk, -2.8, -.8, H+.2, 4, -.03, .5); [G.quad('c_wist', (x, 3.3, 2.08), .26, .36, .2) for x in (.75, 1.05, 1.35)]
    G.done(); daysky(41, 1.0); sun((-.60, -.02, -.52), 6, 'fff0da'); sun((.16, -.70, -.62), 5.5, 'fff0da'); fog((0, 1, 2), (5.7, 7.1, 4.2), .035, an=.3); light('AREA', (.6, -1.8, 2.2), 330, 'f0ece4', 2.2, to=(-.4, 4, 1.2))
    camera((1.75, -.75, 1.6), (-.62, 3.9, 1.2), 18); render('6_garden_shack', .85); bpy.data.objects.remove(bpy.context.scene.camera); light('AREA', (.3, 1.7, 2.2), 45, 'f0ece4', 1.6, to=(0, 4.6, 1.5)); camera((.12, 1.75, 1.62), (0, 4.6, 1.5), 18); render('6_garden_shack_weapon_wall', .8)

# ================================================================= 7. POOL
def pool():
    M = out_mats(); G = Geo(M); r = G.rng; M.pbr('hedge', tex_plain('2c5424', '4c7c38', base=24, seed=130), 1, 1.)
    N = 768; g = g_rose('moz', N, 131, ['f8d078', 'f0a050', '4c9cc4', '2c6ca4']); a = np.empty(N*N*4, np.float32); g.pixels.foreach_get(a); a = a.reshape(N, N, 4)[..., :3]
    def caustic(H, W, s): p = fbm(max(H, W), base=14, octv=3, seed=s)[:H, :W]; q = fbm(max(H, W), base=15, octv=3, seed=s+1)[:H, :W]; return np.exp(-np.abs(p-q)*40)[..., None]
    y, x = np.mgrid[0:1024, 0:512]; tile = np.where((((x//16)+(y//16)) % 2)[..., None], rgb('4cc0cc'), rgb('3cacc0')).astype(np.float32); i0 = 512-256; sm = a[::N//512+0 or 1][:512, :512] if N == 512 else a[(np.arange(512)*N//512)][:, (np.arange(512)*N//512)]
    yy, xx = np.mgrid[0:512, 0:512]; m = ((xx-256)**2+(yy-256)**2 < 236**2)[..., None]; tile[i0:i0+512] = np.where(m, sm*.62+rgb('48b8c8')*.42, tile[i0:i0+512]); tile = tile*(.82+.1*np.sin(y/40)[..., None])+caustic(1024, 512, 132)*.36
    S.water_mat(M, 'pw', '000000', '000000', .28); nt = M.m['pw'].node_tree; im = next(q for q in nt.nodes if q.type == 'TEX_IMAGE'); im.image = to_image('poolfloor', tile.astype(np.float32)); im.extension = 'EXTEND'
    M.glass('g_a', g_iris_window('pa', 512, 1024, 133, 5), 1.5); M.glass('g_b', g_sun('pb', 134), 1.4); M.sheer('sheer', 'f4eee4', .82); PX, Y0, Y1 = 4.6, 2.5, 21.5; CX = 7.4
    G.poly('path', [(-13, -8, 0), (13, -8, 0), (13, 30, 0), (-13, 30, 0)]); G.poly('pw', [(-PX, Y0, .06), (PX, Y0, .06), (PX, Y1, .06), (-PX, Y1, .06)], [(0, 0), (1, 0), (1, 1), (0, 1)])
    for c, z in (((0, Y0-.35, 0), (2*PX+1.4, .7, .2)), ((0, Y1+.35, 0), (2*PX+1.4, .7, .2)), ((-PX-.35, 12, 0), (.7, Y1-Y0, .2)), ((PX+.35, 12, 0), (.7, Y1-Y0, .2))): G.box('trim', c, z)
    ys = [-4+3.4*i for i in range(10)]; HC = 5.4
    for sg in (-1, 1):
        for yy_ in ys: G.column('trim', (sg*CX, yy_, 0), .36, HC, 24, .09)
        G.box('trim', (sg*CX, 11, HC), (1.1, 36, .75)); G.box('trim', (sg*CX, 11, HC+.75), (1.45, 36.4, .18)); G.poly('roof', [(sg*(CX-.8), -7, HC+.95), (sg*(CX-.8), 29, HC+.95), (sg*12.2, 29, HC+2.4), (sg*12.2, -7, HC+2.4)])
        for i, yy_ in enumerate(ys[:-1]):
            f = F((sg*11.6, yy_+1.7, 0), (0, 1, 0), (sg, 0, 0)); G.bay('stone', f, -1.7, 1.7, 0, HC+2.4, 0, 1.9, 1.0, 3.0, .95, .6); G.pane(['g_a', 'g_b'][i % 2], f, 0, 1.9, 1.0, 3.0, .95, .3, mull=1, r=.05, bars=1)
            G.ivy(F((sg*CX, yy_+1.7, 0), (0, 1, 0), (sg, 0, 0)), -1.3, 1.3, HC+.9, 4, -.75, 1.4)
            if sg > 0 and i in (2, 3, 5, 6):  # curtained changing cabins
                drape(G, 'sheer' if i % 2 else 'fabric2', (CX+.45, yy_+.35, 0), (CX+.45, yy_+(3.05 if i != 3 else 2.1), 0), .05, 3.2, 20, .1); G.box('iron', (CX+.45, yy_+1.7, 3.2), (.06, 3.3, .06)); G.box('stone', (CX+2.2, yy_+.02, 0), (3.4, .2, 3.3))
            elif sg < 0 and i % 2 == 0: pot(G, (-CX, yy_+1.7, 0), 'c_leaf', 1.5)
    for i in range(5): G.column('trim', (-5.0+i*2.5, 26.6, 0), .36, HC, 24, .09)
    G.box('trim', (0, 26.6, HC), (13.7, 1.1, .75)); [G.poly('trim', [(-7.6, y_, HC+.75), (7.6, y_, HC+.75), (0, y_, HC+3.1)]) for y_ in (26.0, 27.2)]; [G.poly('roof', [(s_*7.9, 25.8, HC+.72), (s_*7.9, 29, HC+.72), (0, 29, HC+3.2), (0, 25.8, HC+3.2)]) for s_ in (-1, 1)]; G.box('stone', (0, 29.6, 0), (24, .5, HC+1))
    G.lathe('gold', (0, 25.95, HC+1.55), [(0, 0), (.0, 0)], 8) if False else G.poly('gold', [(math.cos(t*PI/10)*.55, 25.96, HC+1.6+math.sin(t*PI/10)*.55) for t in range(20)])
    G.box('trim', (0, 23.7, 0), (2.4, 1.7, 1.0)); G.statue('statue', (0, 23.7, 1.0), 4.6); M.card('c_fall', card('fall', 128, c_fall), .35, .5); G.quad('c_fall', (0, 21.6, .05), 1.8, 1.0, 0); G.box('trim', (0, 22.3, .75), (2.0, 1.4, .25))
    for i, yy_ in enumerate((3.6, 6.4, 9.2, 14.2, 17)):
        c = Vector((-5.95, yy_, 0)); G.box('wood', c+Vector((0, 0, .28)), (.75, 1.9, .07)); [G.box('wood', c+Vector((x_, y_, 0)), (.07, .07, .3)) for x_ in (-.3, .3) for y_ in (-.8, .8)]; G.box('linen' if i % 2 else 'fabric', c+Vector((0, -.2, .35)), (.68, 1.4, .1)); 
        G.poly('linen' if i % 2 else 'fabric', [c+Vector(p) for p in ((-.34, .5, .42), (.34, .5, .42), (.34, 1.05, .95), (-.34, 1.05, .95))])
    for sg in (-1, 1): G.sweep('gold', [(sg*.35-2.8, Y0-.5, .2), (sg*.35-2.8, Y0-.45, 1.0), (sg*.35-2.8, Y0-.05, 1.05), (sg*.35-2.8, Y0+.12, .1)], .035, 6)
    for x_, y_ in ((-5.9, 23.6), (5.9, 23.6), (-3.6, 24), (3.6, 24)): G.cypress((x_, y_, 0), 5.2, .75)
    for i in range(60): G.poly('linen' if i % 3 else 'fabric2', [Vector((px, py, .075)) for px, py in (lambda a_, b_, t: [(a_+math.cos(t+k*PI/2)*.07, b_+math.sin(t+k*PI/2)*.05) for k in range(4)])(r.uniform(-4.3, 4.3), r.uniform(3, 21), r.uniform(0, 3))])
    for sg in (-1, 1): tholos(G, (sg*19, 44, 0), 5.5, 3, 8); G.tree('bark', 'c_leaf', (sg*12, 35, 0), 9, 5, 170, 2.8)
    G.done(); daysky(42); sun((.52, .30, -.66), 5.2, 'fff0da'); fog((0, 14, 8), (60, 50, 24), .003); light('AREA', (0, -6, 8), 700, 'f0ece4', 10, to=(0, 10, 0))
    camera((-3.0, -5.2, 2.7), (.8, 13, 2.0), 20); render('7_pool', .35)

# ================================================================= 8. PARK + WALKING TRACK
def park():
    M = out_mats(); G = Geo(M); r = G.rng; M.pbr('hedge', tex_plain('2c5424', '4c7c38', base=24, seed=140), 1, 1.); M.pbr('track', tex_plain('a8583c', 'c47c54', base=48, seed=141), 2, .95, .3); M.flat('line', 'ece4d4', .8); S.water_mat(M, 'pond', '2c7484', 'b4e4e0', .12)
    M.glass('g_a', g_iris_window('ka', 512, 1024, 142, 5), 1.5); M.glass('g_b', g_sun('kb', 143), 1.5); G.poly('grass', [(-120, -25, 0), (120, -25, 0), (120, 160, 0), (-120, 160, 0)]); n = 90
    def P(t, k, z=0): a = 2*PI*t/n; d = 1+.06*math.sin(3*a+.6); q = Vector((math.cos(a)*22*d, 26+math.sin(a)*22*d, 0)); o = Vector((math.cos(a), math.sin(a), 0)); return q+o*k+Vector((0, 0, z))
    for t in range(n):
        G.poly('track', [P(t, -1.7, .03), P(t+1, -1.7, .03), P(t+1, 1.7, .03), P(t, 1.7, .03)])
        for k in (-1.7, -.57, .57, 1.7): G.poly('line', [P(t, k-.045, .045), P(t+1, k-.045, .045), P(t+1, k+.045, .045), P(t, k+.045, .045)])
    # pond with footbridge (dark gap beneath)
    rim = [(math.cos(i*PI/16)*9*(1+.12*math.sin(2*i*PI/16+1)), 27+math.sin(i*PI/16)*5.6*(1+.1*math.cos(3*i*PI/16)), .05) for i in range(32)]; G.poly('pond', rim)
    for p in rim: G.lathe('stone', (p[0]+r.uniform(-.1, .1), p[1], -.1), [(r.uniform(.35, .6), 0), (.35, .3), (0, .42)], 6)
    m = 12; B = lambda t, y, z=0: Vector((-10.5+21*t/m*.62+3.5, 25.4+y, .25+1.9*math.sin(PI*t/m)+z))
    for t in range(m):
        G.poly('path', [B(t, -1.3), B(t+1, -1.3), B(t+1, 1.3), B(t, 1.3)])
        for y in (-1.3, 1.3): G.poly('stone', [B(t, y, -.5), B(t+1, y, -.5), B(t+1, y, .12), B(t, y, .12)]); G.lathe('trim', B(t+.5, y), [(.1, 0), (.06, .2), (.1, .45), (.06, .7), (.1, .8)], 6); G.sweep('trim', [B(t, y, .85), B(t+1, y, .85)], .12, 4)
    for i in range(70): a = r.uniform(0, 2*PI); G.cross(['c_iris', 'c_leaf', 'c_lav'][i % 3], (math.cos(a)*10.3, 27+math.sin(a)*6.7, 0), .9, 1.1)
    # stained glass arches spanning the track
    for t, mt in ((60, 'g_b'), (83, 'g_a'), (8, 'g_b'), (30, 'g_a')):
        c = P(t, 0); a = 2*PI*t/n; u = Vector((math.cos(a), math.sin(a), 0)); f = F(c, u, (-u.y, u.x, 0)); G.bay('stone', f, -3.3, 3.3, 0, 6.6, 0, 4.4, 0, 2.6, 2.2, .7); T = [f(math.cos(q*PI/12)*2.2, 2.6+math.sin(q*PI/12)*2.2, .35) for q in range(13)]
        G.poly(mt, T, [(.5+.5*math.cos(q*PI/12), .55+.45*math.sin(q*PI/12)) for q in range(13)]); G.box('trim', f(0, 2.5, .35), (4.4, .25, .16), a)
        for x in (-3.0, 3.0): G.column('trim', f(x, 0, -.35), .3, 6.4)
        G.box('trim', f(0, 6.6, .3), (7.4, 1.6, .5), a); [G.poly('trim', [f(-3.7, 7.1, d), f(3.7, 7.1, d), f(0, 8.6, d)]) for d in (-.4, 1.0)]; [G.poly('roof', [f(s_*3.9, 7.05, -.5), f(s_*3.9, 7.05, 1.1), f(0, 8.7, 1.1), f(0, 8.7, -.5)]) for s_ in (-1, 1)]; G.ivy(f, -3, 3, 6.7, 8, -.65, 1.5)
    for t in range(2, 90, 11): p = P(t, 3.0); bench(G, p, 2*PI*t/n-PI/2); lamp(G, P(t+2.5, 2.7))
    for t0, k in ((70, 5.4), (76, 5.4), (50, 5.6), (56, 5.6), (18, 5.4), (0, 5.6)): a, b = P(t0, k), P(t0+4, k); hedge(G, (a.x, a.y), (b.x, b.y), 1.9, 1.1)
    for a, b in (((-9, 14), (-4, 14)), ((3, 38), (9, 39)), ((10, 15), (13.5, 19))): hedge(G, a, b, 1.6, 1.1)
    for x, y, R in ((-13, 12, 4), (12, 34, 4), (-8, 40, 4), (-31, 20, 5), (-30, 36, 5), (31, 14, 5), (32, 32, 5), (-20, 56, 5), (4, 56, 5), (22, 54, 5), (-40, 50, 6), (42, 48, 6)): G.tree('bark', 'c_blos' if x in (12, -20) else 'c_leaf', (x, y, 0), 6.5, R, 170, 2.5)
    for i in range(12): G.cypress((-33+i*6, 62+(i % 2)*2, 0), 9, 1.2)
    for i in range(260): x, y = r.uniform(-17, 17), r.uniform(8, 44); (math.hypot(x/11, (y-27)/7) > 1) and G.cross('c_lav' if i % 3 else 'c_iris', (x, y, 0), .55, .5)
    palace(G, (0, 105, 0), 1.0); G.done(); daysky(43); sun((.62, .25, -.60), 5.2, 'fff0da'); fog((0, 50, 14), (190, 130, 30), .0035)
    camera((-6.2, -1.9, 3.1), (3.5, 24, 1.5), 22); render('8_park_walking_track', .4)

# ================================================================= 9. THEATRE
def memory_frame():
    """still from Iris's reel: election night, seen from the crowd"""
    W, H = 512, 288; y, x = np.mgrid[0:H, 0:W].astype(np.float32); I = np.zeros((H, W, 3), np.float32); I[:] = rgb('2c2a3c'); r = np.random.default_rng(5); I += (np.exp(-((x-256)/150)**2-((y-150)/120)**2))[..., None]*rgb('d89a58')*.9
    for cx, sl in ((120, .5), (256, 0), (392, -.5)): I += (np.exp(-((x-cx-(H-y)*sl)/(10+(H-y)*.16))**2)*.34)[..., None]*rgb('ffe8b8')
    for i in range(16):   # bunting
        c = 16+i*32; top = 262-16*math.sin(PI*((c % 256)/256)); m = (np.abs(x-c) < (y-(top-26))*.5) & (y < top) & (y > top-26); I[m] = rgb(['c86c44', 'e8e0d0', '4470a8'][i % 3])
    def el(cx, cy, a, b, c): m = ((x-cx)/a)**2+((y-cy)/b)**2 < 1; I[m] = rgb(c)*(.8+.35*np.clip((x[m]-cx)/a*.5+.5, 0, 1))[..., None]
    el(256, 168, 27, 50, 'd8ccb0'); el(256, 128, 42, 40, '70707a'); I[(np.abs(x-256) < 46) & (y < 122) & (y > 40)] = rgb('6c6c78')     # hair, gray suit
    el(256, 186, 17, 23, 'e8d4c4'); m = (((x-256)/22)**2+((y-200)/17)**2 < 1) & (y > 194+.25*np.abs(x-256)); I[m] = rgb('e4d8bc'); el(249, 187, 2.6, 1.8, '7c4cc0'); el(263, 187, 2.6, 1.8, '7c4cc0'); el(257, 174, 5, 1.4, 'a85c58')
    for s in (-1, 1):     # raised arms
        t = np.clip(((x-(256+s*38))*s*50+(y-138)*70)/7400, 0, 1); d = np.hypot(x-(256+s*(38+50*t)), y-(138+70*t)); I[d < 9.5-2*t] = rgb('70707a'); el(256+s*90, 212, 8, 9, 'e8d4c4')
    m = (np.abs(x-256) < 58-(110-y)*.12) & (y < 104); I[m] = rgb('74482c')*(.8+.3*((x[m]//9) % 2))[..., None]; m = (np.abs(x-256) < 62) & (np.abs(y-104) < 5); I[m] = rgb('a06c40'); el(256, 72, 17, 17, 'e0b050'); el(256, 72, 11, 11, '4470a8')
    for i in range(24): el(r.uniform(0, W), r.uniform(6, 34), 17, 21, '17151f')
    for i in range(170): cx, cy = r.uniform(0, W), r.uniform(40, H); m = (np.abs(x-cx) < 2.2) & (np.abs(y-cy) < 1.6); I[m] = rgb(['e8a040', '5c90d0', 'f0e4d0', 'c86c5c'][r.integers(4)])
    I = I*(1-.55*np.clip(((x/W-.5)**2+(y/H-.5)**2)*2.2, 0, 1))[..., None]; g = I.mean(-1, keepdims=True); I = g+(I-g)*.85; I[:, [77, 78, 401]] += .12; m = (np.minimum(x, W-x) < 5) | (np.minimum(y, H-y) < 5); I[m] = .03; return to_image('memory', I)
def theatre():
    M = base_mats(); leaf_mats(M); G = Geo(M); r = G.rng; X, Y = 10.5, 25.; M.glowtex('g_screen', memory_frame(), 1.05); M.flat('black', '100e12', .9); M.pbr('velvet', tex_plain('8c3c28', 'b85c3c', base=32, seed=150), 1, .9, .2); M.pbr('seat', tex_plain('2c4874', '4c6ca0', base=32, seed=151), .8, .9, .2); M.glow('credit', 'f8ecd0', 2.4)
    M.glass('g_a', g_iris_window('ta', 512, 1024, 152, 5), 1.0); M.glass('g_b', g_sun('tb', 153), 1.0); [M.glowtex('g_d%d' % i, g_emblem('td%d' % i, h, i), .9) for i, h in enumerate(HUES)]
    G.poly('dark', [(-X, -3, -.01), (X, -3, -.01), (X, Y, -.01), (-X, Y, -.01)]); f = F((0, Y, 0), (1, 0, 0), (0, 1, 0)); G.poly('stone', [f(-X, 0), f(X, 0), f(X, 18), f(-X, 18)]); [G.poly('stone', [(q*X, a, 0), (q*X, b, 0), (q*X, b, 11.6), (q*X, a, 11.6)]) for q in (-1, 1) for a, b in ((-3, -.94), (20.54, Y))]
    # stage, screen, proscenium
    G.box('wood', (0, 22.6, 0), (17, 4.8, 1.1)); G.box('gold', (0, 20.18, .9), (17, .08, .14)); sf = F((0, 24.6, 0), (1, 0, 0), (0, 1, 0)); G.box('black', (0, 24.75, 1.9), (12.0, .2, 6.9)); G.poly('g_screen', [sf(-5.7, 2.1, -.02), sf(5.7, 2.1, -.02), sf(5.7, 8.5, -.02), sf(-5.7, 8.5, -.02)], [(0, 0), (1, 0), (1, 1), (0, 1)])
    for sg in (-1, 1):
        for x in (7.0, 9.3): G.column('trim', (sg*x, 20.9, 0), .55, 9.4, 24, .09)
        drape(G, 'velvet', (sg*8.8, 22.2, 0), (sg*5.7, 22.2, 0), 1.1, 9.5, 30, .22); G.box('gold', (sg*7.2, 21.95, 4.0), (1.6, .3, .14))
    G.box('trim', (0, 20.9, 9.4), (2*X, 1.7, 1.0)); G.box('trim', (0, 20.9, 10.4), (2*X, 2.0, .2)); [G.poly('trim', [(-9.8, y, 10.6), (9.8, y, 10.6), (0, y, 13.6)]) for y in (20.1, 21.6)]; drape(G, 'velvet', (-6.8, 21.5, 0), (6.8, 21.5, 0), 8.5, 9.6, 60, .14)
    q = [(math.cos(t*PI/12)*.9, 20.05, 11.75+math.sin(t*PI/12)*.9) for t in range(24)]; G.poly('gold', q); [G.poly('gold', [(math.cos(a-.09)*.95, 20.06, 11.75+math.sin(a-.09)*.95), (math.cos(a)*1.45, 20.06, 11.75+math.sin(a)*1.2), (math.cos(a+.09)*.95, 20.06, 11.75+math.sin(a+.09)*.95)]) for a in np.arange(16)*PI/8]
    # raked seating with centre aisle
    for k in range(9):
        y = 16.4-k*1.75; z = k*.34; G.box('dark', (0, y-.1, 0), (2*X, 1.76, z+.02)) if z else None; G.box('runner', (0, y-.1, z+.02), (1.7, 1.76, .02)) if 'runner' in M.m else None
        for sg in (-1, 1):
            for i in range(7): c = Vector((sg*(1.45+i*.92), y, z)); G.box('seat', c+Vector((0, .1, .32)), (.66, .55, .16)); G.box('seat', c+Vector((0, -.24, .32)), (.72, .14, .82), 0, .93); [G.box('wood', c+Vector((a, .02, 0)), (.08, .6, .62)) for a in (-.42, .42)]
    # side walls: windows above, boxes with curtains, ten contestant panels below
    for sg in (-1, 1):
        for i in range(5):
            w = F((sg*X, 1.2+i*4.3, 0), (0, 1, 0), (sg, 0, 0)); G.bay('stone', w, -2.15, 2.15, 0, 11.6, 0, 1.9, 7.2, 9.4, .95, .6); G.pane(['g_a', 'g_b'][i % 2], w, 0, 1.9, 7.2, 9.4, .95, .3, mull=1, r=.05, bars=1); G.column('trim', w(2.15, 0, -.15), .3, 11.4, 20, .09)
            z = max(0, (16.4-(1.2+i*4.3))/1.75*.34); j = i+(5 if sg > 0 else 0); G.pane('g_d%d' % j, w, 0, 1.0, z+1.1, z+2.3, .5, -.04, frame='gold', mull=0, r=.03)
            if i in (2, 3): G.box('black', w(0, 4.25, -.02), (.06, 2.7, 2.3)); G.box('trim', w(0, 3.9, -.6), (1.2, 3.1, .3)); [G.lathe('trim', w(a, 4.2, -1.1), [(.07, 0), (.04, .15), (.08, .35), (.05, .6)], 6) for a in np.linspace(-1.4, 1.4, 9)]; G.box('trim', w(0, 4.8, -1.1), (.2, 3.0, .1)); drape(G, 'velvet', w(-1.45, 0, -.15), w(-.55, 0, -.15), 4.2, 6.6, 10, .07); drape(G, 'velvet', w(.95, 0, -.15), w(1.45, 0, -.15), 4.2, 6.6, 7, .07)
    G.vault('vault', 'trim', -X, X, [-3, 2, 7, 12, 17, 22, 25], 11.4, 5.2)
    for sg in (-1, 1): pot(G, (sg*9.4, 19.3, 0), 'c_leaf', 1.5)
    G.done(); font = bpy.data.fonts.load('/System/Library/Fonts/Supplemental/Georgia Bold.ttf')
    for body, x, z, s_ in (('IRIS', -5.3, 3.0, .85), ('2006', -5.3, 2.42, .5)): c = bpy.data.curves.new('t', 'FONT'); c.body = body; c.font = font; c.size = s_; c.materials.append(M.m['credit']); o = bpy.data.objects.new('t', c); o.location = (x, 24.5, z); o.rotation_euler = (PI/2, 0, 0); bpy.context.scene.collection.objects.link(o)
    world('d4dce8', .4); sun((-.70, .12, -.52), 7, 'fff0da'); fog((0, 11, 7), (20.8, 28, 17), .015, an=.35); light('SPOT', (0, -1.6, 9.6), 1100, 'fff0d8', .05, to=(0, 24, 5.4), spot=.47); light('AREA', (0, 21.4, 7.4), 1100, 'f0ece4', 7, to=(0, 8, 1)); light('AREA', (0, 0, 10.8), 1500, 'f0ece4', 9, to=(0, 14, 1))
    camera((-1.5, -1.1, 5.2), (.35, 20, 5.35), 20); render('9_theatre', .8)

# ================================================================= 10. HEDGE MAZE
def maze():
    M = out_mats(); G = Geo(M); r = G.rng; M.pbr('hedge', tex_plain('2c5424', '4c7c38', base=24, seed=160), 1, 1.); M.glass('g_a', g_sun('za', 161), 1.5); M.glass('g_b', g_iris_window('zb', 512, 1024, 162, 5), 1.5); G.poly('grass', [(-60, -20, 0), (60, -20, 0), (60, 90, 0), (-60, 90, 0)]); G.poly('path', [(-1.55, -6, .02), (1.55, -6, .02), (1.55, 14.2, .02), (-1.55, 14.2, .02)]); h = 3.0
    G.poly('path', [(-9, 4.1, .015), (9, 4.1, .015), (9, 6.3, .015), (-9, 6.3, .015)]); G.poly('path', [(-9, 9.0, .015), (9, 9.0, .015), (9, 11.0, .015), (-9, 11.0, .015)])
    for a, b in (((-2.1, -6), (-2.1, 3.7)), ((2.1, -6), (2.1, 8.5)), ((-2.1, 6.8), (-2.1, 14)), ((2.1, 11.5), (2.1, 14)), ((-7, 6.8), (-2.1, 6.8)), ((-8, 3.7), (-2.1, 3.7)), ((2.1, 8.5), (8, 8.5)), ((2.1, 11.5), (8, 11.5)), ((-7.4, 3.7), (-7.4, 9)), ((7.6, 8.5), (7.6, 14)), ((-9, 15), (-3.1, 15)), ((3.1, 15), (9, 15)), ((-12, 21), (-3, 21)), ((3, 21), (12, 21))): hedge(G, a, b, h, 1.0, dens=8)
    f = F((0, 14.6, 0), (1, 0, 0), (0, 1, 0)); G.bay('stone', f, -2.7, 2.7, 0, 5.4, 0, 2.7, 0, 2.3, 1.35, .7); T = [f(math.cos(q*PI/12)*1.35, 2.3+math.sin(q*PI/12)*1.35, .3) for q in range(13)]; G.poly('g_a', T, [(.5+.5*math.cos(q*PI/12), .61+.35*math.sin(q*PI/12)) for q in range(13)]); G.box('trim', f(0, 2.2, .3), (2.7, .2, .13))
    for x in (-2.3, 2.3): G.column('trim', f(x, 0, -.3), .28, 5.3)
    G.box('trim', f(0, 5.4, .2), (6.0, 1.5, .4)); [G.poly('trim', [f(-3, 5.8, d), f(3, 5.8, d), f(0, 7.1, d)]) for d in (-.4, .8)]; [G.poly('roof', [f(s_*3.2, 5.75, -.5), f(s_*3.2, 5.75, .9), f(0, 7.2, .9), f(0, 7.2, -.5)]) for s_ in (-1, 1)]; G.ivy(f, -2.5, 2.5, 5.5, 9, -.6, 1.5)
    G.box('trim', (0, 19.4, 0), (1.4, 1.4, .9)); G.statue('statue', (0, 19.4, .9), 3.6); G.box('trim', (-6.4, 5.2, 0), (.8, .8, .9)); G.statue('statue', (-6.4, 5.2, .9), 2.0, rz=PI/2)
    for sg in (-1, 1):
        for y in np.arange(-5, 14, .55):
            if (sg < 0 and 3.4 < y < 7) or (sg > 0 and 8.2 < y < 11.8): continue
            G.cross(['c_iris', 'c_lav', 'c_iris', 'c_rose'][r.integers(4)], (sg*(1.5+r.uniform(-.08, .08)), y, 0), .55, .62)
    lamp(G, (-1.4, 7.3, 0), 2.6); lamp(G, (1.4, 2.6, 0), 2.6); bench(G, (6.9, 9.9, 0), -PI/2); tholos(G, (-7, 48, 0), 5, 3, 8.5)
    for x, y in ((-13, 28), (12, 30), (18, 22), (-20, 20)): G.tree('bark', 'c_leaf', (x, y, 0), 7, 4.5, 150, 2.6)
    for x in (-5, -8, 5, 8): G.cypress((x, 24, 0), 8, 1.1)
    G.done(); daysky(44); sun((-.52, -.34, -.62), 6.5, 'fff0da'); fog((0, 20, 8), (60, 60, 20), .006); light('AREA', (0, -5, 5), 160, 'f0ece4', 4, to=(0, 6, 1))
    camera((1.0, -2.6, 1.68), (-1.0, 9, 2.0), 21); render('10_hedge_maze', .6)

# ================================================================= 0b. BIGGER ISLAND: original map code, unchanged core, plus additions
EXTRA = '''
    M.pbr('hedge', tex_plain('2c5424', '4c7c38', base=24, seed=130), 3, 1.); M.pbr('track', tex_plain('a8583c', 'c47c54', base=48, seed=141), 6, .95); M.flat('line', 'ece4d4', .8); M.flat('screen', '2c4874', .5)
    def way(*p):
        for a, b in zip(p, p[1:]): road(a, b, 4.4); G.lathe('path', (*b, .13), [(2.2, 0), (0, 0)], 12)
    way((-73, 0), (-104, 0)); way((-16, 47), (-44, 66), (-78, 64)); way((16, 47), (40, 66), (58, 66)); way((70, 0), (88, 0), (104, 0)); way((88, 0), (92, -13))
    # pool
    c = Vector((-128, 0, 0)); G.box('path', c, (46, 58, .5)); G.box('trim', c+Vector((0, 0, .5)), (21, 38, .5)); G.box('pool', c+Vector((0, 0, .55)), (18, 35, .5))
    for i in range(9):
        for s_ in (-1, 1): G.column('trim', c+Vector((s_*16, -26+i*6.5, .5)), .95, 11)
    for i in range(1, 5): [G.column('trim', c+Vector((-16+i*6.4, s_*26, .5)), .95, 11) for s_ in (-1, 1)]
    for s_ in (-1, 1): G.box('trim', c+Vector((s_*16, 0, 11.5)), (3, 55, 1.6)); G.box('trim', c+Vector((0, s_*26, 11.5)), (35, 3, 1.6)); G.poly('roof', [c+Vector(p) for p in ((s_*14.5, -27.5, 13.2), (s_*14.5, 27.5, 13.2), (s_*23, 27.5, 16), (s_*23, -27.5, 16))]); G.box('stone', c+Vector((s_*22.4, 0, 0)), (1, 55, 16))
    # theatre
    c = Vector((-88, 84, 0)); temple(G, c, 30, 34, 15, 6)
    # hedge maze
    c = Vector((80, 82, 0)); 
    for a, b in (((-17, -13), (-3, -13)), ((3, -13), (17, -13)), ((-17, 13), (17, 13)), ((-17, -13), (-17, 13)), ((17, -13), (17, 13)), ((-12, -8), (8, -8)), ((-12, -8), (-12, 4)), ((-12, 8), (12, 8)), ((12, -13), (12, 3)), ((-7, -3), (-7, 8)), ((-2, -3), (7, -3)), ((7, -3), (7, 3)), ((-2, -3), (-2, 3))): p, q = Vector((*a, 0)), Vector((*b, 0)); G.box('hedge', c+(p+q)/2, ((q-p).length+1.8, 1.8, 4.4), math.atan2((q-p).y, (q-p).x))
    G.statue('statue', c+Vector((2, 2, 0)), 6)
    # park
    c = Vector((130, -4, 0)); n = 56; P2 = lambda t, k, z: c+Vector((math.cos(2*PI*t/n)*(20+k)*(1+.05*math.sin(6*PI*t/n)), math.sin(2*PI*t/n)*(28+k)*(1+.05*math.sin(6*PI*t/n)), z))
    for t in range(n):
        G.poly('track', [P2(t, -2.6, .2), P2(t+1, -2.6, .2), P2(t+1, 2.6, .2), P2(t, 2.6, .2)])
        for k in (-2.6, 0, 2.6): G.poly('line', [P2(t, k-.18, .26), P2(t+1, k-.18, .26), P2(t+1, k+.18, .26), P2(t, k+.18, .26)])
    G.poly('pool', [c+Vector((math.cos(i*PI/12)*8, 2+math.sin(i*PI/12)*11, .2)) for i in range(24)]); G.box('trim', c+Vector((0, 2, .2)), (20, 3.4, 1.6))
    for x, y in ((-10, -16), (9, -17), (-9, 19), (10, 18), (0, -20)): G.tree('bark', 'c_leaf', c+Vector((x, y, 0)), 6, 4, 60, 3.4)
    # garden shack + extra beds
    c = Vector((93, -20, 0)); G.box('wood', c, (10, 9, 6)); [G.poly('roof', [c+Vector(p) for p in ((s_*6, -5.6, 5.6), (s_*6, 5.6, 5.6), (0, 5.6, 10), (0, -5.6, 10))]) for s_ in (-1, 1)]; G.poly('wood', [c+Vector(p) for p in ((-5, -4.5, 6), (5, -4.5, 6), (0, -4.5, 9.7))]); G.pane('g_iw', F(c+Vector((0, -4.5, 0)), (1, 0, 0), (0, 1, 0)), 2, 2.4, 1.6, 3.2, 1.2, -.1, frame='trim', mull=0, r=.12); G.box('dark', c+Vector((-2, -4.55, 0)), (2.2, .2, 4.2))
    for x in (84, 102): G.box('lavbed', (x, -20, 0), (3, 18, 1.5)); [G.cross('c_lav', (x+r.uniform(-1.4, 1.4), -20+r.uniform(-9, 9), 0), 2.6, 2.9) for _ in range(26)]
    # woods on the new land
    keep = [(-128, 0, 34, 38), (-88, 84, 24, 26), (80, 82, 24, 20), (130, -4, 30, 38), (93, -18, 16, 15)]
    for k in range(420):
        a = r.uniform(0, 2*PI); q = math.sqrt(r.uniform(.2, .84)); R_ = RIM(a); x, y = math.cos(a)*R_[0]*q, math.sin(a)*R_[1]*q
        if (x/97)**2+(y/74)**2 < 1 or any(abs(x-u) < w and abs(y-v) < h_ for u, v, w, h_ in keep) or (abs(y) < 5) or (abs(x) < 28 and y < 0): continue
        if min(abs((y-47)-(x_-16)*.68) if 16 < (x_ := abs(x)) < 46 else 99, 99) < 5 or (40 < abs(x) < 80 and 60 < y < 70): continue
        G.tree('bark', 'c_blos' if r.random() < .14 else 'c_leaf', (x, y, 0), 7, 4.4, 40, 4) if k % 3 else G.cypress((x, y, 0), 12, 1.8)
    G.done(); cam ='''
def RIM(a):
    bay = 1-.36*math.exp(-(((a+PI/2+PI) % (2*PI)-PI)/.36)**2); return 172*bay, (122 if math.sin(a) > 0 else 108)*bay
def map_big():
    src = inspect.getsource(S.map_view)
    def R(a, b): nonlocal src; assert a in src, a; src = src.replace(a, b)
    R("def map_view():", "def _m():"); R("math.cos(i*2*PI/N)*92*k*rim[i % N], math.sin(i*2*PI/N)*70*k*rim[i % N]", "math.cos(i*2*PI/N)*RIM(i*2*PI/N)[0]*k*rim[i % N], math.sin(i*2*PI/N)*RIM(i*2*PI/N)[1]*k*rim[i % N]")
    R("    G.done(); cam =", EXTRA.lstrip('\n')); R("camera((60, -165, 172), (0, -6, 6), 50)", "camera((60, -165, 172), (2, 5, 4), 50)"); R("ortho_scale = 244", "ortho_scale = 396"); R("(u.x-.5)*244, (u.y-.5)*244", "(u.x-.5)*396, (u.y-.5)*396")
    R("c.size = 6.2", "c.size = 8.6"); R("+5; me", "+6.5; me"); R("4.2, -.5", "5.8, -.5"); R("('PIER', (17, -88, 7))", "('PIER', (20, -92, 7)), ('POOL', (-128, 0, 32)), ('THEATRE', (-88, 84, 44)), ('HEDGE MAZE', (80, 82, 20)), ('PARK + TRACK', (130, -4, 24)), ('GARDEN SHACK', (100, -40, 4))"); R("'0_map_layout'", "'0_map_layout_bigger'")
    ns = dict(globals()); exec(src, ns); ns['_m']()
SC2 = dict(shack=shack, pool=pool, park=park, theatre=theatre, maze=maze, mapbig=map_big)
if __name__ == '__main__': main(SC2)
