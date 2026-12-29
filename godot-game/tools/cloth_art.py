# Draws the patterns for table linen, one per channel, each repeating: red = iris figures woven tone on tone, green = embroidered stems and leaves for a border, blue = its flowers.
# Blender -b --factory-startup -P tools/cloth_art.py        (then tools/cloth_build.gd)
import os, sys, math, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from glass_relief import save
S = 512; v, u = np.mgrid[0:S, 0:S].astype(np.float32)/S+.5/S
ss = lambda a, b, x: np.clip((x-a)/(b-a), 0, 1)**2*(3-2*np.clip((x-a)/(b-a), 0, 1))
def el(x, y, cx, cy, a, rx, ry, soft=.10):      # an oval, wrapped round the edges
    dx, dy = (x-cx+.5) % 1-.5, (y-cy+.5) % 1-.5; d = np.sqrt(((dx*math.cos(a)+dy*math.sin(a))/rx)**2+((-dx*math.sin(a)+dy*math.cos(a))/ry)**2); return 1-ss(1-soft, 1+soft, d)
def figure(cx, cy, k):
    m = el(u, v, cx, cy+.20*k, 0, .065*k, .15*k); E = lambda *q: np.maximum(m, el(u, v, *q))
    for s in (-1, 1):
        for q in ((cx+s*.11*k, cy+.15*k, s*.55, .050*k, .13*k), (cx+s*.15*k, cy-.01*k, s*1.15, .050*k, .13*k), (cx+s*.10*k, cy-.27*k, -s*.45, .028*k, .15*k)): m = E(*q)
    m = E(cx, cy-.06*k, 0, .045*k, .12*k); return E(cx, cy-.26*k, 0, .012*k, .16*k)
R = np.maximum(figure(.25, .25, .50), figure(.75, .75, .50))
d = np.abs(((u+v) % 1)-.5), np.abs(((u-v) % 1)-.5)      # a lattice of double lines round the figures
for q in d: R = np.maximum(R, .8*(1-ss(.006, .012, np.abs(q-.018)))); R = np.maximum(R, el(u, v, .25, .75, 0, .035, .035)); R = np.maximum(R, el(u, v, .75, .25, 0, .035, .035))
# the border: u along it, v across; one wave of vine to a repeat
y = .5+.20*np.sin(u*2*np.pi); slope = np.sqrt(1+(.20*2*np.pi*np.cos(u*2*np.pi))**2); G = 1-ss(.020, .034, np.abs(v-y)/slope); B = np.zeros_like(u)
for i in range(8):
    t = (i+.5)/8; a = math.atan(.20*2*math.pi*math.cos(t*2*math.pi)); s = 1 if i % 2 else -1; cy = .5+.20*math.sin(t*2*math.pi); w = a+s*.95; L = .085
    G = np.maximum(G, el(u, v, t+math.cos(w)*L, cy+math.sin(w)*L, w, .080, .030))
for cx, cy, k in ((.25, .36, 1.), (.75, .64, 1.)):
    for i in range(5): a = i*2*math.pi/5+cx; B = np.maximum(B, el(u, v, cx+math.cos(a)*.075*k, cy+math.sin(a)*.075*k, a, .066, .042))
    c = el(u, v, cx, cy, 0, .030, .030); B = B*(1-c); G = np.maximum(G*(1-ss(.2, .8, B)), c)
st = .80+.20*np.sin((u+v)*S*.9)      # thread by thread
save(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'paint_src', 'damask.png'), np.stack([R, G*st, B*st, np.ones_like(R)], -1).astype(np.float32)); print('CLOTH ok')
