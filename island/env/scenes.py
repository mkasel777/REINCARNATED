import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

def chair(G, c, rz, mat='dark', seat='fabric'):
    c = Vector(c); R = Matrix.Rotation(rz, 3, 'Z')
    for x in (-.2, .2):
        G.box(mat, c+R @ Vector((x, -.2, 0)), (.05, .05, .45), rz); G.box(mat, c+R @ Vector((x, .2, 0)), (.05, .05, 1.05), rz)
    G.box(seat, c+Vector((0, 0, .43)), (.48, .48, .08), rz); G.box(seat, c+R @ Vector((0, .2, .6)), (.38, .05, .42), rz)
def table(G, c, r=.55, cloth='linen', n=2, rot=0.):
    c = Vector(c); f = lambda a, z: .07*(1-z/.76)*math.cos(9*a)
    G.lathe(cloth, c, [(r*1.12, .28), (r*1.03, .72), (r, .76), (0, .76)], 27, fold=f)
    G.lathe('dark', c, [(.3, 0), (.06, .08), (.06, .7)], 8); G.lathe('linen', c+Vector((0, 0, .76)), [(.028, 0), (.028, .17)], 6); G.lathe('candle', c+Vector((0, 0, .94)), [(.012, 0), (.022, .025), (0, .08)], 6)
    for i in range(n):
        a = rot+i*2*PI/n; d = Vector((math.cos(a), math.sin(a), 0)); chair(G, c+d*(r+.38), a-PI/2)
        G.lathe('linen', c+d*r*.62+Vector((0, 0, .765)), [(.13, .012), (0, .012)], 10)
def armchair(G, c, rz, m='fabric2'):
    c = Vector(c); R = Matrix.Rotation(rz, 3, 'Z')
    G.box(m, c+Vector((0, 0, .12)), (.9, .85, .33), rz); G.box(m, c+R @ Vector((0, .38, .12)), (.95, .2, 1.0), rz, .92)
    for x in (-.45, .45): G.box(m, c+R @ Vector((x, -.02, .12)), (.18, .85, .55), rz)
def lantern(G, p, L=1.2, mat='lamp', r=.16):
    p = Vector(p); G.sweep('gold', [p, p-Vector((0, 0, L))], .015, 4); q = p-Vector((0, 0, L+.5))
    G.lathe('gold', q, [(r*.4, -.06), (r*1.15, 0), (r*1.0, .03)], 6); G.lathe(mat, q, [(r*.85, .03), (r, .36)], 6); G.lathe('gold', q, [(r*1.15, .36), (r*.3, .55), (0, .6)], 6)
def pot(G, c, leaf='c_leaf', k=1.):
    c = Vector(c); G.lathe('trim', c, [(.22*k, 0), (.36*k, .45*k), (.32*k, .5*k), (0, .46*k)], 8); G.clump(leaf, c+Vector((0, 0, 1.05*k)), .5*k, 16, .75*k, 1.2)

# ================================================================= 1. TOWN HALL
def hall_geo():
    M = base_mats(); leaf_mats(M); G = Geo(M); Ra = 20.; side = 2*Ra*math.tan(PI/8); Rc = Ra/math.cos(PI/8); H = 21.
    for i in range(3): M.glass('g_w%d' % i, g_iris_window('w%d' % i, 640, 1024, seed=i+1, n=7 if i else 5, sky=[('24408c', '3f6cc4', '7fa8e0', 'f0b48c', 'f4a04c'), ('2c5098', '5488d0', 'a0c4e8', 'f4c890', 'f0a058'), ('34488c', '6c84c8', 'e0a888', 'f0a050', 'f8cc78')][i]), 1.5)
    M.glass('g_dome', g_dome('dome'), 1.15, 1.3); M.glass('g_rose', g_rose('rose', seed=3), 1.9)
    r = g_rose('inlay', 768, seed=9, cols=['ece0c8', 'c8a070', '8c94a0', '5c6470'], lead=2); M.pbr('inlay', r, 1, .14, 0.)
    for i in range(8):
        a = PI/2+i*PI/4; n = Vector((math.cos(a), math.sin(a), 0)); u = Vector((-n.y, n.x, 0)); f = F(n*Ra, u, n); hs = side/2
        G.bay('stone', f, -hs, hs, 0, 6.6, 0, 3.4, 0, 3, 2.2, 1.6); G.sweep('trim', [f(-1.7, 0, -.05)]+[f(x, 3.5+y, -.05) for x, y in arch(3.4, 1.7)]+[f(1.7, 0, -.05)], .22, 6)
        if i != 4: G.poly('g_w%d' % (i % 3), [f(-1.7, 0, 1.5), f(1.7, 0, 1.5), f(1.7, 5.2, 1.5), f(-1.7, 5.2, 1.5)], [(0, 0), (1, 0), (1, .8), (0, .8)]); G.box('dark', f(0, 0, 1.4), (.12, .12, 5.2))
        G.bay('stone', f, -hs, hs, 6.6, H+1, 0, 9.4, 8, 13.4, 6.4, 1.4); G.pane('g_w%d' % (i % 3), f, 0, 9.4, 8, 13.4, 6.4, .8, mull=3, r=.13, bars=2)
        # rose set in each arch head
        c = f(0, 15.9, .74); N = 20; ring = [c+u*math.cos(t*2*PI/N)*2.0+Vector((0, 0, math.sin(t*2*PI/N)*2.0)) for t in range(N)]; G.poly('g_rose', ring, [(.5+.5*math.cos(t*2*PI/N), .5+.5*math.sin(t*2*PI/N)) for t in range(N)]); G.sweep('trim', ring, .2, 6, closed=True)
        # gallery ledge + balustrade
        for z, d, h in ((6.3, 1.5, .4), (7.35, .28, .14)):
            p = f(0, z, -d/2 if z < 7 else -1.3); G.box('trim', p, (side-(1.2 if z < 7 else 1.6), d, h), math.atan2(u.y, u.x))
        for k in range(23): G.lathe('trim', f(-hs+1+k*(side-2)/22, 6.7, -1.3), [(.09, 0), (.05, .15), (.11, .35), (.05, .6), (.09, .66)], 6)
        v = Vector((math.cos(a+PI/8), math.sin(a+PI/8), 0)); G.cluster('trim', v*(Rc-.7), .75, H+.6)
        G.ivy(f, -hs+1, hs-1, 6.5, 22, -1.6, 2.0); G.ivy(f, -hs+1.6, hs-1.6, 21, 9, -.1, 2.6)
        for sg in (-1, 1): pot(G, f(sg*3.2, 0, -1.1), 'c_leaf', 1.7); G.cypress(f(sg*5.6, 0, -1.4), 5.2, .75)
        # banner
        for sg in (-1, 1):
            p = f(sg*(hs-1.75), 13.5, -.25); q = [p-u*.6, p+u*.6]; G.poly('fabric2' if i % 2 else 'fabric', [q[0], q[1], q[1]-Vector((0, 0, 5.4)), p-Vector((0, 0, 6.3)), q[0]-Vector((0, 0, 5.4))]); G.box('gold', p, (1.4, .08, .08), math.atan2(u.y, u.x))
    # dome
    prof = [(1, 0), (.93, 3.2), (.80, 6.2), (.62, 8.8), (.41, 10.7), (.19, 11.7)]; z0 = H+.8; V = lambda i, k: Vector((math.cos(PI/8+i*PI/4)*Rc*prof[k][0], math.sin(PI/8+i*PI/4)*Rc*prof[k][0], z0+prof[k][1]))
    UV = lambda p: (.5+p.x/Rc/2, .5+p.y/Rc/2)
    for i in range(8):
        for k in range(5): q = [V(i, k), V(i+1, k), V(i+1, k+1), V(i, k+1)]; G.poly('g_dome', q, [UV(p) for p in q])
        G.sweep('trim', [V(i, k)-Vector((0, 0, .1)) for k in range(6)], .34, 6, .2)
        G.sweep('lead', [(V(i, k)+V(i+1, k))/2-Vector((0, 0, .05)) for k in range(6)], .08, 4)
        for k in range(6): G.sweep('trim' if k in (0, 5) else 'lead', [V(i, k), V(i+1, k)], .34 if k in (0, 5) else .09, 6)
    top = [V(i, 5) for i in range(8)]; G.poly('g_dome', top, [UV(p) for p in top])
    # floor, inlay, dais, ten stands, god
    G.poly('marble', [(math.cos(PI/8+i*PI/4)*(Rc+3), math.sin(PI/8+i*PI/4)*(Rc+3), 0) for i in range(8)])
    G.poly('inlay', [(math.cos(i*PI/24)*8.6, math.sin(i*PI/24)*8.6, .012) for i in range(48)], [(.5+.5*math.cos(i*PI/24), .5+.5*math.sin(i*PI/24)) for i in range(48)])
    G.sweep('gold', [(math.cos(i*PI/24)*8.7, math.sin(i*PI/24)*8.7, .02) for i in range(48)], .07, 4, closed=True)
    for k in range(3): G.lathe('trim', (0, 14.6, k*.28), [(4.4-k*.6, 0), (4.4-k*.6, .28), (0, .28)], 24)
    G.box('trim', (0, 14.8, .84), (2.8, 2.4, 1.1), 0, .92); G.statue('statue', (0, 14.8, 1.94), 8.2)
    for i in range(10):
        a = PI/2+(i+.5)*2*PI/10; c = Vector((math.cos(a)*6.6, math.sin(a)*6.6, 0)); G.box('dark', c, (.95, .55, .12), a+PI/2); G.box('dark', c+Vector((0, 0, .1)), (.62, .36, .95), a+PI/2, .9); G.box('gold', c+Vector((0, 0, 1.04)), (.86, .52, .07), a+PI/2)
    for i in range(8): a = i*PI/4+PI/8; p = Vector((math.cos(a)*14.5, math.sin(a)*14.5, 0)); G.lathe('gold', p, [(.35, 0), (.05, .15), (.05, 2.2), (.3, 2.3)], 8); G.lathe('candle', p+Vector((0, 0, 2.35)), [(.05, 0), (.07, .08), (0, .26)], 6)
    G.done(); return M
def town_hall():
    hall_geo(); world('88a8f0', .6); sun((.34, -.74, -.62), 24, 'ffc890'); fog((0, 0, 16), (44, 44, 36), .0055, 'e4e8f0', .15)
    light('AREA', (0, -14, 12), 1700, '88a4ec', 14, to=(0, 6, 2)); light('AREA', (-14, 4, 15), 1500, '8cacf4', 8, to=(6, 0, 6)); light('SPOT', (3, 2, 15), 5000, 'ffe0b0', .5, to=(0, 14.8, 6), spot=.75)
    for i in range(8): a = i*PI/4+PI/8; light('POINT', (math.cos(a)*14.3, math.sin(a)*14.3, 3.0), 170, 'ffb060', .2)
    c = camera((0, -18.6, 2.0), (0, 14, 9.6), 15); render('1_town_hall', .35, leak=[(.95, .95, .5, 'ff9a70', .10), (0, .2, .5, '6a4cff', .10)])
    bpy.data.objects.remove(c); camera((-4.5, -9, 1.7), (.6, 3.2, 26), 14); render('1_town_hall_ceiling', .3, leak=[(0, 0, .5, 'ffa060', .08)])

# ================================================================= 2. LAVENDER / IRIS GARDEN
def tholos(G, c, r, tiers, h, k=1., win='g_winlit', n=12):
    """round Greek tower: stacked colonnades, terracotta cap"""
    c = Vector(c); z = 0.; r0 = r
    G.lathe('trim', c, [(r*1.3, 0), (r*1.3, h*.05), (r*1.2, h*.05), (r*1.2, h*.1)], 20); z = h*.1
    for t in range(tiers):
        H = h*(1-.12*t); G.lathe('stone', c+Vector((0, 0, z)), [(r*.72, 0), (r*.72, H)], n)
        for i in range(n):
            a = i*2*PI/n; q = Vector((math.cos(a), math.sin(a), 0)); G.lathe('trim', c+q*r+Vector((0, 0, z)), [(r*.10, 0), (r*.075, H*.05), (r*.066, H*.9), (r*.11, H*.95), (r*.11, H)], 7)
            b = a+PI/n; q = Vector((math.cos(b), math.sin(b), 0)); G.pane(win, F(c+q*r*.72*math.cos(PI/n), (-q.y, q.x, 0), -q), 0, r*.24, z+H*.1, z+H*.6, r*.12, -.04*r, frame=None)
        z += H; G.lathe('trim', c+Vector((0, 0, z)), [(r*.8, 0), (r*1.12, 0), (r*1.12, H*.09), (r*1.2, H*.11), (r*1.2, H*.16), (r*.6, H*.16)], 20); z += H*.16; r *= .74
    r /= .74; G.lathe('roof', c+Vector((0, 0, z)), [(r*1.18, 0), (r*.9, r*.42), (r*.5, r*.72), (0, r*.9)], 20); G.lathe('gold', c+Vector((0, 0, z+r*.86)), [(r*.12, 0), (r*.05, r*.1), (r*.09, r*.2), (0, r*.5)], 8)
def temple(G, c, w, d, h, n=6, win='g_winlit', side=True):
    """pedimented temple, front toward -y; c = centre of floor"""
    c = Vector(c); st = h*.05
    for k in range(3): G.box('trim', c+Vector((0, 0, k*st)), (w+h*(.36-.12*k), d+h*(.36-.12*k), st))
    z = 3*st; G.box('stone', c+Vector((0, 0, z)), (w*.76, d-h*.5, h)); cr = h*.075; P = [(-w/2+w*i/(n-1), sy*d/2) for i in range(n) for sy in (-1, 1)]; m = max(3, int(d/(w/(n-1))))
    if side: P += [(sx*w/2, -d/2+d*i/m) for i in range(1, m) for sx in (-1, 1)]
    for x, y in P: G.lathe('trim', c+Vector((x, y, z)), [(cr*1.35, 0), (cr, h*.05), (cr*.85, h*.9), (cr*1.4, h*.95), (cr*1.4, h)], 9)
    f = F(c+Vector((0, -d/2+h*.25, 0)), (1, 0, 0), (0, 1, 0)); G.pane(win, f, 0, w*.2, z, z+h*.6, w*.1, -.05, frame=None); [G.pane(win, f, sg*w*.25, w*.12, z+h*.15, z+h*.6, w*.06, -.05, frame=None) for sg in (-1, 1)]
    z += h; e = cr*1.6; G.box('trim', c+Vector((0, 0, z)), (w+2*e, d+2*e, h*.16)); z += h*.16; W, D, T = w/2+e*1.4, d/2+e*1.3, w*.2; V = lambda x, y, q: c+Vector((x, y, z+q))
    for y in (-D+e*.5, D-e*.5): G.poly('trim', [V(-W, y, 0), V(W, y, 0), V(0, y, T)])
    for sg in (-1, 1): G.poly('roof', [V(sg*W, -D, 0), V(sg*W, D, 0), V(0, D, T+.02*h), V(0, -D, T+.02*h)])
    q = [V(math.cos(t*PI/8)*T*.3, -D+e*.42, T*.38+math.sin(t*PI/8)*T*.3) for t in range(16)]; G.poly('gold', q)
def palace(G, c, k=1., win='g_winlit', **_):
    c = Vector(c); G.box('stone', c+Vector((0, 10, 0))*k, (76*k, 40*k, 5*k)); G.box('stone', c+Vector((0, 14, 5))*k, (56*k, 32*k, 4*k))
    tholos(G, c+Vector((0, 16, 9))*k, 9.5*k, 3, 10*k, win=win, n=14); temple(G, c+Vector((0, -2, 5))*k, 20*k, 12*k, 8*k, 6, win)
    for sg in (-1, 1):
        tholos(G, c+Vector((sg*20, 12, 9))*k, 5*k, 3, 7.4*k, win=win, n=10); tholos(G, c+Vector((sg*32, 4, 5))*k, 4.4*k, 2, 7.4*k, win=win, n=10)
        for q in range(7): G.cypress(c+Vector((sg*(13+q*3.6), -9.5-(q % 2), 0))*k, (9-(q % 3))*k, 1.3*k)
def out_mats():
    M = base_mats(); leaf_mats(M); M.pbr('roof', tex_blocks('a05c40', 'cc8a60', '6c4438', 10, 8, seed=22), 3, .7); M.glowtex('g_winlit', g_vines('winlit', 256, 512, 5, ('ffb0e8', 'c98cff', '8fa8ff', 'ffd9a0')), 2.4); return M
def rotunda(G, c, R, h, n=8):
    c = Vector(c)
    for k in range(3): G.lathe('trim', c+Vector((0, 0, k*.18)), [(R+1.5-k*.4, 0), (R+1.5-k*.4, .18), (0, .18)], 24)
    for i in range(n): a = (i+.5)*2*PI/n; G.column('trim', c+Vector((math.cos(a)*R, math.sin(a)*R, .54)), .32, h)
    z = h+.54; G.lathe('trim', c+Vector((0, 0, z)), [(R-.45, 0), (R+.5, 0), (R+.5, .5), (R+.75, .6), (R+.75, .85), (R+.3, .85)], 32)
    P = [(R+.2, .85), (R*.92, R*.42), (R*.7, R*.72), (R*.38, R*.92), (.35, R)]; z += .0
    for k in range(4):
        for i in range(16):
            q = [(P[k][0], i), (P[k][0], i+1), (P[k+1][0], i+1), (P[k+1][0], i)]; hh = [P[k][1], P[k][1], P[k+1][1], P[k+1][1]]
            v = [c+Vector((math.cos(j*PI/8)*r, math.sin(j*PI/8)*r, z+y)) for (r, j), y in zip(q, hh)]; G.poly('g_rot', v, [(.5+(p.x-c.x)/R/2.2, .5+(p.y-c.y)/R/2.2) for p in v])
    for i in range(16): G.sweep('trim' if i % 2 == 0 else 'lead', [c+Vector((math.cos(i*PI/8)*r, math.sin(i*PI/8)*r, z+y)) for r, y in P], .11 if i % 2 == 0 else .05, 4)
    G.lathe('gold', c+Vector((0, 0, z+R)), [(.4, 0), (.15, .3), (.2, .5), (0, 1.3)], 8)
def garden():
    M = out_mats(); G = Geo(M); r = G.rng
    M.glass('g_rot', g_rose('rot', 768, 12), 1.1); M.glass('g_ruin', g_iris_window('ruin', 512, 1024, 21, 5), 1.7); M.glass('g_ruin2', g_sun('ruin2'), 1.6)
    G.poly('grass', [(-90, -10, 0), (90, -10, 0), (90, 140, 0), (-90, 140, 0)])
    for y in range(-6, 24, 2): G.box('path', (r.uniform(-.05, .05), y+1, 0), (3.0, 1.96, .06), r.uniform(-.01, .01))
    # lavender rows + iris border
    for sg in (-1, 1):
        for row in range(11):
            x0 = 3.0+row*1.45
            for y in np.arange(-5, 40, .42):
                if math.hypot(sg*x0, y-27) < 8.5: continue
                x = sg*(x0+r.uniform(-.16, .16)); h = r.uniform(.85, 1.15); G.cross('c_lav', (x, y+r.uniform(-.1, .1), -.02), 1.0, h)
        for y in np.arange(-4.5, 18, .34): G.cross('c_iris', (sg*(1.95+r.uniform(-.16, .16)), y, 0), .85, r.uniform(.8, 1.15))
    rotunda(G, (0, 27, 0), 4.6, 5.6); G.box('trim', (0, 27, .54), (1.3, 1.3, .9), 0, .9); G.statue('statue', (0, 27, 1.44), 3.9)
    # free-standing glass walls: sun pours through them across the rows
    for sg, y, m in ((1, 5.5, 'g_ruin'), (1, 12.5, 'g_ruin2'), (1, 19, 'g_ruin'), (-1, 9, 'g_ruin2'), (-1, 16.5, 'g_ruin')):
        f = F((sg*7.6, y, 0), (0, 1, 0), (sg, 0, 0)); G.bay('stone', f, -2.3, 2.3, 0, 8.0, 0, 3.3, .8, 4.2, 2.9, .7); G.pane(m, f, 0, 3.3, .8, 4.2, 2.9, .35, mull=1, r=.08, bars=1)
        for a in (-2.35, 2.35): G.column('trim', f(a, 0, -.25), .36, 8, 20, .1)
        G.box('trim', f(0, 8, 0), (1.6, 5.6, .6)); [G.poly('trim', [f(-2.8, 8.6, d), f(2.8, 8.6, d), f(0, 10.0, d)]) for d in (-.75, .75)]; [G.poly('roof', [f(q*2.95, 8.55, -.85), f(q*2.95, 8.55, .85), f(0, 10.1, .85), f(0, 10.1, -.85)]) for q in (-1, 1)]; G.ivy(f, -2.5, 2.5, 8.4, 9, -.9, 2.4)
        for k in range(16): G.quad('c_wist' if k % 2 else 'c_rose', f(r.uniform(-2.4, 2.4), 6.4+r.uniform(-.4, 1), -.15), 1.2, 1.5, PI/2+r.uniform(-.4, .4))
    for sg in (-1, 1):
        for q in range(6): G.cypress((sg*(5.6+1.7*q), 31.5+q*1.2, 0), 8.5-q*.3, 1.15)
    for x, y in ((-14.5, 22), (15.5, 25), (-19, 10), (21, 13), (-11, 40), (12, 41), (-24, 33), (25, 34)): G.tree('bark', 'c_blos' if x in (-19, 21) else 'c_leaf', (x, y, 0), 6.5, 4, 150, 2.4)
    # willow curtain close to camera
    for sg in (-1, 1):
        for k in range(26): G.quad('c_will' if k % 5 else 'c_wist', (sg*r.uniform(2.4, 6.4), r.uniform(-1.5, 3), r.uniform(3.0, 4.2)), 1.3, 2.7, r.uniform(-.5, .5))
    palace(G, (0, 82, 0), 1.35, 'g_winlit'); G.done()
    world(image=sky('sk', ['f0e4d0', 'c4d8ec', '8cb4e0', '5c90d0', '3c70b8'], glow=(58, 17, 'ffc890', 9, .9), stars=0, clouds=('ffffff', .6)), k=.65)
    sun((-.80, -.42, -.40), 11, 'ffc898'); fog((0, 45, 14), (190, 120, 30), .0032, 'c4d0ec', .5); light('POINT', (0, 26, 5), 500, 'ffd090', .4)
    camera((-.5, -4.6, 1.75), (.35, 22, 4.6), 23); render('2_lavender_iris_garden', .55, leak=[(1, .85, .55, 'ffa070', .16)])

# ================================================================= 3. FOUNTAIN
def water_mat(M, n, deep, lit, k):
    S = 512; a = fbm(S, base=8, octv=3, seed=31); b = fbm(S, base=9, octv=3, seed=32); v = np.exp(-np.abs(a-b)*34); M.pbr(n, lerp(rgb(deep), rgb(lit), np.clip(v, 0, 1)), 6, .06, .25)
    t = M.m[n].node_tree; p = next(q for q in t.nodes if q.type == 'BSDF_PRINCIPLED'); i = next(q for q in t.nodes if q.type == 'TEX_IMAGE'); t.links.new(i.outputs[0], p.inputs['Emission Color']); p.inputs['Emission Strength'].default_value = k
def fountain():
    M = out_mats(); G = Geo(M); r = G.rng; water_mat(M, 'water', '1f7f9c', 'a8fff0', .42); M.card('c_fall', card('fall', 128, c_fall), .35, .5)
    M.glass('g_a', g_iris_window('fa', 512, 1024, 41, 5), 1.6); M.glass('g_b', g_sun('fb'), 1.4); M.glass('g_c', g_sun('fc', 9, ['fff0b8', 'f8c868', 'e8b490', '88b4e4', '3c70c4', '24488c']), 1.5)
    G.poly('path', [(-34, -12, 0), (34, -12, 0), (34, 24, 0), (-34, 24, 0)]); c = Vector((0, 8, 0))
    G.lathe('trim', c, [(7.6, 0), (7.6, .55), (7.8, .62), (7.8, .8), (7.0, .8), (7.0, .3)], 32); G.poly('water', [c+Vector((math.cos(i*PI/16)*7.05, math.sin(i*PI/16)*7.05, .58)) for i in range(32)])
    prof = [(1.1, .3), (.9, .9), (.45, 1.3), (.4, 2.1), (.8, 2.4), (3.1, 2.95), (3.25, 3.15), (3.0, 3.12), (0, 3.0)]; G.lathe('statue', c, prof, 24)
    G.lathe('statue', c, [(.6, 3), (.3, 3.4), (.28, 4.1), (.6, 4.35), (1.7, 4.7), (1.8, 4.85), (1.6, 4.83), (0, 4.75)], 20)
    G.lathe('water', c, [(2.98, 3.08), (0, 3.09)], 24); G.lathe('water', c, [(1.58, 4.8), (0, 4.81)], 20); G.statue('statue', c+Vector((0, 0, 4.7)), 3.4)
    for R, z0, z1, n in ((3.25, .58, 3.15, 22), (1.82, 3.05, 4.85, 14)):
        for i in range(n): a = i*2*PI/n; G.quad('c_fall', c+Vector((math.cos(a)*(R+.05), math.sin(a)*(R+.05), z0)), 2*PI*R/n*.8, z1-z0, a+PI/2, -.03)
    for i in range(16):   # jets
        a = i*PI/8; P = [c+Vector((math.cos(a)*q, math.sin(a)*q, .6+z)) for q, z in ((6.6, 0), (6.1, 1.0), (5.5, 1.5), (4.8, 1.35), (4.2, .5), (3.95, 0))]; G.sweep('water', P, .035, 4, .05)
    # stepped cascade behind
    for k in range(6):
        y = 22+k*3.2; z = k*2.0; w = 8.6-k*.75; G.box('stone', (0, y+3, 0), (60, 6, z+2.0)); G.poly('water', [(-w, y-.1, z+2.06), (w, y-.1, z+2.06), (w, y+3.3, z+2.06), (-w, y+3.3, z+2.06)])
        for q in range(9): G.quad('c_fall', (-w+(q+.5)*2*w/9, y-.12-.03*(q % 2), z-.02), 2*w/9*1.05, 2.12, 0)
        for sg in (-1, 1):
            for j in range(16): x = sg*(w+.6+j*1.3+r.uniform(-.3, .3)); G.cross(['c_leaf', 'c_lav', 'c_rose', 'c_iris', 'c_leaf'][j % 5], (x, y+.8+r.uniform(-.3, .8), z+1.95), 1.5, 1.7)
            G.lathe('trim', (sg*(w+.35), y+.3, z+2.0), [(.22, 0), (.22, .3), (.45, .7), (.4, .75), (0, .7)], 8)
    # curved colonnade of glass arches either side
    for sg in (-1, 1):
        for i in range(4):
            a = PI/2-sg*(1.0+i*.36); p = Vector((math.cos(a)*14.5, 8+math.sin(a)*14.5, 0)); n = Vector((math.cos(a), math.sin(a), 0)); f = F(p, (-n.y, n.x, 0), n)
            G.bay('stone', f, -2.6, 2.6, 0, 8.4, 0, 3.6, 1.0, 4.6, 2.9, .8); G.pane(['g_a', 'g_c', 'g_b'][i % 3], f, 0, 3.6, 1.0, 4.6, 2.9, .4, mull=1, r=.09, bars=1); G.box('trim', f(0, 8.4, .1), (5.3, 1.9, .6), a+PI/2); G.ivy(f, -2.4, 2.4, 8.5, 9, -.9, 2.3); G.column('trim', f(-2.6, 0, -.3), .34, 8.4)
            if i == 3 or i == 0: G.column('trim', f(2.6, 0, -.3), .34, 8.4)
            for k in range(8): G.quad('c_wist' if k % 2 else 'c_rose', f(r.uniform(-2.5, 2.5), 7+r.uniform(-.3, .8), -.35), 1.4, 1.7, a+PI/2+r.uniform(-.3, .3))
        for i in range(26): a = PI/2-sg*(.62+i*.085); G.cross('c_iris' if i % 3 else 'c_lav', (math.cos(a)*12.6+r.uniform(-.2, .2), 8+math.sin(a)*12.6, 0), 1.2, 1.2)
        for x, y in ((17, 30), (12, 41), (24, 38), (22, 22)): G.tree('bark', 'c_blos' if x % 2 else 'c_leaf', (sg*x, y, 4), 8, 5, 170, 2.8)
        for k in range(7): G.box('trim', (sg*3.4, -5+k*.0, 0), (.8, .8, .9)) if k == 0 else None
    for sg in (-1, 1):
        for q in range(6): G.cypress((sg*(9.6+q*2.3), 21.0+(q % 2)*1.2, 0), 10.5-(q % 2), 1.25)
        G.ivy(F((sg*18, 22, 0), (1, 0, 0), (0, 1, 0)), -9, 9, 2.1, 16, -.15, 1.8)
    for sg in (-1, 1): tholos(G, (sg*17, 48, 10), 5.5, 2, 7.5)
    temple(G, (0, 47, 12), 15, 11, 6.5, 6)
    G.done()
    world(image=sky('sk', ['f0e4d0', 'c0d8f0', '84b0e0', '548ad0', '3468b4'], glow=(-9, 17, 'ffd890', 5, .28), clouds=('ffffff', .65), seed=18), k=.55)
    sun((.30, -.78, -.50), 6.5, 'ffcf98', .012); fog((0, 20, 12), (90, 74, 30), .0032, 'c4d0ec', .35); light('AREA', (0, 14, 16), 2600, 'a4bcec', 16, to=(0, 32, 4)); light('AREA', (0, -12, 9), 900, '94acec', 12, to=(0, 8, 2))
    for a in range(4): light('POINT', (math.cos(a*PI/2)*5, 8+math.sin(a*PI/2)*5, .9), 160, '60ffe8', .3)
    camera((-7.2, -8.8, 2.6), (1.0, 14, 5.6), 20); render('3_fountain_court', .45, leak=[(.3, .7, .4, 'ffc080', .08)])

# ================================================================= 4. DORMS
HUES = [('b48cff', '6a35d8', 'ffd070'), ('ffe08a', 'c07828', 'b890ff'), ('8fffc0', '2a9a78', 'ffe08a'), ('8fb4ff', '2a48c8', 'e8ecff'), ('ff8f9c', 'b02850', 'ffd070'), ('ffd0ea', 'e05cc0', '8fb4ff'), ('9ce8ff', '2888c8', 'fff0b0'), ('ffb890', 'd0583c', 'b48cff'), ('c8c8ff', '4a4a98', 'ff8fd0'), ('f0a0ff', '9a30c8', '9ce8ff')]
def dorm_hall():
    M = base_mats(); leaf_mats(M); G = Geo(M); r = G.rng; W = 7.4; L = 34; B = 6.2
    M.glass('g_moon', g_moon('mo'), 1.9); M.glass('g_sun', g_sun('su'), 1.6); M.glass('g_up', g_iris_window('up', 512, 768, 51, 5), 1.5); M.glass('g_rose', g_rose('ro', 768, 52), 1.7)
    for i, h in enumerate(HUES): M.glowtex('g_d%d' % i, g_emblem('d%d' % i, h, i), .95)
    M.pbr('runner', tex_checker(['34507c', '44649c'], 4, seed=61, diag=True), 2, .95, .1)
    G.poly('marble', [(-W, -4, 0), (W, -4, 0), (W, L, 0), (-W, L, 0)]); G.box('runner', (0, 18, 0), (2.4, 44, .03)); [G.box('gold', (x, 18, 0), (.07, 44, .035)) for x in (-1.22, 1.22)]
    for sg in (-1, 1):
        for i in range(-1, 5):
            yc = 5.0+i*B; f = F((sg*W, yc, 0), (0, 1, 0), (sg, 0, 0)); j = i+(5 if sg > 0 else 0)
            if i >= 0:
                G.bay('stone', f, -B/2, B/2, 0, 5.2, 0, 1.9, 0, 2.7, 1.4, .7)
                G.poly('dark', [f(-.95, 0, .16), f(.95, 0, .16), f(.95, 4.1, .16), f(-.95, 4.1, .16)]); G.pane('g_d%d' % j, f, 0, 1.45, .75, 2.7, 1.1, .10, frame='gold', mull=0, r=.03); G.lathe('gold', f(.75, 1.0, .4), [(0, 0), (.06, .05), (0, .1)], 6)
                G.sweep('trim', [f(-.95, 0, -.03)]+[f(x, 3.15+y, -.03) for x, y in arch(1.9, .95)]+[f(.95, 0, -.03)], .13, 6)
                light('POINT', f(0, 2.6, -1.3), 20, HUES[j][0], .25)
                for a in (-1.75, 1.75): G.box('gold', f(a, 2.7, -.1), (.2, .1, .1)); G.lathe('lamp', f(a, 2.8, -.22), [(.07, 0), (.12, .28), (0, .4)], 6)
                pot(G, f(-2.7, 0, -.6), 'c_leaf', 1.35); G.ivy(f, -B/2+.3, B/2-.3, 5.2, 8, -.35, 1.3)
            else: G.bay('stone', f, -B/2, B/2, 0, 5.2, 0, 1.9, 0, 2.7, 1.4, .7)
            G.bay('stone', f, -B/2, B/2, 5.2, 11, 0, 4.4, 6, 7.4, 3.0, .7); G.pane('g_up', f, 0, 4.4, 6, 7.4, 3.0, .4, mull=2, r=.08); G.box('trim', f(0, 5.05, -.15), (.5, B, .3)); G.cluster('trim', f(B/2, 0, -.1), .32, 9)
    f = F((0, L, 0), (1, 0, 0), (0, 1, 0)); G.bay('stone', f, -W, 0, 0, 17, -3, 4.2, 1.4, 6.4, 3.6, .9); G.bay('stone', f, 0, W, 0, 17, 3, 4.2, 1.4, 6.4, 3.6, .9)
    G.pane('g_moon', f, -3, 4.2, 1.4, 6.4, 3.6, .4, mull=1, r=.09, bars=1); G.pane('g_sun', f, 3, 4.2, 1.4, 6.4, 3.6, .4, mull=1, r=.09, bars=1)
    c = f(0, 11.6, -.12); N = 20; ring = [c+Vector((math.cos(t*PI/10)*1.7, 0, math.sin(t*PI/10)*1.7)) for t in range(N)]; G.poly('g_rose', ring, [(.5+.5*math.cos(t*PI/10), .5+.5*math.sin(t*PI/10)) for t in range(N)]); G.sweep('trim', ring, .18, 6, closed=True)
    G.vault('vault', 'trim', -W, W, [-4.3+B*k for k in range(7)], 9, 5.6)
    for y in (8, 20): lantern(G, (0, y, 14.4), 3.6, r=.42); light('POINT', (0, y, 9.6), 420, 'ffc890', .4)
    # shared lounge
    for x, y, a in ((-3.3, 10.6, 2.3), (-3.5, 8.3, .8), (3.2, 14.6, -2.3), (3.3, 17, -.9), (-3.2, 21, 2.2), (3.2, 24, -2.2)): armchair(G, (x, y, 0), a, 'fabric2' if x < 0 else 'fabric')
    for x, y in ((-2.8, 9.5), (2.6, 15.8)): G.lathe('dark', (x, y, 0), [(.3, 0), (.05, .06), (.05, .5), (.42, .52), (.42, .57), (0, .57)], 10); G.lathe('candle', (x, y, .57), [(.03, 0), (.04, .08), (0, .16)], 6)
    G.done(); world('6f80ff', .5); sun((-.62, .16, -.80), 18, 'ffdcd0'); sun((.06, -.86, -.34), 7, 'ffd8f0'); fog((0, 19, 8), (16, 50, 18), .008, 'e0e6f2')
    light('AREA', (0, -3, 9), 500, '88a4ec', 8, to=(0, 12, 2)); camera((-2.6, -3.4, 2.5), (1.0, 14, 4.1), 17); render('4_dorm_hall_ten_doors', .6, leak=[(0, .9, .5, '7a50ff', .14)])
def bedroom():
    M = base_mats(); leaf_mats(M); G = Geo(M); r = G.rng; M.glass('g_big', g_rose_lancet('big'), 1.7); M.glass('g_side', g_sun('sd'), 1.5); M.sheer('sheer', 'f4eee4', .32)
    M.pbr('wallp', tex_plain('b0a088', 'dccfb8', seed=71, base=6), 3, .95, .15); M.pbr('rug', tex_checker(['c47c50', '40609c', 'e8d0a8'], 6, seed=72, diag=True), 2.6, 1., .1)
    X, Y, H = 5, 5.2, 7.6; G.poly('wood', [(-X, -5, 0), (X, -5, 0), (X, Y, 0), (-X, Y, 0)])
    f = F((0, Y, 0), (1, 0, 0), (0, 1, 0)); G.bay('wallp', f, -X, X, 0, H+3, 0, 6, .9, 3.6, 4.0, .9); G.pane('g_big', f, 0, 6, .9, 3.6, 4.0, .4, mull=4, r=.08, bars=1)
    g = F((X, 0, 0), (0, 1, 0), (1, 0, 0)); G.bay('wallp', g, -5, Y, 0, H+3, 1.0, 2.0, .9, 3.2, 1.8, .7); G.pane('g_side', g, 1.0, 2.0, .9, 3.2, 1.8, .4, mull=1, r=.06, bars=1); G.poly('wallp', [(-X, -5, 0), (-X, Y, 0), (-X, Y, H+3), (-X, -5, H+3)])
    for sg in (-1, 1): G.poly('dark', [(sg*X, -5, H), (sg*X, Y, H), (0, Y, H+3), (0, -5, H+3)])
    for y in (-3, 0, 3): [G.sweep('wood', [(sg*X, y, H-.6), (0, y, H+2.8)], .15, 4) for sg in (-1, 1)]; G.box('wood', (0, y, H-.4), (2*X, .22, .26))
    G.box('rug', (0, .6, 0), (6.4, 4.6, .03)); G.box('wood', (-.3, 2.7, .03), (4.0, 3.4, .28)); G.box('linen', (-.3, 2.8, .3), (3.3, 2.7, .38), 0, .97); G.box('fabric', (-.3, 2.2, .52), (3.42, 1.75, .22), .02, .96)
    for x in (-1.2, .55): G.lathe('linen', (x, 3.75, .68), [(0, 0), (.62, .06), (.68, .16), (.45, .27), (0, .3)], 10, sy=.5)
    G.lathe('fabric2', (-.35, 3.3, .7), [(0, 0), (.34, .05), (.36, .13), (0, .26)], 8, sy=.55)
    def curtain(p0, p1, z, n=26, amp=.10):
        p0, p1 = Vector(p0), Vector(p1); d = p1-p0; nn = Vector((-d.y, d.x, 0)).normalized(); P = [p0+d*(i/n)+nn*amp*math.sin(i*1.25) for i in range(n+1)]
        for a, b in zip(P, P[1:]): G.poly('sheer', [a+Vector((0, 0, .02))+nn*.12, b+Vector((0, 0, .02))+nn*.12, b+Vector((0, 0, z)), a+Vector((0, 0, z))])
    curtain((-3.5, 4.75, 0), (-1.9, 4.65, 0), 6.7); curtain((2.0, 4.65, 0), (3.6, 4.75, 0), 6.7); curtain((-3.0, 1.2, 0), (-2.8, 4.2, 0), 5.4)
    pot(G, (4.0, 4.0, 0), 'c_leaf', 1.9); pot(G, (-4.2, 4.2, 0), 'c_leaf', 1.7); pot(G, (4.2, -2.9, 0), 'c_leaf', 1.4); G.ivy(f, -4.9, -3.2, 7.5, 6, -.1, 3); G.ivy(f, 3.2, 4.9, 7.5, 6, -.1, 3); G.box('dark', (4.3, -1.2, 0), (1.1, 2.2, .78)); chair(G, (3.4, -1.2, 0), PI/2); G.lathe('gold', (4.4, -.5, .78), [(.1, 0), (.02, .05), (.02, .3)], 6); G.lathe('lamp', (4.4, -.5, 1.05), [(.18, 0), (.1, .22)], 8)
    G.box('dark', (-4.6, .3, 0), (.7, 2.6, 2.6)); [G.box(['fabric', 'fabric2', 'linen', 'wood'][k % 4], (-4.42, -.85+k*.105, .3+.62*q), (.35, .08, .36+.12*((k*7) % 3)/2)) for q in range(3) for k in range(23)]
    for z in (.25, .87, 1.49): G.box('dark', (-4.2, .3, z), (.14, 2.6, .05))
    G.lathe('dark', (2.2, 3.4, 0), [(.28, 0), (.05, .06), (.05, .5), (.34, .52), (.34, .56), (0, .56)], 10); G.lathe('candle', (2.2, 3.4, .56), [(.03, 0), (.04, .09), (0, .18)], 6)
    G.done(); world('8cacf0', .9); sun((-.30, -.76, -.58), 20, 'ffdcc0', .01); fog((0, 0, 5), (10.6, 11, 11.2), .016, 'e4e8f0', .2); light('AREA', (0, -4, 5), 330, '90acec', 5, to=(0, 3, 1.5)); light('POINT', (4.2, -.5, 1.4), 70, 'ffb870', .15)
    camera((-1.6, -4.7, 1.6), (.35, 4, 2.65), 19); render('4_dorm_bedroom', .5, leak=[(1, .1, .45, 'ff90b0', .12)])
def g_rose_lancet(name):
    g = Glass(1024, 1024, 81); g.shatter(g.all(), 420, grad(['f0a060', 'f4c080', 'a8c4e8', '6c9cdc', '3c6cc0', '7c70c4'], .7))
    for cx, cy, R in ((0, .62, .27), (-.36, .30, .17), (.36, .30, .17)):
        for k in range(8): a = k*PI/4+PI/8; g.add(g.petal(cx+math.cos(a)*R*.2, cy+math.sin(a)*R*.2, a, R*.8, R*.28, .95), ['ff7a28', 'ffc850'][k % 2])
        g.add(g.disk(cx, cy, R*.22), 'ffe090')
    P = [('6a35d8', '8f5cf0', 'b48cff', '4a22a8'), ('2c55e0', '4f86ff', '9cc0ff', '2038b0'), ('c04ad8', 'e07cf0', 'ffb0f0', '8a2cc0')]
    for i in range(10): x = -.9+.2*i; g.iris(x, -.45+.22*(i % 2), .125, 0, P[i % 3], stem=(x, -1))
    return g.image(name, 2)

# ================================================================= 5. RESTAURANTS
SHOPS = [('e0a050', ('ffd890', 'ffb060', 'ffe8c0', 'ff9f80'), 'ffb060'), ('c050a0', ('ffb0e0', 'e07cf0', 'ffd0f0', 'b48cff'), 'ff90d0'), ('3890b0', ('80d8e8', '70a8e8', 'ffe0a0', 'ffb070'), '80e0ff'), ('5a48c8', ('b080e8', '8f60d0', 'ffc080', 'e088b0'), 'a890ff')]
def restaurant_row():
    M = out_mats(); G = Geo(M); r = G.rng; W = 7.; L = 46; B = 9.2
    M.pbr('wet', tex_checker(['6c6860', 'b8ac98'], 3, seed=91), 3, .10, .05); M.pbr('front', tex_plain('b4a288', 'e0d2b8', seed=92), 1.8, .5, .2)
    M.glass('g_roof', g_vines('roof', 1024, 1024, 93, ('3460b0', '6c9cdc', 'e8b088', 'f4c070')), 1.0); water_mat(M, 'sea', '3c7490', 'd8e4e4', .2)
    for i, (c, s, l) in enumerate(SHOPS):
        M.glowtex('g_s%d' % i, g_vines('s%d' % i, 768, 512, 94+i, s, (c, 'ffffff', '8a5cff')), 1.7); S = 128; y, x = np.mgrid[0:S, 0:S]; k = ((x//16) % 2)[..., None]; M.pbr('aw%d' % i, (rgb(c)*k+rgb('e8dcf0')*(1-k)).astype(np.float32)*(.8+.3*fbm(S, base=8, octv=3)[..., None]), 2.2, .9, 0.)
        g = Glass(256, 256, i); g.shatter(g.all(), 40, grad(s, .8)); g.add(g.disk(0, 0, .72), 'fff0d0')
        cc = ['7a3fd0', 'c03080', '1f70b0', '4a30b0'][i]
        if i == 0: g.add(g.disk(0, .22, .36) & (g.y < .34), cc); g.add(g.stroke([(0, -.55), (0, -.1)], .05), cc); g.add(g.stroke([(-.25, -.55), (.25, -.55)], .05), cc)
        if i == 1: [g.add(g.petal(0, 0, q*PI/3, .58, .2), cc if q % 2 else 'ff80c8') for q in range(6)]; g.add(g.disk(0, 0, .14), 'ffc040')
        if i == 2: g.add(g.petal(.45, 0, PI, .85, .26, .7), cc); g.add(g.petal(-.55, .0, .7, .3, .1), cc); g.add(g.petal(-.55, 0, -.7, .3, .1), cc); g.add(g.disk(.22, .07, .05), 'ffffff')
        if i == 3: g.add(g.disk(-.02, 0, .5), 'ffe090'); g.add(g.disk(.2, .12, .42), 'fff0d0'); g.add(g.disk(.3, .1, .09), cc)
        M.glowtex('g_i%d' % i, g.image('i%d' % i, 3), 1.6)
    G.poly('wet', [(-W, -4, 0), (W, -4, 0), (W, L, 0), (-W, L, 0)]); G.poly('sea', [(-200, L, -1.5), (200, L, -1.5), (200, 400, -1.5), (-200, 400, -1.5)])
    for sg in (-1, 1):
        for i in range(-1, 5):
            f = F((sg*W, 4.6+i*B, 0), (0, 1, 0), (sg, 0, 0)); j = (i+(2 if sg > 0 else 0)) % 4
            if i == 4: # open bay to the sea
                G.bay('front', f, -B/2, B/2, 0, 6.4, 0, 6.6, 0, 3.4, 2.4, .4, True)
            else:
                G.bay('front', f, -B/2, B/2, 0, 6.4, -.9, 5.2, .7, 2.6, 2.0, .5, True); G.pane('g_s%d' % j, f, -.9, 5.2, .7, 2.6, 2.0, .25, True, 'gold', 3, .045, 1)
                G.box('dark', f(3.2, 0, .0), (.14, 1.5, 3.2)); G.pane('g_s%d' % j, f, 3.2, 1.0, .8, 2.3, .6, -.1, True, 'gold', 0, .03)
                a0, a1 = -3.7, 1.9; G.poly('aw%d' % j, [f(a0, 4.95, -.02), f(a1, 4.95, -.02), f(a1, 4.1, -1.7), f(a0, 4.1, -1.7)], [(0, 0), (5.6/2.2, 0), (5.6/2.2, .8), (0, .8)]); G.poly('aw%d' % j, [f(a0, 4.1, -1.7), f(a1, 4.1, -1.7), f(a1, 3.8, -1.7), f(a0, 3.8, -1.7)], [(0, 0), (5.6/2.2, 0), (5.6/2.2, .2), (0, .2)])
                c = f(3.3, 4.7, -1.15); ring = [c+f.n*math.cos(t*PI/10)*.72+Vector((0, 0, math.sin(t*PI/10)*.72)) for t in range(20)]; G.poly('g_i%d' % j, ring, [(.5-sg*.5*math.cos(t*PI/10), .5+.5*math.sin(t*PI/10)) for t in range(20)]); G.sweep('gold', ring, .06, 5, closed=True); G.sweep('iron', [f(3.3, 5.5, 0), f(3.3, 5.5, -1.8)], .04, 4)
                light('AREA', f(-.9, 3.0, -.3), 130, SHOPS[j][2], 3.2, to=f(-.9, .5, -5))
                for a in (-2.7, .6): table(G, f(a, 0, -2.0), .5, 'linen', 2, r.uniform(0, 1.2)); light('POINT', f(a, 1.25, -2.0), 9, 'ffb868', .05)
                pot(G, f(2.2, 0, -.6), 'c_iris' if i % 2 else 'c_rose', .8)
            G.box('trim', f(0, 6.4, -.1), (1.1, B, .5)); G.column('trim', f(B/2, 0, -.3), .34, 6.4, 20, .1); G.ivy(f, -B/2+.4, B/2-.4, 6.5, 9, -.7, 1.3)
            for k in range(1, 4): G.sweep('iron', [f(B/2-k*.0, 5.0, -.25), f(B/2-.5*k, 5.0+.45*k, -.25), f(B/2-1.7, 6.35, -.25)], .05, 4) if k == 1 else None
            f0 = f
    A = arch(2*W, 5.4, 8, True); ys = [B*k for k in range(-1, 6)]
    for y0, y1 in zip(ys, ys[1:]):
        for q, ((a, b), (c, d)) in enumerate(zip(A, A[1:])):
            u0, u1 = q/16, (q+1)/16; G.poly('g_roof', [(a, y0, 6.6+b), (a, y1, 6.6+b), (c, y1, 6.6+d), (c, y0, 6.6+d)], [(u0, 0), (u0, .6), (u1, .6), (u1, 0)]); 
        for a, b in A[::2]: G.sweep('iron', [(a, y0, 6.55+b), (a, y1, 6.55+b)], .05, 4)
        for y in (y0, (y0+y1)/2): G.sweep('iron', [(a, y, 6.5+b) for a, b in A], .16 if y == y0 else .07, 5)
    for y in (4.6, 13.8, 23, 32.2): lantern(G, (0, y, 11.9), 4.6, r=.36); light('POINT', (0, y, 6.6), 200, 'ffc890', .35)
    for sg in (-1, 1):
        for x in np.arange(1.2, 7, .7): G.lathe('iron', (sg*x, L-.3, 0), [(.05, 0), (.03, .5), (.05, 1.0)], 5)
        G.box('iron', (sg*4, L-.3, 1.0), (6, .1, .08))
    palace(G, (-14, 230, -2), .95, 'g_winlit'); G.done()
    world(image=sky('sk', ['f4dcb8', 'd4dce8', '94b8e0', '5c8ccc', '3c68b0'], glow=(3, 9, 'fff0b0', 3.2, .9), clouds=('ffffff', .65), seed=28, stars=0), k=.5)
    sun((.02, -.92, -.24), 1.6, 'ffb070', .02); sun((.50, .1, -.86), 9, 'ffcf98', .01); fog((0, 50, 8), (30, 110, 24), .0016, 'c4d0ec', .2)
    camera((.7, -2.6, 1.7), (-.2, 22, 3.7), 19); render('5_restaurant_row', .25, leak=[(0, .9, .5, 'ff90c0', .10)])
def restaurant_in():
    M = base_mats(); leaf_mats(M); G = Geo(M); r = G.rng; X, Y = 8.5, 13.; M.glass('g_v', g_vines('v', 1024, 1024, 101, ('2c54a4', '5c90d8', 'a4c4e8', 'f0a868', 'f8d088')), 1.6); M.glass('g_v2', g_vines('v2', 768, 768, 102, ('3460b0', '78a8e0', 'f0b080', 'f8d088')), 1.3); M.glass('g_sky', g_vines('v3', 1024, 1024, 103, ('3c68b8', '80acdf', 'e8c0a0', 'f4b870')), 1.2)
    M.pbr('panel', tex_wood('3a2a4c', '5c4468', 5, seed=104), 2, .45, .25)
    G.poly('marble', [(-X, -5, 0), (X, -5, 0), (X, Y, 0), (-X, Y, 0)]); f = F((0, Y, 0), (1, 0, 0), (0, 1, 0))
    G.bay('stone', f, -X, X, 0, 13, 0, 9.4, .9, 4.2, 3.9, .8, True); G.pane('g_v', f, 0, 9.4, .9, 4.2, 3.9, .35, True, 'gold', 5, .07, 1)
    for sg in (-1, 1):
        for i in range(3):
            g = F((sg*X, -2+i*6, 0), (0, 1, 0), (sg, 0, 0)); G.bay('stone', g, -3, 3, 0, 7.2, 0, 4.2, .9, 3.6, 2.1, .7, True); G.pane('g_v2', g, 0, 4.2, .9, 3.6, 2.1, .35, True, 'gold', 2, .055, 1); G.column('trim', g(3, 0, -.25), .3, 7.2)
            G.box('fabric2' if i % 2 else 'fabric', g(0, 0, -.55), (.7, 3.6, .48)); G.box('fabric2' if i % 2 else 'fabric', g(0, .4, -.22), (.16, 3.6, .8))
            table(G, (sg*(X-1.75), -2+i*6, 0), .62, 'linen', 1, 0 if sg < 0 else PI); light('POINT', (sg*(X-1.75), -2+i*6, 1.3), 14, 'ffb868', .06)
            for k in range(7): G.quad('c_ivy' if k % 3 else 'c_wist', g(-2.8+k*.95, 5.4+r.uniform(-.2, .3), -.4), 1.3, 1.7, PI/2+r.uniform(-.4, .4))
    A = arch(2*X, 4.6, 8, True); ys = [-5, 1, 7, 13]
    for y0, y1 in zip(ys, ys[1:]):
        for q, ((a, b), (c, d)) in enumerate(zip(A, A[1:])): G.poly('g_sky', [(a, y0, 7.2+b), (a, y1, 7.2+b), (c, y1, 7.2+d), (c, y0, 7.2+d)], [(q/16, 0), (q/16, .5), ((q+1)/16, .5), ((q+1)/16, 0)])
        for a, b in A[::2]: G.sweep('gold', [(a, y0, 7.15+b), (a, y1, 7.15+b)], .05, 4)
        G.sweep('trim', [(a, y0, 7.1+b) for a, b in A], .22, 6)
    for x, y in ((-2.9, .4), (2.9, 1.4), (-2.7, 5.2), (2.8, 6.2), (0, 3.4), (0, 8.4), (-3.2, 9.6), (3.2, 10.2)):
        table(G, (x, y, 0), .72, 'linen', 4, r.uniform(0, 1.5)); light('POINT', (x, y, 1.35), 34, 'ffb060', .06); G.lathe('trim', (x+.18, y+.12, .76), [(.04, 0), (.06, .1), (.03, .2)], 6); G.quad('c_iris', (x+.18, y+.12, .84), .45, .5, 0)
    lantern(G, (0, 4, 11.6), 3.2, r=.55); light('POINT', (0, 4, 7.4), 160, 'ffd0a0', .5); light('SPOT', (0, 2, 7), 1500, 'ffc080', .5, to=(0, 13, 8), spot=1.6)
    for x in (-6.2, 6.2): pot(G, (x, 12, 0), 'c_leaf', 2.2)
    G.ivy(f, -8, -5, 10, 10, -.1, 3.5); G.ivy(f, 5, 8, 10, 10, -.1, 3.5); G.ivy(f, -5, 5, 10.8, 9, -.1, 1.6)
    G.done(); world('88a8f0', .7); sun((-.42, -.76, -.50), 22, 'ffd8a8', .01); fog((0, 4, 6), (17.6, 18.6, 13), .009, 'e4e8f0', .2); light('AREA', (0, -4, 6), 260, '90acec', 6, to=(0, 5, 1))
    camera((-1.5, -4.6, 1.75), (.4, 9, 3.5), 18); render('5_restaurant_inside', .45, leak=[(1, .9, .5, 'ffa080', .14)])
# ================================================================= 0. MAP LAYOUT
def map_view():
    M = out_mats(); G = Geo(M); r = G.rng; water_mat(M, 'sea', '2c6484', '4c88a0', .08); water_mat(M, 'pool', '1f8fa8', 'a8fff0', .6); M.tile['sea'] = 60; M.tile['stone'] = 7; M.tile['roof'] = 7; M.tile['path'] = 6
    M.glass('g_dome', g_dome('dome', 1024), 1.7); M.glass('g_rot', g_rose('rot', 512, 12), 1.6); M.glowtex('g_iw', g_iris_window('iw', 256, 512, 3), 2.0); M.glowtex('g_vv', g_vines('vv', 768, 768, 9, ('3460b0', '78a8e0', 'f0b080', 'f4c070')), 1.0); M.pbr('lavbed', tex_plain('5a7a40', '9468d0', base=32, seed=77), 5, 1., .5); M.glow('text', 'fff4e4', 3.2); M.flat('plate', '1c1840', .6)
    for i, h in enumerate(HUES): M.glowtex('g_d%d' % i, g_emblem('d%d' % i, h, i), 2.4)
    G.poly('sea', [(-400, -400, -5), (400, -400, -5), (400, 400, -5), (-400, 400, -5)])
    N = 44; rim = [(1+.05*math.sin(3*a+1)+.035*math.sin(7*a)+r.uniform(-.012, .012)) for a in np.linspace(0, 2*PI, N, endpoint=False)]; P = lambda i, k, z: Vector((math.cos(i*2*PI/N)*92*k*rim[i % N], math.sin(i*2*PI/N)*70*k*rim[i % N], z))
    G.poly('grass', [P(i, 1, 0) for i in range(N)]); [G.poly('stone', [P(i, 1.05, -7), P(i+1, 1.05, -7), P(i+1, 1, 0), P(i, 1, 0)]) for i in range(N)]
    # paths from the hall
    def road(a, b, w=5):
        a, b = Vector((*a, .12)), Vector((*b, .12)); n = Vector((-(b-a).y, (b-a).x, 0)).normalized()*w/2; G.poly('path', [a-n, b-n, b+n, a+n])
    for b in ((-60, 0), (56, 0), (0, 50), (0, -92)): road((0, 0), b)
    G.lathe('path', (0, 0, .14), [(31, 0), (0, 0)], 32)
    # 1 hall
    Rr = 20; pr = [(Rr, 0), (Rr, 21), (Rr+1.4, 21.4), (Rr+1.4, 23), (Rr, 23)]; G.lathe('stone', (0, 0, 0), pr, 8, rz=PI/8); dm = [(1, 0), (.93, 3.6), (.8, 7), (.62, 10), (.41, 12.2), (.17, 13.4), (0, 13.6)]
    for k in range(6):
        for i in range(8):
            v = [Vector((math.cos(PI/8+j*PI/4)*Rr*q[0], math.sin(PI/8+j*PI/4)*Rr*q[0], 23+q[1])) for j, q in ((i, dm[k]), (i+1, dm[k]), (i+1, dm[k+1]), (i, dm[k+1]))]; v = v[:3] if k == 5 else v; G.poly('g_dome', v, [(.5+p.x/Rr/2, .5+p.y/Rr/2) for p in v])
    for i in range(8):
        a = PI/8+i*PI/4; G.sweep('gold', [Vector((math.cos(a)*Rr*q, math.sin(a)*Rr*q, 23+z)) for q, z in dm], .32, 5); [G.lathe('trim', (math.cos(a+q*PI/12)*24, math.sin(a+q*PI/12)*24, 1), [(1.3, 0), (1.0, .8), (.85, 14.6), (1.5, 15.4), (1.5, 16)], 10) for q in range(3)]
        b = i*PI/4; n = Vector((math.cos(b), math.sin(b), 0)); f = F(n*Rr*math.cos(PI/8), (-n.y, n.x, 0), -n); G.pane('g_iw', f, 0, 8, 7, 13, 5.5, -.2, frame='trim', mull=2, r=.16); G.pane('g_iw', f, 0, 4, 0, 3.5, 2.2, -.2, frame='trim', mull=0, r=.2)
    G.lathe('trim', (0, 0, 0), [(27, 0), (27, .5), (26, .5), (26, 1), (18, 1)], 32); G.lathe('trim', (0, 0, 17), [(19, 0), (25.6, 0), (25.6, 1.4), (26.4, 1.6), (26.4, 2.4), (25.5, 2.4)], 32); G.lathe('roof', (0, 0, 19.4), [(25.8, 0), (19.5, 3.2)], 32); G.lathe('gold', (0, 0, 36.4), [(1.2, 0), (.4, 1), (.6, 1.8), (0, 5)], 8)
    # 3 dorm wing (west): ten rooms, ten lit colours
    temple(G, (-64, 0, 0), 20, 54, 12, 5)
    fE = F((-56.4, 0, 1.8), (0, 1, 0), (-1, 0, 0)); fS = F((-64, -25, 0), (1, 0, 0), (0, 1, 0))
    for i in range(10): G.pane('g_d%d' % i, fE, -20.5+(i % 5)*10.2, 3.6, 1.2+(i//5)*5.8, 3.6+(i//5)*5.8, 1.9, -.2, frame='trim', mull=0, r=.13)
    # 2 garden (east)
    for sg in (-1, 1):
        for q in range(9): x0 = 38+q*4.6; G.box('lavbed', (x0, sg*15.5, 0), (3.0, 22-max(0, q-5)*3.2, 1.5)) if abs(x0-60) > 12 or True else None
    for x in np.arange(38, 80, 2.4):
        for y in np.arange(-26, 27, 1.7):
            if abs(y) < 3.4 or math.hypot(x-60, y) < 11 or (x/84)**2+(y/60)**2 > .9: continue
            G.cross('c_lav' if int(x/2.4) % 3 else 'c_iris', (x, y, 0), 2.6, 2.9)
    G.lathe('path', (60, 0, .18), [(12, 0), (12, 1.55), (0, 1.55)], 24); rotunda(G, (60, 0, 1.4), 6.5, 8); G.statue('statue', (60, 0, 2), 6.5)
    for sg in (-1, 1):
        for x in (42, 52, 68): f = F((x, sg*16, 0), (1, 0, 0), (0, 1, 0)); G.bay('stone', f, -3.4, 3.4, 0, 12, 0, 5, 1, 6.5, 4, 1.2); G.pane('g_iw', f, 0, 5, 1, 6.5, 4, .4, mull=1, r=.12)
    # fountain court (north)
    G.lathe('path', (0, 44, .16), [(17, 0), (0, 0)], 28); G.lathe('trim', (0, 44, 0), [(9, 0), (9, 1.6), (8.2, 1.6), (8.2, 1)], 24); G.lathe('pool', (0, 44, 1.2), [(8.2, 0), (0, 0)], 24); G.lathe('statue', (0, 44, 1), [(1.4, 0), (.7, 3), (4, 4.6), (4, 5), (0, 4.8)], 16); G.statue('statue', (0, 44, 5.6), 6)
    for k in range(4): G.box('stone', (0, 62+k*3, 0), (44-k*6, 6, 3+k*3)); G.box('pool', (0, 61.6+k*3, 0), (11-k, 6, 3.3+k*3))
    for i in range(9): a = PI*(-.12+i*.155); G.column('trim', (math.cos(a)*16.5, 44+math.sin(a)*13, 0), .6, 9)
    # 4 restaurant arcade (south) running out to pier
    for sg in (-1, 1):
        G.box('stone', (sg*8.5, -48, 0), (7, 36, 7)); f = F((sg*12, -48, 0), (0, 1, 0), (-sg, 0, 0)); g = F((sg*8.5, -66, 0), (1, 0, 0), (0, 1, 0)); G.pane('g_vv', g, 0, 4.4, .8, 3.4, 2, -.15, True, 'gold', 1, .1)
        for k in range(4): G.pane('g_vv', f, -13.5+k*9, 5.4, .8, 3.2, 2.2, -.15, True, 'gold', 1, .1); M.m.get('aw%d' % k) or M.flat('aw%d' % k, SHOPS[k][0], .9); G.poly('aw%d' % k, [f(-17+k*9, 6.6, -.1), f(-10+k*9, 6.6, -.1), f(-10+k*9, 5.4, -3), f(-17+k*9, 5.4, -3)])
    A = arch(24.6, 9, 8, True)
    for (a, b), (c, d) in zip(A, A[1:]): G.poly('g_vv', [(a, -66, 7+b), (a, -30, 7+b), (c, -30, 7+d), (c, -66, 7+d)], [(a/24.6+.5, 0), (a/24.6+.5, 1.4), (c/24.6+.5, 1.4), (c/24.6+.5, 0)])
    for y in np.arange(-66, -29, 6): G.sweep('iron', [(a, y, 7.1+b) for a, b in A], .3, 5)
    G.box('wood', (0, -86, -1.2), (11, 42, 1.4)); [G.box('wood', (x, y, -8), (.9, .9, 8)) for x in (-5, 5) for y in range(-106, -70, 7)]; [G.lathe('candle', (x, y, 3.0), [(.3, 0), (.4, .5), (0, 1)], 6) or G.box('iron', (x, y, 0), (.25, .25, 3)) for x in (-5, 5) for y in range(-105, -70, 11)]
    for k in range(130):
        a = r.uniform(0, 2*PI); q = math.sqrt(r.uniform(.35, .93)); x, y = math.cos(a)*84*q, math.sin(a)*63*q
        if abs(x) < 32 and abs(y) < 32 or abs(x) < 25 or abs(y) < 5 or (x > 34 and abs(y) < 29) or (x < -48 and abs(y) < 31) or (-55 < x < 0 and -24 < y < 24): continue
        G.tree('bark', 'c_blos' if r.random() < .22 else 'c_leaf', (x, y, 0), 6, 4, 46, 3.6) if k % 2 else G.cypress((x, y, 0), 11, 1.7)
    G.done(); cam = camera((60, -165, 172), (0, -6, 6), 50); cam.data.type = 'ORTHO'; cam.data.ortho_scale = 244; cam.data.clip_end = 900; q = cam.rotation_euler; bpy.context.view_layer.update(); mw = cam.matrix_world
    font = bpy.data.fonts.load('/System/Library/Fonts/Supplemental/Georgia Bold.ttf')
    from bpy_extras.object_utils import world_to_camera_view as wc
    for t, p in (('TOWN HALL', (-20, 14, 44)), ('DORMS', (-64, 0, 34)), ('LAVENDER + IRIS GARDEN', (62, 0, 27)), ('FOUNTAIN COURT', (26, 74, 20)), ('RESTAURANTS', (-34, -57, 10)), ('PIER', (17, -88, 7))):
        u = wc(bpy.context.scene, cam, Vector(p)); L = mw @ Vector(((u.x-.5)*244, (u.y-.5)*244*9/16, -30)); c = bpy.data.curves.new('t', 'FONT'); c.body = t; c.font = font; c.size = 6.2; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.materials.append(M.m['text']); o = bpy.data.objects.new('t', c); o.location = L; o.rotation_euler = q; bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.update(); w = o.dimensions.x+5; me = bpy.data.meshes.new('pl'); me.from_pydata([(-w/2, -4.2, -.5), (w/2, -4.2, -.5), (w/2, 4.2, -.5), (-w/2, 4.2, -.5)], [], [(0, 1, 2, 3)]); me.materials.append(M.m['plate']); z = bpy.data.objects.new('pl', me); z.location = L; z.rotation_euler = q; z.visible_shadow = False; o.visible_shadow = False; bpy.context.scene.collection.objects.link(z)
    world('d8a8d0', .7); sun((-.62, .42, -.60), 4.4, 'ffb880', .02)
    render('0_map_layout', .15, bloom=.22)
SC = dict(map=map_view, hall=town_hall, garden=garden, fountain=fountain, dorm=dorm_hall, bed=bedroom, row=restaurant_row, inside=restaurant_in)
if __name__ == '__main__': main(SC)
