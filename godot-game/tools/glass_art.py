# Paints the stained-glass windows: irises and lavender on long curling stems, suns whose rays cross the whole window, gold scrolls,
# Every pane is cut from one sheet of glass, so it has ONE flat colour: shading comes only from cutting a shape into more pieces.
# Run by Blender's python: Blender -b --factory-startup -P tools/glass_art.py -- <folder for results> <share> <of how many> [only these names, with commas]
# Writes name.png (colour, with the painted lines) and name_l.png (red = distance to the lead's edge, 8 steps a dot; green, blue = the pane's own numbers; alpha = solder).
# Then tools/glass_build.gd packs them.
import sys, os, math, numpy as np, bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glass_relief import save, nearest, smooth, shift, blur
out, me, all_ = sys.argv[sys.argv.index('--')+1:][:3]; only = (sys.argv[sys.argv.index('--')+4:] or [''])[0]; me, all_ = int(me), int(all_)
PI = math.pi; THICK, THIN = 3.1, 1.3
def rgb(h): return np.array([int(h[i:i+2], 16)/255 for i in (0, 2, 4)], np.float32) if isinstance(h, str) else np.asarray(h, np.float32)
def mix(a, b, t): return rgb(a)*(1-t)+rgb(b)*t
def lite(c, t=.35): return mix(c, 'fff6e4', t)
def dark(c, t=.25): c = rgb(c); g = c.mean(); return np.clip(g+(c-g)*(1+t*.8), 0, 1)*(1-t*.8)      # deeper, not greyer
def noise(H, W, cells, r):
    n = max(2, int(math.ceil(cells*W/H))+1); g = r.random((cells+1, n+1)).astype(np.float32); y = np.linspace(0, cells-1e-3, H); x = np.linspace(0, n-1e-3, W); iy, ix = y.astype(int), x.astype(int); fy, fx = (y-iy)[:, None], (x-ix)[None]; fy, fx = fy*fy*(3-2*fy), fx*fx*(3-2*fx)
    a = g[iy][:, ix]*(1-fx)+g[iy][:, ix+1]*fx; b = g[iy+1][:, ix]*(1-fx)+g[iy+1][:, ix+1]*fx; return (a*(1-fy)+b*fy).astype(np.float32)
def streaks(H, W, r):      # long wavering threads of milk in the glass
    y, x = np.mgrid[0:H, 0:W].astype(np.float32); n = noise(H, W, 6, r); u = x/W*W/H*15+n*2.4+y/H*3; v = y/H*3.2; g = r.random((8, 64)).astype(np.float32)*.6+.2; iu, iv = np.floor(u).astype(int), np.floor(v).astype(int); a, b = u-iu, v-iv; a, b = a*a*(3-2*a), b*b*(3-2*b); z = lambda i, j: g[i % 8, j % 64]; return (z(iv, iu)*(1-a)+z(iv, iu+1)*a)*(1-b)+(z(iv+1, iu)*(1-a)+z(iv+1, iu+1)*a)*b
def line(d, w): return np.clip(w/2+.5-np.abs(d), 0, 1)       # d in dots
def grad(cs, jit=.35, key=lambda x, y: (y+1)/2):
    def f(x, y, r): t = np.clip(key(x, y)+r.uniform(-jit, jit)*.5, 0, .999)*(len(cs)-1); i = int(t); return mix(cs[i], cs[i+1], t-i)
    return f
class Art:
    def __init__(s, W, H, seed=0):
        s.W, s.H, s.r, s.asp, s.px = W, H, np.random.default_rng(seed), W/H, 2/H
        s.xs = ((np.arange(W)+.5)/W*2-1).astype(np.float32)*s.asp; s.ys = ((np.arange(H)+.5)/H*2-1).astype(np.float32)
        s.col = np.zeros((H, W, 3), np.float32); s.wid = [1.]; s.lab = np.zeros((H, W), np.int32); s.op = streaks(H, W, s.r); s.ink = np.zeros((H, W), np.float32); s.lit = np.ones((H, W), np.float32); s.cols = [np.zeros(3, np.float32)]; s.grp = [0]; s.orn = [0]; s.g = 0
    def win(s, x0, x1, y0, y1):
        a, b = np.searchsorted(s.xs, (x0, x1)); c, d = np.searchsorted(s.ys, (y0, y1)); q = (slice(c, d), slice(a, b)); return q, s.xs[a:b][None], s.ys[c:d][:, None]
    def new(s): s.g += 1; return s.g
    def add(s, q, m, c, g=None, j=.05, orn=0, ink=None, lit=None, wid=1.):
        if m.size == 0: return
        m = np.broadcast_to(m, s.lab[q].shape)
        if not m.any(): return
        c = c[np.broadcast_to(m, c.shape[:2])].mean(0) if isinstance(c, np.ndarray) and c.ndim == 3 else rgb(c); c = np.clip(c*(1+s.r.uniform(-j, j))+s.r.uniform(-j, j, 3)*.20, 0, 1).astype(np.float32)
        s.wid.append(wid); s.cols.append(0); s.grp.append(s.new() if g is None else g); s.orn.append(0); s.lab[q][m] = len(s.cols)-1; s.col[q][m] = c
    # ---- shapes
    def disk(s, cx, cy, r, c, g=None, orn=0, dome=.25, r0=0.):
        q, x, y = s.win(cx-r, cx+r, cy-r, cy+r); d = np.hypot(x-cx, y-cy); hi = np.exp(-(((x-cx)/r+.35)**2+((y-cy)/r-.35)**2)*3.5); s.add(q, (d < r) & (d >= r0), c, g, orn=orn, lit=1-dome*(d/r)**2+dome*1.4*hi)
    def ring(s, cx, cy, r0, r1, n, cs, ph=0., g=None, mark=None):
        q, x, y = s.win(cx-r1, cx+r1, cy-r1, cy+r1); d = np.hypot(x-cx, y-cy); a = ((np.arctan2(y-cy, x-cx)/(2*PI)*n+ph) % n); k = a.astype(int); g = g or s.new(); f = a-k-.5; u = (d-(r0+r1)/2)/(r1-r0)*2; wide = d*2*PI/n
        ink = None
        if mark == 'gem': e = np.abs(u)*(r1-r0)/2+np.abs(f)*wide; w = min((r1-r0)*.32, 2*PI*r1/n*.36); ink = np.maximum(line((e-w)/s.px, 1.3), line((e-w*.4)/s.px, 1.6))
        if mark == 'bar': ink = np.maximum(line((np.abs(u)-.55)*(r1-r0)/2/s.px, 1.2), 0)
        if mark == 'arch': e = np.hypot(f*wide, (d-r0)); ink = np.maximum(line((e-wide*.40)/s.px, 1.3), line((e-wide*.24)/s.px, 1.1))
        band = (d >= r0) & (d < r1)
        for i in range(n): s.add(q, band & (k == i), cs[i % len(cs)], g, ink=ink)
    def beads(s, cx, cy, R, r, n, cs, ph=0.):
        g = s.new()
        for i in range(n): a = (i+ph)*2*PI/n; s.disk(cx+math.cos(a)*R, cy+math.sin(a)*R, r, cs[i % len(cs)], g)
    def petal(s, cx, cy, a, L, w, c, p=.75, c2=None, rim=None, veins=0, ruff=0., wave=0., cross=(), g=None, tint=.25):
        """c: colour, c2: colour of the other half, rim: colour of a rim, veins: painted lines on each half, cross: places where a lead crosses it"""
        ex, ey = math.cos(a), math.sin(a); R = w*(1.1+ruff)+wave*w; X = [cx, cx+ex*L]; Y = [cy, cy+ey*L]; q, x, y = s.win(min(X)-R, max(X)+R, min(Y)-R, max(Y)+R); dx, dy = x-cx, y-cy
        t = (dx*ex+dy*ey)/L; v = -dx*ey+dy*ex; tt = np.clip(t, 1e-4, 1-1e-4); v = v-wave*w*np.sin(tt*2*PI*1.25)*tt; h = w*np.sin(PI*tt**p); 
        if ruff: h = h*(1+ruff*np.sin(tt*38+np.sign(v)*1.3)*np.clip(tt*3-.6, 0, 1))
        u = v/np.maximum(h, 1e-5); m = (t > 0) & (t < 1) & (np.abs(u) < 1); g = g or s.new(); big = w/s.px; lit = 1+tint*(1-tt*1.5)-.10*np.abs(u)**3; ink = np.zeros(m.shape, np.float32)
        if veins:
            for k in range(1, veins+1):
                e = k/(veins+1)*.92; keep = np.clip((1-e*.45-tt)*9, 0, 1)*np.clip((tt-.10)*14, 0, 1); ink = np.maximum(ink, line((np.abs(u)-e*(.45+.55*tt))*h/s.px, 1.15)*keep*.8)
        if rim is not None and big > 9:
            s.add(q, m, rim, g, lit=lit, ink=line((np.abs(u)-.90)*h/s.px, 1.)*.0+np.clip(np.sin(tt*L/s.px*.55)*1.6-.6, 0, 1)*np.clip((np.abs(u)-.83)*9, 0, 1)*.45)
            i = max(.60, 1-6.5/big); m = m & (np.abs(u) < i-.10*np.clip(tt*4-3, 0, 1)) & (t > .05) & (t < 1-max(.09, 8*s.px/L))
        if c2 is not None and big > 7: s.add(q, m & (v >= 0), c, g, ink=ink, lit=lit); s.add(q, m & (v < 0), c2, g, ink=ink, lit=lit)
        else: s.add(q, m, c, g, ink=np.maximum(ink, line(v/s.px, 1.4)*np.clip((.8-tt)*8, 0, 1)*.8) if veins else ink, lit=lit)
        for n_, k in enumerate(cross):
            z = np.where(v >= 0, 1, -1)*.10+0; hi = m & (t-np.abs(v)/L*.8 > k)
            s.add(q, hi & (v >= 0), lite(c, .10+.10*n_), g, ink=ink, lit=lit); s.add(q, hi & (v < 0), lite(c2 if c2 is not None else c, .10+.10*n_), g, ink=ink, lit=lit)
    def stroke(s, pts, r0, r1, c, c2=None, joints=0):
        P = np.array(pts); q, x, y = s.win(P[:, 0].min()-r0, P[:, 0].max()+r0, P[:, 1].min()-r0, P[:, 1].max()+r0); n = len(P)-1; best = np.full(np.broadcast(x, y).shape, 9., np.float32); al = best*0; side = best*0
        for i in range(n):
            a, b = P[i], P[i+1]; d = b-a; t = np.clip(((x-a[0])*d[0]+(y-a[1])*d[1])/(d@d+1e-9), 0, 1); e = np.hypot(x-a[0]-t*d[0], y-a[1]-t*d[1]); k = e < best; best = np.where(k, e, best); al = np.where(k, (i+t)/n, al); side = np.where(k, np.sign((x-a[0])*d[1]-(y-a[1])*d[0]), side)
        m = best < r0+(r1-r0)*al; g = s.new(); ink = line(best/s.px-r0/s.px*.45, 1.)*(side > 0)*.6; k = (al*joints).astype(int) if joints else al.astype(int)*0
        for i in range(max(joints, 1)): s.add(q, m & (k == i), c if i % 2 == 0 or c2 is None else c2, g, ink=ink, lit=1+.22*side*np.clip(best/r0, 0, 1))
    # ---- grounds
    def opal(s, q, c, k=0): return c if isinstance(c, np.ndarray) else rgb(c)
    def rack(s, stops, v, loose=.55): return rgb(stops[int(np.clip(round(v*(len(stops)-1)+s.r.normal(0, loose)), 0, len(stops)-1))])
    def shade(s, stops, v): v = np.clip(v, 0, .9999)*(len(stops)-1); i = v.astype(int); f = (v-i)[..., None]; S_ = np.stack([rgb(z) for z in stops]+[rgb(stops[-1])]); return (S_[i]*(1-f)+S_[i+1]*f).astype(np.float32)
    def panes(s, id_, f, wid=1.5, j=.05):
        g = s.new(); o = np.argsort(id_, axis=None, kind='stable'); v = id_.ravel()[o]
        for z in np.split(o, np.flatnonzero(np.diff(v))+1):
            y, x = np.divmod(z, s.W); k = (slice(y.min(), y.max()+1), slice(x.min(), x.max()+1)); s.add(k, id_[k] == id_.ravel()[z[0]], f(float(s.xs[x].mean()), float(s.ys[y].mean())), g, j=j, wid=wid)
    def rays(s, cx, cy, n, radii, stops, low=None):
        """panes between lines that spread from a point and rings about it"""
        X, Y = s.xs[None], s.ys[:, None]; R = np.hypot(X-cx, Y-cy); k = ((np.arctan2(Y-cy, X-cx)/(2*PI)*n+.5) % n).astype(int); r = np.searchsorted(np.array(radii), R)
        s.panes(k+n*(r*2+0), lambda x, y: s.rack(low, (x/s.asp+1)/2, .9) if low is not None and y < -.42 else s.rack(stops, math.hypot(x-cx, y-cy)/1.25, .45))
    def lattice(s, nx, ny, stops, warp=.012, dots=None):
        """a tall leaded grid, a little hand-made; dots: small knots of four beads where lines cross"""
        X, Y = s.xs[None]+0*s.ys[:, None], s.ys[:, None]+0*s.xs[None]; u = (X+warp*np.sin(Y*5+1))/(2*s.asp)*nx+nx/2; v = (Y+warp*np.sin(X*7))*ny/2+ny/2; s.panes((np.floor(u)*1000+np.floor(v)+5000).astype(int), lambda x, y: s.rack(stops, (y+1)/2, .8))
        if dots:
            for i in range(1, nx):
                for k in range(1, ny):
                    if (i+k) % 2 == 0: x, y = (i-nx/2)*2*s.asp/nx, (k-ny/2)*2/ny; z = .0135; g = s.new(); [s.disk(x+dx*z, y+dy*z, z*.95, dots[(i+k+n_) % len(dots)], g) for n_, (dx, dy) in enumerate(((1, 0), (0, 1), (-1, 0), (0, -1)))]
    def crackle(s, n, stops, tall=1.45):
        """many-sided panes, taller than wide, with gently bowed edges"""
        r = s.r; A = s.asp; P = np.zeros((0, 2)); K = np.array([tall**.5, tall**-.5])
        for i in range(n): c = np.stack([r.uniform(-A, A, 14), r.uniform(-1, 1, 14)], 1); d = np.min(np.hypot(*((c[:, None]-P[None])*K).transpose(2, 0, 1)), 1) if len(P) else np.zeros(14); P = np.vstack([P, c[np.argmax(d)]])
        sp = math.sqrt(4*A/n); best = np.full((s.H, s.W), 99., np.float32); id_ = np.zeros((s.H, s.W), np.int32); a, b = r.uniform(0, 6, 2)
        for i, (px, py) in enumerate(P):
            q, x, y = s.win(px-sp*2.4, px+sp*2.4, py-sp*3, py+sp*3); xx, yy = x+sp*.10*np.sin(y*7/sp*.35+a), y+sp*.10*np.sin(x*7/sp*.35+b); d = ((xx-px)*K[0])**2+((yy-py)*K[1])**2; k = d < best[q]; best[q][k] = np.broadcast_to(d, k.shape)[k]; id_[q][k] = i
        s.panes(id_, lambda x, y: s.rack(stops, (y+1)/2+.10*math.sin(x*5+a), .75))
    def border(s, w, cs=('f2dfae', 'ecd49a', 'f6e8c4'), gold=('d98a2c', 'e6a43c'), n=6):
        """a band of long pale panes, a narrow gold one inside it, squares at the corners"""
        A = s.asp; X, Y = s.xs[None], s.ys[:, None]; ex, ey = A-np.abs(X), 1-np.abs(Y); m = np.minimum(ex, ey); side = ex < ey; q = (slice(None), slice(None)); nx = max(3, int(round(n*A))); f = w*1.34
        for lo, hi, mul, c, wd in ((0, w, 1, cs, 2.2), (w, f, 2, gold, 1.5)):
            k = np.where(side, np.floor((Y+1)*n*mul/2), np.floor((X+A)*nx*mul/(2*A))).astype(int); id_ = np.where(side, k+(X > 0)*1000, 5000+k+(Y > 0)*1000); band = (m >= lo) & (m < hi); g = s.new()
            for i, z in enumerate(np.unique(id_[band])):
                r_ = np.where((id_ == z) & band); z_ = (slice(r_[0].min(), r_[0].max()+1), slice(r_[1].min(), r_[1].max()+1)); mm = band[z_] & (id_[z_] == z); s.add(z_, mm, s.opal(z_, rgb(c[i % len(c)])), g, wid=wd)
        for sx in (-1, 1):
            for sy in (-1, 1): x0, y0 = sx*(A-w/2), sy*(1-w/2); z_, x, y = s.win(x0-w/2, x0+w/2, y0-w/2, y0+w/2); s.add(z_, np.ones(np.broadcast(x, y).shape, bool), '7a52c4')
    # ---- long curling shapes
    def rib(s, pts, w, cs, prof='leaf', lanes=2, joints=(), veins=0, ruff=0., alt=.16, n=22, g=None, edge=0., wid=1.):
        """a shape that follows a curve through pts. cs: colours from root to tip; lanes: panes side by side; joints: where leads cross it"""
        P = np.array(pts, float); E = np.vstack([2*P[0]-P[1], P, 2*P[-1]-P[-2]]); Q = []
        for t in np.linspace(0, len(P)-1-1e-6, n+1): i = int(t); f = t-i; a, b, c, d = E[i:i+4]; Q.append(.5*(2*b+(c-a)*f+(2*a-5*b+4*c-d)*f*f+(3*b-a-3*c+d)*f**3))
        Q = np.array(Q); R = w*(1.08+ruff); q, x, y = s.win(Q[:, 0].min()-R, Q[:, 0].max()+R, Q[:, 1].min()-R, Q[:, 1].max()+R); sh = np.broadcast(x, y).shape
        if 0 in sh: return
        best = np.full(sh, 99., np.float32); al = np.zeros(sh, np.float32); sd = np.ones(sh, np.float32); L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(Q, axis=0).T))]); L /= L[-1]
        for i in range(n):
            a, b = Q[i], Q[i+1]; d = b-a; t = np.clip(((x-a[0])*d[0]+(y-a[1])*d[1])/(d@d+1e-12), 0, 1); e = (x-a[0]-t*d[0])**2+(y-a[1]-t*d[1])**2; k = e < best; best = np.where(k, e, best); al = np.where(k, L[i]+(L[i+1]-L[i])*t, al); sd = np.where(k, np.where((x-a[0])*d[1]-(y-a[1])*d[0] > 0, 1, -1), sd)
        X_, Y_ = {'leaf': ((0, .25, .6, .85, 1), (.55, 1, .85, .42, 0)), 'petal': ((0, .12, .35, .62, .84, .95, 1), (.10, .26, .62, 1, .86, .46, 0)), 'stem': ((0, .9, 1), (1, .8, .7)), 'flame': ((0, .3, 1), (1, .72, 0)), 'curl': ((0, .1, .7, 1), (.3, 1, .7, .35))}[prof]
        z = np.linspace(0, 1, 65); pr = np.interp(z, X_, Y_); pr = np.convolve(np.pad(pr, 3, 'edge'), np.array([1, 2, 3, 4, 3, 2, 1])/16, 'valid') if prof in ('leaf', 'petal') else pr; h = w*np.interp(al, z, pr).astype(np.float32); v = np.sqrt(best)*sd
        if ruff: h = h*(1+ruff*np.sin(al*26+sd*1.4+P[0, 0]*9)*np.clip(al*2.5-.8, 0, 1))
        u = v/np.maximum(h, 1e-5); m = np.abs(u) < 1; C = s.opal(q, s.shade(cs, al), .16); C = C+(1-C)*edge*(np.abs(u)**3)[..., None]; g = g or s.new(); lane = np.clip(((u+1)/2*lanes).astype(int), 0, lanes-1); al2 = al-np.abs(u)*.035+(lane % 2)*(.055 if lanes > 2 else 0)-(lane // 2)*.03*(lanes > 2); jn = sum((al2 > z_).astype(int) for z_ in joints) if joints else 0*lane
        for i in range(lanes):
            for k in range(len(joints)+1): c = C*(1-alt*((i+k) % 2)) if lanes < 3 else C*(1-alt*(i % 2 == 1)); s.add(q, m & (lane == i) & (jn == k), c, g, j=.05, wid=wid)
    # ---- things
    def iris(s, cx, cy, k, pal, rot=0., flip=1):
        """an iris: upright petals behind, broad falls that sweep out and hang, gold at the throat; each petal is cut into flat pieces"""
        pal = [rgb(z) for z in pal]; dp, md, lt = pal; pale = mix(lt, 'f4ecff', .35); c, z = math.cos(rot), math.sin(rot); r = s.r; w_ = lambda a=.05: r.uniform(-a, a); P = lambda *q: [(cx+k*((x+(w_() if i > 1 else 0))*flip*c-(y+(w_() if i > 1 else 0))*z), cy+k*(x*flip*z+y*c)) for i, (x, y) in enumerate(q)]; big = k/s.px > 90
        L = 3 if big else 2; J = (.36, .60, .80) if big else (.55,); K = dict(ruff=.13, alt=.0)
        s.rib(P((0, 0), (.10, .42), (.02, .86), (.14, 1.20)), .27*k, [dp, dp, md], 'petal', 2, J[1:] if big else (), **K)
        s.rib(P((0, .02), (-.36, .30), (-.52, .74), (-.24, 1.14)), .30*k, [dp, md, md, lt], 'petal', L, J, edge=.10, **K)
        s.rib(P((0, .02), (.40, .24), (.66, .62), (.56, 1.02)), .28*k, [dp, md, lt, lt], 'petal', L, J, edge=.10, **K)
        s.rib(P((0, .02), (-.46, .22), (-.98, .10), (-1.26, -.32), (-1.14, -.74)), .33*k, [dp, dp, md, lt, pale], 'petal', L, J, edge=.12, **K)
        s.rib(P((0, .02), (.48, .12), (.98, .10), (1.28, -.20), (1.36, -.62)), .30*k, [dp, md, md, lt, pale], 'petal', L, J, edge=.12, **K)
        s.rib(P((0, .04), (.05, -.34), (-.08, -.80), (.10, -1.24)), .42*k, [dp, md, md, lt, pale], 'petal', L, J, edge=.12, **K)
        for q in (((0, .04), (-.24, .15), (-.52, .13)), ((0, .04), (.26, .10), (.54, .08)), ((0, .06), (.02, -.20), (0, -.50))): s.rib(P(*q), .070*k, ['f2c24a', 'e79a2c'], 'leaf', 1, (.55,) if big else ())
    def bud(s, x, y, k, pal, rot):
        P = lambda *q: [(x+k*(a*math.cos(rot)-b*math.sin(rot)), y+k*(a*math.sin(rot)+b*math.cos(rot))) for a, b in q]
        for q, c in ((((0, 0), (-.16, .4), (.02, .95)), pal[1]), (((0, 0), (.18, .4), (.06, .90)), pal[2]), (((0, 0), (.02, .45), (.10, 1.05)), pal[0])): s.rib(P(*q), .13*k, [c, pal[0]], 'leaf', 1, (.5,))
        for q in (((0, -.1), (-.18, .18), (-.10, .52)), ((0, -.1), (.18, .18), (.12, .48))): s.rib(P(*q), .09*k, ['4d9150', 'a3b658'], 'leaf', 1)
    def leaf(s, bx, by, dx, h, w=.034, cs=('2c6b4c', '4d9150', '86ad4e', 'c2c866'), lean=0.):
        """a long blade that rises, bends over and curls at its tip"""
        s.rib([(bx, by), (bx+dx*.16+lean, by+h*.50), (bx+dx*.58+lean, by+h*.92), (bx+dx*1.02+lean, by+h*.96), (bx+dx*1.26+lean, by+h*.78), (bx+dx*1.18+lean, by+h*.62)], w, list(cs), 'leaf', 2, (.22, .42, .60, .76) if h > .5 else (.35, .65), n=26)
    def plant(s, bx, by, F, k0=1., blades=((-1, .75), (1, .62), (-.6, .45), (.7, .95))):
        """flowers F = (x, y, size, colours, tilt) on stems from one root, with blades"""
        w = .011*k0; big = [b for b in blades if b[1] > .6]
        for dx, h in big: s.leaf(bx, by, dx*.26*k0, h, .030*k0)
        for x, y, k, pal, t in F:
            my = (by+y)/2; s.rib([(bx+(x-bx)*.10, by), (bx+(x-bx)*.12-.03*k0, by+(y-by)*.40), (bx+(x-bx)*.72, by+(y-by)*.78), (x, y)], w*1.25, ['3b7a4a', '6a9a4c', 'a3b658'], 'stem', 1, (.2, .4, .6, .8))
        for dx, h in blades:
            if h <= .6: s.leaf(bx, by, dx*.30*k0, h, .032*k0)
        for i, (x, y, k, pal, t) in enumerate(F): s.rib([(x+k*.02, y-k*1.55), (x-k*.14, y-k*.9), (x, y-k*.30)], k*.11, ['4d9150', 'b4c462'], 'leaf', 1); s.iris(x, y, k, pal, t, 1 if i % 2 else -1)
    def lav(s, x, y, h, lean=0., k=1.):
        """a stem of lavender: whorls of plain flat florets"""
        f_ = lambda f: (x+lean*(f*f*.8+f*.2), y+h*f); s.rib([f_(0), f_(.35), f_(.7), f_(1)], .0060*k+s.px*2, ['5c8a50', '8fa95a'], 'stem', 1, (.3, .55)); g = s.new(); C = ['6b46b4', '8d68d0', 'b094e4', '5a389e']; n = max(5, int(h*13)); a = PI/2-lean/h*.9
        for i in range(n):
            f = .52+.48*i/(n-1); cx, cy = f_(f); z = .036*k*(1.2-f*.5); [s.petal(cx, cy, a+sg*(1.0-.45*f), z*1.35, z*.52, C[(i+n_*2) % 4], .8, g=g) for n_, sg in enumerate((-1, 1))]
        s.petal(*f_(1), a, .040*k, .012*k, C[2], .8, g=g)
    def lavs(s, x, y, n, h, way, k=1.):
        """a clump of lavender leaning one way"""
        for i in range(n): u = (i+.5)/n; s.lav(x+way*(u-.5)*.10*k, y, h*(1-.42*abs(u-.35))*s.r.uniform(.92, 1.06), way*(.03+.20*u)*k, k)
    def whip(s, pts, w=.0085, cs=('8c7434', 'b8963e', 'd2b458')): s.rib(pts, w, list(cs), 'stem', 1, tuple(np.linspace(.06, .94, 12)), n=46)
    def spray(s, bx, by, m, kx, ky, F, pals):
        """one iris plant after the old Art Nouveau windows: long bending blades, stems that lean, flowers facing different ways"""
        P = lambda *q: [(bx+m*kx*x, by+ky*y) for x, y in q]; J = (.18, .34, .50, .66, .82)
        for q, w in ((((0, 0), (-.05, .55), (-.10, 1.02), (-.24, 1.26), (-.38, 1.20)), .026), (((0, 0), (.06, .46), (.24, .86), (.44, .96), (.50, .80)), .034)): s.rib(P(*q), w, ['2c6b4c', '4d9150', '86ad4e', 'c2c866'], 'leaf', 2, J, n=30)
        for x, y, k, i, t in F: s.rib(P((0, 0), (x*.15, y*.42), (x*.62, y*.80), (x, y)), .0125, ['3b7a4a', '6a9a4c', 'a3b658'], 'stem', 1, (.2, .4, .6, .8))
        for q, w in ((((0, 0), (-.08, .38), (-.27, .62), (-.44, .56), (-.46, .40)), .036), (((0, 0), (.07, .25), (.24, .42), (.42, .34), (.46, .20)), .034), (((0, 0), (-.05, .20), (-.20, .30), (-.34, .20)), .028)): s.rib(P(*q), w, ['2c6b4c', '4d9150', '86ad4e', 'c2c866'], 'leaf', 2, J, n=30)
        for n_, (x, y, k, i, t) in enumerate(F): X, Y = P((x, y))[0]; s.iris(X, Y, k, pals[i], m*t, m if n_ % 2 else -m)
    def scroll(s, x, y, k, a0, turn=1, cs=('b8842c', 'dca640', 'ecc86c'), leafy=True):
        """a plain gold curl"""
        cx, cy = x+math.cos(a0+turn*PI/2)*k*.55, y+math.sin(a0+turn*PI/2)*k*.55; P = [(cx+math.cos(a0-turn*PI/2+turn*t*3.9*PI/2)*k*.55*(1-.62*t), cy+math.sin(a0-turn*PI/2+turn*t*3.9*PI/2)*k*.55*(1-.62*t)) for t in np.linspace(0, 1, 11)]
        s.rib(P, max(k*.040, .016), list(cs), 'curl', 1, (.2, .4, .6, .8), n=34)
    def sun(s, cx, cy, r, n=16, reach=0., bars=0, ring=True):
        """a plain disc of amber sheets, a cream ring, slim wavering rays, and thin gold bars to the edge"""
        for i in range(bars): a = (i+.5)*2*PI/bars; e = reach*(1 if i % 2 else .62); s.rib([(cx+math.cos(a)*r, cy+math.sin(a)*r), (cx+math.cos(a)*e, cy+math.sin(a)*e)], r*.050, ['e8a636', 'f0c25c'], 'stem', 1, (.2, .4, .6, .8), n=2, alt=.0)
        n *= 2
        for i in range(n):
            a = i*2*PI/n; o = i % 2; L = r*(2.25 if o else 1.72); t = lambda f, b: (cx+math.cos(a+b)*(r*.98+(L-r*.98)*f), cy+math.sin(a+b)*(r*.98+(L-r*.98)*f)); s.rib([t(0, 0), t(.33, .085), t(.68, -.045), t(1, .03)], r*(.105 if o else .095), ['dd6a20', 'eb9a2e', 'f4c24e'] if o else ['f0b040', 'f8d880'], 'flame', 1, (.42,) if o else (), alt=0, n=12)
        s.ring(cx, cy, r*.86, r*1.02, n//2, ['f7e4ae', 'f3d78c'], g=s.new(), ph=.5); q, x, y = s.win(cx-r*.86, cx+r*.86, cy-r*.86, cy+r*.86); d = np.hypot(x-cx, y-cy)/(r*.86); an = (np.arctan2(y-cy, x-cx)/(2*PI)) % 1; g = s.new(); C = ['f0a02c', 'f6b63c', 'ee9026', 'f8c650', 'f2aa34']
        for i in range(10): s.add(q, (d < 1) & (d >= .62) & (((an*10+.5) % 10).astype(int) == i), C[i % 5], g, wid=1.2)
        for i in range(5): s.add(q, (d < .62) & (((an*5) % 5).astype(int) == i), ['fbd970', 'f9cc58', 'fce08a', 'f8c44c', 'fad468'][i], g, wid=1.2)
    def fly(s, cx, cy, k, rot, cs):
        for sg in (1, -1):
            for d, L, w, c in ((-62, .72, .27, cs[1]), (28, 1.0, .33, cs[0])):
                a = rot+PI/2-sg*(PI/2-math.radians(d)); s.petal(cx, cy, a, L*k, w*k, c, 1.15, c2=lite(c, .25), rim=dark(cs[2], .1), veins=2); s.disk(cx+math.cos(a)*L*k*.66, cy+math.sin(a)*L*k*.66, k*.075, 'fff0c0')
        s.petal(cx-math.cos(rot+PI/2)*k*.42, cy-math.sin(rot+PI/2)*k*.42, rot+PI/2, k*.86, k*.055, '5a3a2c')
    def bloom(s, cx, cy, k, c, n=5, ph=0.):
        """an open flower with broad petals, each two or three flat pieces"""
        for i in range(n): a = ph+i*2*PI/n; s.petal(cx, cy, a+PI/n, k*.98, k*.17, '6a9a4c', .9)
        for i in range(n):
            a = ph+i*2*PI/n; t = lambda f, o: (cx+k*(f*math.cos(a)-o*math.sin(a)), cy+k*(f*math.sin(a)+o*math.cos(a))); s.rib([t(.06, 0), t(.5, .05*(-1)**i), t(1, -.04)], k*.40, [dark(c, .22), c, lite(c, .30)], 'petal', 2, (.52,) if k/s.px > 45 else (), ruff=.07, alt=.10, n=8)
        for i in range(5): a = ph+i*2*PI/5+.3; s.disk(cx+math.cos(a)*k*.13, cy+math.sin(a)*k*.13, k*.085, 'eeb33c')
        s.disk(cx, cy, k*.10, 'c9782a')
    def star(s, x, y, k, c='fff2b8'):
        for i in range(8): a = i*PI/4+PI/2; s.petal(x, y, a, k*(1 if i % 2 == 0 else .55), k*.19, c, .5, c2=dark(c, .22))
        s.disk(x, y, k*.16, 'ffffff')
    # ---- finish
    def done(s, name):
        lab, far = smooth(s.lab); H, W = lab.shape; G = np.array(s.grp)[lab]; e = np.zeros((H, W), bool); f = e.copy()
        for ax in (0, 1):
            for a, o in ((G, e), (lab, f)): d = a != np.roll(a, 1, ax); d[(0,) if ax == 0 else (slice(None), 0)] = False; o |= d
        dg = nearest(e)[0] if e.any() else np.full((H, W), 99.); dl = nearest(f)[0]; room = np.zeros(lab.max()+1, np.float32); np.maximum.at(room, lab.ravel(), far.ravel()); room = room[lab]; near = np.clip(1-(dg-dl)/3, 0, 1)      # outlines are bold round each shape, fine inside it, and never swallow a small pane
        w = np.minimum(THIN*np.array(s.wid, np.float32)[lab], room*.20)*(1-near)+np.minimum(THICK, room*.27)*near; dist = far-np.maximum(w, .8)
        orn = np.array(s.orn)[lab]; ink = s.ink; ink = np.maximum(ink, np.where(orn > 0, line(far-9.5, 1.2)*.55, 0)); r = s.r       # a painted line just inside the lead
        for i in np.flatnonzero(np.array(s.orn) > 1):
            m = lab == i if s.H*s.W < 1 else None; yy, xx = s.where(lab, i)
            if yy is None: continue
            sl = (yy, xx); mm = lab[sl] == i; D = np.where(mm, far[sl], 0); top = D.max(); 
            if top < 17: continue
            cy, cx = np.unravel_index(np.argmax(D), D.shape); y, x = np.mgrid[0:D.shape[0], 0:D.shape[1]]; ro = r.uniform(0, 2*PI); x, y = (x-cx)*math.cos(ro)+(y-cy)*math.sin(ro), -(x-cx)*math.sin(ro)+(y-cy)*math.cos(ro); R = min(top-12, 46); d = np.hypot(x, y); a = np.arctan2(y, x); k = s.orn[i]
            if k == 2: n = 5; o = np.maximum(line(d-R*(.62+.30*np.abs(np.cos(a*n/2))), 1.3), line(d-R*.22, 1.4)); o = np.maximum(o, line(np.sin(a*n/2)*d, 1.0)*(d < R*.6)*(d > R*.25))
            elif k == 3:      # a spray of leaves
                o = line(y-np.sin(x/R*2)*R*.12, 1.3)*(np.abs(x) < R*1.05); y_ = y-np.sin(x/R*2)*R*.12
                for c in np.linspace(-.75, .75, 5): u = (x-c*R-np.abs(y_)*.8)/(R*.17); t = np.abs(y_)/(R*.62); o = np.maximum(o, line((np.abs(u)-np.sin(PI*np.clip(t, 0, 1)))*R*.15, 1.2)*(t < 1)*(t > .02)); o = np.maximum(o, line(u*R*.17, .9)*(t < .7)*.8)
            elif k == 4: o = np.maximum(line(((d-a/(2*PI)*R*.36) % (R*.36))-R*.18, 1.4)*(d < R*.95), 0)      # a scroll
            else: o = np.maximum(line(d-R*.85, 1.2), np.maximum(line(np.abs(x)+np.abs(y)-R*.85, 1.2)*(d < R*.85), line(d-R*.30, 1.4)))
            ink[sl] = np.maximum(ink[sl], o*mm*.8)
        C = s.col; g_ = C.mean(-1, keepdims=True); C = np.clip(g_+(C-g_)*1.15, .015, 1); ink = np.clip(ink, 0, 1)[..., None]; C = C*(1-ink*.86)+ink*np.array([.030, .018, .010], np.float32)
        rr = np.random.default_rng(len(name)*7+W); a, b = rr.random(lab.max()+2), rr.random(lab.max()+2); q = np.sort(np.stack([shift(G.astype(np.int32), y, x, -1) for y, x in ((0, 7), (0, -7), (7, 0), (-7, 0), (6, 6), (-6, 6), (6, -6), (-6, -6))]), 0); kn = (far < THICK) & ((np.diff(q, axis=0) != 0).sum(0) >= 2); dk = nearest(kn)[0] if kn.any() else np.full((H, W), 99.)
        save(os.path.join(out, name+'.png'), np.clip(C, 0, 1)); save(os.path.join(out, name+'_l.png'), np.stack([np.clip(.50196+dist*8/255, 0, 1), a[lab], b[lab], np.clip(1-dk/9, 0, 1)], -1).astype(np.float32)); print('ART', name, W, H, 'panes', len(np.unique(lab)), flush=True)
    def where(s, lab, i):
        if not hasattr(s, 'bb'):
            o = np.argsort(lab, axis=None, kind='stable'); v = lab.ravel()[o]; c = np.flatnonzero(np.diff(v))+1; s.bb = {}
            for q in np.split(o, c): y, x = np.divmod(q, lab.shape[1]); s.bb[int(lab.ravel()[q[0]])] = (slice(y.min(), y.max()+1), slice(x.min(), x.max()+1))
        return s.bb.get(int(i), (None, None))
VIO, LIL, MAU, BLU = ('43268c', '6a45ba', 'a487dc'), ('5f3aa6', '8f6acc', 'c6aee8'), ('7a3288', 'a85fae', 'd8a8d2'), ('2f4a9e', '5a7cc8', 'a4bfe6')
FLY = [('e8b45c', 'd98a4c', '6a4aa8')]*3
DAWN = ['a9c9b0', 'b9cfe4', '94b8e0', 'c9d9ea', 'f1e4c0', 'f6ecd2']; NOON = ['c4b8e0', 'a5bfe2', '8cb4de', 'cfdfec', 'f3e8c8']; ROSY = ['a9c6d6', 'bfb6e0', 'dcc6dc', 'f0dccb', 'f4e6bc']; MOSS = ['a4c4a6', 'c6d8bc', 'dfe4de', 'f0e6c6', 'cdc4e2']
def iriswin(W, H, seed, n=5, sky=None):
    s = Art(W, H, seed); A = s.asp; f = A/.5; m = 1 if seed % 2 else -1; s.crackle(int(58*f), sky or [DAWN, NOON, ROSY][seed % 3]); s.sun(0, .66, .105, 12, .95, 20)
    x = lambda *q: [(m*f*a, b) for a, b in q]; s.whip(x((.46, -1), (.47, -.3), (.36, .30), (.02, .44), (-.26, .28), (-.24, .02), (-.04, .0), (.06, .16))); s.whip(x((-.47, -1), (-.46, -.35), (-.42, .20), (-.30, .52), (-.12, .47))); s.whip(x((.45, .1), (.38, .52), (.20, .56), (.16, .44)))
    for sg in (-1, 1): s.lavs(sg*(A-.13), -1, 4 if f < 1.1 else 5, .62 if sg == m else .50, -sg*.6, 1.15)
    P = [VIO, LIL, MAU, BLU] if seed % 3 else [LIL, VIO, BLU, MAU]; s.spray(-.04*m, -1.02, m, f, 1., [(-.17, 1.13, .205, 1, .22), (.24, .82, .215, 0, -.28), (-.20, .52, .19, 2, .34)], P); s.bud(m*f*.17, .27, .13, P[0], -m*.30); s.rib([(m*f*.06, -.45), (m*f*.10, 0), (m*f*.17, .27)], .009, ['3b7a4a', 'a3b658'], 'stem', 1, (.35, .7)); s.border(.045); return s
def sunwin(W, H, seed, cool=False):
    s = Art(W, H, seed); A = s.asp; f = A/.5; m = 1 if seed % 2 else -1; s.rays(0, .28, 40, [.38, .56, .74, .92, 1.10], ['f4d078', 'f5dc9c', 'f3e8c8', 'c3d6ea', '92b6e0', '7ea2d8'] if not cool else ['f3dc9c', 'ecE6d0'.lower(), 'b9cfe8', '88aede', '7690d4'], ['a9c9b0', 'b9cfe4', 'c4b8e0', 'f1e4c0']); s.sun(0, .28, .170, 14, 1.2, 20)
    x = lambda *q: [(m*f*a, b) for a, b in q]; s.whip(x((-.47, -1), (-.44, -.55), (-.30, -.24), (.0, -.20), (.30, -.24), (.44, -.55), (.47, -1)))
    for sg in (-1, 1): s.lavs(sg*(A-.13), -1, 4, .52 if sg == m else .44, -sg*.5, 1.1)
    s.spray(0, -1.02, m, f, .62, [(-.24, .98, .185, 1, .30), (.25, .84, .190, 2, -.34), (.0, .56, .195, 0, .10)], [VIO, LIL, MAU]); s.border(.045); return s
def rose(S, seed, k=12):
    s = Art(S, S, seed); C, Q = math.cos, math.sin; s.rays(0, 0, 48, [.30, .44, .58, .72, .86, 1.0], ['f6e6b4', 'f1d694', 'cfd8ea', '9dbbe2', '7f96d4', '7a72c4'])
    for i in range(k): a = i*2*PI/k; s.rib([(C(a)*.4, Q(a)*.4), (C(a)*1.4, Q(a)*1.4)], .013, ['ffb030', 'ffe08a'], 'flame', 1, (.3, .6), n=2)
    for i in range(k//2):
        a = i*4*PI/k; b = a+2*PI/k
        for sg in (-1, 1): z = b+sg*.10; s.rib([(C(b)*.34, Q(b)*.34), (C(b+sg*.10)*.55, Q(b+sg*.10)*.55), (C(b+sg*.30)*.74, Q(b+sg*.30)*.74), (C(b+sg*.46)*.72, Q(b+sg*.46)*.72), (C(b+sg*.46)*.63, Q(b+sg*.46)*.63)], .026, ['17745c', '4fa850', 'b4d858', 'e8ec80'], 'leaf', 2, (.3, .5, .7)); s.lav(C(z)*.32, Q(z)*.32, 0.001, 0, .01) if False else None
        s.rib([(C(b)*.32, Q(b)*.32), (C(b)*.66, Q(b)*.66)], .014, ['3b7a4a', 'a3b658'], 'stem', 1, (.3, .6), n=2); s.iris(C(b)*.70, Q(b)*.70, .165, [VIO, LIL, MAU][i % 3], b-PI/2)
        for sg in (-1, 1): s.scroll(C(a)*.82, Q(a)*.82, .16, a+sg*PI/2, -sg)
        s.disk(C(a)*.62, Q(a)*.62, .050, 'a487dc'); s.star(C(a)*.62, Q(a)*.62, .046, 'fff0b0')
    s.ring(0, 0, .925, .985, 60, ['c4b8e0', 'ecc060', 'b9cfe8', 'dc9a3c']); s.sun(0, 0, .155, 16); return s
def dome(S, seed):
    s = Art(S, S, seed); C, Q = math.cos, math.sin; s.rays(0, 0, 64, [.24, .34, .45, .56, .67, .78, .89, .98], ['f3d078', 'f4dea4', 'f2ead0', 'c5d6ea', '98b8e2', '7f98d6', '7478c8'])
    pass
    for i in range(8):
        a = i*PI/4+PI/8; m = 1 if i % 2 else -1; p = lambda r, d: (C(a+d*m)*r, Q(a+d*m)*r)
        for d, r1, w in ((.36, .62, .026), (-.34, .70, .028), (.24, .80, .022), (-.17, .52, .024)): s.rib([p(.93, 0), p(.93-(.93-r1)*.55, d*.25), p(r1, d*.72), p(r1+.02, d*1.02), p(r1+.10, d*1.05)], w, ['2c6b4c', '4d9150', '86ad4e', 'c2c866'], 'leaf', 2, (.25, .45, .65), n=24)
        s.rib([p(.93, 0), p(.76, .07), p(.60, .0)], .012, ['3b7a4a', 'a3b658'], 'stem', 1, (.3, .6)); s.rib([p(.93, 0), p(.88, -.16), p(.80, -.29)], .009, ['3b7a4a', 'a3b658'], 'stem', 1, (.5,)); s.iris(*p(.80, -.29), .078, MAU if i % 2 else BLU, a-.29*m+PI/2); s.iris(*p(.56, 0), .135, VIO if i % 2 else LIL, a+PI/2)
        b = a+PI/8; s.star(C(b)*.70, Q(b)*.70, .045, 'fff0b0')
    s.ring(0, 0, .90, .925, 64, ['ffc040', 'f09030']); s.ring(0, 0, .925, .985, 48, ['f2dfae', 'ecd49a', 'f6e8c4']); s.sun(0, 0, .125, 14); return s
def moon(W, H, seed):
    s = Art(W, H, seed); r = s.r; s.rays(.02, .30, 40, [.40, .56, .72, .88, 1.04, 1.2], ['cfe0f0', '98bce4', '6f96d6', '5a74c4', '4c52a8'], ['8aa4dc', 'a294d4', '8cb8dc'])
    for i in range(28): a = (i+.5)*PI/14; s.rib([(.02+math.cos(a)*.31, .30+math.sin(a)*.31), (.02+math.cos(a)*(.62 if i % 2 else .47), .30+math.sin(a)*(.62 if i % 2 else .47))], .014, ['f4f0ff', 'b8c4ff'], 'flame', 1, n=2)
    q, x, y = s.win(-.4, .45, -.1, .72); D, E = np.hypot(x-.02, y-.30), np.hypot(x+.115, y-.36); a = np.arctan2(y-.30, x-.02); C = s.opal(q, s.shade(['fffaf0', 'f0ecff', 'd4d0ff'], D/.31), .5); g = s.new(); k = ((a/(2*PI)*14) % 14).astype(int); [s.add(q, (D < .31) & (E >= .255) & (k == i), C, g, wid=1.2) for i in range(14)]
    C = s.opal(q, s.shade(['6a5cf0', '4a48d8', '3a34b8'], E/.26)); g = s.new(); k = ((np.arctan2(y-.36, x+.115)/(2*PI)*10) % 10).astype(int); [s.add(q, (D < .31) & (E < .255) & (k == i), C, g) for i in range(10)]
    for x0, y0, z in ((-.13, .37, .125), (.30, .80, .075), (-.30, .80, .060), (.38, -.02, .055), (-.37, .02, .060), (.05, .82, .040)): s.star(x0, y0, z)
    for i, (x0, y0, z) in enumerate(((-.40, -.20, .10), (.42, -.24, .11), (-.26, -.17, .085), (.27, -.20, .095), (-.12, -.24, .10), (.10, -.27, .11), (-.42, -.37, .12), (.42, -.42, .12), (-.22, -.36, .12), (.24, -.38, .12), (.0, -.42, .13))):
        w, x, y = s.win(x0-z, x0+z, y0-z, y0+z); d = np.hypot(x-x0, y-y0)/z; s.add(w, d < 1, s.opal(w, s.shade([['f4f0ff', 'c8c4ff'], ['ffe4f0', 'd8b8f4'], ['e0f0ff', 'a8c4ff']][i % 3], np.hypot(x-x0+z*.3, y-y0-z*.3)/z/1.4), .6), ink=line((d-.72)*z/s.px, 1.1)*.35*(x > x0))
    for sg in (-1, 1): s.lavs(sg*(s.asp-.13), -1, 4, .46, -sg*.5, 1.)
    s.plant(0, -1.02, [(-.25, -.60, .130, LIL, .15), (.25, -.62, .130, BLU, -.15), (0, -.68, .145, VIO, 0)], .9, ((-1.6, .34), (1.6, .32), (-.8, .26), (.8, .24))); s.border(.048, ('b4bfe2', 'c4b8e0', 'a5c4e2'), ('6a5cba', '5478c0')); return s
def vines(W, H, seed, sky=None, fl=None):
    s = Art(W, H, seed); A = s.asp; r = s.r; s.crackle(int(95*max(.6, A)), sky or [MOSS, NOON, ROSY][seed % 3]); fl = fl or ['8a5cc4', 'c07cc0', '6a62c0', 'cf7ca4']; G = ['17745c', '4fa850', 'a4cc58']; n = max(2, int(round(A*3))); late = []; dx = 2*A/n
    for i in range(n):
        x0 = -A+dx*(i+.5); m = 1 if i % 2 else -1; z = dx*.36
        P = [(x0, -1.02), (x0+z*m*.9, -.72), (x0+z*m*.6, -.38), (x0-z*m*.7, -.10), (x0-z*m*.9, .24), (x0+z*m*.3, .50), (x0+z*m*.95, .76), (x0+z*m*.2, 1.02)]; s.rib(P, .017, ['7a6430', 'a88a3a', '8f9a48', 'c2a650'], 'stem', 1, tuple(np.linspace(.07, .93, 13)), n=44)
        for y0, d in ((-.62, 1), (-.02, -1), (.62, 1)): s.scroll(x0+z*m*d*.45, y0, z*1.7, PI/2+m*d*.5, m*d, ('7a6430', 'b0903c', 'd2b458'), False)
        for j, y0 in enumerate((-.62, -.46, -.32, -.16, 0, .15, .30, .45, .60, .75, .90)):
            px = np.interp(y0, [q[1] for q in P], [q[0] for q in P]); a = PI/2+(1 if j % 2 else -1)*m*1.0
            for o, L in ((0, .20), (.75, .15), (-.75, .15)): c = ['4d9150', '3a7a54', '86ad4e'][(i+j) % 3]; s.petal(px, y0, a+o, L, L*.27, lite(c, .1), .85, c2=dark(c, .16), cross=(.5,))
            if j % 2 == 0: late.append((px-m*z*.62*(1 if j % 4 else -1), y0+.07, fl[(i+j//2) % len(fl)], j)); s.rib([(px, y0), (px-m*z*.4*(1 if j % 4 else -1), y0+.02), (px-m*z*.62*(1 if j % 4 else -1), y0+.07)], .007, ['4fa850', 'a4cc58'], 'stem', 1)
    for x, y, c, t in late: s.bloom(x, y, .130 if t % 4 else .110, c, 5, t*.4+x)
    for sg in (-1, 1): s.lavs(sg*(A-.13), -1, 4, .46, -sg*.6, 1.05)
    for i in range(n): x0 = -A+dx*(i+.5); s.plant(x0, -1.02, [(x0+(.05 if i % 2 else -.05), -.56+.06*(i % 2), .145, [VIO, LIL, MAU][(i+seed) % 3], .1 if i % 2 else -.1)], .85, ((-1, .40), (1, .36), (-.6, .28), (.7, .62)))
    s.border(.046); return s
def ceiling(W, H, seed):
    s = Art(W, H, seed); A = s.asp; X, Y = s.xs[None]+0*s.ys[:, None], s.ys[:, None]+0*s.xs[None]; s.panes((np.floor((X+A)/(2*A)*22+.10*np.sin(Y*4))*100+np.floor((Y+1)*4+.12*np.sin(X*5))).astype(int), lambda x, y: s.rack(['f4e6b8', 'f1dfc0', 'c9d9ea', '9dbbe2', '8ca4da', 'a49ad6'], abs(x)/A, .6)); rows = [(.52, .02, .30, VIO, .0), (.74, .56, .22, LIL, .3), (.72, -.58, .22, MAU, -.3)] if A < 2.6 else [(.42, .02, .28, VIO, 0), (.58, .58, .20, LIL, .3), (.60, -.60, .20, MAU, -.3), (.80, .10, .20, BLU, .1)]
    for sg, L, w in ((1, .50, .055), (-1, .54, .055), (1, .30, .045), (-1, .32, .045)): x1 = -A+L*A; s.rib([(-A, sg*.05), (-A+(x1+A)*.5, sg*.12), (x1, sg*.42), (x1+.08*A, sg*.74), (x1-.04*A, sg*.84), (x1-.12*A, sg*.70)], w, ['2c6b4c', '4d9150', '86ad4e', 'c2c866'], 'leaf', 2, (.2, .35, .5, .65, .8), n=30)
    for fx, y0, k, c, t in rows: s.rib([(-A, y0*.15), (-A+A*(1-fx)*.45, y0*.30-.06), (-fx*A-k*.3, y0*.95), (-fx*A, y0)], .024, ['3b7a4a', '6a9a4c', 'a3b658'], 'stem', 1, (.2, .4, .6, .8)); s.iris(-fx*A, y0, k, c, -PI/2+t*.6)
    s.sun(0, 0, .25, 18, 1.05, 24); s.border(.055)
    h = W//2; g0 = max(s.grp)+1; k0 = len(s.cols); s.cols += s.cols[:]; s.wid += s.wid[:]; s.grp += [g+g0 for g in s.grp]; s.orn += s.orn[:]; s.lab[:, -h:] = s.lab[:, :h][:, ::-1]
    for z in (s.ink, s.lit, s.col): z[:, -h:] = z[:, :h][:, ::-1].copy()
    return s
HUES = [('b48cff', '6a35d8', 'ffd070'), ('ffe08a', 'c07828', 'b890ff'), ('8fffc0', '2a9a78', 'ffe08a'), ('8fb4ff', '2a48c8', 'e8ecff'), ('ff8f9c', 'b02850', 'ffd070'), ('ffd0ea', 'e05cc0', '8fb4ff'), ('9ce8ff', '2888c8', 'fff0b0'), ('ffb890', 'd0583c', 'b48cff'), ('c8c8ff', '4a4a98', 'ff8fd0'), ('f0a0ff', '9a30c8', '9ce8ff')]
def emblem(W, H, seed):
    s = Art(W, H, seed); a, b, d = HUES[seed]; pa = [mix(a, 'f1e8d2', z) for z in (.45, .60, .78, .66)]; s.lattice(6, 8, pa, .0, [b, lite(b, .3)]); q, x, y = s.win(-.5, .5, -.6, .9)
    for sx in (-1, 1): s.scroll(sx*.10, .74, .20, 0 if sx > 0 else PI, sx, (dark(d, .2), d, lite(d, .4))); s.scroll(sx*.10, -.50, .20, 0 if sx > 0 else PI, -sx, (dark(d, .2), d, lite(d, .4)))
    for sg in (-1, 1): s.lavs(sg*(s.asp-.17), -1, 4, .44, -sg*.7, 1.)
    s.leaf(0, -1.02, .22, .36, .024); s.leaf(0, -1.02, -.22, .36, .024); e = np.abs(x)/.40+np.abs(y-.15)/.56; g = s.new(); k = (np.arctan2((y-.15)/.56, x/.40)/(2*PI)*4 % 4); k4 = (k*4).astype(int)
    for i in range(16): s.add(q, (e < 1) & (e > .82) & (k4 == i), s.opal(q, d if i % 2 else lite(d, .3)), g, wid=1.6)
    s.add(q, (e <= .82) & (e > .75), b); g = s.new(); an = (np.arctan2(y-.15, x)/(2*PI)*16+.5) % 16; [s.add(q, (e <= .75) & (an.astype(int) == i), s.opal(q, s.shade(['fff8e0', lite(a, .3), a], e/.75)), g, wid=1.3) for i in range(16)]
    s.rib([(0, -.24), (.02, -.05), (0, .15)], .014, ['3b7a4a', 'a3b658'], 'stem', 1, (.5,)); s.leaf(0, -.25, .10, .26, .020); s.leaf(0, -.25, -.10, .22, .020); s.iris(0, .19, .185, (dark(b, .15), mix(b, a, .35), lite(a, .30))); s.border(.055, (lite(a, .5), lite(b, .35), lite(d, .4)), (d, dark(d, .15))); return s
def sign(S, i):
    s = Art(S, S, i); c = ['7a3fd0', 'c03080', '1f70b0', '4a30b0'][i]; X, Y = s.xs[None], s.ys[:, None]; q = (slice(None), slice(None)); s.rays(0, 0, 20, [.80, 1.1], ['fff4d8', 'fff0cc', 'ffe0a0', lite(c, .55), lite(c, .3)]); s.ring(0, 0, .74, .84, 28, ['ffc040', 'ffe08a']); s.beads(0, 0, .79, .030, 14, [c, 'f07828'])
    if i == 0:
        b = np.broadcast_to((np.hypot(X, Y-.22) < .36) & (Y < .34), s.lab.shape); g = s.new(); [s.add(q, b & (np.floor((X+.36)/.18) == k), s.opal(q, s.shade([c, lite(c, .35)], (Y+.14)/.5+0*X)), g) for k in range(4)]; s.add(q, b & (Y > .20), s.opal(q, 'ffb040'), g); s.rib([(0, -.12), (0, -.58)], .05, [c, lite(c, .3)], 'stem', 1, (.5,), n=2); s.rib([(-.26, -.56), (.26, -.56)], .05, [c, lite(c, .3), c], 'stem', 1, (.5,), n=2); s.disk(0, -.33, .075, 'ffd070')
        for sg in (-1, 1): s.rib([(sg*.06, -.50), (sg*.36, -.44), (sg*.56, -.16), (sg*.50, .14)], .045, ['17745c', '9ccc50'], 'leaf', 2, (.5,)); [s.disk(sg*(.44+.06*(k % 2)), -.36-.065*k, .042, 'a04ad8') for k in range(3)]
    if i == 1: [s.petal(math.cos(k*PI/3+PI/6)*.05, math.sin(k*PI/3+PI/6)*.05, k*PI/3+PI/6, .64, .10, '4fa850', c2='2f8a5c', veins=2) for k in range(6)]; s.bloom(0, 0, .62, c, 6)
    if i == 2:
        for a_ in (.72, -.72): s.petal(-.46, 0, a_+PI, .34, .11, lite(c, .2), c2=c, veins=2)
        s.rib([(.56, .02), (.20, .05), (-.20, -.02), (-.56, .02)], .27, [lite(c, .35), c, dark(c, .1), c], 'leaf', 3, (.25, .42, .58, .74), 2); s.petal(.05, .20, 2.4, .30, .09, 'ffb040', veins=2); s.disk(.38, .08, .055, 'fff4dc'); s.disk(.39, .08, .026, '20305c'); [s.disk(.60+.03*(k % 2), .20+.09*k, .028+.006*k, 'bfe8ff') for k in range(3)]
    if i == 3:
        for k in range(18): t = k*PI/9; s.rib([(math.cos(t)*.44, math.sin(t)*.44), (math.cos(t)*.68, math.sin(t)*.68)], .040, ['ffa830', 'ffe08a'] if k % 2 else ['8a68e8', 'd0b8ff'], 'flame', 1, n=2)
        D, E = np.hypot(X+.02, Y), np.hypot(X-.2, Y-.12); a = (np.arctan2(Y, X+.02)/(2*PI)*12 % 12).astype(int); g = s.new(); [s.add(q, (D < .5) & (a == k), s.opal(q, 'ffe8a0'), g) for k in range(12)]; s.add(q, (E < .42) & (D < .5), s.opal(q, '5a48c8')); s.star(.18, .12, .22); s.star(.02, .32, .09); s.star(.30, -.16, .08)
    return s
def lancet(S):
    s = Art(S, S, 81); s.crackle(120, ['a9c9b0', 'b9cfe4', '94b8e0', 'c4b8e0', 'c9d9ea', 'f1e4c0', 'f6ecd2']); s.sun(0, .58, .150, 14, 1.5, 28)
    for sg in (-1, 1): x = lambda *q: [(sg*a, b) for a, b in q]; s.whip(x((.96, -1), (.95, -.2), (.86, .5), (.48, .70), (.22, .42), (.40, .16), (.62, .30))); s.whip(x((.03, -1), (.06, -.4), (.02, .05), (.20, .30), (.34, .18))); s.lavs(sg*.86, -1, 5, .62, -sg*.6, 1.15); s.lavs(sg*.12, -1, 3, .46, sg*.5, 1.)
    s.spray(-.50, -1.02, 1, .95, 1., [(-.20, 1.08, .205, 1, .24), (.24, .84, .215, 0, -.28), (-.18, .50, .19, 2, .32)], [VIO, LIL, MAU]); s.spray(.50, -1.02, -1, .95, .96, [(-.20, 1.10, .205, 2, .24), (.22, .80, .215, 1, -.28), (-.18, .52, .19, 0, .32)], [BLU, VIO, LIL]); s.border(.045); return s
T = (768, 1536)
ALL = {'fo_g_c_b3622929476': lambda: sunwin(*T, 9, True), 'g_a_b2167059824': lambda: iriswin(*T, 142), 'g_a_b3822923838': lambda: iriswin(*T, 133), 'g_b_b1128189765': lambda: sunwin(*T, 143), 'g_side_b1716723663': lambda: sunwin(*T, 6), 'g_su_b938223444': lambda: sunwin(*T, 10),
    'g_big_b1568233427': lambda: lancet(1280), 'g_dome_b2646618973': lambda: dome(1280, 4), 'g_dome_b2840874862': lambda: dome(1536, 5), 'g_fan_b3654066653': lambda: ceiling(1536, 768, 94), 'g_roof_b997657414': lambda: ceiling(1536, 768, 93), 'g_sky_b4068533337': lambda: ceiling(1400, 420, 103),
    'g_iw_b1032036471': lambda: iriswin(*T, 3), 'g_moon_b362642465': lambda: moon(*T, 5), 'g_rose_b1981339210': lambda: rose(1280, 3), 'g_rose_b2300694221': lambda: rose(1152, 52), 'gd_g_rot_b3557714741': lambda: rose(1152, 12), 'g_up_b3167311214': lambda: iriswin(768, 1152, 51),
    'g_v_b3090036597': lambda: vines(1280, 1280, 101), 'g_v2_b3168042173': lambda: vines(1152, 1152, 102), 'g_vv_b3640876444': lambda: vines(1280, 1280, 9), 'g_winlit_b2540363704': lambda: vines(768, 1536, 5),
    'g_w0_b1821672467': lambda: iriswin(960, 1536, 1), 'g_w1_b331179886': lambda: iriswin(960, 1536, 2, 7), 'g_w2_b332808817': lambda: iriswin(960, 1536, 4, 7), 'gd_g_ruin_b2105079266': lambda: iriswin(*T, 21)}
D = '3275374915 3271098320 1812835249 4252490370 2049467433 1871272181 3572750354 428628955 129128019 4009257920'.split()
for i, b in enumerate(D): ALL['g_d%d_b%s' % (i, b)] = lambda i=i: emblem(576, 1152, i)
for i, b in enumerate('2996324029 2033015586 1687540817 638362738'.split()): ALL['g_i%d_b%s' % (i, b)] = lambda i=i: sign(640, i)
SHOPS = [('ffd890', 'ffb060', 'ffe8c0', 'ff9f80'), ('ffb0e0', 'e07cf0', 'ffd0f0', 'b48cff'), ('80d8e8', '70a8e8', 'ffe0a0', 'ffb070'), ('b080e8', '8f60d0', 'ffc080', 'e088b0')]; TINT = ['e0a050', 'c050a0', '3890b0', '5a48c8']
for i, b in enumerate('405548687 604728042 3057592085 1624725969'.split()): ALL['g_s%d_b%s' % (i, b)] = lambda i=i: vines(1152, 768, 94+i, [lite(c, .45) for c in SHOPS[i]], [TINT[i], 'b080f4', lite(TINT[i], .3), '8a68f0'])
# ---- the same windows at every other shape they are built in: drawn anew for each, never pulled (names from tools/glass_fit.gd)
def fanlight(W, H, seed):
    """a wide low window over a door: half a sun rising from the sill, irises to both sides, a band of panes round the arch"""
    s = Art(W, H, seed); A = s.asp; X, Y = s.xs[None], s.ys[:, None]; far = math.hypot(A, 2)
    s.rays(0, -1, 44 if A < 3 else 60, list(np.linspace(.62, far, 7 if A < 3 else 9)[:-1]), ['f6d98a', 'f5dc9c', 'f3e8c8', 'cfdcea', 'a5bfe2', '92b6e0', '8a9ada']); s.sun(0, -1, .40, 16, min(far, 3.2), 20)
    n = 1 if A < 2.1 else 2 if A < 3 else 4; P = [VIO, LIL, MAU, BLU]
    for m in (-1, 1):
        for i in range(n):
            x0 = A*(.52 if n == 1 else (.40+.36*i if n == 2 else .27+.185*i)); hi = -1+2*math.sqrt(max(0, 1-(x0/A)**2)); y0 = min(hi-.62, .22-.16*(i % 2)); k = .30 if n > 1 else min(.30, .20*A)
            s.plant(m*x0*.86, -1.02, [(m*x0, y0, k, P[(i+(m > 0)*2+seed) % 4], -m*.18)], 1.25, ((-1, .62), (1, .56), (-.5, .40), (.6, .80)))
        s.lavs(m*A*(.80 if n < 3 else .88), -1, 4, .62, -m*.5, 1.5)
    q = (slice(None), slice(None)); e = np.hypot(X/A, (Y+1)/2); a = np.arctan2((Y+1)/2, X/A)/PI; N = int(16+7*A); wx = .085/A if A > 1 else .085
    for lo, hi, mul, cs, wd in ((.955, 9, 1, ('f2dfae', 'ecd49a', 'f6e8c4'), 2.2), (.925, .955, 2, ('d98a2c', 'e6a43c'), 1.5)):
        g = s.new(); k = np.clip((a*N*mul).astype(int), 0, N*mul-1); band = (e >= lo) & (e < hi); [s.add(q, band & (k == i), cs[i % len(cs)], g, wid=wd) for i in range(N*mul)]
    g = s.new(); k = np.floor((X+A)/(2*A)*int(9*A)).astype(int); k = np.broadcast_to(k, s.lab.shape); band = np.broadcast_to(Y < -.925, s.lab.shape); [s.add(q, band & (k == i), ('f2dfae', 'ecd49a', 'f6e8c4')[i % 3], g, wid=2.2) for i in range(int(9*A)+1)]
    return s
def broad(W, H, seed, sun=(0, .58, .150)):
    """a broad window: two iris plants leaning together under one round sun"""
    s = Art(W, H, seed); A = s.asp; P = [VIO, LIL, MAU, BLU]; P = P[seed % 4:]+P[:seed % 4]; cx, cy, r = sun; s.crackle(int(130*A), [DAWN, NOON, ROSY][seed % 3]); s.sun(cx, cy, r, 14 if r < .2 else 18, 1.5, 28)
    for sg in (-1, 1):
        x = lambda *q: [(sg*a*A, b) for a, b in q]; s.whip(x((.95, -1), (.94, -.2), (.88, .5), (.60, .90), (.40, .84))); s.whip(x((.03, -1), (.07, -.55), (.02, -.30), (.16, -.16), (.30, -.28))); s.lavs(sg*(A-.14), -1, 5, .62, -sg*.6, 1.15); s.lavs(sg*.10, -1, 3, .40, sg*.5, 1.)
    s.spray(-.50*A, -1.02, 1, .95*max(A, .74), 1., [(-.20, 1.02, .19, 1, .24), (.18, .74, .20, 0, -.28), (-.20, .46, .175, 2, .32)], P); s.spray(.50*A, -1.02, -1, .95*max(A, .74), .96, [(-.20, 1.04, .19, 2, .24), (.18, .70, .20, 1, -.28), (-.20, .48, .175, 3, .32)], P); s.border(.045); return s
def slim(W, H, seed):
    """a tall slit in a tower: one iris climbing towards a small sun"""
    s = Art(W, H, seed); A = s.asp; s.crackle(46, [MOSS, NOON, ROSY][seed % 3]); s.sun(0, .70, .085, 10, .9, 14); s.whip([(-A*.7, -1), (-A*.75, -.3), (A*.6, .0), (A*.55, .34), (-A*.4, .46)])
    s.plant(0, -1.02, [(-.05, .22, .125, LIL, .15), (.07, -.10, .13, VIO, -.15), (-.06, -.42, .12, MAU, .15)], .8, ((-1, .80), (1, .66), (-.6, .42), (.7, .52))); s.lavs(A*.5, -1, 3, .34, -.3, .8); s.border(.035); return s
def fitted(name, W, H):
    base = name.split('~')[0]; a = W/H; n = sum(map(ord, base)) % 90
    if '~roof' in name: return ceiling(W, H, n)
    if '~gable' in name: return fanlight(W, H, n)
    if base.startswith('g_d') and base[3].isdigit(): return emblem(W, H, int(base[3]))
    if base.startswith('g_s') and base[3].isdigit(): i = int(base[3]); return vines(W, H, 94+i, [lite(c, .45) for c in SHOPS[i]], [TINT[i], 'b080f4', lite(TINT[i], .3), '8a68f0'])
    if a < .4: return slim(W, H, n)
    if base.startswith(('g_v', 'g_winlit')): return vines(W, H, {'g_v_': 101, 'g_v2': 102}.get(base[:4], 5))
    if base.startswith('g_w') and a > .7: return broad(W, H, int(base[3])+1, (0, .339, .30))      # behind the town hall's round windows, sun and all
    if base.startswith(('g_su', 'g_side', 'g_b_', 'fo_g_c')): return rose(W, n) if base.startswith('g_su') and W == H else fanlight(W, H, n) if a > 1.05 else broad(W, H, n) if a > .83 else sunwin(W, H, n, base.startswith('fo'))
    return broad(W, H, n) if a > .75 else iriswin(W, H, n)
if __name__ == '__main__' and only and only.startswith('fit '):
    todo = [l.split()[1:] for l in open(only[4:]) if l.startswith('FIT ')]
    for n, w, h in sorted(todo)[me::all_]: os.path.exists(os.path.join(out, n+'_l.png')) or fitted(n, int(w), int(h)).done(n)
elif __name__ == '__main__':
    for n in [n for n in sorted(ALL) if not only or any(o in n for o in only.split(','))][me::all_]: os.path.exists(os.path.join(out, n+'_l.png')) or ALL[n]().done(n)      # finished ones are kept
