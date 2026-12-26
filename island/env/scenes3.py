"""Walk-around parts: walls and doors behind the approved cameras, plus kitchen, cellar and tunnels, which had no picture.
Sizes follow game/map.js. Imported by bake.py; changes nothing in the locked files."""
import math
from mathutils import Vector
import hd as H
K, S, S2, T = H.K, H.scenes, H.scenes2, H.T; PI = math.pi; F, Geo = K.F, K.Geo
def door(G, f, w, h, mat='dark', d=-.04, back=None):
    """double door with rails and gold handles, on wall frame f, foot at (0, 0)"""
    yaw = math.atan2(f.u.y, f.u.x); G.box(mat, f(0, 0, d+.02), (w, .08, h), yaw); tr = 'trim' if 'trim' in G.M.m else mat
    for a in (-w/2-.07, w/2+.07): G.box(tr, f(a, 0, d), (.14, .16, h+.14), yaw)
    G.box(tr, f(0, h, d), (w+.28, .16, .16), yaw); n = 2 if w > 1.5 else 1
    for i in range(n):
        c = (i-(n-1)/2)*w/n
        for z0, z1 in ((.18, h*.46), (h*.54, h-.18)): G.box(mat, f(c, z0, d-.045), (w/n*.68, .05, z1-z0), yaw, .97)
        G.lathe('gold', f(c+(w/n*.40)*(1 if n == 1 or i == 0 else -1), h*.47, d-.09), [(0, -.045), (.04, -.02), (.045, .02), (0, .045)], 10)
    if back: G.poly('dark', [f(-back[0]/2, 0, d+.08), f(back[0]/2, 0, d+.08), f(back[0]/2, back[1], d+.08), f(-back[0]/2, back[1], d+.08)])
def endwall(G, mat, x0, x1, y, h, th=.4, top=None, rise=0):
    """wall across the room at y, facing +y; top = arch rise"""
    G.box(mat, ((x0+x1)/2, y-th/2, 0), (x1-x0, th, h))
    if top:
        A = K.arch(x1-x0, top, 14)
        for (a, b), (c, d) in zip(A, A[1:]): G.poly(mat, [((x0+x1)/2+a, y, h), ((x0+x1)/2+c, y, h), ((x0+x1)/2+c, y, h+d), ((x0+x1)/2+a, y, h+b)])
def banner(G, f, a, z, w=1.2, L=5.4, m='fabric'):
    G.poly(m, [f(a-w/2, z, -.1), f(a+w/2, z, -.1), f(a+w/2, z-L, -.1), f(a, z-L-.8, -.1), f(a-w/2, z-L, -.1)]); G.box('gold', f(a, z, -.1), (w+.25, .08, .08), math.atan2(f.u.y, f.u.x))
back = lambda y: F((0, y, 0), (1, 0, 0), (0, -1, 0))

def x_shack(G):
    f = back(-3); G.box('plank', (0, -3.05, 0), (5.8, .1, 2.5)); G.poly('plank', [(-2.9, -3, 2.5), (2.9, -3, 2.5), (0, -3, 4.0)]); G.box('plank', (2.98, 1.35, 0), (.05, 1.2, 2.12)); G.box('floorw', (2.93, 1.35, .3), (.06, 1.1, .12)); G.box('floorw', (2.93, 1.35, 1.7), (.06, 1.1, .12)); G.lathe('rust', (2.88, .9, 1.05), [(0, -.04), (.035, 0), (0, .04)], 8)
def x_hall(G):
    Ra = 20.
    for i in (0, 2, 4, 6):
        a = PI/2+i*PI/4; n = Vector((math.cos(a), math.sin(a), 0)); f = F(n*Ra, (-n.y, n.x, 0), n)
        if i == 4: G.poly('g_w1', [f(-1.7, 0, 1.5), f(1.7, 0, 1.5), f(1.7, 5.2, 1.5), f(-1.7, 5.2, 1.5)], [(0, 0), (1, 0), (1, .8), (0, .8)])
        door(G, f, 3.1, 3.3, d=.8)
def x_dorm(G):
    f = back(-4.1); endwall(G, 'stone', -8, 8, -4.1, 10.9, .5, 5.6); G.box('trim', (0, -4.05, 5.05), (14.8, .3, .5)); G.box('trim', (0, -4.05, 0), (14.8, .2, .34))
    for x, m in ((-4.6, 'fabric2'), (0, 'fabric'), (4.6, 'fabric2')): banner(G, f, x, 10.2, 1.7, 3.6, m)
    for sg in (-1, 1): door(G, F((sg*7.4, -1.2, 0), (0, 1, 0), (sg, 0, 0)), 1.75, 2.9, d=.16, back=(1.95, 4.2)); S.pot(G, (sg*5.6, -3.3, 0), 'c_leaf', 1.5); S.armchair(G, (sg*2.6, -3.2, 0), PI, 'fabric' if sg > 0 else 'fabric2')
def x_bed(G):
    f = back(-5); endwall(G, 'wallp', -5, 5, -5, 10.6); door(G, F((-1.6, -5, 0), (1, 0, 0), (0, -1, 0)), 1.3, 2.3); G.box('trim', (0, -4.97, 0), (10, .06, .2)); G.sweep('wood', [(-5, -4.93, 7.58), (0, -4.93, 10.55), (5, -4.93, 7.58)], .14, 6)
    for sg in (-1, 1): G.poly('dark', [(sg*5.1, -5.45, 7.84), (sg*5.1, 5.35, 7.84), (0, 5.35, 10.9), (0, -5.45, 10.9)])      # outer roof: keeps sunlight off the seams
    G.box('gold', (2.0, -4.97, 1.5), (1.5, .06, 1.9)); G.box('fabric2', (2.0, -4.94, 1.6), (1.3, .05, 1.7)); G.box('dark', (2.0, -4.75, 0), (1.9, .5, .85)); G.lathe('trim', (2.5, -4.75, .85), [(.09, 0), (.14, .15), (.06, .3), (.1, .36)], 12)
def x_row(G):
    f = back(-4); endwall(G, 'front', -7.4, 7.4, -4, 6.6, .5, 5.4); door(G, f, 2.6, 3.0); G.box('trim', (0, -3.95, 6.3), (14, .3, .5)); G.box('trim', (0, -3.95, 0), (14, .2, .34))
    for sg in (-1, 1): banner(G, f, sg*3.6, 5.8, 1.5, 3.2, 'fabric' if sg > 0 else 'fabric2'); S.pot(G, (sg*2.3, -3.4, 0), 'c_leaf', 1.4)
    # the pier end: a front wall with the same door and windows you see from outside, and glass in the last side bays
    f = F((0, 46, 0), (1, 0, 0), (0, 1, 0)); G.bay('front', f, -2.4, 2.4, 0, 6.6, 0, 3.0, 0, 3.4, 1.4, .5, True); door(G, f, 2.9, 3.3, d=.3); G.pane('g_s0', f, 0, 3.0, 3.42, 3.44, 1.36, .25, True, 'gold', 2, .045)
    for sg in (-1, 1):
        G.bay('front', f, min(sg*2.4, sg*7), max(sg*2.4, sg*7), 0, 6.6, sg*4.6, 3.4, .9, 3.4, 1.6, .5, True); G.pane('g_s%d' % (1 if sg > 0 else 2), f, sg*4.6, 3.4, .9, 3.4, 1.6, .25, True, 'gold', 2, .05, 1); S.pot(G, (sg*2.5, 45.4, 0), 'c_leaf', 1.4)
        G.pane('g_s%d' % ((4+(2 if sg > 0 else 0)) % 4), F((sg*7, 41.4, 0), (0, 1, 0), (sg, 0, 0)), 0, 6.6, 0, 3.4, 2.4, .25, True, 'gold', 4, .06, 2)
    import hd_fix; G.M.glass('g_fan', hd_fix.g_ceiling('fan', 1024, 512, 94), 1.0)      # its own sheet: roof glass is re-mapped by distance along the hall
    A = K.arch(14, 5.4, 8, True)
    for (a, b), (c, d) in zip(A, A[1:]): G.poly('g_fan', [(a, 46.05, 6.6), (c, 46.05, 6.6), (c, 46.05, 6.6+d), (a, 46.05, 6.6+b)], [(.5+a/14, .5), (.5+c/14, .5), (.5+c/14, .5+d/11), (.5+a/14, .5+b/11)])
    for q in range(1, 8): t = q*PI/8; G.sweep('iron', [(0, 46, 6.6), (6.9*math.cos(t), 46, 6.6+5.3*math.sin(t))], .06, 5)
    G.sweep('iron', [(2.6*math.cos(q*PI/12), 46, 6.6+2.1*math.sin(q*PI/12)) for q in range(13)], .06, 5); G.sweep('trim', [(a, 46, 6.6+b) for a, b in A], .2, 6); G.box('trim', (0, 45.95, 6.3), (14, .35, .5)); G.box('trim', (-4.4, 45.95, 0), (5.2, .15, .34)); G.box('trim', (4.4, 45.95, 0), (5.2, .15, .34))
def x_inside(G):
    f = back(-5); endwall(G, 'stone', -8.9, 8.9, -5, 7.2, .5, 4.6); G.box('trim', (0, -4.95, 7.0), (17, .3, .45)); G.box('trim', (0, -4.95, 0), (17, .2, .34))
    for x, w in ((-4, 1.5), (5.6, 1.3)): door(G, F((x, -5, 0), (1, 0, 0), (0, -1, 0)), w, 2.4)
    for x, m in ((-6.6, 'fabric2'), (.8, 'fabric'), (7.4, 'fabric2')): banner(G, f, x, 6.4, 1.3, 3.0, m)
    G.box('dark', (.8, -4.7, 0), (2.6, .55, .95)); G.lathe('trim', (.8, -4.7, .95), [(.12, 0), (.2, .2), (.08, .42), (.14, .5)], 14); [G.quad('c_iris', (.8, -4.7, 1.35), .7, .75, a) for a in (0, 1.5)]; [G.lathe('linen', (.8+q, -4.7, .95), [(.09, 0), (.1, .02), (0, .03)], 10) for q in (-.9, -.6, .6, .9)]
def x_theatre(G):
    G.box('dark', (0, -.79, 0), (21, 4.42, 2.74)); f = back(-3); endwall(G, 'stone', -10.5, 10.5, -3, 11.4, .4, 5.2); door(G, F((0, -3, 2.74), (1, 0, 0), (0, -1, 0)), 2.3, 2.7)
    G.box('trim', (0, -2.95, 6.6), (21, .3, .4)); G.box('trim', (0, -2.9, 8.9), (1.8, .4, .2)); G.box('black', (0, -2.95, 9.1), (1.2, .2, .9)); G.box('trim', (0, -2.9, 10.0), (1.8, .4, .2)); G.lathe('gold', (0, -2.7, 9.45), [(.18, 0), (.2, .25), (.12, .3)], 12)
    for x, m in ((-6.6, 'velvet'), (-3.4, 'fabric2'), (3.4, 'fabric2'), (6.6, 'velvet')): banner(G, f, x, 8.6, 1.4, 3.4, m)
    for s in (-1, 1):
        for q in range(2): G.box('wood', (s*9, 23.6, 0), (.9-q*.45, 1.4, .37*(q+1))); G.box('wood', (s*5, 19.6+q*.3, 0), (1.6, .9-q*.45, .37*(q+1)))
    door(G, F((10.5, 24.3, 0), (0, 1, 0), (1, 0, 0)), 1.1, 2.2)

# ------------------------------------------------------------------ rooms without an approved picture
def mats():
    M = K.base_mats(); K.leaf_mats(M); M.pbr('copper', K.tex_plain('9c5430', 'd88a54', base=16, seed=201), .6, .3, .1, .8); M.pbr('plank', K.tex_wood('5a4430', '94744e', 5, seed=120), 1.3, .85, .5); M.pbr('clay', K.tex_plain('a05c3c', 'cc8a60', seed=126), .8, .85); M.flat('steel', 'b4b8bc', .3, .9); M.flat('wine', '3c1428', .15); M.flat('greenglass', '2c5a40', .12); return M
def shellroom(G, X, y0, y1, h, wall, floor, ceil, holes=()):
    G.poly(floor, [(-X, y0, 0), (X, y0, 0), (X, y1, 0), (-X, y1, 0)]); G.poly(ceil, [(-X, y0, h), (X, y0, h), (X, y1, h), (-X, y1, h)][::-1])
    for a, b in (((-X, y0), (X, y0)), ((X, y0), (X, y1)), ((X, y1), (-X, y1)), ((-X, y1), (-X, y0))):
        if ('W' in holes) and a[0] == b[0] == -X: continue
        G.poly(wall, [(*a, 0), (*b, 0), (*b, h), (*a, h)]); c = ((a[0]+b[0])/2, (a[1]+b[1])/2, 0); L = math.dist(a, b); G.box('trim', c, (L, .12, .2), math.atan2(b[1]-a[1], b[0]-a[0]))
def beams(G, X, ys, h, m='dark'): [G.box(m, (0, y, h-.22), (2*X, .2, .22)) for y in ys]
def kitchen():
    M = mats(); G = Geo(M); r = G.rng; M.glass('g_k', K.g_sun('kit', 210), 1.4); shellroom(G, 4.5, -3.5, 3.5, 3.2, 'vault', 'marble', 'plank', 'W'); beams(G, 4.5, (-2.4, -.8, .8, 2.4), 3.2)
    f = F((-4.5, 0, 0), (0, 1, 0), (-1, 0, 0)); G.bay('wallp' if 'wallp' in M.m else 'vault', f, -3.5, 3.5, 0, 3.2, 0, 2.4, 1.25, 1.7, 1.1, .5); G.pane('g_k', f, 0, 2.4, 1.25, 1.7, 1.1, .25, mull=2, r=.035, bars=1)
    G.box('wood', (0, -.2, 0), (3.5, 1.0, .86)); G.box('trim', (0, -.2, .86), (3.6, 1.1, .06)); G.box('dark', (-4.1, 0, 0), (.76, 5, .86)); G.box('trim', (-4.1, 0, .86), (.8, 5, .06))
    G.box('dark', (4, 1, 0), (1, 3, 2.2)); [G.box('wood', (3.48, 1+q*.74, .12), (.05, .68, 1.95)) for q in (-1.4, -.45, .45, 1.4) if abs(q) > 1]; [[G.box('wood', (3.48, 1+q*.7, .15+k*.16), (.05, .62, .09)) for k in range(12)] for q in (-.5, .5)]
    door(G, F((0, 3.5, 0), (1, 0, 0), (0, 1, 0)), 1.4, 2.3); door(G, F((-2.4, -3.5, 0), (1, 0, 0), (0, -1, 0)), 1.2, 2.2, 'plank')
    G.box('iron', (2.6, -3.1, 0), (1.7, .75, .92)); G.box('iron', (2.6, -3.2, 2.0), (1.9, .55, 1.2), 0, .6); [G.lathe('iron', (2.6+q, -3.1, .92), [(.17, 0), (.17, .03), (0, .03)], 12) for q in (-.42, .42)]; G.lathe('copper', (2.18, -3.1, .95), [(.19, 0), (.2, .24), (.22, .26), (.19, .25), (.18, .03), (0, .03)], 18)
    for a, b, y in ((-4.5, -3.1, -3.46), (-1.7, 4.5, -3.46), (-4.5, -.8, 3.46), (.8, 4.5, 3.46)): G.box('dark', ((a+b)/2, y, 0), (b-a, .1, .3))
    for x in (-1.2, -.4, .4, 1.2):      # stools at the island
        G.lathe('wood', (x, .72, .57), [(.13, 0), (.185, .015), (.19, .05), (.17, .07), (0, .06)], 18); G.lathe('iron', (x, .72, .27), [(.150, 0), (.165, .012), (.150, .024)], 14)
        for a in range(4): t = PI/4+a*PI/2; G.sweep('wood', [(x+math.cos(t)*.10, .72+math.sin(t)*.10, .58), (x+math.cos(t)*.18, .72+math.sin(t)*.18, 0)], .02, 6)
    G.sweep('iron', [(-1.6, -.2, 2.35), (1.6, -.2, 2.35)], .025, 6); [G.sweep('iron', [(x, -.2, 2.35), (x, -.2, 3.2)], .012, 5) for x in (-1.4, 1.4)]
    for i in range(7): x = -1.35+i*.45; q = .11+.03*(i % 3); G.sweep('steel', [(x, -.2, 2.33), (x, -.2, 2.0)], .012, 5); G.lathe('copper', (x, -.2, 1.98-q*1.2), [(0, 0), (q*.7, .02), (q, q*.7), (q*1.05, q*.72), (q*.9, q*.6), (0, .04)], 16)
    G.poly('steel', [(.02, -.24, .935), (.36, -.24, .935), (.44, -.2, .935), (.02, -.16, .935)]); G.sweep('dark', [(-.16, -.2, .945), (.03, -.2, .945)], .018, 6); G.box('plank', (.15, -.2, .92), (.9, .5, .012))
    for i in range(3): G.lathe('clay', (-1.2+i*.32, -.35, .92), [(.09, 0), (.13, .12), (.07, .26), (.09, .3)], 12)
    for z in (1.55, 2.05):
        G.box('wood', (.2, 3.36, z), (.02, .02, .02)); G.box('wood', (-2.6, 3.32, z), (2.4, .32, .04)); G.box('wood', (2.4, 3.32, z), (1.9, .32, .04))
        for i in range(8): G.lathe(['clay', 'greenglass', 'linen', 'copper'][r.integers(4)], (-3.6+i*.29, 3.32, z+.04), [(.07, 0), (.09, .12), (.05, .2), (.06, .24), (0, .25)], 10)
        for i in range(6): G.lathe(['linen', 'clay', 'greenglass'][r.integers(3)], (1.65+i*.3, 3.32, z+.04), [(.08, 0), (.1, .14), (.04, .22), (0, .23)], 10)
    for y in (-1.9, -1.3, 1.5, 2.1): K.Geo.lathe(G, 'clay', (-4.1, y, .92), [(.09, 0), (.14, .2), (.12, .22), (0, .2)], 12); G.quad('c_iris' if y > 0 else 'c_leaf', (-4.1, y, 1.1), .45, .5, r.uniform(0, 3))
    for i in range(6): G.quad('c_ivy', (-4.35, -2.2+i*.85, 2.35), .7, .8, PI/2)
    S.lantern(G, (0, 1.6, 3.2), .55, r=.15); H.K.light('POINT', (0, 1.6, 2.1), 60, 'ffc890', .12); G.done(); H.K.world('d4dce8', .8); S.sun((.78, .10, -.60), 16, 'fff0da'); H.K.light('AREA', (0, 0, 3.0), 60, 'f0ece4', 3, to=(0, 0, 0)); S.render('kitchen', 1.0)
def barrel(G, c, r=.45, h=1.1):
    G.lathe('plank', c, [(r*.82, 0), (r, h*.35), (r, h*.65), (r*.82, h), (r*.76, h-.03), (0, h-.03)], 18); [G.lathe('iron', Vector(c)+Vector((0, 0, z*h)), [(q*r, 0), (q*r, .05)], 18) for z, q in ((.10, .90), (.32, 1.0), (.62, 1.01), (.85, .92))]
def cellar():
    M = mats(); G = Geo(M); r = G.rng; shellroom(G, 3.5, -3, 3, 2.6, 'stone', 'path', 'vault'); [G.sweep('trim', [(x, y, 2.6-.5*(abs(x)/3.5)**4) for x in [q*3.5/6 for q in range(-6, 7)]], .13, 6) for y in (-2.9, -.95, .95, 2.9)]
    for y in (-1.8, 0, 1.8): barrel(G, (-2.9, y, 0), .5)
    G.box('dark', (3.25, 0, 0), (.08, 3, 1.8)); [G.box('wood', (2.9, y, 0), (.8, .05, 1.8)) for y in (-1.5, -.75, 0, .75, 1.5)]; [G.box('wood', (2.9, 0, z), (.8, 3, .04)) for z in (.02, .38, .74, 1.1, 1.46, 1.8)]
    for q in range(5):
        for i in range(14):
            if r.random() < .8: y = -1.38+i*.2125; G.sweep('greenglass' if r.random() < .6 else 'wine', [(3.2, y, .10+q*.36), (2.72, y, .10+q*.36)], .045, 8); G.sweep('greenglass', [(2.72, y, .10+q*.36), (2.55, y, .10+q*.36)], .016, 6)
    door(G, F((0, 3, 0), (1, 0, 0), (0, 1, 0)), 1.2, 2.1, 'plank'); door(G, F((0, -3, 0), (1, 0, 0), (0, -1, 0)), 1.1, 1.9, 'plank'); G.box('iron', (0, -2.9, .5), (1.05, .03, .08)); G.box('iron', (0, -2.9, 1.4), (1.05, .03, .08))
    for i in range(14): G.quad('c_ivy', (r.uniform(-3.2, 3.2), -2.9, 1.2+r.uniform(0, .4)), .6, 1.2, 0)
    S.lantern(G, (0, .4, 2.6), .25, r=.14); H.K.light('POINT', (0, .4, 1.75), 90, 'ffc890', .1); G.done(); H.K.world('d4dce8', .03); S.sun((0, 0, -1), .001, 'fff0da'); S.render('cellar', 1.1)
def tunnel(pts, ends):
    def f():
        M = mats(); G = Geo(M); r = G.rng; on = []; h = 2.3; key = set()
        for (x, y), (u, v) in zip(pts, pts[1:]):
            dx, dy = ((u > x)-(u < x))*2, ((v > y)-(v < y))*2
            while True:
                if (x, y) not in key: key.add((x, y)); on.append((x, y))
                if (x, y) == (u, v): break
                x += dx; y += dy
        for i, (x, y) in enumerate(on):
            G.poly('path', [(x-1, y-1, 0), (x+1, y-1, 0), (x+1, y+1, 0), (x-1, y+1, 0)]); op = [(a, b) for a, b in ((1, 0), (0, 1), (-1, 0), (0, -1)) if (x+2*a, y+2*b) not in key]
            G.poly('vault', [(x-1, y+1, h), (x+1, y+1, h), (x+1, y-1, h), (x-1, y-1, h)])
            for a, b in op: G.poly('stone', [(x+a+b, y+b-a, 0), (x+a-b, y+b+a, 0), (x+a-b, y+b+a, h), (x+a+b, y+b-a, h)]); G.box('trim', (x+a*.96, y+b*.96, 0), (.1 if a else 2, 2 if a else .1, .14))
            straight = {(1, 0), (-1, 0)} <= set(op) or {(0, 1), (0, -1)} <= set(op); ns = (1, 0) in op and (-1, 0) in op
            if straight and i % 2 == 0: G.sweep('trim', [((x+q if ns else x), (y if ns else y+q), z) for q, z in [(-.95, 0), (-.95, 1.65)]+[(-.95*math.cos(k*PI/8), 1.65+.58*math.sin(k*PI/8)) for k in range(1, 8)]+[(.95, 1.65), (.95, 0)]], .09, 6)
            if i % 7 == 3: S.lantern(G, (x, y, h), .12, r=.12); H.K.light('POINT', (x, y, 1.62), 60, 'ffc890', .1)
            if r.random() < .5 and op: a, b = op[0]; G.quad('c_ivy', (x+a*.9, y+b*.9, h-1.3+r.uniform(0, .4)), .7, 1.2, PI/2 if a else 0)
            for _ in range(3): H.put('petal' if r.random() < .3 else 'moss', (x+r.uniform(-.9, .9), y+r.uniform(-.9, .9), .02), r.uniform(.3, .7))
        for x, y, u, n, w, t in ends: door(G, F((x, y, 0), u, n), w, t, 'plank')
        G.done(); H.K.world('d4dce8', .02); S.sun((0, 0, -1), .001, 'fff0da'); S.render('tunnel', .7)
    return f
def ladder(G):   # under the shack hatch, start of tunnel A
    for s in (-.28, .28): G.sweep('wood', [(.9, s, 0), (.82, s, 2.3)], .035, 6)
    for i in range(7): G.sweep('wood', [(.89-i*.011, -.28, .25+i*.31), (.89-i*.011, .28, .25+i*.31)], .025, 6)
SC3 = dict(kitchen=kitchen, cellar=cellar, tunnelA=tunnel([(0, 0), (-74, 0), (-74, -32)], [(-74, -33, (1, 0, 0), (0, -1, 0), 1, 1.95)]), tunnelB=tunnel([(0, 0), (0, -36), (-6, -36)], [(0, 1, (1, 0, 0), (0, 1, 0), 1, 1.95), (-7, -36, (0, 1, 0), (-1, 0, 0), 1, 1.95)]))
EXTRA = dict(shack=x_shack, hall=x_hall, dorm=x_dorm, bed=x_bed, row=x_row, inside=x_inside, theatre=x_theatre, tunnelA=ladder)
