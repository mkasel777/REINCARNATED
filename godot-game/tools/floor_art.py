# Paints the inlaid floor of the town hall by the rules of the stained glass: every piece one flat colour, shading only by cutting more pieces, bold dark outlines.
# One quarter is drawn; the shader turns it round for the other three. Lines that meet the quarter's edge are joints, so no seam shows.
# Blender -b --factory-startup -P tools/floor_art.py -- <folder> 0 1 [dots along the quarter's side]
import sys, os, math, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import glass_art as ga
from glass_art import Art, PI, mix, lite, dark, VIO, LIL, MAU, BLU
Q = int((sys.argv[sys.argv.index('--')+4:] or ['3072'])[0]); M = Q//16; N = Q+M; ga.THICK, ga.THIN = 5.4*Q/3072, 2.3*Q/3072
C, S_ = math.cos, math.sin
CREAM = ['f0e2c4', 'e9d8b6', 'f4ead2', 'e4d3b4']; COOL = ['cdd3e4', 'd9dcea', 'c3cbe0']
s = Art(N, N, 7); s.asp = 1.; s.px = 1/Q; s.xs = ((np.arange(N)+.5-M)/Q).astype(np.float32); s.ys = s.xs.copy()
X, Y = s.xs[None]+0*s.ys[:, None], s.ys[:, None]+0*s.xs[None]; R = np.hypot(X, Y); A = np.arctan2(Y, X)
def at(r, a): return (C(a)*r, S_(a)*r)
def band(r0, r1, n, cs, ph=0., wid=1.): 
    k = np.floor(A/(2*PI)*n+ph).astype(int); g = s.new(); m = (R >= r0) & (R < r1)
    for i in np.unique(k[m]): s.add((slice(None), slice(None)), m & (k == i), cs[int(i) % len(cs)], g, wid=wid, j=.03)
def almond(a, r0, r1, w, cs, joints, alt=.10, p=.85):
    """pointed at both ends, a joint along its middle, others across it like the veins of a leaf"""
    u, v = X*C(a)+Y*S_(a), -X*S_(a)+Y*C(a); t = np.clip((u-r0)/(r1-r0), 1e-4, 1-1e-4); h = w*np.sin(PI*t**p); m = (u > r0) & (u < r1) & (np.abs(v) < h); g = s.new(); k = sum((t-np.abs(v)/w*.045 > j).astype(int) for j in joints); n = len(joints)
    for sd in (0, 1):
        for i in range(n+1): s.add((slice(None), slice(None)), m & ((v < 0) == bool(sd)) & (k == i), ga.dark(mix(cs[int(i/(n+1e-6)*(len(cs)-1))], cs[min(int(i/(n+1e-6)*(len(cs)-1))+1, len(cs)-1)], (i/(n+1e-6)*(len(cs)-1)) % 1), alt*sd*1.6), g, j=.03)
def lens(a, d, r, w, cs):
    """the same, lying along the border"""
    t = (np.angle(np.exp(1j*(A-a)))/d+1)/2; v = R-r; m = (t > 0) & (t < 1) & (np.abs(v) < w*np.sin(PI*np.clip(t, 0, 1))); g = s.new()
    for i in range(4): s.add((slice(None), slice(None)), m & ((v < 0) == bool(i % 2)) & ((t > .5) == bool(i//2)), cs[i], g, j=.02)
# the ground: quiet pale stone, in few large pieces, cooler outwards
for r0, r1, n, cs, ph in ((0, .22, 16, CREAM[:2], 0), (.22, .40, 24, [CREAM[0], CREAM[2]], 0), (.40, .56, 32, [CREAM[1], CREAM[2], CREAM[0], CREAM[3]], 0), (.56, .73, 32, [CREAM[2], COOL[1], CREAM[0], COOL[1]], .0), (.73, .90, 48, [COOL[0], COOL[1], COOL[2], COOL[1]], 0)): band(r0, r1, n, cs, ph)
# lavender beside the almonds
for i in range(-1, 4):
    a = i*PI/4
    for sg in (-1, 1):
        for j, (d, h, k) in enumerate(((.150, .30, 1.0), (.205, .25, .85))):
            f = lambda t, d=d, h=h, sg=sg, a=a: at(.575+h*t, a+sg*(d+.055*t*t)); s.rib([f(0), f(.4), f(.7), f(1)], .0042, ['4f8456', '86a65c'], 'stem', 1, (.35,)); g = s.new(); n = 8
            for q in range(n):
                t = .46+.54*q/(n-1); x, y = f(t); z = .026*k*(1.25-t*.6); w = a+sg*(d+.11*t)
                for e, o in enumerate((-1, 1)): s.petal(x, y, w+o*(.95-.4*t), z*1.35, z*.55, ['6b46b4', '8d68d0', 'b094e4', '5a389e'][(q+e*2) % 4], .8, g=g)
            s.petal(*f(1), w, .028*k, .009*k, 'b094e4', .8, g=g)
# great almonds, on the axes and between: a rim, an inner rim, a heart, each cut across
for i in range(-1, 4):
    a = i*PI/4; warm = i % 2 == 0; o, l, h = (['c8501c', 'e07a26', 'f0a43c'], ['f6cf7c', 'fbe3a8'], ['8a3a86', 'b45fa4']) if warm else (['24459c', '3b6cc4', '6f9ade'], ['c4d8f0', 'e4ecf6'], ['5a389e', '8d68d0'])
    almond(a, .490, .892, .088, [o[0], o[1], o[2], o[1], o[0]], (.18, .34, .50, .66, .82))
    almond(a, .550, .832, .053, [l[0], l[1], l[0]], (.34, .66), .05); almond(a, .605, .777, .026, [h[0], h[1], h[0]], (.5,), .14)
# twelve petals round the sun, orange and violet
for i in range(-1, 5):
    a = i*PI/6; c = ['c8501c', 'e07a26', 'efa040', 'f7cf84'] if i % 2 == 0 else ['4a2c96', '6d48bc', '9670d4', 'c4a8ea']
    almond(a, .165, .480, .056, c, (.24, .46, .68), .12, .80); almond(a, .225, .410, .019, [lite(c[2], .3), lite(c[3], .3)], (.5,), .06, .8)
# eight irises, looking outwards, each with two blades
for i in range(-1, 4):
    a = i*PI/4+PI/8
    for sg, r1, w in ((1, .70, .017), (-1, .66, .016)): s.rib([at(.44, a), at(.52, a+sg*.05), at(.61, a+sg*.17), at(r1, a+sg*.235), at(r1+.035, a+sg*.20)], w, ['1f5c44', '3f8450', '78a24c', 'b8c262'], 'leaf', 2, (.25, .48, .70), n=22)
    s.rib([at(.43, a), at(.55, a+.01), at(.66, a)], .0075, ['3b7a4a', 'a3b658'], 'stem', 1, (.3, .65)); s.iris(*at(.745, a), .098, [VIO, LIL][i % 2], a-PI/2, 1 if i % 2 else -1)
# the sun
s.sun(0, 0, .092, 16)
# the border: gold line, long pale stones with discs between, gold line
band(.900, .912, 64, ['d9a040', 'c98a30'], 0, .8); band(.912, .980, 32, ['5a3fa8', '4a6cc0'], 0); g = s.new()
for i in range(-1, 18):
    a = (i+.5)*PI/16; x, y = at(.946, a); w = .5*PI/16*.946
    lens(a, .084, .946, .026, ['f0e2c4', 'e2d2b0', 'f8efda', 'ebdcbc']); s.disk(x, y, .0155, ['e07a26', 'c8447c', 'efb040', '7a50c8'][i % 4]); s.disk(x, y, .0075, 'fbe6b0')
band(.980, 1.6, 64, ['d9a040', 'c98a30'], 0, .8)
def done():
    save = ga.save
    def cut(path, img): save(path, img[M:, M:])
    ga.save = cut; s.done('floor_hall')
done()
