# The sound of water, made from sums: thousands of tiny bubbles, each ringing for an instant, over a soft rush. Every loop joins its own start.
# Run: Blender -b --factory-startup -P tools/make_water.py    Out: sound/water.bin (16-bit, left and right) and sound/water.json
import numpy as np, json, os
R = 32000; HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); g = np.random.default_rng(11)
def rush(n, shape):                 # noise coloured by shape(frequency), going round without a seam
    f = np.fft.rfftfreq(n, 1/R); return np.stack([(lambda s: s/np.abs(s).max())(np.fft.irfft(np.exp(2j*np.pi*g.random(len(f)))*shape(f), n)) for _ in (0, 1)])
def band(lo, hi, tilt=0.): return lambda f: np.where(f > 5, (np.maximum(f, 5)/lo)**2/(1+(np.maximum(f, 5)/lo)**2)/(1+(f/hi)**2)*(np.maximum(f, 5)/lo)**-tilt, 0)
def slow(n, secs, deep):            # gentle swelling, also seamless
    k = max(1, round(n/R/secs)); t = np.arange(n)/n*2*np.pi; s = sum(np.sin(t*(k+i)+g.random()*6.28)*.6**i for i in range(4)); s = (s-s.min())/(s.max()-s.min()); return 1-deep+deep*s
def bubbles(n, each, lo, hi, ring=1., power=1.4):      # each: how many a second
    o = np.zeros((2, n), np.float32)
    for _ in range(int(each*n/R)):
        f = lo*(hi/lo)**g.random(); a = (lo/f)**.6*g.random()**power; d = 13*(f/600)**1.05/ring; m = min(int(R*5/d), n); t = np.arange(m)/R; rise = f*(1+d*.10*t*g.random()*3)
        s = a*np.sin(2*np.pi*np.cumsum(rise)/R)*np.exp(-d*t)*np.minimum(1, t*R/12); at = g.integers(n); p = g.random(); ix = (at+np.arange(m)) % n; o[0, ix] += s*np.sqrt(1-p*.8); o[1, ix] += s*np.sqrt(.2+p*.8)
    return o/np.abs(o).max()
def loop(secs, *layers): n = int(R*secs); return sum(k*x(n) for k, x in layers)
made = {
    'fountain': loop(9, (.34, lambda n: rush(n, band(700, 5200, .35))*slow(n, 1.3, .25)), (.50, lambda n: bubbles(n, 420, 420, 4200)), (.36, lambda n: bubbles(n, 34, 260, 900, 1.3)), (.12, lambda n: rush(n, band(140, 600)))),
    'cascade': loop(10, (.55, lambda n: rush(n, band(320, 3600, .55))*slow(n, 2.0, .22)), (.30, lambda n: rush(n, band(90, 420))*slow(n, 3.1, .3)), (.30, lambda n: bubbles(n, 380, 300, 2600))),
    'spout': loop(7, (.20, lambda n: rush(n, band(900, 4200, .3))*slow(n, .9, .4)), (.62, lambda n: bubbles(n, 85, 330, 2100, 1.3)), (.3, lambda n: bubbles(n, 12, 240, 620, 1.6))),
    'pool': loop(11, (.45, lambda n: bubbles(n, 7, 190, 700, 1.7)*slow(n, 2.2, .85)), (.30, lambda n: rush(n, band(260, 1100, .4))*slow(n, 2.2, .9)**2), (.10, lambda n: rush(n, band(1200, 4200))*slow(n, 1.6, .9)**2)),
    'pond': loop(12, (.60, lambda n: bubbles(n, 11, 420, 1700, 1.5)*slow(n, 1.7, .7)), (.13, lambda n: rush(n, band(500, 2200, .4))*slow(n, 2.6, .7))),
    'sea': loop(16, (.62, lambda n: rush(n, band(160, 1500, .5))*slow(n, 5.3, .92)**2), (.30, lambda n: rush(n, band(1500, 6500, .3))*slow(n, 5.3, .97)**3), (.22, lambda n: rush(n, band(50, 190))*slow(n, 8, .5))),
}
index = {}; out = b''; at = 0
for k, x in made.items():
    x = x-x.mean(1, keepdims=True); x = np.tanh(x/np.sqrt((x**2).mean())*.16*1.1)/1.1; q = np.round(np.clip(x.T, -1, 1)*32767).astype('<i2'); index[k] = [at, len(q)]; at += len(q); out += q.tobytes()
    print('LOOP', k, 'loud %.3f' % np.sqrt((x**2).mean()), 'top %.2f' % np.abs(x).max(), 'seam %.4f' % np.abs(x[:, 0]-x[:, -1]).max(), 'usual step %.4f' % np.abs(np.diff(x)).mean())
open(HERE+'/sound/water.bin', 'wb').write(out); json.dump({'rate': R, 'index': index}, open(HERE+'/sound/water.json', 'w')); print('SIZE %.1f MB' % (len(out)/1e6))
