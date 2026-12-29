# Draws the map of lawn and paving from the island's own floors. Reads world/paint/floors.json, writes paint_src/lawn.png
import sys, os, json; import numpy as np
sys.argv = sys.argv[:1]; here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here); import paint
W, H = 2048, 1408; k = 370/W; j = json.load(open(os.path.join(here, '..', 'paint_src', 'floors.json'))); m = json.load(open(os.path.join(here, '..', 'world', 'map.json')))
grass, pave, block = (np.zeros((H, W), bool) for _ in range(3)); px = lambda x, y: ((x+180)/k, (124.4-y)/k)
def tri(M, t):
    q = np.array([px(t[i], t[i+1]) for i in (0, 2, 4)]); x0, y0 = np.floor(q.min(0)).astype(int); x1, y1 = np.ceil(q.max(0)).astype(int)+1; x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, W), min(y1, H)
    if x1 <= x0 or y1 <= y0: return
    Y, X = np.mgrid[y0:y1, x0:x1]; X = X+.5; Y = Y+.5; e = [(q[(i+1) % 3, 0]-q[i, 0])*(Y-q[i, 1])-(q[(i+1) % 3, 1]-q[i, 1])*(X-q[i, 0]) for i in range(3)]; M[y0:y1, x0:x1] |= ((e[0] >= 0) & (e[1] >= 0) & (e[2] >= 0)) | ((e[0] <= 0) & (e[1] <= 0) & (e[2] <= 0))
for t in j['grass']: tri(grass, t)
for t in j['pave']: tri(pave, t)
for t in j['block']: tri(block, t)
Y, X = np.mgrid[0:H, 0:W]; X = (X+.5)*k-180; Y = 124.4-(Y+.5)*k
for c in m['zones']['island']['cols']:
    if c[7] < .5 and c[8] > .06:
        dx, dy = X-c[1], Y-c[2]
        block |= (dx/(c[3]+.05))**2+(dy/(c[4]+.05))**2 < 1 if c[0] == 1 else (np.abs(dx*c[5]+dy*c[6]) < c[3]+.05) & (np.abs(dy*c[5]-dx*c[6]) < c[4]+.05)
block |= ((X-130)/9.3)**2+((Y+2)/5.9)**2 < 1
def dist(S):                                 # metres to the nearest marked spot, by jumping outward
    I = np.where(S, np.arange(H*W).reshape(H, W), -1); yy, xx = np.mgrid[0:H, 0:W]; best = np.where(S, 0, 1e12); s = 64
    while s:
        for a in (-s, 0, s):
            for b in (-s, 0, s):
                J = np.full_like(I, -1); sy, sx = slice(max(0, a), H+min(0, a)), slice(max(0, b), W+min(0, b)); ty, tx = slice(max(0, -a), H+min(0, -a)), slice(max(0, -b), W+min(0, -b)); J[ty, tx] = I[sy, sx]
                d = np.where(J >= 0, (J//W-yy)**2+(J % W-xx)**2, 1e12); n = d < best; best = np.where(n, d, best); I = np.where(n, J, I)
        s //= 2
    return np.sqrt(np.minimum(best, 1e6))*k
d = dist(pave)-dist(~pave); open_ = (grass | pave) & ~block; near = dist(~grass & ~pave | block) > .12
im = np.zeros((H, W, 3), np.float32); im[..., 0] = np.clip(d/12+.5, 0, 1); im[..., 1] = open_ & near; im[..., 2] = pave; paint.wr(os.path.join(here, '..', 'paint_src', 'lawn.png'), im); print('lawn %.0f%% paving %.0f%%' % (100*grass.mean(), 100*pave.mean()))
