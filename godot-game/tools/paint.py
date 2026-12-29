# Hand-painted surface pictures, drawn by sums. Run: Blender's python tools/paint.py [names]
# Every picture repeats without a seam and keeps the average colour of the one it replaces, so the baked light still suits it.
import sys, os, zlib, struct, math, json
import numpy as np
S = 768
yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)/S
def wr(p, a):
    a = np.round(np.clip(a, 0, 1)*255).astype(np.uint8); h, w = a.shape[:2]; raw = b''.join(b'\0'+a[y].tobytes() for y in range(h))
    ch = lambda t, d: struct.pack('>I', len(d))+t+d+struct.pack('>I', zlib.crc32(t+d))
    open(p, 'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6 if a.shape[2] == 4 else 2, 0, 0, 0))+ch(b'IDAT', zlib.compress(raw, 6))+ch(b'IEND', b''))
def rgb(h): return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)], np.float32)
def ss(a, b, x): t = np.clip((x-a)/(b-a), 0, 1); return t*t*(3-2*t)
def mix(a, b, t): t = np.asarray(t)[..., None]; return a+(b-a)*t
def noise(cy, cx, seed, u=None, v=None):       # smooth and seamless; cy, cx = how many bumps up and across
    g = np.random.default_rng(seed).random((cy, cx)).astype(np.float32); y = (yy if v is None else v)*cy; x = (xx if u is None else u)*cx
    y0 = np.floor(y).astype(int); x0 = np.floor(x).astype(int); fy = y-y0; fx = x-x0; fy = fy*fy*(3-2*fy); fx = fx*fx*(3-2*fx)
    a = g[y0 % cy, x0 % cx]; b = g[y0 % cy, (x0+1) % cx]; c = g[(y0+1) % cy, x0 % cx]; d = g[(y0+1) % cy, (x0+1) % cx]
    return (a*(1-fx)+b*fx)*(1-fy)+(c*(1-fx)+d*fx)*fy
def fbm(base, seed, o=4, u=None, v=None): return sum(noise(base*2**i, base*2**i, seed+i, u, v)*.5**i for i in range(o))/sum(.5**i for i in range(o))
def brush(seed, way):                         # dry brush strokes: 0 across 1 up 2, 3 slanting
    u, v = [(xx, yy), (yy, xx), (xx+yy, yy), (xx-yy, yy)][way % 4]
    if way % 4 < 2: q = noise(90, 7, seed, u, v)*.6+noise(170, 13, seed+1, u, v)*.4
    else: q = noise(5, 80, seed, u, v)*.6+noise(9, 150, seed+1, u, v)*.4
    return ss(.28, .72, q)
def cells(n, seed, wob=.03, sq=1.0):          # stone facets: which one, how far to its rim, which way that rim faces
    r = np.random.default_rng(seed); m = max(1, int(round(n*sq))); P = r.uniform(.12, .88, (m, n, 2)).astype(np.float32)
    x = (xx+(fbm(5, seed+3)-.5)*wob)*n; y = (yy+(fbm(5, seed+7)-.5)*wob)*m; ix = np.floor(x).astype(int); iy = np.floor(y).astype(int); best = np.full((S, S), 9., np.float32); bx = by = 0; idn = np.zeros((S, S), int); bx = np.zeros((S, S), np.float32); by = bx.copy()
    asp = n/m
    for j in range(-2, 3):
        for i in range(-2, 3):
            p = P[(iy+j) % m, (ix+i) % n]; dx = ix+i+p[..., 0]-x; dy = (iy+j+p[..., 1]-y)*asp; d = dx*dx+dy*dy; k = d < best
            best = np.where(k, d, best); bx = np.where(k, dx, bx); by = np.where(k, dy, by); idn = np.where(k, ((iy+j) % m)*n+(ix+i) % n, idn)
    e = np.full((S, S), 9., np.float32); ex = np.zeros((S, S), np.float32); ey = ex.copy(); nb = idn.copy()
    for j in range(-2, 3):
        for i in range(-2, 3):
            c = ((iy+j) % m)*n+(ix+i) % n; p = P[(iy+j) % m, (ix+i) % n]; dx = ix+i+p[..., 0]-x; dy = (iy+j+p[..., 1]-y)*asp; qx = dx-bx; qy = dy-by; l = np.sqrt(qx*qx+qy*qy); d = np.where((c != idn) & (l > 1e-3), ((dx+bx)*qx+(dy+by)*qy)*.5/np.maximum(l, 1e-3), 9.); k = d < e
            e = np.where(k, d, e); ex = np.where(k, qx/np.maximum(l, 1e-3), ex); ey = np.where(k, qy/np.maximum(l, 1e-3), ey); nb = np.where(k, c, nb)
    return idn, e/n*S, ex, ey, nb, -bx, -by
LX, LY = -.55, -.83                           # painted light comes from upper left
def rock(n, seed, depth=1., line=1.6, crack=.22, sq=1.):   # tone about .5
    i, e, ex, ey, nb, px, py = cells(n, seed, sq=sq); r = np.random.default_rng(seed+50); N = i.max()+1; tilt = r.uniform(-1, 1, (N, 2)); lv = r.uniform(-1, 1, N)
    face = tilt[i, 0]*LX+tilt[i, 1]*LY; t = .5+depth*(.13*face+.05*lv[i]+.16*(tilt[i, 0]*px+tilt[i, 1]*py))
    st = np.stack([brush(seed+11*k, k) for k in range(4)]); t += depth*.07*(np.take_along_axis(st, (i % 4)[None], 0)[0]-.5)+.05*(fbm(24, seed+60, 3)-.5)
    to = ex*LX+ey*LY; w = line*(.6+.9*noise(26, 26, seed+61)); rim = 1-ss(w*.5, w*1.5, e); near = 1-ss(0, 14, e)
    t += depth*(.24*rim*ss(-.1, .7, to)-.13*rim*ss(-.1, .7, -to)+.05*near*to)
    pair = np.random.default_rng(seed+51).random(N*N)[np.minimum(i, nb)*N+np.maximum(i, nb)]; c = (pair < crack)*(1-ss(w*.7, w*2.3, e)); t -= .32*depth*c
    # flakes knocked off: pale patch, dark lip beneath
    f = fbm(9, seed+70, 3); f2 = np.roll(f, (3, 2), (0, 1)); fl = ss(.655, .665, f); t += depth*(.09*fl-.16*np.clip(ss(.655, .665, f2)-fl, 0, 1)); return t
def tone(t, dark, mid, light, warm=None):     # paint is mixed in a few steps, not a smooth ramp
    q = 11; t = np.clip(t, 0, 1); s = np.floor(t*q+(noise(150, 150, 5)-.5)*.9+.5)/q; t = t*.45+s*.55
    a = mix(rgb(dark), rgb(mid), ss(.0, .5, t)); return mix(a, rgb(light), ss(.5, 1., t))
def blocks(rows, cols, seed, pal, mortar):
    r = np.random.default_rng(seed); wob = 4.5; X = xx+(fbm(7, seed+1)-.5)*wob*2/S; Y = yy+(fbm(7, seed+2)-.5)*wob*2/S; row = np.floor(Y*rows).astype(int); xs = X*cols+(row % 2)*.5; col = np.floor(xs).astype(int); fy = Y*rows-row; fx = xs-col; row %= rows; col %= cols
    dl, dr, du, dd = fx/cols*S, (1-fx)/cols*S, fy/rows*S, (1-fy)/rows*S; k = 13; cx = np.maximum(k-np.minimum(dl, dr), 0); cy = np.maximum(k-np.minimum(du, dd), 0); e = np.where((cx > 0) & (cy > 0), k-np.sqrt(cx*cx+cy*cy), np.minimum(np.minimum(dl, dr), np.minimum(du, dd))); e += (noise(40, 40, seed+4)-.5)*5
    v = r.uniform(-1, 1, (rows, cols))[row, col]; h = r.uniform(-1, 1, (rows, cols))[row, col]; t = rock(5, seed+8, .62, 1.2, .10)+.055*v
    up = 1-ss(2, 11, np.minimum(du, dl*1.2)); dn = 1-ss(2, 13, np.minimum(dd, dr*1.2)); t += .19*up*(.5+noise(30, 30, seed+5))-.17*dn
    im = tone(t, *pal)*(1+np.stack([h*.05, h*.0, -h*.06], -1)); m = ss(2.2, 5., e); g = rgb(mortar)*(.55+.6*fbm(30, seed+6, 3))[..., None]
    return mix(g, im, m)
def wood(planks, seed, pal, joints=1, nails=True):
    r = np.random.default_rng(seed); p = np.floor(xx*planks).astype(int); f = xx*planks-p; off = r.random(planks)[p]; n = noise(3, 3, seed)*.0+0; v = (yy+off)
    if joints: j = np.floor(v*joints); fj = v*joints-j; pid = (p*7+j.astype(int) % joints) % 97
    else: fj = np.full_like(xx, .5); pid = p
    lv = np.random.default_rng(seed+1).uniform(-1, 1, 97)[pid]; ph = np.random.default_rng(seed+2).random(97)[pid]
    bend = (noise(5, planks*2, seed+3)-.5)*.42+(noise(11, planks*2, seed+4)-.5)*.12; g = f+bend+ph*3
    # knots push the grain aside
    kn = 0; ring = 0
    for q in range(planks+1):
        a, b, w = r.random(), r.random(), r.uniform(.010, .018); a = (np.floor(a*planks)+.3+.4*r.random())/planks; dx = (xx-a+.5) % 1-.5; dy = ((yy-b+.5) % 1-.5)*.55; d = np.sqrt(dx*dx+dy*dy); g = g+np.exp(-(d/(w*2.4))**2)*.9; kn = np.maximum(kn, 1-ss(w*.45, w*.9, d)); ring = np.maximum(ring, np.exp(-((d-w*1.2)/(w*.35))**2))
    lines = .5+.5*np.cos(g*2*np.pi*5.5); fine = noise(9, 260, seed+5)*.6+noise(20, 420, seed+6)*.4
    t = .52+.10*lv+.17*(ss(.12, .6, lines)-.6)+.20*(fine-.5)+.10*(brush(seed+7, 1)-.5)-.30*kn-.10*ring
    ed = np.minimum(f, 1-f)/planks*S; t += .16*(1-ss(2, 5, np.abs(f/planks*S-4)))-.05*(1-ss(0, 12, (1-f)/planks*S)); gap = 1-ss(1.2, 3., ed+(noise(60, 60, seed+8)-.5)*1.5)
    if joints: ej = np.minimum(fj, 1-fj)/joints*S; gap = np.maximum(gap, 1-ss(1., 2.6, ej)); t += .10*(1-ss(2, 5, np.abs(fj/joints*S-4)))
    im = tone(t, *pal); im = mix(im, rgb(pal[0])*.28, gap)
    if joints and nails:
        for s in (.22, .78): d = np.hypot((f-s)/planks*S, ej-13); im = mix(im, rgb('16100c'), (1-ss(3., 4.2, d))*.85); d2 = np.hypot((f-s)/planks*S+1.1, np.abs(ej-13)+1.); im = mix(im, rgb('a08c78'), (1-ss(.6, 1.6, d2))*.8)
    return im
def star(u, v, n, a, b, turn=0.): r_ = np.hypot(u, v); t = np.arctan2(v, u)+turn; w = np.abs((t*n/(2*np.pi)) % 1-.5)*2; return 1-ss(-.012, .012, r_-(b+(a-b)*w**1.6))
def motif(kind, k, half=True):                # small woven emblems, in offset rows
    y = yy*k; x = xx*k+(np.floor(y) % 2)*.5; u = x % 1-.5; v = y % 1-.5
    if kind == 'sun': return np.maximum(star(u, v, 12, .33, .17), 0)*(1-(np.hypot(u, v) < .135)*(np.hypot(u, v) > .10))
    if kind == 'moon': a = 1-ss(-.012, .012, np.hypot(u, v)-.27); b = 1-ss(-.012, .012, np.hypot(u-.12, v+.04)-.23); return np.maximum(a*(1-b), star(u-.13, v+.03, 5, .11, .045, .3))
    if kind == 'iris':                        # three petals up, two falling, a stem with leaves
        el = lambda cx, cy, a, rx, ry: 1-ss(.86, 1.06, np.sqrt((((u-cx)*math.cos(a)+(v-cy)*math.sin(a))/rx)**2+((-(u-cx)*math.sin(a)+(v-cy)*math.cos(a))/ry)**2)); m = el(0, -.21, 0, .075, .15)
        for s in (-1, 1): m = np.maximum(m, np.maximum(el(s*.13, -.12, s*.75, .055, .13), np.maximum(el(s*.13, .02, -s*1.0, .05, .12), el(s*.10, .27, -s*.45, .03, .17))))
        return np.maximum(m, (np.abs(u) < .014)*(v > 0)*(v < .42))
def cloth(seed, base, motifs=None, k=2, gold='d8b060', amount=.55, weave=.10, sheen=1.):
    n = 128; wv = .5+.5*np.sin(xx*2*np.pi*n+np.pi*(np.floor(yy*n) % 2)); wh = .5+.5*np.sin(yy*2*np.pi*n); t = .5+weave*(wv*.6+wh*.4-.5)+.20*sheen*(fbm(3, seed, 4)-.5)+.09*(brush(seed+2, 2)-.5)+.07*(brush(seed+4, 3)-.5)+.06*(noise(200, 200, seed+5)-.5)
    im = tone(t, *base)
    if motifs: m = motif(motifs, k)*(.72+.45*noise(120, 120, seed+9)); sh = np.roll(motif(motifs, k), (3, 2), (0, 1)); im = im*(1-.28*np.clip(sh-m, 0, 1))[..., None]; im = mix(im, rgb(gold)*(.8+.4*wv)[..., None], np.clip(m, 0, 1)*amount)
    return im
def marble(k, seed, cols, rough=1.):
    x, y = (xx+yy)*k, (xx-yy)*k+k; X, Y = np.floor(x).astype(int), np.floor(y).astype(int); i = (X+Y) % len(cols); fx, fy = x-X, y-Y; h = np.random.default_rng(seed).uniform(-1, 1, 64)[((X % (2*k))*5+(Y % (2*k))*11) % 64]
    n = fbm(4, seed, 5, xx+h*0, yy); a = np.abs(n-.5+.06*h); v = np.exp(-(a*42)**2); n2 = fbm(6, seed+9, 5); v2 = np.exp(-(np.abs(n2-.47)*60)**2); t = .5+.10*h+.42*(fbm(5, seed+3, 5)-.5)+.08*(brush(seed+4, 2+0)-.5)
    e = np.minimum(np.minimum(fx, 1-fx), np.minimum(fy, 1-fy))/k*S*.7; lit = np.minimum(fx, fy)/k*S*.7; im = sum(tone(t, *c)*(i == q)[..., None] for q, c in enumerate(cols)); im = mix(im, np.where((i == 0)[..., None], rgb('c4b496'), rgb('8c7a62')), np.clip(v*.42+v2*.22, 0, 1))
    im = im*(1+.16*(1-ss(3, 7, np.abs(lit-5)))[..., None]); return mix(rgb('2c2620')*np.ones_like(im), im, ss(.8, 2.4, e+(noise(50, 50, seed+6)-.5)*1.6))
def plaster(seed, pal, k=3):
    t = .5+.24*(fbm(4, seed, 5)-.5)+.08*(brush(seed+1, 2)-.5)+.08*(brush(seed+2, 3)-.5); m = motif('iris', k); w = ss(.30, .62, fbm(4, seed+4, 4)); t = t+(.13*m-.10*np.clip(np.roll(m, (2, 2), (0, 1))-m, 0, 1))*w+.03*((xx*k*4) % 1 > .5)*w
    f = fbm(6, seed+8, 5); fl = ss(.765, .773, f); lip = np.clip(ss(.765, .773, np.roll(f, (-4, -3), (0, 1)))-fl, 0, 1); im = tone(t+.10*lip, *pal); under = tone(rock(9, seed+20, .6), '5c4c3c', '8a765e', 'b8a486')
    im = mix(im, under, fl*.8); a = np.abs(fbm(5, seed+12, 5)-.5); c = np.exp(-(a*150)**2)*ss(.52, .66, fbm(3, seed+15, 3)); return im*(1-.45*c)[..., None]
def spines():                                # sixteen book backs, then a strip of page edges and leather
    im = np.zeros((S, S, 3), np.float32); r = np.random.default_rng(4); pal = ['b4582c', '2c4a88', 'e0cca4', '7c2c24', '4c78b4', 'c88838', '54305c', '365c60', '943c20', '203058', 'cc9c5c', '6c8cb8', '5c3420', 'a86850', '3c4c70', 'd8b888']
    W, H = S//8, 320; yp, xp = np.mgrid[0:S, 0:S]; grain = fbm(40, 81, 3); st = brush(82, 1); st2 = brush(83, 0); wear = fbm(14, 84, 4)
    for b in range(16):
        c, w = b % 8, b//8; sl = (slice(w*H, (w+1)*H), slice(c*W, (c+1)*W)); u = (xp[sl]-c*W+.5)/W; v = (yp[sl]-w*H+.5)/H; t = .52+.30*np.exp(-((u-.34)/.16)**2)-.34*ss(.6, 1., u)-.16*(1-ss(0, .16, u))+.16*(grain[sl]-.5)+.12*(st[sl]-.5)
        base = rgb(pal[b]); pale = base.mean() > .55; g = rgb('6c4a24') if pale else rgb('ecc468'); n = [4, 3, 5, 2, 4][b % 5]; bands = [(.10+.80*(i+.0)/(n-1)) for i in range(n)]; gold = np.zeros_like(u)
        for q in bands: d = (v-q)*H; t += .20*np.exp(-((d+3)/2.6)**2)-.24*np.exp(-((d-5)/2.8)**2); gold = np.maximum(gold, (np.abs(np.abs(d)-10) < 1.3)*1.)
        for q in (.03, .97): gold = np.maximum(gold, (np.abs((v-q)*H) < 1.5)*1.)
        lab = np.zeros_like(u); mid = (bands[0]+bands[1])/2; hh = (bands[1]-bands[0])*.30
        if b % 3 != 1: lab = (np.abs(v-mid) < hh)*(np.abs(u-.5) < .42)*1.
        wd = np.random.default_rng(b+60); k = 3+b % 2       # words, as a brush would dash them in
        for i in range(k): q = mid+(i-(k-1)/2)*hh*.52; l = wd.uniform(.16, .30); gold = np.maximum(gold, (np.abs((v-q)*H) < 2.4)*(np.abs(u-.5) < l)*(np.sin(u*95+i*7+b)+np.sin(u*57+b*3) > -.7))
        em = (bands[-2]+bands[-1])/2; U = (u-.5)*W/62; V = (v-em)*H/62; k = b % 4
        if k == 0: gold = np.maximum(gold, star(U, V, 10, .34, .17))
        elif k == 1: gold = np.maximum(gold, (np.hypot(U, V) < .26)*(np.hypot(U-.12, V+.05) > .22))
        elif k == 2: gold = np.maximum(gold, (np.abs(np.abs(U)+np.abs(V)*.7-.24) < .035)*1.+(np.hypot(U, V) < .07))
        else: gold = np.maximum(gold, np.maximum((np.abs(np.hypot(U, V)-.22) < .03), star(U, V, 5, .15, .06))*1.)
        if n > 3: gold = np.maximum(gold, star((u-.5)*W/62, (v-(bands[1]+bands[2])/2)*H/62, 4, .20, .06))
        if lab.any(): base_ = mix(base*np.ones((*u.shape, 3), np.float32), base*.42 if pale or b % 2 else rgb('40140e'), lab); g_ = rgb('ecc468') if pale else g; gg = np.where(lab[..., None] > 0, g_, g)
        else: base_ = base*np.ones((*u.shape, 3), np.float32); gg = g*np.ones_like(base_)
        q = np.floor(np.clip(t, 0, 1)*12+.5)/12; q = .5*q+.5*t; col = base_*(.42+1.15*q)[..., None]; rub = ss(.60, .70, wear[sl])*.5+(1-ss(.0, .05, np.minimum(v, 1-v)))*.35; col = mix(col, base*.5+rgb('d8c0a0')*.5, np.clip(rub, 0, .6)); im[sl] = mix(col, gg*(.55+.9*q)[..., None], gold*(.92-.5*ss(.56, .66, wear[sl])))
    sl = slice(640, S); im[sl] = tone(.55+.34*(noise(1, 330, 90)-.5)+.10*(st2-.5), 'a88c64', 'dcc8a0', 'fbf2dc')[sl]; return im
def picture():                               # the oil painting over the desk: a temple on a headland at sunset
    u, v = xx, yy; b = brush(91, 0); b2 = brush(92, 2); n = fbm(5, 93, 4); t = ss(0, .62, v+.10*(n-.5)+.03*(b-.5)); im = mix(mix(np.ones((S, S, 3), np.float32)*rgb('3c5c9c'), rgb('9cb0d0'), ss(0, .5, t)), rgb('f8b868'), ss(.45, 1, t)); cl = ss(.52, .60, fbm(4, 95, 5, u, v*1.0))*(1-ss(.40, .56, v)); im = mix(im, rgb('f4d8c0')*(.8+.3*b)[..., None], cl*.8)
    d = np.hypot(u-.64, (v-.40)*1.3); im = mix(im, rgb('ffe6a8'), np.exp(-(d/.16)**2)*.8); im = mix(im, rgb('fff6d8'), 1-ss(.058, .064, d+.006*(b-.5))); sea = ss(.600, .606, v+.004*(b-.5)); w = noise(70, 6, 96)*.6+noise(120, 12, 97)*.4; s = mix(np.ones((S, S, 3), np.float32)*rgb('2c4c84'), rgb('5078a8'), ss(.3, .8, w)); s = mix(s, rgb('ffc880'), ss(.48, .7, w+.45*np.exp(-((u-.64)/.09)**2)-.2)*np.exp(-((u-.64)/.15)**2)); im = mix(im, s, sea)
    hill = .60-.15*np.exp(-((u-.22)/.17)**2)-.05*np.exp(-((u-.40)/.10)**2)+.02*(n-.5); h = ss(-.003, .003, v-hill)*(v < .66+.06*(1-ss(.0, .5, u))+.02*(n-.5))*(u < .60); im = mix(im, mix(np.ones((S, S, 3), np.float32)*rgb('4c5840'), rgb('a88c54'), ss(.4, .8, b2*.6+n*.4)), h)
    X = (u-.22)/.105; Y = (v-.452)/.105; tem = (np.abs(X) < 1)*(Y < 0)*(Y > -.72); col = np.abs((X*3.5+.5) % 1-.5) < .26; ent = (np.abs(X) < 1.08)*(np.abs(Y+.76) < .07); st = (np.abs(X) < 1.12)*(np.abs(Y-.02) < .06); ped = (Y < -.82)*(Y > -1.25+.42*np.abs(X))*(np.abs(X) < 1.08); im = mix(im, rgb('5c4c58'), tem*.9); im = mix(im, np.where((X > .1)[..., None], rgb('fff0d0'), rgb('e0c8b0'))*(.86+.2*b)[..., None], np.clip(tem*col+ent+st+ped, 0, 1)*1.)
    for cx, cy, a in ((.42, .575, .075), (.46, .585, .055), (.06, .60, .09)): q = np.hypot((u-cx)/.013, (v-cy+a)/a); im = mix(im, rgb('28382c')*(.8+.5*b)[..., None], 1-ss(.9, 1.02, q+.12*(noise(60, 60, 98)-.5)))
    for cx, cy, z in ((.80, .66, .05), (.90, .622, .024)): X = (u-cx)/z; Y = (v-cy)/z; im = mix(im, rgb('fff4dc'), ((Y < 0)*(Y > -1.7+1.7*np.abs(X-.1))*(X > -.75))*1.); im = mix(im, rgb('54301c'), ((np.abs(X) < 1-Y*1.2)*(Y > .04)*(Y < .3))*1.)
    im = im*(.90+.2*brush(99, 1))[..., None]*(1-.35*ss(.35, .75, np.hypot(u-.5, v-.5)))[..., None]; return im
def leaf_(im, al, cx, cy, ang, L, W, tone_, rib=.10, point=1.5, wrap=True, rim=.10):
    """one painted leaf or blade, from (cx, cy) outward: im holds tone, al holds cover"""
    h, w = im.shape; c, s_ = math.cos(ang), math.sin(ang); mx, my = cx+c*L/2, cy+s_*L/2; R = L/2+W+2; ys = np.arange(int(my-R), int(my+R)+1); xs = np.arange(int(mx-R), int(mx+R)+1)
    if not wrap: ys = ys[(ys >= 0) & (ys < h)]; xs = xs[(xs >= 0) & (xs < w)]
    if not len(ys) or not len(xs): return
    X, Y = np.meshgrid(xs, ys); u = ((X-cx)*c+(Y-cy)*s_)/L; v = (-(X-cx)*s_+(Y-cy)*c)/W; k = np.clip(u, 0, 1); half = np.sin(np.pi*k**(.62 if point > 1 else .8))**.8*(1-k*.25); q = half-np.abs(v); m = np.clip(q*W+.5, 0, 1)*((u > 0) & (u < 1)); iy, ix = np.ix_(ys % h, xs % w)
    side = np.where((v*c+0*s_ if abs(c) > .1 else v) > 0, -1., 1.); t = tone_+.05*side+rib*(np.abs(v) < .12)*(u > .08)*(u < .85)+.10*(k-.5)-rim*(q*W < 1.3); im[iy, ix] = im[iy, ix]*(1-m)+t*m; al[iy, ix] = np.maximum(al[iy, ix], m)
def lawn():                                  # seen from above: short real turf. thousands of fine blades, clover, dead leaves, soil between
    r = np.random.default_rng(300); big = fbm(3, 301, 3); t = (.20+.10*(noise(200, 200, 303)-.5)+.10*(noise(60, 60, 304)-.5)).astype(np.float32); al = np.zeros_like(t); soil = np.zeros_like(t); sa = np.zeros_like(t); dead = np.zeros_like(t); da = np.zeros_like(t)
    for i in range(11000):
        x, y = r.uniform(0, S, 2); b = big[int(y), int(x)]; a = r.uniform(0, 2*PI_); u = i/11000; leaf_(t, al, x, y, a, r.uniform(12, 27), r.uniform(1.0, 1.9), .25+.27*u+.22*(b-.5)+.07*(-math.sin(a)*.8-math.cos(a)*.5)+r.uniform(-.08, .08), 0, 1.5, True, .02)
        if i % 13 == 0 and b < .56 and u > .45:
            z = r.uniform(4.5, 7.5); c = r.uniform(0, 6); q = r.uniform(.44, .60)
            for j in range(3): leaf_(t, al, x, y, c+j*2*PI_/3, z*1.5, z*.62, q+.05*(j-1), .08, .7, True, .06)
        if i % 170 == 0: z = r.uniform(12, 22); q = r.uniform(.36, .62); leaf_(t, al, x+2, y+2, a, z, z*.27, .14, 0, 1.5, True, 0); leaf_(t, al, x, y, a, z, z*.27, q, .08, 1.5, True, .07); leaf_(dead, da, x, y, a, z, z*.27, 1, 0, 1.5, True, 0)
    g = tone(t, '2c4028', '558044', 'a4bc72'); brown = tone(t, '40301f', '8a6a42', 'c8a468'); return mix(g, brown, np.maximum(dead, .32*(1-ss(.16, .27, t))))
PI_ = math.pi
def hedge():                                 # clipped leaf wall: small leaves in shallow layers, dark gaps, bits of twig
    r = np.random.default_rng(310); t = np.full((S, S), .13, np.float32); al = np.zeros_like(t); lum = fbm(5, 311, 3)
    for lay in range(4):
        for i in range(2600): x, y = r.uniform(0, S, 2); a = r.uniform(0, 2*PI_); leaf_(t, al, x, y, a, r.uniform(13, 22), r.uniform(3.4, 5.4), .24+lay*.075+.20*(lum[int(y), int(x)]-.5)+.09*(-math.sin(a)*.5-math.cos(a)*.3)+r.uniform(-.07, .07), .05, 1.5, True, .06)
    return tone(t, '232e26', '4a6038', 'a2a868')
def bark():
    r = np.random.default_rng(320); g = xx*9+(noise(4, 9, 321)-.5)*1.6+(noise(9, 18, 322)-.5)*.5; f = np.abs((g % 1)-.5)*2; gap = 1-ss(.06, .30, f+.5*(noise(5, 14, 323)-.4)); t = .55+.16*(np.sin(g*2*np.pi)*.5)+.16*(brush(324, 1)-.5)+.12*(fbm(5, 325, 4)-.5)-.38*gap; h = np.roll(gap, 4, 1); return tone(t+.16*np.clip(h-gap, 0, 1), '20161c', '6c5040', 'c09c74')
def sand():
    r = np.random.default_rng(330); t = .55+.18*(fbm(4, 331, 4)-.5)+.07*(brush(332, 0)-.5)+.05*(noise(230, 230, 333)-.5); al = np.zeros_like(t); t = t.astype(np.float32)
    for i in range(90): x, y = r.uniform(0, S, 2); q = r.uniform(3, 9); leaf_(t, al, x+1.5, y+2.5, .1, q*2, q*.7, .22, 0, .5); leaf_(t, al, x, y, .1, q*2, q*.7, r.uniform(.5, .8), 0, .5, True, .12)
    return tone(t, '9c8058', 'd8bc8c', 'f8e8c0')
def dabs():                                  # eight cut-out brush shapes: red = tone, alpha = cover
    r = np.random.default_rng(340); C = 256; O = np.zeros((C*2, C*4, 4), np.float32)
    for k in range(8):
        t = np.zeros((C, C), np.float32); al = np.zeros_like(t); q = lambda *a, **b: leaf_(t, al, *a, wrap=False, **b)
        if k < 3:                                # rounded clump: leaves fan out from the middle, back row first
            lob = [(128+r.uniform(-34, 34), 120+r.uniform(-26, 30), r.uniform(30, 48)) for _ in range(6)]
            for lay in range(5):
                for i in range((46, 40, 34, 26, 16)[lay]):
                    cx, cy, R = lob[r.integers(6)]; R *= (1.35, 1.1, .85, .6, .4)[lay]; a = r.uniform(0, 2*PI_); up = -lay*5+8; x, y = cx+math.cos(a)*R*.8, cy+math.sin(a)*R*.62+up; way = a*.0+math.atan2(math.sin(a)*.8+.25, math.cos(a))+r.uniform(-.8, .8)
                    q(x, y, way, r.uniform(24, 40), r.uniform(8, 12.5), .24+lay*.105+.12*(-math.sin(a)*.8-math.cos(a)*.4)+.10*(128-y)/90+r.uniform(-.07, .07))
        elif k == 3:                             # blossom: five-petal rounds
            for i in range(74):
                a, R = r.uniform(0, 2*PI_), math.sqrt(r.random())*92; x, y = 128+math.cos(a)*R, 128+math.sin(a)*R*.88; z = r.uniform(11, 17); b = .42+.0035*i+.18*(-math.sin(a)*R/88)+r.uniform(-.08, .08)
                for j in range(5): q(x, y, j*2*PI_/5+i, z*1.25, z*.52, b+.05*(j % 2), rib=.04, rim=.07)
                q(x-3, y, 0, 6, 3, .16, rib=0)
        elif k == 4:                             # ivy: broad pointed leaves, tips hanging
            for i in range(22): x = r.uniform(62, 194); y = 24+i*7.6; q(x, y, PI_/2+(x-128)*.006*-1+r.uniform(-.6, .6), r.uniform(44, 62), r.uniform(17, 23), .34+.012*i*r.uniform(.6, 1.3)+r.uniform(-.09, .12))
        elif k == 5:                             # willow: long narrow leaves, all falling
            for i in range(40): x = r.uniform(84, 172); y = 4+i*4.3; q(x, y, PI_/2+(x-128)*-.008+r.uniform(-.35, .35), r.uniform(56, 84), r.uniform(6, 9), .36+.006*i+r.uniform(-.10, .12))
        elif k == 6:                             # fern frond, growing upward
            for i in range(19): u = i/18; y = 236-u*216; L = 8+96*(1-u)**.75*min(1, .45+u*3); [q(128, y, -PI_/2+s*(1.32-u*.75), L, max(4.5, 8.5-u*4), .40+.30*u+(.07 if s < 0 else -.05)+r.uniform(-.03, .03)) for s in (-1, 1)]
            q(128, 252, -PI_/2, 240, 3.5, .74, rib=0)
        else:                                    # grass: a fan of broad blades
            for i in range(17): f = r.uniform(-1, 1); d = i/17; q(128+f*9, 250-abs(f)*5, -PI_/2+f*1.0, (240-abs(f)*105)*r.uniform(.62, 1.), r.uniform(6.5, 9.5), .24+.44*d+r.uniform(-.08, .08), rib=.08)
        v = O[(k//4)*C:(k//4+1)*C, (k % 4)*C:(k % 4+1)*C]; st = brush(350+k, k % 4)[:C, :C]*.5+brush(360+k, 2)[:C, :C]*.5; v[..., 0] = v[..., 1] = v[..., 2] = np.clip(np.where(al > .02, t/np.maximum(al, .02)*1., .4)+.10*(st-.5), 0, 1); v[..., 3] = al
    return O
def sprays():                                # eight leafy twigs, 512 dots each: red = tone, green = each leaf's own number, blue = twig, alpha = cover
    C = 512; O = np.zeros((C*2, C*4, 4), np.float32)
    for k in range(8):
        r = np.random.default_rng(700+k); t = np.zeros((C, C), np.float32); al = np.zeros_like(t); d = np.zeros_like(t); da = np.zeros_like(t); tw = np.zeros_like(t); ta = np.zeros_like(t)
        def leaf(x, y, a, L, W, b, rib=.07, rim=.05, point=1.5):
            L *= 1; leaf_(t, al, x, y, a, L, W, b, rib, point, False, rim); leaf_(d, da, x, y, a, L, W, r.random(), 0, point, False, 0); leaf_(tw, ta, x, y, a, L, W, 0, 0, point, False, 0)
        def stem(p, q, w, b=.30):
            a = math.atan2(q[1]-p[1], q[0]-p[0]); L = math.hypot(q[0]-p[0], q[1]-p[1])
            for i in range(max(2, int(L/3))): x = p[0]+(q[0]-p[0])*i*3/L; y = p[1]+(q[1]-p[1])*i*3/L; leaf_(t, al, x-w, y, a, w*3.2, w, b, 0, 1.5, False, .03); leaf_(tw, ta, x-w, y, a, w*3.2, w, 1, 0, 1.5, False, 0)
        up = -PI_/2
        if k < 6:                                # main twig from the bottom middle, bending; side twigs; leaves in rough pairs, back row dark, front row light
            bend = r.uniform(.25, .6)*(1 if k % 2 else -1); path = [(256., 506.)]; a = up-bend*.6
            for i in range(24): a += bend/16+r.normal()*.05; path.append((path[-1][0]+math.cos(a)*18.5, path[-1][1]+math.sin(a)*18.5))
            twigs = [(path, 3.2)]
            for i in range(3, 22, 2 if k < 4 else 3):
                s_ = 1 if (i//2) % 2 else -1; b = math.atan2(path[i+1][1]-path[i][1], path[i+1][0]-path[i][0])+s_*r.uniform(.5, 1.0); q = [path[i]]
                for j in range(int(r.integers(6, 11)*(1-.45*i/24)*1.25)): b += -s_*.05+r.normal()*.07; q.append((q[-1][0]+math.cos(b)*15, q[-1][1]+math.sin(b)*15))
                twigs.append((q, 1.9))
            for lay in range(3):
                if lay == 1: [stem(q[i], q[i+1], w*(1-.6*i/len(q)), .34) for q, w in twigs for i in range(len(q)-1)]
                for q, w in twigs:
                    for i in range(1, len(q)):
                        b = math.atan2(q[i][1]-q[i-1][1], q[i][0]-q[i-1][0]); e = .55+.45*i/len(q)
                        for s_ in (-1, 1):
                            if r.random() < (.12, .10, .45)[lay]: continue
                            x, y = q[i][0]+r.uniform(-5, 5), q[i][1]+r.uniform(-5, 5); w_ = b+s_*r.uniform(.25, 1.25)+(.12 if math.cos(b) > 0 else -.12); base = (.20, .42, .60)[lay]+.14*(-math.sin(w_)*.7-math.cos(w_)*.45)+.10*(256-y)/256+r.uniform(-.09, .09)
                            if k < 4 or lay == 0 or r.random() < .16: leaf(x, y, w_, r.uniform(30, 54)*(1.12-.3*e), r.uniform(4.2, 7.4), base-(.10 if k > 3 else 0))
                        if k > 3 and lay > 0:         # blossom: small loose five-petal flowers, half of them turned away
                            for _ in range(3 if lay == 1 else 2):
                                x, y = q[i][0]+r.normal()*15, q[i][1]+r.normal()*15; z = r.uniform(8, 14); f = r.uniform(.45, 1.); c0 = r.uniform(0, 2*PI_); base = (.50, .68)[lay-1]+.16*(256-y)/256+r.uniform(-.12, .10)
                                for j in range(5): p = c0+j*2*PI_/5; leaf(x, y, math.atan2(math.sin(p)*f, math.cos(p)), z*(.6+.4*abs(math.cos(p)) if f < .8 else 1), z*.42, base+.06*(j % 2)-.05*math.sin(p), .02, .05)
                                leaf(x-2, y, 0, 4.5, 2.2, .22, 0, 0)
        elif k == 6:                             # cypress plume: a feather of fine scales sweeping upward
            for lay in range(3):
                for i in range((34, 44, 40)[lay]):
                    u = (i+r.random())/44; x0 = 256+r.normal()*7; y0 = 505-u*400; s_ = 1 if i % 2 else -1; a = up+s_*(r.uniform(.25, .75)*(1.05-u*.6)); L = (190-120*u)*r.uniform(.65, 1.05); x, y = x0, y0; n = int(L/7)
                    for j in range(n):
                        a += -s_*.030; x += math.cos(a)*7; y += math.sin(a)*7; b = (.18, .40, .58)[lay]+.16*j/n+.06*(-s_)+r.uniform(-.07, .07)
                        for m in (-1, 1): leaf(x, y, a+m*r.uniform(.25, .75), r.uniform(15, 24)*(1.15-.5*j/n), r.uniform(2.6, 4.2), b, .03, .03)
        else:                                    # a thin open twig for the outside edge: few leaves, much sky
            for m in range(5):
                a = up+(m-2)*.32+r.normal()*.08; p = (256+(m-2)*5., 505.); n = int(r.integers(18, 28)*(1-.1*abs(m-2)))
                for i in range(n):
                    a += (m-2)*.012+r.normal()*.05; q = (p[0]+math.cos(a)*16, p[1]+math.sin(a)*16); stem(p, q, 2.3*(1-.7*i/n), .33); p = q
                    if i > 3:
                        for s_ in (-1, 1):
                            if r.random() < .72: leaf(p[0], p[1], a+s_*r.uniform(.3, 1.1), r.uniform(26, 46), r.uniform(3.6, 6.), .46+.16*(i/n)+.10*(-s_)+r.uniform(-.14, .14))
        v = O[(k//4)*C:(k//4+1)*C, (k % 4)*C:(k % 4+1)*C]; st = brush(750+k, 2)[:C, :C]*.6+brush(760+k, 3)[:C, :C]*.4; m = np.maximum(al, .02)
        v[..., 0] = np.clip(t+.13*(st-.5), 0, 1); v[..., 1] = d; v[..., 2] = tw; v[..., 3] = al*(1-.0*st)
    return O
def bushes():                                # clumps for bushes and hedges, 512 dots each: leaf 3, blossom 3, ivy 1, willow 1, in the same hand
    C = 512; O = np.zeros((C*2, C*4, 4), np.float32)
    for k in range(8):
        r = np.random.default_rng(800+k); t = np.zeros((C, C), np.float32); al = np.zeros_like(t); q = lambda x, y, a, L, W, b, rib=.07, rim=.05: leaf_(t, al, x, y, a, L, W, b, rib, 1.5, False, rim)
        if k < 4:
            tips = [(256+math.cos(a)*r.uniform(70, 150), 250+math.sin(a)*r.uniform(60, 125)) for a in np.arange(17)*2*PI_/17+r.uniform(-.15, .15, 17)]+[(256+r.normal()*60, 240+r.normal()*48) for _ in range(12)]
            for lay in range(5):
                for (cx, cy) in tips:
                    out = math.atan2(cy-256, cx-256)
                    for i in range((34, 32, 28, 22, 14)[lay]):
                        a = r.uniform(0, 2*PI_); R = r.uniform(4, 44)*(1.2, 1.05, .9, .75, .6)[lay]; x, y = cx+math.cos(a)*R, cy+math.sin(a)*R*.85-lay*4+8; w_ = math.atan2(math.sin(a)*.8+math.sin(out)*.7-.25, math.cos(a)*.8+math.cos(out)*.7)+r.normal()*.35
                        base = .25+lay*.080+.11*(-math.sin(w_)*.75-math.cos(w_)*.4)+.07*(256-y)/170+r.uniform(-.11, .11)
                        if k == 3 and lay > 1:
                            z = r.uniform(9, 15); c0 = r.uniform(0, 6); [q(x, y, c0+j*2*PI_/5, z, z*.44, base+.12+.05*(j % 2), .02) for j in range(5)]; q(x-2, y, 0, 5, 2.4, .2, 0, 0)
                        else: q(x, y, w_, r.uniform(16, 28), r.uniform(3.4, 5.6), base)
        elif k == 4:                             # ivy: many small pointed leaves of mixed size on trailing stems
            for s_ in range(5):
                x = 150+s_*54+r.uniform(-12, 12); y = 8; n = int(r.integers(26, 38))
                for i in range(n):
                    x += r.normal()*5; y += 13; L = r.uniform(24, 46)*(1.05-.4*i/n); a = PI_/2+r.uniform(-1.25, 1.25); b = .36+.10*math.cos(a)*-1+.006*i+r.uniform(-.14, .15); q(x, y, a, L, L*.36, b); q(x, y, a-.75, L*.62, L*.20, b-.04, .04); q(x, y, a+.75, L*.62, L*.20, b+.05, .04)
        elif k == 5:                             # willow: fine hanging leaves
            for s_ in range(7):
                x = 160+s_*32+r.uniform(-9, 9); y = 4
                for i in range(int(r.integers(26, 40))): x += r.normal()*3; y += 12; m = 1 if i % 2 else -1; q(x, y, PI_/2+m*r.uniform(.15, .6), r.uniform(46, 78), r.uniform(4, 6.4), .36+.007*i+.06*m+r.uniform(-.12, .13))
        else:                                    # fern and grass stay as they were, at twice the size
            for i in range(26 if k == 6 else 26):
                if k == 6:
                    u = i/25; y = 476-u*436; L = 16+192*(1-u)**.75*min(1, .45+u*3)
                    for m in (-1, 1):
                        a = -PI_/2+m*(1.32-u*.75); q(256, y, a, L, 5, .42+.26*u, 0); n = int(L/15)
                        for j in range(1, n): f = j/n; q(256+math.cos(a)*L*f, y+math.sin(a)*L*f, a-m*.55, 26*(1-f*.6), 5, .40+.30*u+.07*(-m)+r.uniform(-.05, .05), .03); q(256+math.cos(a)*L*f, y+math.sin(a)*L*f, a+m*.75, 24*(1-f*.6), 4.5, .33+.28*u+r.uniform(-.05, .05), .03)
                else: f = r.uniform(-1, 1); q(256+f*18, 500-abs(f)*10, -PI_/2+f*1.0, (480-abs(f)*210)*r.uniform(.6, 1.), r.uniform(9, 16), .24+.44*i/26+r.uniform(-.08, .08), .08)
        v = O[(k//4)*C:(k//4+1)*C, (k % 4)*C:(k % 4+1)*C]; st = brush(850+k, k % 4)[:C, :C]*.5+brush(860+k, 2)[:C, :C]*.5; v[..., 0] = v[..., 1] = v[..., 2] = np.clip(np.where(al > .02, t, .4)+.11*(st-.5), 0, 1); v[..., 3] = al
    return O
def mass():                                  # four cut-outs, 1024 dots each: two boughs of small leaves on twigs, one reaching spray, one of blossom. red tone, green leaf's own number, blue twig
    C = 1024; O = np.zeros((C, C*4, 4), np.float32)
    for k in range(4):
        r = np.random.default_rng(930+k); t = np.zeros((C, C), np.float32); al = np.zeros_like(t); d = np.zeros_like(t); da = np.zeros_like(t); tw = np.zeros_like(t); ta = np.zeros_like(t)
        def leaf(x, y, a, L, W, b, rib=.05, rim=.05): leaf_(t, al, x, y, a, L, W, b, rib, 1.5, False, rim); leaf_(d, da, x, y, a, L, W, r.random(), 0, 1.5, False, 0); leaf_(tw, ta, x, y, a, L, W, 0, 0, 1.5, False, 0)
        def stem(q, w):
            for i in range(len(q)-1): a = math.atan2(q[i+1][1]-q[i][1], q[i+1][0]-q[i][0]); L = math.hypot(q[i+1][0]-q[i][0], q[i+1][1]-q[i][1]); u = 1-.65*i/len(q); leaf_(t, al, q[i][0], q[i][1], a, L*1.8, w*u, .34, 0, 1.5, False, .03); leaf_(tw, ta, q[i][0], q[i][1], a, L*1.8, w*u, 1, 0, 1.5, False, 0)
        def walk(x, y, a, n, st, turn): q = [(x, y)]; [(q.append((q[-1][0]+math.cos(a+turn*i)*st, q[-1][1]+math.sin(a+turn*i)*st))) for i in range(n)]; return q
        twigs = []
        if k == 2:                               # a spray reaching up and out of the crown: twigs seen, sky between
            for f in np.linspace(-1, 1, 7): m = walk(512+f*20, 1000, -PI_/2+f*.75+r.normal()*.06, int(r.integers(26, 34)*(1-.25*abs(f))), 27, f*.012); twigs.append((m, 3.6)); [twigs.append((walk(*m[i], -PI_/2+f*.75+(1 if i % 2 else -1)*r.uniform(.45, .9), int(r.integers(4, 9)), 22, 0), 2.2)) for i in range(7, len(m)-2, 3)]
        else:                                    # boughs: twigs run from the middle every way, thinning toward a feathered rim
            for a in np.arange(26)*2*PI_/26+r.uniform(-.1, .1, 26):
                R = r.uniform(.74, 1.06)*(1-.16*math.sin(a)); m = walk(512+math.cos(a)*6, 520+math.sin(a)*6, a, int(17*R), 26, r.uniform(-.02, .02)); twigs.append((m, 3.0)); [twigs.append((walk(*m[i], a+(1 if i % 2 else -1)*r.uniform(.5, 1.05), int(r.integers(3, 7)), 21, 0), 1.9)) for i in range(3, len(m)-1, 2)]
        for lay in range(4):
            if lay == 2: [stem(q, w) for q, w in twigs]
            for q, w in twigs:
                for i in range(1, len(q)):
                    b = math.atan2(q[i][1]-q[i-1][1], q[i][0]-q[i-1][0]); far = math.hypot(q[i][0]-512, q[i][1]-512)/420
                    for s_ in (-1, 1):
                        if r.random() < ((.05, .10, .22, .50)[lay] if k != 2 else (.55, .35, .30, .5)[lay])+.12*far: continue
                        x, y = q[i][0]+r.normal()*7, q[i][1]+r.normal()*7; w_ = b+s_*r.uniform(.3, 1.3); base = (.24, .40, .52, .62)[lay]+.10*(-math.sin(w_)*.7-math.cos(w_)*.45)+r.uniform(-.09, .09)
                        if k == 3 and lay > 0 and r.random() < .74:
                            for _ in range(2):
                                x2, y2 = x+r.normal()*11, y+r.normal()*11; z = r.uniform(9, 14); f = r.uniform(.5, 1); c0 = r.uniform(0, 6)
                                for j in range(5): p = c0+j*2*PI_/5; leaf(x2, y2, math.atan2(math.sin(p)*f, math.cos(p)), z, z*.42, base+.12+.05*(j % 2)-.05*math.sin(p), .0, .05)
                                leaf(x2-2, y2, 0, 5, 2.4, .26, 0, 0)
                        else: leaf(x, y, w_, r.uniform(26, 44)*(1.05-.2*far), r.uniform(5.2, 8.6), base-(.12 if k == 3 else 0))
        v = O[:, k*C:(k+1)*C]; v[..., 0] = np.clip(t, 0, 1); v[..., 1] = d; v[..., 2] = tw; v[..., 3] = al
    return O
def boughs():                                # four cut-outs, 1024 dots each: two leafy branches growing up from the foot, a curtain of hanging strands, a cypress plume. red tone, green leaf's own number, blue twig
    C = 1024; O = np.zeros((C, C*4, 4), np.float32)
    for k in range(4):
        r = np.random.default_rng(1200+k); t = np.zeros((C, C), np.float32); al = np.zeros_like(t); d = np.zeros_like(t); da = np.zeros_like(t); tw = np.zeros_like(t); ta = np.zeros_like(t)
        def leaf(x, y, a, L, W, b, rib=.07, rim=.07): leaf_(t, al, x, y, a, L, W, b, rib, 1.5, False, rim); leaf_(d, da, x, y, a, L, W, r.random(), 0, 1.5, False, 0); leaf_(tw, ta, x, y, a, L, W, 0, 0, 1.5, False, 0)
        def stem(q, w):
            for i in range(len(q)-1): a = math.atan2(q[i+1][1]-q[i][1], q[i+1][0]-q[i][0]); L = math.hypot(q[i+1][0]-q[i][0], q[i+1][1]-q[i][1]); u = 1-.6*i/len(q); leaf_(t, al, q[i][0], q[i][1], a, L*1.9, w*u, .36, 0, 1.5, False, .03); leaf_(tw, ta, q[i][0], q[i][1], a, L*1.9, w*u, 1, 0, 1.5, False, 0)
        def walk(x, y, a, L, turn, st=20):
            q = [(x, y)]
            for i in range(max(2, int(L/st))): q.append((q[-1][0]+math.cos(a+turn*i)*st, q[-1][1]+math.sin(a+turn*i)*st))
            return q
        if k < 2:                                # one main shoot, side shoots left and right with air between them, smaller ones on those
            main = walk(512, 1015, -PI_/2+(-.05, .06)[k], 900, (.004, -.005)[k]); twigs = [(main, 7.0)]
            for j in range(11):
                i = 5+int(j*3.4); sd = 1 if (j+k) % 2 else -1
                if i >= len(main)-2: break
                f = i/len(main); m = walk(*main[i], -PI_/2+sd*r.uniform(.72, 1.02), r.uniform(330, 440)*(1.05-.75*f)*(.75+.5*min(1, f*3)), -sd*r.uniform(.008, .03)); twigs.append((m, 4.4))
                for z in range(4, len(m)-1, 4): s2 = 1 if (z//4) % 2 else -1; twigs.append((walk(*m[z], math.atan2(m[z][1]-m[z-1][1], m[z][0]-m[z-1][0])+s2*r.uniform(.55, .9), r.uniform(70, 130), 0), 2.8))
            order = [(q, w, 0) for q, w in twigs]
            for lay in range(3):
                if lay == 1: [stem(q, w) for q, w in twigs]
                for q, w, _ in order:
                    for i in range(1, len(q)):
                        if w > 6 and i < 12: continue
                        b = math.atan2(q[i][1]-q[i-1][1], q[i][0]-q[i-1][0])
                        for s_ in (-1, 1):
                            if r.random() < (.62, .45, .60)[lay]: continue
                            w_ = b+s_*r.uniform(.35, 1.15); L = r.uniform(36, 58); base = (.26, .44, .58)[lay]+.07*(-math.sin(w_)*.7-math.cos(w_)*.5)+r.uniform(-.09, .09); leaf(q[i][0]+r.normal()*4, q[i][1]+r.normal()*4, w_, L, L*r.uniform(.19, .25), base)
                        if i == len(q)-1 and lay == 2: leaf(q[i][0], q[i][1], b, 50, 11, .62)
        elif k == 2:                             # strands of unlike length, long narrow leaves pointing down
            xs = np.linspace(70, 954, 15)+r.uniform(-22, 22, 15); st = [walk(x, 8, PI_/2+r.uniform(-.05, .05), r.uniform(430, 960), r.uniform(-.006, .006)) for x in xs]
            for lay in range(2):
                for q in st[lay::2]:
                    stem(q, 3.4)
                    for i in range(1, len(q)):
                        b = math.atan2(q[i][1]-q[i-1][1], q[i][0]-q[i-1][0]); f = i/len(q)
                        for s_ in (-1, 1):
                            if r.random() < .22: continue
                            w_ = b+s_*r.uniform(.22, .75); L = r.uniform(36, 62)*(1.1-.45*f); leaf(q[i][0], q[i][1], w_, L, L*.14+1.2, (.38, .54)[lay]+r.uniform(-.10, .10)-.06*math.cos(w_))
        else:                                    # plume: tight sprigs laid like scales, each a few small green fingers
            for i in range(1500):
                u = i/1500; y = 90+880*(1-(1-u)**1.0)*1.0; y = 1000-(y-60); wd = 330*math.sin(PI_*min(1, .10+.88*(1000-y)/960))**.7; x = 512+r.uniform(-1, 1)*wd*(1-.0*u); out = (x-512)/330
                a = -PI_/2+out*.55+r.normal()*.13; b = .34+.22*r.random()+.10*(1-abs(out)); z = r.uniform(34, 62)
                for j in (-1, 1, 0): leaf(x, y, a+j*.34, z*(1 if j == 0 else .72), 5.4, b+(.07 if j == 0 else -.03), .05, .06)
        v = O[:, k*C:(k+1)*C]; v[..., 0] = np.clip(t, 0, 1); v[..., 1] = d; v[..., 2] = tw; v[..., 3] = al
    return O
def rind():                                  # old bark: long plates parted by deep cracks, fine flaking grain, pale lichen. red tone, green lichen, blue crack
    near = lambda g, w: 1-ss(w*.35, w, np.abs((g % 1)-.5)*2)      # two families of wandering cracks that cross, so the plates between them are long and pointed
    w1, w2 = (fbm(3, 960, 3)-.5)*5.5, (fbm(3, 961, 3)-.5)*5.5; wide = .20+.34*noise(7, 9, 962); g1, g2 = xx*13+w1, xx*11+w2; c1 = near(g1, wide)*ss(.30, .52, noise(9, 13, 971)); c2 = near(g2, wide*.8)*ss(.36, .56, noise(8, 12, 972)); crack = np.maximum(c1, c2)
    lip = np.roll(crack, (3, 5), (0, 1))-np.roll(crack, (-2, -4), (0, 1)); grain = noise(26, 210, 963)-.5; flake = noise(90, 70, 964)-.5; fine = noise(300, 300, 965)-.5; plate = noise(10, 26, 966)-.5
    split = near(yy*17+(noise(11, 14, 967)-.5)*5, .13)*ss(.50, .62, noise(12, 20, 968)); t = .56+.20*plate+.20*grain+.13*flake+.10*fine+.16*lip-.36*crack-.13*split
    lich = ss(.54, .66, fbm(7, 969, 4))*ss(.35, .70, fbm(40, 970, 3)); return np.dstack([np.clip(t+.10*lich, 0, 1), lich, crack])
def grit():                                  # wear for stone, laid over any wall in metres: red grain and pits, green rain streaks, blue hairline cracks, alpha blotches
    fine = noise(330, 330, 980)*.5+noise(170, 170, 981)*.3+noise(80, 80, 982)*.2; r = np.random.default_rng(983); t = .5+(fine-.5)*1.3; al = np.zeros((S, S), np.float32); t = t.astype(np.float32)
    for _ in range(420): x, y = r.uniform(0, S, 2); q = r.uniform(1.6, 5.5); leaf_(t, al, x+q*.4, y+q*.4, .3, q*2.2, q*.9, .72, 0, .5, True, 0); leaf_(t, al, x, y, .3, q*2, q*.8, r.uniform(.10, .26), 0, .5, True, 0)
    col = noise(2, 54, 984)*.55+noise(3, 130, 985)*.45; st = ss(.50, .74, col)*(.45+.55*noise(5, 20, 986)); lines = np.zeros((S, S), np.float32)
    for n, sd in ((3, 987), (6, 988)): e = cells(n, sd, wob=.16)[1]; lines = np.maximum(lines, (1-ss(.5, 2.0, e))*ss(.50, .60, noise(4, 4, sd+5)))
    return np.dstack([np.clip(t, 0, 1), st, lines, fbm(4, 990, 5)])
STONE = ('6c5a46', 'ab987e', 'eadcc2')
DO = {
 'sprays': sprays, 'bushes': bushes, 'mass': mass, 'boughs': boughs, 'rind': rind, 'grit': grit,
 'stone': lambda: blocks(4, 2, 1, STONE, '4a3e30'), 'trim': lambda: tone(rock(5, 4, .75, 1.3, .12), '6e5c48', 'b8a68a', 'f2e6cc'), 'vault': lambda: tone(rock(5, 25, .75, 1.3, .16), '64543f', 'a8967c', 'e0d0b2'),
 'statue': lambda: tone(rock(4, 33, 1.0, 1.8, .22), '5a5752', 'a5a099', 'f0ebe0'), 'marble': lambda: marble(2, 6, [('4e463c', '7c7468', 'a89c8a'), ('a4967c', 'd8ccb6', 'f6eedc')]),
 'wood': lambda: wood(4, 3, ('40240f', '8a5630', 'c88c50')), 'dark': lambda: wood(4, 13, ('1e1006', '55341a', '94602e')), 'plank': lambda: wood(4, 23, ('3a2c20', '7c6148', 'b89a74')), 'floorw': lambda: wood(5, 29, ('382818', '785638', 'b08a5c'), 2),
 'fabric': lambda: cloth(8, ('6a301a', 'b06a44', 'e09c66'), 'sun', 3, 'f0c070', .34), 'fabric2': lambda: cloth(9, ('1c2f58', '466aa0', '7c9ccc'), 'moon', 3, 'd8d0c0', .30), 'linen': lambda: cloth(10, ('b8a48e', 'ecdcca', 'fffaf0'), 'iris', 3, 'c8a878', .20, .13),
 'velvet': lambda: cloth(18, ('3a0c0c', '8a2420', 'c84c38'), 'sun', 2, 'c88c40', .30, .05, 1.6), 'seat': lambda: cloth(19, ('14264c', '305890', '5c86bc'), 'moon', 4, 'a8b4c8', .30, .06, 1.4), 'spines': spines, 'grass': lawn, 'hedge': hedge, 'bark': bark, 'sand': sand, 'path': lambda: blocks(5, 3, 41, ('6c5c4a', 'b4a48a', 'ecdfc6'), '4a4434'), 'roof': lambda: blocks(8, 5, 43, ('5c2c1c', 'a86040', 'dc9c70'), '3a2018'), 'dabs': dabs, 'picture': picture, 'wallp': lambda: plaster(71, ('8a7860', 'c6b69c', 'efe3cc')),
}
if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__)); out = os.path.join(here, '..', 'paint_src'); old = json.load(open(os.path.join(here, 'paint_means.json')))
    for n in sys.argv[1:] or DO:
        a = np.clip(DO[n](), 0, 1)
        if n in ('dabs', 'sprays', 'bushes', 'mass', 'boughs', 'rind', 'grit'): wr(os.path.join(out, n+'.png'), a); print(n, flush=True); continue
        a = a**2.2
        if n in old: a = a*(np.array(old[n])/a.mean((0, 1)))**{'statue': .5, 'grass': .45, 'hedge': .3, 'sand': .8}.get(n, .85)
        wr(os.path.join(out, n+'.png'), a**(1/2.2)); print(n, flush=True)
