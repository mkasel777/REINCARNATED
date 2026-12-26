"""Draws plan/map_plan.svg and prints route lengths. 1 unit = 1 metre, north is up."""
import math, heapq
N = dict(hall=(0,-20), hallN=(0,20), hallW=(-20,0), hallE=(20,0), dorm=(-54,0), dormW=(-74,0), pool=(-105,0), fount=(0,44), fW=(-16,47), fE=(16,47), w1=(-44,66), theatre=(-78,64), e1=(40,66), maze=(63,69), garden=(48,0), gE=(76,0), g2=(92,0), shack=(92,-14), park=(110,0), rest=(0,-30), restS=(0,-66), pier=(0,-100), pN=(-128,31), parkN=(128,26), parkS=(122,-34), se=(60,-52), sw=(-50,-50), dS=(-64,-28))
OLD = ['hall-hallN','hall-hallW','hall-hallE','hallN-hallW','hallN-hallE','hallW-dorm','dorm-dormW','dormW-pool','hallN-fount','fount-fW','fount-fE','fW-w1','w1-theatre','fE-e1','e1-maze','hallE-garden','garden-gE','gE-g2','g2-shack','g2-park','hall-rest','rest-restS','restS-pier']
NEW = {'pool-pN':[], 'pN-theatre':[(-118,52)], 'maze-parkN':[(104,60)], 'park-parkN':[(112,16)], 'park-parkS':[(110,-20)], 'shack-se':[(84,-38)], 'parkS-se':[(96,-54)], 'se-restS':[(30,-64)], 'restS-sw':[(-26,-62)], 'sw-dS':[], 'dS-dormW':[(-78,-20)]}
SEC = {'shack-restS':('Tunnel A: shack hatch to food court cellar'), 'fount-hallN':('Tunnel B: behind waterfall to town hall gallery')}
def run(edges):
    g = {}
    for e, m in edges:
        a, b = e.split('-'); P = [N[a], *m, N[b]]; d = sum(math.dist(p, q) for p, q in zip(P, P[1:])); g.setdefault(a, []).append((b, d)); g.setdefault(b, []).append((a, d))
    def sp(a, b):
        D = {a: 0}; h = [(0, a)]
        while h:
            d, u = heapq.heappop(h)
            if u == b: return d
            for v, w in g[u]:
                if d+w < D.get(v, 1e9): D[v] = d+w; heapq.heappush(h, (d+w, v))
    return sp
o = [(e, []) for e in OLD]; a = run(o); b = run(o+list(NEW.items())); c = run(o+list(NEW.items())+[('shack-restS', [])])
K = ['hall','dorm','pool','theatre','fount','maze','garden','shack','park','restS','pier']
print('metres, current paths -> with new paths')
for i, u in enumerate(K):
    for v in K[i+1:]: print(f'{u:8}{v:8}{a(u,v):6.0f} ->{b(u,v):5.0f}  jog {b(u,v)/4:4.0f}s  walk {b(u,v)/2:4.0f}s')
print('shack-restS by tunnel', round(c('shack','restS')))
X = lambda x: 700+x*3.55; Y = lambda y: 455-y*3.2
def rim(t):
    bay = 1-.36*math.exp(-(((t+math.pi/2+math.pi) % (2*math.pi)-math.pi)/.36)**2); w = 1+.05*math.sin(3*t+1)+.035*math.sin(7*t); return 172*bay*w*math.cos(t), (122 if math.sin(t) > 0 else 108)*bay*w*math.sin(t)
s = ['<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1400 1010" width="1400" height="1010" font-family="Helvetica, Arial, sans-serif"><rect width="1400" height="1010" fill="#dbe8ee"/>']
s.append('<polygon fill="#cddbb4" stroke="#b79f73" stroke-width="7" points="'+' '.join(f'{X(p[0]):.0f},{Y(p[1]):.0f}' for p in (rim(i*math.pi/90) for i in range(180)))+'"/>')
line = lambda P, st: s.append('<polyline fill="none" '+st+' points="'+' '.join(f'{X(x):.0f},{Y(y):.0f}' for x, y in P)+'"/>')
for e in OLD: p, q = e.split('-'); line([N[p], N[q]], 'stroke="#f7efdd" stroke-width="13" stroke-linecap="round"')
for e, m in NEW.items(): p, q = e.split('-'); line([N[p], *m, N[q]], 'stroke="#d9772f" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"')
line([(92,-22),(60,-34),(12,-52)], 'stroke="#5a3f9a" stroke-width="5" stroke-dasharray="4 9" stroke-linecap="round"'); line([(5,60),(9,40),(9,18)], 'stroke="#5a3f9a" stroke-width="5" stroke-dasharray="4 9" stroke-linecap="round"')
def box(x, y, w, h, c): s.append(f'<rect x="{X(x-w/2):.0f}" y="{Y(y+h/2):.0f}" width="{w*3.55:.0f}" height="{h*3.2:.0f}" rx="5" fill="{c}" stroke="#4a4038" stroke-width="2"/>')
I, O_ = '#e9c9a4', '#b9d0e6'
s.append(f'<ellipse cx="{X(0)}" cy="{Y(0)}" rx="85" ry="77" fill="{I}" stroke="#4a4038" stroke-width="2"/>'); box(-64,0,20,54,I); box(-88,84,30,34,I); box(0,-48,24,36,I); box(93,-20,10,9,I); box(-128,0,46,58,O_); box(0,60,34,30,O_); box(80,82,34,26,O_); box(58,0,40,50,O_)
s.append(f'<ellipse cx="{X(130)}" cy="{Y(-4)}" rx="74" ry="92" fill="{O_}" stroke="#a8583c" stroke-width="8"/>'); box(0,-88,8,42,'#a9805a')
def lab(x, y, t, u='', k=17): s.append(f'<text x="{X(x):.0f}" y="{Y(y):.0f}" text-anchor="middle" font-size="{k}" font-weight="700" fill="#2b2622">{t}</text>'+(f'<text x="{X(x):.0f}" y="{Y(y)+18:.0f}" text-anchor="middle" font-size="13" fill="#2b2622">{u}</text>' if u else ''))
lab(0,1,'Town hall','trial + meetings'); lab(-64,3,'Dorms','10 rooms',16); lab(-88,86,'Theatre','memory reels'); lab(0,-46,'Food court','+ dining',15); lab(-128,2,'Pool','changing cabins'); lab(0,62,'Fountain court','waterfall'); lab(80,84,'Hedge maze','statue centre'); lab(58,3,'Garden','lavender + iris'); lab(130,-3,'Park','track + pond'); lab(93,-33,'Shack','',15); lab(0,-114,'Pier','arrival',15)
H = [(-140,-20),(-116,-20),(-134,20),(-96,74),(-80,74),(-88,97),(-69,-20),(-58,18),(-9,-10),(9,-10),(-8,-60),(7,-34),(12,51),(-13,73),(70,74),(94,92),(88,74),(44,18),(72,-19),(97,-20),(90,-23),(130,14),(120,-20),(142,-14)]
for x, y in H: s.append(f'<circle cx="{X(x):.0f}" cy="{Y(y):.0f}" r="7" fill="#b3202c" stroke="#fff" stroke-width="2"/>')
L = [('Existing path','<line x1="0" x2="34" stroke="#f7efdd" stroke-width="12"/>'),('New path','<line x1="0" x2="34" stroke="#d9772f" stroke-width="7"/>'),('Secret tunnel','<line x1="0" x2="34" stroke="#5a3f9a" stroke-width="5" stroke-dasharray="4 7"/>'),('Hiding spot','<circle cx="17" r="7" fill="#b3202c" stroke="#fff" stroke-width="2"/>'),('Loads through a door','<rect y="-9" width="34" height="18" rx="4" fill="#e9c9a4" stroke="#4a4038"/>'),('Open air, no loading','<rect y="-9" width="34" height="18" rx="4" fill="#b9d0e6" stroke="#4a4038"/>')]
for i, (t, m) in enumerate(L): s.append(f'<g transform="translate({36+i*225},975)">{m}<text x="46" y="6" font-size="15" fill="#2b2622">{t}</text></g>')
s.append(f'<g transform="translate(1180,905)"><line x2="{50*3.55:.0f}" stroke="#2b2622" stroke-width="4"/><text y="-9" font-size="14" fill="#2b2622">50 m, about 13 s jogging</text></g><text x="40" y="56" font-size="19" font-weight="700" fill="#2b2622">N ↑</text></svg>')
open('plan/map_plan.svg', 'w').write('\n'.join(s))
