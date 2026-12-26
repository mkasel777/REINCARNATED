"""Detailed flowers for the garden only. Writes game/data/plants_fine.js; plants.js (every other place) is not touched.
Blender -b --factory-startup -P env/garden_hd.py"""
import os, sys, json, gzip, base64, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy
from mathutils import Vector
import bake as B
H = B.H; PI = math.pi; UP = Vector((0, 0, 1))
KINDS = ('iris', 'lav', 'fox', 'delph', 'poppy', 'daisy', 'hyd', 'rose', 'fern', 'wist')
PETAL = {'irisA', 'irisB', 'roseA', 'roseB', 'poppy', 'white', 'wist', 'blue', 'pink', 'lav'}; LEAF = {'leaf', 'fern', 'ivy', 'grass'}
STEM_, LEAF_, PETAL_, BELL_ = 40, 90, 150, 210     # what the vertex belongs to, read by the shader

class Fine(H.PM):
    """same plants, same random numbers, so every flower stands where it did; petals get real outlines, ruffles and a position for veins"""
    def __init__(s, seed): super().__init__(seed); s.X = []; s.q = 0
    def add(s, vs, fs, m, x=None): super().add(vs, fs, m); s.X += x if x is not None else [(128, 128, 128, STEM_)]*len(vs)
    def id(s): s.q += 1; return s.q*97 % 251
    def blade(s, p, d, up, L, w, m, bend=.5, seg=4, fold=.25, shape=None, kind=None, across=None):
        p, d, up = Vector(p), Vector(d).normalized(), Vector(up); u = d.cross(up); u = (u if u.length > 1e-4 else d.orthogonal()).normalized(); up = u.cross(d).normalized()
        pet = m in PETAL; sh = shape or (lambda t: math.sin(PI*min(1, .08+t*.92))**.75); us = across or ((-1, 1) if m == 'lav' else (-1, -.5, 0, .5, 1) if L > .06 and w > .012 and (pet or m == 'leaf') else (-1, 0, 1)); i_ = s.id(); ph = i_*.7
        n = seg+2 if pet and L > .06 else max(seg, 3) if pet and L > .05 else seg; ts = [1-(1-i/n)**(1.5 if pet else 1.15) for i in range(n+1)]; vs, xs, c, t0 = [], [], p.copy(), 0.
        ruf = {'irisA': .30, 'irisB': .24, 'poppy': .20, 'roseA': .10, 'roseB': .10}.get(m, 0) if L > .06 else 0
        for t in ts:
            a = -bend*t; dd = d*math.cos(a)+up*math.sin(a); nn = up*math.cos(a)-d*math.sin(a); c = c+dd*(L*(t-t0)); t0 = t
            W = w*sh(t)*(math.sqrt(max(0, 1-((t-.72)/.28)**2))*.96+.04 if pet and t > .72 else 1)     # round tip instead of a straight cut
            for k in us: vs.append(c+u*W*k+nn*W*fold*abs(k)**1.5+nn*w*ruf*math.sin(t*13+ph+k*1.7)*k*k*t); xs.append((int(127.5+127*k), int(255*t), i_, kind or (PETAL_ if pet else LEAF_ if m in LEAF else STEM_)))
        N = len(us); s.add(vs, [(i*N+k, i*N+k+1, (i+1)*N+k+1, (i+1)*N+k) for i in range(n) for k in range(N-1)], m, xs)
    def bell(s, c, e, q, m):
        """foxglove bell: narrow throat, belly, flared five-lobed lip"""
        e = Vector(e).normalized(); x = e.orthogonal().normalized(); y = e.cross(x); vs, xs, n, i_ = [], [], 10, s.id(); prof = ((0, .10), (.18, .24), (.6, .32), (.86, .40), (1.0, .56))
        for t, r in prof:
            for k in range(n+1): a = k*2*PI/n; lip = 1+(.16*math.cos(5*a) if t == 1 else 0); vs.append(Vector(c)+e*q*1.12*t*(1+(.05*math.cos(5*a) if t == 1 else 0))+(x*math.cos(a)+y*math.sin(a))*q*r*lip); xs.append((int(255*k/n), int(255*t), i_, BELL_))
        s.add(vs, [(i*(n+1)+k, i*(n+1)+k+1, (i+1)*(n+1)+k+1, (i+1)*(n+1)+k) for i in range(len(prof)-1) for k in range(n)], m, xs)

def spire(s, m):
    for i in range(3):
        b = s.rv()*.09; h = s.r.uniform(.75, 1.05); P = [b+UP*h*t+s.rv()*.01 for t in (0, .3, .6, 1)]; s.tube(P, .009, 'stem', 5, .004)
        for k in range(26):
            t = k/26; z = h*(.36+.62*t); a = k*2.4; q = .072*(1-.68*t); o = Vector((math.cos(a), math.sin(a), 0)); f = z/h; j = min(2, int(f/.3) if f < .6 else 2); lo = (0, .3, .6, 1)[j]; hi = (0, .3, .6, 1)[j+1]; c = P[j].lerp(P[j+1], (f-lo)/(hi-lo))
            if t > .86: s.blade(c, o*.5+UP, o, q*.8, q*.28, 'stem' if t > .93 else m, .2, 2, .5); continue
            if m == 'pink': s.bell(c, o-UP*.62, q, m); continue
            e = (o+UP*.12).normalized(); x = e.orthogonal().normalized(); y = e.cross(x); c = c+o*q*.34; s.tube([c-o*q*.34, c], .003, 'stem', 3)
            for g in range(5): A = g*2*PI/5+k; r = x*math.cos(A)+y*math.sin(A); s.blade(c, r+e*.22, e, q*.80, q*.40, m, -.25, 3, .22, lambda t: .35+.75*math.sin(PI*min(1, t*.62+.1)), None, (-1, 0, 1))
            for g in range(4): A = g*PI/2+k*.7; r = x*math.cos(A)+y*math.sin(A); s.blade(c+e*q*.05, r+e*1.1, e, q*.26, q*.11, 'white', .2, 1, .2)
    for i in range(12): s.blade(s.rv()*.06, s.rv(.7), UP, s.r.uniform(.22, .36), .05, 'leaf', .9, 6)
def hyd(s):
    for i in range(44): v = s.rv(s.r.uniform(.1, 1)); s.blade(v*s.r.uniform(.05, .3)+UP*s.r.uniform(.05, .5), v, UP, .22, .064, 'leaf', .6, 5, .16)
    for i in range(6):
        c = s.rv()*s.r.uniform(.05, .34)+UP*s.r.uniform(.55, .82); s.tube([c*.3, c], .008, 'stem', 4)
        for j in range(64):
            v = Vector(s.r.normal(size=3)); v.z = abs(v.z)*.9-.15; v.normalize(); x = v.orthogonal().normalized(); y = v.cross(x); R = .118+.022*((j*37) % 11)/10; a0 = j*1.1
            for q in range(4): a = a0+q*PI/2; s.blade(c+v*R, x*math.cos(a)+y*math.sin(a)+v*.12, v, .034, .0185, 'blue' if i % 2 else 'pink', .25, 3, .14, lambda t: .28+.80*math.sin(PI*min(1, t*.60+.12)), None, (-1, 1))
PR = dict(H.PR, fox=lambda s: spire(s, 'pink'), delph=lambda s: spire(s, 'blue'), hyd=hyd)

def main():
    out = B.Out(); mats = list(H.LM); kinds = {}
    for k in KINDS:
        kinds[k] = []
        for v in range(3):
            b = Fine(v*31+len(k)*7+ord(k[0])); PR[k](b); me = b.mesh('x'); me.calc_loop_triangles(); n = len(me.vertices); assert n == len(b.X)
            co = np.empty(n*3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); nr = np.empty(n*3, np.float32); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3)
            tr = np.empty(len(me.loop_triangles)*3, np.int32); me.loop_triangles.foreach_get('vertices', tr); mi = np.empty(len(me.loop_triangles), np.int32); me.loop_triangles.foreach_get('material_index', mi); row = np.zeros(n, np.uint8); row[tr.reshape(-1, 3)] = np.array([mats.index(m) for m in b.M], np.uint8)[mi][:, None]
            c = co.mean(0); lo, hi = co.min(0), co.max(0); X = np.array(b.X, np.uint8)
            ao = np.clip(np.linalg.norm(co-c, axis=1)/.5, 0, 1)**1.3*.75+.25 if k == 'rose' else np.full(n, .85) if k == 'wist' else np.clip(.35+.65*(co[:, 2]-lo[2])/max(1e-3, hi[2]-lo[2])*1.5, 0, 1)
            r = np.zeros(n, dtype=[('p', '<i2', 3), ('m', 'u1'), ('w', 'u1'), ('n', 'i1', 3), ('a', 'u1'), ('x', 'u1', 4)]); r['p'] = np.round(np.clip(co/2, -1, 1)*32767); r['m'] = row; r['w'] = X[:, 2]; r['n'] = np.round(nr*127); r['a'] = np.round(ao*255); r['x'] = X
            kinds[k].append(dict(v=out.add(r), i=out.add(tr.astype(np.uint16 if n < 65536 else np.uint32)), big=int(n >= 65536), n=len(tr), lo=lo.tolist(), hi=hi.tolist()))
    h = json.dumps(dict(kinds=kinds, stride=16)).encode(); z = gzip.compress(len(h).to_bytes(4, 'little')+h+b' '*((-len(h)) % 4)+bytes(out.b), 9)
    open(os.path.join(B.GAME, 'plants_fine.js'), 'w').write('ZONEDATA("plants_fine","%s");' % base64.b64encode(z).decode()); print('FINE', {k: v[0]['n']//3 for k, v in kinds.items()}, '%.1f MB' % (len(z)*4/3e6))
main()
