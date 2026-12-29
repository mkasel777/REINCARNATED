# Models leaves, flowers and twigs in 3D and photographs them for the foliage cards: real folds, veins and shade between leaves.
# Run: Blender -b --factory-startup -P tools/leaves.py -- [spray0 spray1 willow cypress wist0 wist1 wleaf blossom clump0 clump1 clump2 clumpb ivy strands hedge] [join]
# Each picture: red light and shade, green each leaf's own number, blue what it is (0 leaf, .5 wood, 1 flower), alpha cover; _n: which way the surface faces.
import bpy, math, sys, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); SRC = os.path.join(HERE, '..', 'paint_src'); RAW = os.environ.get('RAW', '/tmp/leaves'); os.makedirs(RAW, exist_ok=True); sys.path.insert(0, HERE)
PI = math.pi; V = lambda *a: np.array(a, float)
def unit(v): return v/max(np.linalg.norm(v), 1e-9)
class Heap:
    def __init__(s, seed): s.v = []; s.f = []; s.uv = []; s.c = []; s.n = 0; s.r = np.random.default_rng(seed); s.wrap = False
    def add(s, v, f, uv, c):
        for o in ([V(x, y, 0) for x in (-2, 0, 2) for y in (-2, 0, 2)] if s.wrap else [V(0, 0, 0)]):
            if s.wrap and (np.abs((v+o)[:, :2]).min(0) > 1.12).any(): continue
            s.v.append(v+o); s.f.append(f+s.n); s.uv.append(uv); s.c.append(np.tile(c, (len(v), 1))); s.n += len(v)
    def leaf(s, p, d, up, L, W, kind=0., num=None, fold=.25, curl=.35, fat=.42, tip=1.0, lobes=0, rows=8, twist=0., blunt=False):
        """one blade: p foot, d the way it grows, up the way its face looks"""
        d = unit(d); x = unit(np.cross(d, up)); z = np.cross(x, d); t = np.linspace(0, 1, rows+1); k = np.linspace(-1, 1, 5)
        w = np.sin(PI*np.clip(t, 0, 1)**(math.log(.5)/math.log(fat)))**.85*(1-t**6*(1-.15)); w[0] = .04; w = w*(1-t)**(.12*tip)
        if blunt: w = np.sqrt(np.clip(1-(2*(.06+.93*t)-1)**2, 0, 1))**.8
        if lobes: w = w*(1+.30*np.cos(t*PI*2*lobes))
        T, K = np.meshgrid(t, k, indexing='ij'); Wd = W/2*w[:, None]
        h = np.abs(K)*Wd*fold*2-curl*L*T**2*.5+W*.05*np.sin(T*9+K*2+s.r.random()*6)*np.abs(K); along = L*(T-.12*curl*T**2); a = twist*T
        X = K*Wd; v = p+along[..., None]*d+(X*np.cos(a))[..., None]*x+(h+X*np.sin(a))[..., None]*z
        i = np.arange(rows)[:, None]*5+np.arange(4)[None]; f = np.stack([i, i+1, i+6, i+5], -1).reshape(-1, 4)
        s.add(v.reshape(-1, 3), f, np.stack([K*.5+.5, T], -1).reshape(-1, 2), [s.r.random() if num is None else num, kind, s.r.random(), 1])
    def stem(s, q, w0, w1, seg=6):
        q = np.array(q); n = len(q); t = np.gradient(q, axis=0); R = []
        for i in range(n):
            d = unit(t[i]); x = unit(np.cross(d, V(.2, .1, 1))); y = np.cross(d, x); w = w0+(w1-w0)*i/(n-1); a = np.arange(seg)*2*PI/seg; R.append(q[i]+w*(np.cos(a)[:, None]*x+np.sin(a)[:, None]*y))
        i = np.arange(n-1)[:, None]*seg+np.arange(seg)[None]; j = np.arange(n-1)[:, None]*seg+(np.arange(seg)[None]+1) % seg
        s.add(np.concatenate(R), np.stack([i, j, j+seg, i+seg], -1).reshape(-1, 4), np.full((n*seg, 2), .5), [s.r.random(), .5, 0, 1])
    def walk(s, p, d, L, n, bend=V(0, 0, 0), jit=.05):
        q = [np.array(p, float)]; d = unit(d)
        for i in range(n): d = unit(d+bend/n+s.r.normal(size=3)*jit); q.append(q[-1]+d*L/n)
        return q
    def flower(s, p, look, R, num, petals=5, cup=.35):
        look = unit(look); x = unit(np.cross(look, V(.3, 1, .2))); y = np.cross(look, x); a0 = s.r.random()*6
        for j in range(petals): a = a0+j*2*PI/petals+s.r.normal()*.1; d = math.cos(a)*x+math.sin(a)*y+look*cup; s.leaf(p, d, look, R, R*.92, 1., np.clip(num+s.r.normal()*.05, 0, 1), .12, .10, .62, .2, rows=6, blunt=True)
    def pea(s, p, out, R, num):             # wisteria floret: a round banner stood up behind, two rounded wings cupped in front
        r = s.r; out = unit(out+r.normal(size=3)*.25); up = unit(V(0, 1, .15)-out*.15); side = unit(np.cross(out, up)); s.leaf(p-up*R*.15, up+out*.18+side*r.normal()*.2, out, R*1.25, R*1.45, 1., num, -.12, -.45, .5, .1, rows=7, blunt=True)
        for m in (-1, 1): s.leaf(p+out*R*.10-up*R*.05, out*.75-up*.55+side*m*.30, up*.7+side*m*.6+out*.5, R*.92, R*.72, 1., min(1, num+.20), .25, .35, .5, .3, rows=6, blunt=True)
    def mesh(s):
        me = bpy.data.meshes.new('m'); v = np.concatenate(s.v); f = np.concatenate(s.f); me.vertices.add(len(v)); me.vertices.foreach_set('co', v.astype('f').ravel()); me.loops.add(f.size); me.loops.foreach_set('vertex_index', f.astype('i').ravel()); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(len(f), dtype='i')*4)
        me.polygons.foreach_set('use_smooth', np.ones(len(f), bool)); uv = me.uv_layers.new(name='uv'); uv.data.foreach_set('uv', np.concatenate(s.uv)[f.ravel()].astype('f').ravel()); at = me.attributes.new('tag', 'FLOAT_COLOR', 'POINT'); at.data.foreach_set('color', np.concatenate(s.c).astype('f').ravel()); me.update(); me.validate(); return me

def spray(h, k):                             # a leafy branch with air between its side shoots, leaves turned to the light
    r = h.r; main = h.walk((0, -1, 0), (.03*(1-2*k), 1, 0), 1.66, 22, V((-.12, .14)[k], 0, .1), .03); h.stem(main, .015, .005); shoots = [(main, 12)]
    for j in range(9):
        i = 3+j*2; m = 1 if (j+k) % 2 else -1; f = i/22; L = (1.02-.70*f)*r.uniform(.82, 1.10); n = max(4, int(L*11)); q = h.walk(main[i], V(m*r.uniform(1.0, 1.35), .62, r.uniform(-.35, .5)), L, n, V(0, .22, 0), .05); h.stem(q, .008, .003); shoots.append((q, 2))
        for z in range(2, n-1, 2): e = 1 if z % 4 else -1; d = unit(q[z]-q[z-1]); b = h.walk(q[z], d*.8+V(-d[1], d[0], 0)*e*.8+V(0, 0, r.uniform(-.4, .5)), L*r.uniform(.22, .36), 3, jit=.08); h.stem(b, .005, .002); shoots.append((b, 1))
    for q, first in shoots:
        for i in range(first, len(q)):
            d = unit(q[i]-q[i-1])
            for m in (-1, 1):
                if r.random() < .13: continue
                out = np.cross(d, V(0, 0, 1))*m; L = r.uniform(.125, .185); w = d*r.uniform(.35, .8)+out*r.uniform(.6, 1.)+V(0, -.18, r.uniform(-.25, .45)); h.leaf(q[i]+r.normal(size=3)*.006, w, V(-.1, .55, 1)+r.normal(size=3)*.42, L, L*r.uniform(.54, .68), fold=r.uniform(.15, .4), curl=r.uniform(.2, .7), twist=r.normal()*.35)
        d = unit(q[-1]-q[-2]); L = r.uniform(.12, .16); h.leaf(q[-1], d+V(0, 0, .2), V(0, .4, 1)+r.normal(size=3)*.3, L, L*.6, curl=.4)
def willow(h, lines=12, top=.98):            # hanging strands, long narrow leaves curling every way
    r = h.r
    for j in range(lines):
        x = (j+.5)/lines*1.8-.9+r.normal()*.03; L = r.uniform(.85, 1.90); n = int(L*17); q = h.walk((x, top, r.uniform(-.2, .2)), (r.normal()*.06, -1, 0), L, n, V(r.normal()*.15, 0, 0), .035); h.stem(q, .006, .002)
        for i in range(1, n+1):
            f = i/n
            for m in (0, 1):
                if r.random() < .08: continue
                a = i*2.4+m*PI+r.normal()*.4; l = r.uniform(.15, .23)*(1.05-.45*f); h.leaf(q[i], V(math.cos(a)*.62, -1+.3*r.random(), math.sin(a)*.62), V(math.cos(a)*.7, .5, .8+math.sin(a)*.5)+r.normal(size=3)*.3, l, l*r.uniform(.15, .20), fold=.3, curl=r.uniform(-.1, .8), fat=.4, twist=r.normal()*.8)
def cypress(h):                              # upswept feathery sprays packed into a plume
    r = h.r
    for j in range(230):
        t = (j+.5)/230; y = -.98+1.62*t; wd = .62*math.sin(PI*min(1, .16+.80*t))**.7; a = r.uniform(0, 2*PI); o = V(math.cos(a), 0, math.sin(a)); p = o*wd*r.uniform(.35, .95)*V(1, 0, .6)+V(0, y, 0); q = h.walk(p, o*.30+V(0, 1, .12), r.uniform(.24, .40), 7, -o*.35+V(0, .3, 0), .05); h.stem(q, .010, .004, 5); num = r.random()
        for i in range(0, 8):
            for m in range(5): b = m*1.26+i*.7; z = r.uniform(.045, .085)*(1.15-.08*i); d = unit(q[min(i+1, 7)]-q[max(i-1, 0)]); s_ = unit(np.cross(d, V(math.cos(b), .1, math.sin(b)))); h.leaf(q[i], d*.95+s_*.62, s_+V(0, 0, .5), z, z*.26, 0., np.clip(num+r.normal()*.08, 0, 1), curl=-.35, rows=4)
def raceme(h, x, L, z=0., R=.155):          # one hanging cluster: full and pale at the shoulder, deeper and closed at the tip
    r = h.r; n = int(L*30); q = h.walk((x, .97, z), (r.normal()*.05, -1, 0), L, n, V(r.normal()*.08, 0, 0), .014); h.stem(q, .008, .002); g = r.uniform(-.06, .06)
    for i in range(1, n+1):
        f = i/n; wide = R*(min(1., .55+f*5))*(1-f)**.62+.012
        for m in range(4 if f < .8 else 3):
            a = i*2.39996+m*2*PI/4+r.normal()*.2; o = V(math.cos(a), 0, math.sin(a)); sz = (.078*(1-f)**.42+.018)*r.uniform(.85, 1.15); p = q[i]+o*wide*r.uniform(.72, 1.05)+V(0, r.normal()*.012-.02*f, 0)
            if o[2] > -.75: h.stem([q[i], p], .0028, .002, 4)
            if f > .86: h.leaf(p, o*.5-V(0, .8, 0), o, sz*1.2, sz*.75, 1., np.clip(.80+g+r.normal()*.05, 0, 1), rows=4)
            else: h.pea(p, o+V(0, -.12, .10), sz, np.clip(.12+.62*f+g+r.normal()*.06, 0, 1))
def wist(h, k):
    for x, L, z in ([(-.70, 1.30, 0), (-.25, 1.88, .15), (.24, 1.05, 0), (.68, 1.62, .1)], [(-.68, 1.72, .1), (-.22, 1.15, 0), (.22, 1.50, .15), (.70, .92, 0)])[k]: raceme(h, x, L, z)
def wleaf(h):                                # wisteria's own leaves: paired leaflets along arching stalks
    r = h.r; tw = h.walk((0, .97, -.1), (.1, -1, 0), .50, 6, jit=.04); h.stem(tw, .014, .008)
    for j in range(13):
        a = j*2.39996; p = tw[j % 6]; o = V(math.cos(a), 0, math.sin(a)*.8); L = r.uniform(.70, 1.12); q = h.walk(p, o*r.uniform(.7, 1.1)+V(0, .30-.05*j, .25), L, 10, V(0, -1.25, 0), .03); h.stem(q, .006, .002)
        for i in range(2, 11):
            d = unit(q[i]-q[i-1]); s_ = unit(np.cross(d, V(0, .5, 1)))
            for m in (-1, 1): z = r.uniform(.15, .21)*(1.1-.03*i); h.leaf(q[i], d*.55+s_*m-V(0, .25, 0), np.cross(s_, d)*1.+V(0, .3, .6)+r.normal(size=3)*.22, z, z*.40, fold=.25, curl=r.uniform(.3, .8), fat=.38)
        h.leaf(q[-1], d-V(0, .3, 0), V(0, .3, 1), .20, .08, curl=.4)
def ball(h, c, R, n, sz, num):               # a round head of small flowers
    for i in range(n): y = 1-2*(i+.5)/n; a = i*2.39996; o = V(math.cos(a)*math.sqrt(1-y*y), y, math.sin(a)*math.sqrt(1-y*y)); (h.flower(c+o*R*h.r.uniform(.8, 1.05), o+h.r.normal(size=3)*.25, sz*h.r.uniform(.8, 1.15), np.clip(num+.25*(1-y)*.5+h.r.normal()*.08, 0, 1)) if o[2] > -.45 else None)
def blossom(h):
    r = h.r; main = h.walk((0, -1, 0), (.03, 1, 0), 1.62, 24, V(.2, 0, 0), .05); h.stem(main, .018, .007); tips = [main[-1]]
    for j in range(9):
        i = 5+j*2; m = 1 if j % 2 else -1; f = i/24; L = (.92-.66*f)*r.uniform(.8, 1.1); q = h.walk(main[i], V(m*1.25, .6, r.uniform(-.4, .5)), L, 8, V(0, .4, 0), .08); h.stem(q, .009, .004); tips += [q[-1], q[5], q[3]]; tips += [q[6]+V(0, .06, .06)]
        for i in (2, 4, 7): z = r.uniform(.12, .17); h.leaf(q[i], V(m*.6, r.uniform(-.5, .9), r.uniform(-.3, .3)), V(0, .5, 1)+r.normal(size=3)*.4, z, z*.46, curl=.5)
    for t in tips: ball(h, t, r.uniform(.050, .085), 16, .060, r.uniform(.05, .45))
def clump(h, k):                             # bush: a rounded dome of leaves growing outward, small shoots breaking the outline
    r = h.r; bloom = k == 3
    for i in range(520):
        y = r.uniform(-.75, 1); a = r.uniform(0, 2*PI); s_ = math.sqrt(1-y*y); o = V(math.cos(a)*s_, y, math.sin(a)*s_)
        if o[2] < -.35: continue
        lump = .5+.13*math.sin(a*3+k*2)+.10*math.sin(y*6+a*2+k); p = o*V(1.12, .86, .8)*lump*r.uniform(.72, 1.08)-V(0, .05, 0); L = r.uniform(.17, .27); h.leaf(p, o*.7+V(0, .45, .15)+r.normal(size=3)*.45, o+V(0, .35, .5)+r.normal(size=3)*.35, L, L*r.uniform(.40, .52), fold=r.uniform(.15, .4), curl=r.uniform(.2, .8))
    for i in range(24):
        a = i*2.39996; y = r.uniform(-.3, 1); s_ = math.sqrt(1-y*y); o = V(math.cos(a)*s_, y, abs(math.sin(a)*s_)*.6); q = h.walk(o*.42, o+V(0, .3, .1), r.uniform(.22, .42), 5, V(0, .2, 0), .08); h.stem(q, .008, .004)
        for j in range(1, 6):
            for m in (-1, 1): d = unit(q[j]-q[j-1]); L = r.uniform(.14, .21); h.leaf(q[j], d*.6+np.cross(d, V(0, 0, 1))*m*.9+V(0, 0, .2), V(0, .4, 1)+r.normal(size=3)*.4, L, L*.45, curl=r.uniform(.2, .7))
        if bloom: ball(h, q[-1], .085, 22, .085, .3)
    if bloom:
        for i in range(30): a = i*2.39996; R = .52*math.sqrt((i+.5)/30); ball(h, V(math.cos(a)*R*1.1, math.sin(a)*R*.9, .50-R*.5), .10, 24, .09, .3)
def ivy(h):
    r = h.r
    for j in range(6):
        q = h.walk((-.42+j*.168+r.normal()*.03, .98, r.uniform(-.1, .1)), (0, -1, 0), r.uniform(1.35, 1.95), 24, jit=.09); h.stem(q, .010, .004)
        for i in range(1, 25):
            if r.random() < .12: continue
            a = PI*(i % 2)+r.normal()*.5; L = r.uniform(.17, .29)*(1.08-.4*i/24); d = V(math.cos(a)*.8, -.75, .35); up = V(math.cos(a)*.2, .35, 1)+r.normal(size=3)*.3; p = q[i]+d*.05; h.leaf(p, d, up, L, L*.62, fold=.2, curl=.35, fat=.34); s_ = unit(np.cross(d, up))
            n_ = h.c[-1][0][0]
            for m in (-1, 1): h.leaf(p, d*.45+s_*m*.8, up, L*.62, L*.40, 0, n_, .2, .3, .4)
def hedge(h):
    r = h.r; h.wrap = True
    for i in range(5200):
        x, y = r.uniform(-1, 1, 2); z = -.22+.30*(i/5200)+.10*math.sin(x*PI*2+math.sin(y*PI))*math.cos(y*PI*2); L = r.uniform(.070, .110); a = r.uniform(0, 2*PI); h.leaf(V(x, y, z), V(math.cos(a), math.sin(a)*.8+.2, .45), V(-.1, .4, 1)+r.normal(size=3)*.45, L, L*.52, curl=.5, rows=5)
JOBS = {'spray0': (1024, lambda h: spray(h, 0)), 'spray1': (1024, lambda h: spray(h, 1)), 'willow': (1024, willow), 'cypress': (1024, cypress), 'wist0': (1024, lambda h: wist(h, 0)), 'wist1': (1024, lambda h: wist(h, 1)), 'wleaf': (1024, wleaf), 'blossom': (1024, blossom),
        'clump0': (512, lambda h: clump(h, 0)), 'clump1': (512, lambda h: clump(h, 1)), 'clump2': (512, lambda h: clump(h, 2)), 'clumpb': (512, lambda h: clump(h, 3)), 'ivy': (512, ivy), 'strands': (512, lambda h: willow(h, 6)), 'hedge': (768, hedge)}

def material(kind):
    m = bpy.data.materials.new(kind); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = lambda k, **a: [setattr(n, x, y) for n in [t.nodes.new(k)] for x, y in a.items()] and n_(t) or n_(t); L = t.links.new; out = t.nodes.new('ShaderNodeOutputMaterial'); tag = t.nodes.new('ShaderNodeAttribute'); tag.attribute_name = 'tag'
    if kind == 'tag': e = t.nodes.new('ShaderNodeEmission'); L(tag.outputs['Color'], e.inputs[0]); L(e.outputs[0], out.inputs[0]); return m
    if kind == 'face':
        g = t.nodes.new('ShaderNodeNewGeometry'); a = t.nodes.new('ShaderNodeVectorMath'); a.operation = 'MULTIPLY_ADD'; a.inputs[1].default_value = (.5, .5, .5); a.inputs[2].default_value = (.5, .5, .5); L(g.outputs['Normal'], a.inputs[0]); e = t.nodes.new('ShaderNodeEmission'); L(a.outputs[0], e.inputs[0]); L(e.outputs[0], out.inputs[0]); return m
    # light and shade: grey skin, light through thin blades, a raised rib with side veins, slight sheen
    def math_(op, a, b=None, c=None):
        n = t.nodes.new('ShaderNodeMath'); n.operation = op
        for i, v in enumerate((a, b, c)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L(v, n.inputs[i])
        return n.outputs[0]
    uv = t.nodes.new('ShaderNodeUVMap'); uv.uv_map = 'uv'; xy = t.nodes.new('ShaderNodeSeparateXYZ'); L(uv.outputs[0], xy.inputs[0]); rgb = t.nodes.new('ShaderNodeSeparateColor'); L(tag.outputs['Color'], rgb.inputs[0]); who = rgb.outputs[1]; rnd = rgb.outputs[2]
    u = math_('ABSOLUTE', math_('SUBTRACT', xy.outputs[0], .5)); leafy = math_('LESS_THAN', who, .25); wood = math_('COMPARE', who, .5, .2)
    rib = math_('SMOOTH_MIN', math_('MULTIPLY', u, 14.), 1., .2); side = math_('PINGPONG', math_('SUBTRACT', math_('MULTIPLY', xy.outputs[1], 7.), math_('MULTIPLY', u, 5.)), .5); vein = math_('MINIMUM', math_('MULTIPLY', side, 5.), 1.)
    skin = math_('MULTIPLY', math_('ADD', .80, math_('MULTIPLY', rnd, .26)), math_('SUBTRACT', 1.12, math_('MULTIPLY', math_('MULTIPLY', leafy, math_('ADD', math_('MULTIPLY', rib, .12), math_('MULTIPLY', math_('SUBTRACT', 1., vein), -.10))), 1.)))
    skin = math_('MULTIPLY', skin, math_('SUBTRACT', 1., math_('MULTIPLY', wood, .45))); skin = math_('MULTIPLY', skin, .62); col = t.nodes.new('ShaderNodeCombineColor'); [L(skin, col.inputs[i]) for i in range(3)]
    bump = t.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = .5; bump.inputs['Distance'].default_value = .004; L(math_('MULTIPLY', math_('MULTIPLY', rib, vein), leafy), bump.inputs['Height'])
    d = t.nodes.new('ShaderNodeBsdfDiffuse'); tr = t.nodes.new('ShaderNodeBsdfTranslucent'); gl = t.nodes.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .42; [L(col.outputs[0], n.inputs[0]) for n in (d, tr)]; [L(bump.outputs[0], n.inputs['Normal']) for n in (d, gl)]
    a = t.nodes.new('ShaderNodeMixShader'); L(math_('MULTIPLY', math_('SUBTRACT', 1., wood), .34), a.inputs[0]); L(d.outputs[0], a.inputs[1]); L(tr.outputs[0], a.inputs[2]); b = t.nodes.new('ShaderNodeMixShader'); b.inputs[0].default_value = .07; L(a.outputs[0], b.inputs[1]); L(gl.outputs[0], b.inputs[2]); L(b.outputs[0], out.inputs[0]); return m
def n_(t): return t.nodes[-1]
def photograph(name):
    size, make = JOBS[name]; bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; h = Heap(sum(map(ord, name))*7); make(h); me = h.mesh(); ob = bpy.data.objects.new('m', me); sc.collection.objects.link(ob)
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = 2; co = bpy.data.objects.new('c', cam); co.location = (0, 0, 6); sc.collection.objects.link(co); sc.camera = co
    su = bpy.data.lights.new('s', 'SUN'); su.energy = 3.4; su.angle = .5; so = bpy.data.objects.new('s', su); so.rotation_euler = (-.85, -.35, 0); sc.collection.objects.link(so); wo = bpy.data.worlds.new('w'); sc.world = wo; wo.use_nodes = True; wo.node_tree.nodes['Background'].inputs[1].default_value = .75; wo.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1)
    sc.render.engine = 'CYCLES'; sc.render.film_transparent = True; sc.render.resolution_x = sc.render.resolution_y = size; sc.render.threads_mode = 'FIXED'; sc.render.threads = 5; sc.cycles.max_bounces = 5; sc.cycles.use_denoising = False; sc.view_settings.view_transform = 'Raw'
    try: pr = bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type = 'METAL'; pr.get_devices(); [setattr(d, 'use', d.type == 'METAL') for d in pr.devices]; sc.cycles.device = 'GPU'
    except Exception as e: print('no gpu', e)
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_depth = '16'; sc.render.image_settings.color_mode = 'RGBA'; me.materials.append(None)
    for kind, n in (('light', 48), ('tag', 8), ('face', 8)): me.materials[0] = material(kind); sc.cycles.samples = n; sc.render.filepath = os.path.join(RAW, name+'_'+kind+'.png'); bpy.ops.render.render(write_still=True)
    print('PHOTO', name, len(me.polygons), flush=True)
def rd(p): i = bpy.data.images.load(p, check_existing=False); i.colorspace_settings.name = 'Non-Color'; a = np.empty(i.size[0]*i.size[1]*4, 'f'); i.pixels.foreach_get(a); return a.reshape(i.size[1], i.size[0], 4)[::-1]
def plate(name, spread=.17, mid=.50):        # joins the three photographs; light evened so every plate sits round the same middle
    l, t, f = (rd(os.path.join(RAW, name+'_'+k+'.png')) for k in ('light', 'tag', 'face')); al = l[..., 3]; g = l[..., :3].mean(-1); q = np.sqrt(np.clip(g, 0, None)); on = al > .9
    for lo, hi in ((-.1, .25), (.25, .75), (.75, 1.1)):
        w = on & (t[..., 1] >= lo) & (t[..., 1] < hi)
        if w.sum() > 50 and lo != .25: m, s = q[w].mean(), q[w].std(); ww = (t[..., 1] >= lo) & (t[..., 1] < hi); q = np.where(ww, (q-m)/s*spread+mid, q)
    return np.dstack([np.clip(q, 0, 1), t[..., 0], t[..., 1], al]), np.dstack([f[..., 0], f[..., 1], f[..., 2], al])
def join(parts):
    import paint
    if parts & set(list(JOBS)[:8]) and all(os.path.exists(os.path.join(RAW, n+'_face.png')) for n in list(JOBS)[:8]):
        A = [plate(n) for n in list(JOBS)[:8]]; S = lambda k: np.concatenate([np.concatenate([a[k] for a in A[i:i+4]], 1) for i in (0, 4)], 0); paint.wr(os.path.join(SRC, 'boughs.png'), S(0)); n = S(1); n = (n[::2, ::2]+n[1::2, ::2]+n[::2, 1::2]+n[1::2, 1::2])/4; paint.wr(os.path.join(SRC, 'boughs_n.png'), n)
    if parts & set(list(JOBS)[8:14]):
        O = rd(os.path.join(SRC, 'bushes.png')).copy()
        for i, n in enumerate(list(JOBS)[8:14]): a = plate(n, .095)[0]; a[..., 1] = a[..., 2] = a[..., 0]; O[(i//4)*512:(i//4+1)*512, (i % 4)*512:(i % 4+1)*512] = a
        paint.wr(os.path.join(SRC, 'bushes.png'), O)
    if 'hedge' in parts:
        import json; a = plate('hedge', .12, .46)[0]; g = np.where(a[..., 3] > .5, a[..., 0], .05); c = paint.tone(g, '1f2b26', '47613a', 'a3ad6e')**2.2; m = json.load(open(os.path.join(HERE, 'paint_means.json'))); c = c*(np.array(m['hedge'])/c.mean((0, 1)))**.3; paint.wr(os.path.join(SRC, 'hedge.png'), np.clip(c, 0, 1)**(1/2.2))
    print('JOINED', flush=True)
if __name__ == '__main__':
    want = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []; todo = [n for n in want if n in JOBS] or ([] if want else list(JOBS))
    for n in todo: photograph(n)
    if 'join' in want or not want: join(set(todo) or set(JOBS) if 'clump' not in want else {'clump0', 'hedge'})      # 'clump join' joins bushes and hedge again without new photographs
