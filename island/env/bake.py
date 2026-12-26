"""Turns the approved scenes into walkable game data: same geometry, textures and lights, with the light baked in.
Imports the locked scene code without changing it. Run: Blender -b --factory-startup -P env/bake.py -- shack"""
import sys, os, json, base64, gzip, time, math; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
import hd as H
K, S, S2, T = H.K, H.scenes, H.scenes2, H.T; PI = math.pi
GAME = os.path.join(os.path.dirname(K.HERE), 'game', 'data'); TMP = os.environ.get('SP', '/tmp'); SPP = int(os.environ.get('SPP', 96)); t0 = time.time()
def log(*a): print('BAKE', *a, '%.0fs' % (time.time()-t0), flush=True)
class Stop(Exception): pass

# ---------- lighter columns and lathes: same outline, fewer sides ----------
_l0 = H._lathe
def lathe0(s, mat, c, prof, n=12, flute=0., sx=1., sy=1., fold=None, rz=0.):
    if n == 100: n = 40; prof = prof[::1]
    elif n > 40: n = 40
    elif n > 24: n = 24
    if len(prof) > 30: prof = prof[::2]+([prof[-1]] if len(prof) % 2 == 0 else [])
    return _l0(s, mat, c, prof, n, flute, sx, sy, fold, rz)
H._lathe = lathe0

# ---------- remember what each material is ----------
INFO = {}
def wrap(kind):
    f = getattr(K.Mats, kind)
    def g(s, n, *a, **k):
        r = f(s, n, *a, **k); im = next((q.image for q in s.m[n].node_tree.nodes if q.type == 'TEX_IMAGE'), None); d = dict(kind=kind, img=im)
        if kind == 'pbr': d.update(rough=a[2] if len(a) > 2 else k.get('rough', .8), metal=a[4] if len(a) > 4 else k.get('metal', 0.))
        if kind == 'flat': d.update(col=a[0], rough=a[1] if len(a) > 1 else k.get('rough', .6), metal=a[2] if len(a) > 2 else k.get('metal', 0.))
        if kind == 'glow': d.update(col=a[0], k=a[1])
        if kind == 'glowtex': d.update(k=.62 if n == 'g_screen' else (a[1] if len(a) > 1 else 1.))
        if kind == 'glass': d.update(k=(a[1] if len(a) > 1 else k.get('k', 2.5))*.74)
        if kind == 'sheer': d.update(col=a[0], op=a[1] if len(a) > 1 else k.get('op', .4))
        INFO[n] = d; return r
    setattr(K.Mats, kind, g)
for q in ('pbr', 'flat', 'glow', 'glowtex', 'glass', 'card', 'sheer'): wrap(q)
class _Water:     # island parts carry a prefix, such as po:pw
    def __contains__(s, m): return m.split(':')[-1] in H.WATER
WATER = _Water()

# ---------- collect geometry instead of drawing a picture ----------
GEO, PLANTS, EXTRA, SUNS = {}, [], {}, []
def done(s, smooth=40):
    if H.CUR[0] in H.XTRA: H.XTRA[H.CUR[0]](s)
    if H.CUR[0] in EXTRA: EXTRA[H.CUR[0]](s)
    for m, (V, F, U) in s.d.items():
        g = GEO.setdefault(m, ([], [], [])); k = len(g[0]); g[0].extend(V); g[1].extend(tuple(i+k for i in f) for f in F); g[2].extend(U)
    s.d = {}; spawn(s.rng); globals()['MATS'] = s.M
def spawn(r):
    col = bpy.data.collections.get('plants') or bpy.data.collections.new('plants')
    if col.name not in bpy.context.scene.collection.children: bpy.context.scene.collection.children.link(col)
    for k, c, sc, rz, tl in H.INST:
        v = int(r.integers(3)); q = (k, v)
        if q not in H.MESH: b = H.PM(v*31+len(k)*7+ord(k[0])); H.PR[k](b); H.MESH[q] = b.mesh('%s%d' % q)
        o = bpy.data.objects.new(k, H.MESH[q]); o.location = c; o.scale = sc; rr = r.uniform(0, 2*PI) if rz is None else rz; o.rotation_euler = (tl[0], tl[1], rr); col.objects.link(o)
        PLANTS.append((k, v, tuple(c), tuple(sc), rr, tl, rz is not None, float(r.random()), o))
    H.INST.clear()
T.done = done
PANES = []; _pane = T.pane
def pane(s, mat, f, ac, w, sill, spring, rise, d=.4, rnd=False, frame='trim', mull=2, r=.10, bars=0, uvx=(0, 1)):
    if INFO.get(mat, {}).get('kind') == 'glass': PANES.append((mat, list(f(ac-w/2, sill, d)), list(f.u*w), [0, 0, spring+rise-sill], (spring-sill)/(spring+rise-sill)))
    return _pane(s, mat, f, ac, w, sill, spring, rise, d, rnd, frame, mull, r, bars, uvx)
T.pane = pane
CLIP = dict(shack=lambda p: abs(p[0]) < 3.6 and -3.6 < p[1] < 5.2, row=lambda p: p[1] < 47 and abs(p[0]) < 12 and not (45.5 < p[1] < 45.8 and p[2] < 1.3 and abs(p[0]) > 1))   # keep only what a walker can see
def clip(zone):
    k = CLIP.get(zone)
    if not k: return
    for m, (V, F, U) in list(GEO.items()):
        nf, nu, i = [], [], 0
        for f in F:
            if k(sum((V[q] for q in f), Vector())/len(f)): nf.append(f); nu += U[i:i+len(f)]
            i += len(f)
        if nf: GEO[m] = (V, nf, nu)
        else: del GEO[m]
    for q in [q for q in PLANTS if not k(q[2])]: bpy.data.objects.remove(q[8]); PLANTS.remove(q)
LOOK = {}
def stop(name, expo=0., *a, **k): LOOK['expo'] = expo+H.EX.get(H.CUR[0], 0); raise Stop()
for m in (S, S2): m.render = stop
_sun = S.sun
def sun(d, e, col, ang=.012): SUNS.append((list(Vector(d).normalized()), e)); return _sun(d, e, col, ang)
for m in (S, S2): m.sun = sun

import scenes3 as S3
EXTRA = S3.EXTRA; H.ALL.update(S3.SC3)

# ---------- geometry to two bake meshes: big flat faces get a light map, small ones store light per corner ----------
grid = lambda xs, ys, zs: [(x, y, z) for x in xs for y in ys for z in zs]
def tunnelpts(p): return [(a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t, z) for a, b in zip(p, p[1:]) for t in np.linspace(0, 1, max(2, int(math.dist(a, b)/3))) for z in (.7, 1.5)]
PROBE = dict(shack=grid((-1.2, .2, 1.4), (-2, 0, 1.8, 3), (.4, 1.6, 2.3)), hall=[(math.cos(a)*q, math.sin(a)*q, z) for q in (3, 11, 17.2) for a in np.arange(8)*PI/4+.3 for z in (.8, 2, 9)]+[(0, 0, 20)], dorm=grid((-5.5, 0, 5.5), range(-3, 34, 4), (.8, 2.2, 7)), bed=grid((-4.2, -1, 1.8, 3.9), (-4.3, -1.5, .7, 4.3), (.5, 1.6, 4.5)), row=grid((-6, -3, 0, 3, 6), range(-3, 46, 4), (.8, 2, 5.6)), inside=grid((-6, -1.6, 1.5, 6), range(-4, 13, 3), (.5, 1.7, 5)), theatre=grid((-9.6, -5, 0, 5, 9.6), range(-2, 24, 3), (1.6, 4.4, 7.5, 10.5)), kitchen=grid((-3, -.5, 2.8), (-2.6, .9, 2.8), (.5, 1.6, 2.6)), cellar=grid((-1.8, 0, 1.8), (-2.2, 0, 2.2), (.5, 1.6, 2.2)), tunnelA=tunnelpts([(0, 0), (-74, 0), (-74, -32)]), tunnelB=tunnelpts([(0, 0), (0, -36), (-6, -36)]))
FLOOR = ('marble', 'path', 'grass', 'wet', 'floorw', 'wood', 'inlay', 'runner', 'rug', 'dark', 'track')
def simple(m, d, target=None):
    """bake with the plain surface colour: fast, and no speckle from the fine bumps (the game adds those back)"""
    t = m.node_tree
    if d['kind'] in ('pbr', 'flat') and not m.get('plain'):
        t.nodes.clear(); o = t.nodes.new('ShaderNodeOutputMaterial'); b = t.nodes.new('ShaderNodeBsdfDiffuse'); t.links.new(b.outputs[0], o.inputs[0]); m['plain'] = 1
        if d['kind'] == 'flat': b.inputs[0].default_value = (*[float(v)**2.2 for v in K.rgb(d['col'])], 1)
        else: i = t.nodes.new('ShaderNodeTexImage'); i.image = d['img']; u = t.nodes.new('ShaderNodeUVMap'); u.uv_map = 'UV'; t.links.new(u.outputs[0], i.inputs[0]); t.links.new(i.outputs[0], b.inputs[0])
    if target: i = t.nodes.new('ShaderNodeTexImage'); i.image = target; u = t.nodes.new('ShaderNodeUVMap'); u.uv_map = 'LM'; t.links.new(u.outputs[0], i.inputs[0]); t.nodes.active = i
def pack(rects, size, pad=3):
    order = np.argsort([-r[1] for r in rects]); lo, hi = .5, 400.
    def place(d):
        x = y = row = 0; out = {}
        for i in order:
            w, h = min(size-2*pad, max(2, math.ceil(rects[i][0]*d*rects[i][2]))), min(size-2*pad, max(2, math.ceil(rects[i][1]*d*rects[i][2]))); W, Hh = w+2*pad, h+2*pad
            if x+W > size: x = 0; y += row; row = 0
            if y+Hh > size: return None
            out[i] = (x+pad, y+pad, w, h); x += W; row = max(row, Hh)
        return out
    best = place(lo)
    for _ in range(18):
        m = math.sqrt(lo*hi); r = place(m)
        if r: lo, best = m, r
        else: hi = m
    return best, lo
def build(zone, size, big=.3):
    mats = [m for m in GEO if INFO[m]['kind'] in ('pbr', 'flat', 'sheer') and m not in WATER]; idx = {m: i for i, m in enumerate(mats)}; LMf, V, F, UV, MI = [], [], [], [], []
    for m in mats:
        vs, fs, us = GEO[m]; k = 0
        for f in fs:
            P = [vs[i] for i in f]; uv = us[k:k+len(f)]; k += len(f); n = Vector((0, 0, 0))
            for i in range(1, len(P)-1): n += (P[i]-P[0]).cross(P[i+1]-P[0])
            A = n.length/2
            if A < 1e-7: continue
            if A >= big and INFO[m]['kind'] != 'sheer': LMf.append((idx[m], P, uv, n.normalized(), A))
            else: b = len(V); V += P; F.append(tuple(range(b, b+len(P)))); UV += uv; MI.append(idx[m])
    for m in mats: MATS.m[m].use_nodes = True
    tree = BVHTree.FromPolygons([tuple(p) for f in LMf for p in f[1]]+[tuple(v) for v in V], [tuple(range(s, s+len(f[1]))) for s, f in zip(np.cumsum([0]+[len(f[1]) for f in LMf]).tolist(), LMf)]+[tuple(i+sum(len(f[1]) for f in LMf) for i in f) for f in F])
    pr = [Vector(p) for p in PROBE.get(zone, [])]; lo_, hi_ = (np.min(pr, 0)-25, np.max(pr, 0)+25) if pr else (None, None); far = (lambda c: bool((np.array(c) < lo_).any() or (np.array(c) > hi_).any())) if pr else (lambda c: False)
    def seen(c, n):
        for p in pr:
            d = p-c; L = d.length
            if d.dot(n) <= 0: continue
            if tree.ray_cast(c+n*.012, d/L, L-.02)[0] is None: return True
        return False
    out = []; cut = 0
    for mi, P, uv, n, A in LMf:   # face the side people see; drop faces nobody can
        if pr:
            m_ = sum(P, Vector())/len(P); pts = [m_]+[p.lerp(m_, k) for k in (.12, .35, .62) for p in P]+[p.lerp(P[(i_+1) % len(P)], .5).lerp(m_, k) for k in (.15, .5) for i_, p in enumerate(P)]; fa = far(m_); a = not fa and any(seen(c, n) for c in pts); b = not fa and any(seen(c, -n) for c in pts)
            low = not a and not b
            if low: cut += 1; q_ = min(pr, key=lambda p: (p-m_).length_squared); b = (q_-m_).dot(n) < 0
            if b and not a: P, uv, n = P[::-1], uv[::-1], -n
        out.append((mi, P, uv, n, A, .04 if pr and fa else .3 if pr and low else 1.))
    LMf = out; rects, fr = [], []
    for mi, P, uv, n, A, lw in LMf:
        e = max(((P[(i+1) % len(P)]-P[i]) for i in range(len(P))), key=lambda q: q.length).normalized(); g = n.cross(e); a = [p.dot(e) for p in P]; b = [p.dot(g) for p in P]; fr.append((a, b)); w = lw*(1.7 if mats[mi].split(':')[-1] in FLOOR and n.z > .9 else 1.); rects.append((max(a)-min(a), max(b)-min(b), w))
    place, dens = pack(rects, size) if rects else ({}, 0); log(zone, 'light-map faces', len(LMf), 'hidden', cut, 'px per metre %.0f' % dens, 'small faces', len(F))
    build.rects = list(place.values()); v, f, u1, u2, mi_ = [], [], [], [], []
    for i, (mi, P, uv, n, A, lw) in enumerate(LMf):
        x, y, w, h = place[i]; a, b = fr[i]; a0, b0 = min(a), min(b); aw, bh = max(max(a)-a0, 1e-6), max(max(b)-b0, 1e-6); k = len(v); v += P; f.append(tuple(range(k, k+len(P)))); u1 += uv; u2 += [((x+.5+(q-a0)/aw*(w-1))/size, (y+.5+(r-b0)/bh*(h-1))/size) for q, r in zip(a, b)]; mi_.append(mi)
    def mesh(name, v, f, u, mi):
        me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.uv_layers.new(name='UV').data.foreach_set('uv', np.array(u, np.float32).ravel()); [me.materials.append(MATS.m[m]) for m in mats]; me.polygons.foreach_set('material_index', mi); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
    L = mesh('LM', v, f, u1, mi_) if f else None
    if L: L.data.uv_layers.new(name='LM').data.foreach_set('uv', np.array(u2, np.float32).ravel())
    C = mesh('VC', V, F, UV, MI) if F else None
    if C:
        bm = bmesh.new(); bm.from_mesh(C.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for lim in (1.6, .8, .5)+((.34,) if pr and len(F) < 60000 else ()):
            e = [q for q in bm.edges if q.calc_length() > lim and not far(q.verts[0].co)]
            if e: bmesh.ops.subdivide_edges(bm, edges=e, cuts=1, use_grid_fill=False)
        if pr:   # open sheets (curtains, cloth): face the room
            bm.faces.ensure_lookup_table(); seen_ = set()
            for q in bm.faces:
                if q.index in seen_: continue
                st, comp, op = [q], [], False; seen_.add(q.index)
                while st:
                    a = st.pop(); comp.append(a)
                    for e in a.edges:
                        op |= len(e.link_faces) == 1
                        for b in e.link_faces:
                            if b.index not in seen_: seen_.add(b.index); st.append(b)
                if op:
                    votes = 0
                    for a in ([] if far(q.calc_center_median()) else comp[::max(1, len(comp)//9)]): c = a.calc_center_median(); votes += seen(c, a.normal)-seen(c, -a.normal)
                    if votes < 0: [a.normal_flip() for a in comp]
        bm.to_mesh(C.data); bm.free(); C.data.shade_smooth(); C.data.set_sharp_from_angle(angle=math.radians(38)); C.data.color_attributes.new('BAKE', 'FLOAT_COLOR', 'CORNER'); C.data.color_attributes.active_color_index = 0
    build.seen = seen if pr else None; return mats, L, C

def bake(o, kind, size, spp=SPP):
    for q in bpy.context.selected_objects: q.select_set(False)
    o.select_set(True); bpy.context.view_layer.objects.active = o; s = bpy.context.scene; s.render.engine = 'CYCLES'; c = s.cycles; p = bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type = 'METAL'; p.get_devices()
    for d in p.devices: d.use = d.type == 'METAL'
    c.device = 'GPU'; c.samples = spp; c.use_adaptive_sampling = False; c.max_bounces = 5; c.diffuse_bounces = 4; c.transparent_max_bounces = 24; c.sample_clamp_indirect = 8; c.use_denoising = False; c.caustics_reflective = c.caustics_refractive = False
    bpy.ops.object.bake(type='DIFFUSE', pass_filter={'DIRECT', 'INDIRECT'}, target=kind, margin=3, margin_type='EXTEND', use_clear=True, **(dict(uv_layer='LM') if kind == 'IMAGE_TEXTURES' else {}))
def unleak(o):
    """corners buried in a wall or outside the room catch light nobody should see: give them their neighbours' light"""
    if not build.seen: return
    me = o.data; nl = len(me.loops); q = np.empty(nl*4, np.float32); at = me.color_attributes['BAKE'].data; at.foreach_get('color', q); q = q.reshape(-1, 4); lum = q[:, :3].sum(1); memo = {}; fixed = 0
    for p in me.polygons:
        i = np.arange(p.loop_start, p.loop_start+p.loop_total); l = lum[i]; lo = l.min()
        if l.max() < 2.2*lo+.08: continue
        bad = []
        for k in i:
            if lum[k] <= 2.2*lo+.08: continue
            v = me.loops[k].vertex_index; key = (v, p.index if p.use_smooth is False else 0)
            if key not in memo: memo[key] = build.seen(me.vertices[v].co, p.normal)
            if not memo[key]: bad.append(k)
        if bad: good = [k for k in i if k not in bad]; q[bad, :3] = q[good if good else [i[l.argmin()]], :3].mean(0); fixed += len(bad)
    at.foreach_set('color', q.ravel()); log('hidden corners corrected', fixed)
def edges(lm):
    """the outermost dots of a face sit under the neighbouring wall and pick up outside light: hold them to the dots just inside"""
    for x, y, w, h in build.rects:
        if h > 9: [np.minimum(lm[r, x:x+w], lm[q, x:x+w]*1.25+.004, out=lm[r, x:x+w]) for r, q in ((y+2, y+3), (y+1, y+3), (y, y+3), (y+h-3, y+h-4), (y+h-2, y+h-4), (y+h-1, y+h-4))]
        if w > 9: [np.minimum(lm[y:y+h, r], lm[y:y+h, q]*1.25+.004, out=lm[y:y+h, r]) for r, q in ((x+2, x+3), (x+1, x+3), (x, x+3), (x+w-3, x+w-4), (x+w-2, x+w-4), (x+w-1, x+w-4))]
        for k in (1, 2, 3):
            if y >= k and y+h+k <= lm.shape[0]: lm[y-k, x:x+w] = lm[y, x:x+w]; lm[y+h-1+k, x:x+w] = lm[y+h-1, x:x+w]
            if x >= k and x+w+k <= lm.shape[1]: lm[y:y+h, x-k] = lm[y:y+h, x]; lm[y:y+h, x+w-1+k] = lm[y:y+h, x+w-1]
    return lm
def denoise(A, name):
    """OpenImageDenoise through the compositor-free render path is not available for bakes, so filter by edge-aware averaging"""
    L = np.log1p(A*4); out = np.zeros_like(L); W = np.zeros(L.shape[:2]+(1,), L.dtype); pre = sum(np.roll(np.roll(L, i, 0), j, 1) for i in (-1, 0, 1) for j in (-1, 0, 1))/9
    for i in range(-2, 3):
        for j in range(-2, 3): q = np.roll(np.roll(L, i, 0), j, 1); d = np.roll(np.roll(pre, i, 0), j, 1)-pre; w = np.exp(-(i*i+j*j)/5-(d*d).sum(-1, keepdims=True)*260); out += q*w; W += w
    return np.expm1(out/W)/4
def savejpg(arr, path, q=88):
    im = K_to(os.path.basename(path), arr); s = bpy.context.scene.render.image_settings; s.file_format = 'JPEG'; s.quality = q; im.filepath_raw = path; im.file_format = 'JPEG'; im.save(filepath=path, quality=q); bpy.data.images.remove(im)
def K_to(n, a): H_, W = a.shape[:2]; r = np.ones((H_, W, 4), np.float32); r[..., :3] = np.clip(a, 0, 1); im = bpy.data.images.new(n, W, H_); im.pixels.foreach_set(r.ravel()); return im
def pixels(im): a = np.empty(im.size[0]*im.size[1]*4, np.float32); im.pixels.foreach_get(a); return a.reshape(im.size[1], im.size[0], 4)
def shrink(a, m):
    while max(a.shape[:2]) > m: a = a[:a.shape[0]//2*2, :a.shape[1]//2*2]; a = (a[::2, ::2]+a[1::2, ::2]+a[::2, 1::2]+a[1::2, 1::2])/4
    return a

# ---------- write one zone ----------
class Out:
    def __init__(s): s.b = bytearray(); s.j = {}
    def add(s, a):
        while len(s.b) % 4: s.b.append(0)
        o = len(s.b); r = a.tobytes() if hasattr(a, 'tobytes') else bytes(a); s.b += r; return [o, len(r)]
def triangles(o, box0, step, vc, rng):
    me = o.data; me.calc_loop_triangles(); nt = len(me.loop_triangles); L = np.empty(nt*3, np.int32); me.loop_triangles.foreach_get('loops', L); mi = np.empty(nt, np.int32); me.loop_triangles.foreach_get('material_index', mi); nl = len(me.loops)
    vi = np.empty(nl, np.int32); me.loops.foreach_get('vertex_index', vi); co = np.empty(len(me.vertices)*3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); nr = np.empty(nl*3, np.float32); me.corner_normals.foreach_get('vector', nr); nr = nr.reshape(-1, 3); uv = np.empty(nl*2, np.float32); me.uv_layers['UV'].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
    if vc: q = np.empty(nl*4, np.float32); me.color_attributes['BAKE'].data.foreach_get('color', q); x = enc(q.reshape(-1, 4)[:, :3], rng); ex = np.concatenate([x, np.full((nl, 1), 255, np.uint8)], 1).view(np.uint32)[:, 0]
    else: q = np.empty(nl*2, np.float32); me.uv_layers['LM'].data.foreach_get('uv', q); ex = np.ascontiguousarray(np.round(q.reshape(-1, 2)*65535).astype(np.uint16)).view(np.uint32)[:, 0]
    return L, mi, np.round((co[vi]-box0)/step).astype(np.uint16), np.round(np.clip(nr, -1, 1)*127).astype(np.int8), uv, ex
def enc(a, r): return np.round(np.clip(a/r, 0, 1)**(1/2.2)*255).astype(np.uint8)
def write(zone, mats, L, C, lm, rng, extra):
    out = Out(); objs = [(o, v) for o, v in ((L, False), (C, True)) if o]; allv = [np.array([v.co for v in o.data.vertices]) for o, _ in objs]; other = [m for m in GEO if m not in mats]
    allv += [np.array([GEO[m][0][i] for f in GEO[m][1] for i in f]) for m in other]; lo = np.min([a.min(0) for a in allv], 0).astype(np.float32); step = float(max(1e-5, np.max([a.max(0) for a in allv])-lo.min(), *(np.max([a.max(0) for a in allv], 0)-lo))/65535); batches = []; Vb, Ib = [], []; nv = 0
    def push(name, vc, P, N, U, X):
        nonlocal nv
        U = U-np.floor(U.min(0)); us = max(1e-6, float(U.max())); r = np.zeros(len(P), dtype=[('p', '<u2', 3), ('u', '<u2', 2), ('n', 'i1', 3), ('q', 'u1', 3), ('x', '<u4')]); r['p'] = P; r['u'] = np.round(U/us*65535); r['n'] = N; r['x'] = X
        b = np.ascontiguousarray(r).view(np.dtype((np.void, r.dtype.itemsize))); _, first, inv = np.unique(b, return_index=True, return_inverse=True); Vb.append(r[first].tobytes()); I = inv.astype(np.uint32).ravel()+nv; batches.append(dict(m=name, vc=int(vc), s=sum(len(i) for i in Ib), n=len(I), us=us)); Ib.append(I); nv += len(first)
    for o, vc in objs:
        l, mi, P, N, U, X = triangles(o, lo, step, vc, rng)
        for i, m in enumerate(mats):
            t = np.repeat(mi == i, 3)
            if t.any():
                q = l[t]; u = U[q].reshape(-1, 3, 2); u = (u-np.floor(u.min(1, keepdims=True))).reshape(-1, 2) if INFO[m]['kind'] == 'pbr' else U[q]; push(m, vc, P[q], N[q], u, X[q])
    for m in other:
        vs, fs, us = GEO[m]; me = bpy.data.meshes.new('t'); me.from_pydata(vs, [], fs); me.uv_layers.new(name='UV').data.foreach_set('uv', np.array(us, np.float32).ravel()); me.uv_layers.new(name='LM'); o = bpy.data.objects.new('t', me); l, mi, P, N, U, X = triangles(o, lo, step, False, rng); push(m, 2, P[l], N[l], U[l], X[l])
    M = {}
    for m in GEO:
        d = INFO[m]; q = {k: v for k, v in d.items() if k != 'img'}
        if m in WATER: q['kind'] = 'water'
        if d['img']:
            a = pixels(d['img']); al = a[..., 3].min() < .99; a = shrink(a, 1024 if d['kind'] in ('glass', 'glowtex') or m in WATER else 512); p = os.path.join(TMP, 'tx.jpg')
            if al: q['tex'] = out.add(np.round(np.clip(a, 0, 1)*255).astype(np.uint8)); q['raw'] = [a.shape[1], a.shape[0]]
            else: savejpg(a[..., :3], p, 84); q['tex'] = out.add(open(p, 'rb').read())
        M[m] = q
    j = dict(zone=zone, top=np.max([a.max(0) for a in allv], 0).tolist(), lo=lo.tolist(), step=step, rng=rng, mats=M, batches=batches, vert=out.add(b''.join(Vb)), index=out.add(np.concatenate(Ib)), suns=[(d, e) for d, e in SUNS], **extra)
    if lm is not None: p = os.path.join(TMP, 'lm.jpg'); savejpg(np.clip(lm/rng, 0, 1)**(1/2.2), p, 90); j['lm'] = out.add(open(p, 'rb').read())
    if PLANTS:
        kinds = sorted({q[0] for q in PLANTS}); a = np.zeros(len(PLANTS), dtype=[('c', '<f4', 3), ('s', '<f4', 3), ('r', '<f4'), ('t', '<f4', 2), ('k', 'u1'), ('v', 'u1'), ('f', 'u1'), ('q', 'u1'), ('l', 'u1', 3), ('z', 'u1')])
        for i, (k, v, c, sc, rz, tl, fx, q, o) in enumerate(PLANTS): a[i] = (c, sc, rz, tl, kinds.index(k), v, fx, int(q*255), LIT[i], 0)
        j['plants'] = out.add(a); j['kinds'] = kinds
    h = json.dumps(j).encode(); raw = len(h).to_bytes(4, 'little')+h+b' '*((-len(h)) % 4); z = gzip.compress(raw+bytes(out.b), 6); os.makedirs(GAME, exist_ok=True); open(os.path.join(GAME, zone+'.js'), 'w').write('ZONEDATA(%s,"%s");' % (json.dumps(zone), base64.b64encode(z).decode())); log(zone, 'triangles', sum(b['n'] for b in batches)//3, 'vertices', nv, 'file %.1f MB' % (len(z)*4/3/1e6))
LIT = None
def lightplants(rng):
    """light reaching each plant: a tiny upward and a tiny sunward triangle, with small plants hidden so they do not shade themselves"""
    global LIT
    if not PLANTS: return
    sd = -Vector(SUNS[0][0]) if SUNS else Vector((0, 0, 1)); V, F = [], []
    for k, v, c, sc, rz, tl, fx, q, o in PLANTS:
        c = Vector(c); c = c-Vector((0, 0, sc[2]*.5)) if k in ('ivy', 'will', 'wist') else c+Vector((0, 0, 0 if k in ('leaf', 'blos', 'rose') else sc[2]*.6)); o.hide_render = max(sc) < 1.5 or k in ('grass', 'ivy')
        for n in (Vector((0, 0, 1)), sd): x = n.orthogonal().normalized(); y = n.cross(x); b = len(V); V += [c+x*.02, c+y*.02-x*.01, c-y*.02-x*.01]; F.append((b, b+1, b+2))
    me = bpy.data.meshes.new('probe'); me.from_pydata(V, [], F); m = bpy.data.materials.new('pm'); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); o = t.nodes.new('ShaderNodeOutputMaterial'); b = t.nodes.new('ShaderNodeBsdfDiffuse'); t.links.new(b.outputs[0], o.inputs[0]); me.materials.append(m); me.color_attributes.new('BAKE', 'FLOAT_COLOR', 'CORNER'); me.color_attributes.active_color_index = 0; p = bpy.data.objects.new('probe', me); bpy.context.scene.collection.objects.link(p); p.visible_shadow = p.visible_diffuse = False
    bake(p, 'VERTEX_COLORS', 0, 160); a = np.empty(len(F)*12, np.float32); me.color_attributes['BAKE'].data.foreach_get('color', a); a = a.reshape(-1, 2, 3, 4)[..., :3].mean((1, 2)); LIT = enc(a, rng); bpy.data.objects.remove(p)
    for q in PLANTS: q[8].hide_render = False

def run(zone, size=2048, extra=None):
    H.CUR[0] = zone; H.INST.clear(); H.MESH.clear(); K.reset(); GEO.clear(); PLANTS.clear(); SUNS.clear(); INFO.clear(); PANES.clear(); LOOK.clear()
    try: H.ALL[zone]()
    except Stop: pass
    finish(zone, size, extra or {})
def finish(zone, size, extra):
    for o in list(bpy.context.scene.objects):   # fog boxes would grey the bake; the game adds haze itself
        if o.type == 'MESH' and any(m and m.name.startswith('fog') for m in o.data.materials): bpy.data.objects.remove(o)
        elif o.type == 'FONT': me = o.to_mesh(); g = GEO.setdefault('credit', ([], [], [])); k = len(g[0]); g[0].extend(o.matrix_world @ v.co for v in me.vertices); [(g[1].append(tuple(i+k for i in p.vertices)), g[2].extend([(0, 0)]*len(p.vertices))) for p in me.polygons]
    bpy.context.view_layer.update(); lamps = [dict(p=list(o.location), c=list(o.data.color), e=o.data.energy) for o in bpy.context.scene.objects if o.type == 'LIGHT' and o.data.type == 'POINT']
    clip(zone); mats, L, C = build(zone, size)
    for m in GEO:   # glass, water and lamps stay in the scene while baking
        if m not in mats: vs, fs, us = GEO[m]; me = bpy.data.meshes.new(m); me.from_pydata(vs, [], fs); me.uv_layers.new(name='UV').data.foreach_set('uv', np.array(us, np.float32).ravel()); me.materials.append(MATS.m[m]); bpy.context.scene.collection.objects.link(bpy.data.objects.new(m, me))
    im = bpy.data.images.new('LMI', size, size, float_buffer=True); im.colorspace_settings.name = 'Non-Color'
    for m in mats: simple(MATS.m[m], INFO[m], im)
    log(zone, 'plants', len(PLANTS), 'baking'); lm = None
    if L: bake(L, 'IMAGE_TEXTURES', size); lm = edges(pixels(im)[..., :3].copy()); log('light map mean %.3f max %.1f' % (lm.mean(), lm.max()))
    if C: bake(C, 'VERTEX_COLORS', size, SPP*2); unleak(C)
    rng = float(np.clip(np.percentile(lm.max(-1), 99.7) if lm is not None else 4, 1.5, 12)); lm = denoise(np.minimum(lm, rng*1.2), zone) if lm is not None else None; lightplants(rng); write(zone, mats, L, C, lm, rng, dict(lamps=lamps, panes=[q for q in PANES if q[0] in GEO], expo=LOOK.get('expo', 0), **extra))
def plants():
    out = Out(); mats = list(H.LM); rows = np.zeros((len(mats), 8, 4), np.uint8)
    for i, m in enumerate(mats):
        cs = np.stack([K.rgb(c) for c in H.LM[m][0]]); t = np.linspace(0, len(cs)-1, 8); a = np.minimum(t.astype(int), len(cs)-2); f = (t-a)[:, None]; rows[i, :, :3] = np.round((cs[a]*(1-f)+cs[a+1]*f)*255); rows[i, :, 3] = int(H.LM[m][1]*255)
    kinds = {}; blade0, tube0 = H.PM.blade, H.PM.tube     # fewer steps per petal and stem, same outline
    H.PM.blade = lambda q, p, d, up, L, w, m, bend=.5, seg=4, fold=.25, shape=None: blade0(q, p, d, up, L, w*(1.12 if L < .07 else 1), m, bend, 1 if L < .07 else max(2, round(seg*.55)), fold, shape or (lambda t: .55+.45*math.sin(PI*t) if L < .07 else math.sin(PI*min(1, .08+t*.92))**.75))
    H.PM.tube = lambda q, P, r, m, n=4, r1=None: tube0(q, P[::2]+([P[-1]] if len(P) % 2 == 0 else []) if len(P) > 5 else P, r, m, 3, r1)
    for k in H.PR:
        kinds[k] = []
        for v in range(3):
            b = H.PM(v*31+len(k)*7+ord(k[0])); H.PR[k](b); me = b.mesh('x'); me.calc_loop_triangles(); n = len(me.vertices); co = np.empty(n*3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3); nr = np.empty(n*3, np.float32); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3)
            tr = np.empty(len(me.loop_triangles)*3, np.int32); me.loop_triangles.foreach_get('vertices', tr); mi = np.empty(len(me.loop_triangles), np.int32); me.loop_triangles.foreach_get('material_index', mi); row = np.zeros(n, np.uint8); row[tr.reshape(-1, 3)] = np.array([mats.index(m) for m in b.M], np.uint8)[mi][:, None]
            c = co.mean(0); lo, hi = co.min(0), co.max(0)
            ao = np.clip(np.linalg.norm(co-c, axis=1)/.5, 0, 1)**1.3*.75+.25 if k in ('leaf', 'blos', 'rose') else np.clip(.35+.65*(co[:, 2]-lo[2])/max(1e-3, hi[2]-lo[2])*1.5, 0, 1) if k not in ('ivy', 'will', 'wist') else np.full(n, .85)
            r = np.zeros(n, dtype=[('p', '<i2', 3), ('m', 'u1'), ('w', 'u1'), ('n', 'i1', 3), ('a', 'u1')]); r['p'] = np.round(np.clip(co/2, -1, 1)*32767); r['m'] = row; r['w'] = np.random.default_rng(v).integers(0, 255, n); r['n'] = np.round(nr*127); r['a'] = np.round(ao*255)
            kinds[k].append(dict(v=out.add(r), i=out.add(tr.astype(np.uint16 if n < 65536 else np.uint32)), big=int(n >= 65536), n=len(tr), lo=lo.tolist(), hi=hi.tolist()))
    j = dict(kinds=kinds, ramp=out.add(rows), rows=len(mats)); h = json.dumps(j).encode(); z = gzip.compress(len(h).to_bytes(4, 'little')+h+b' '*((-len(h)) % 4)+bytes(out.b), 6); open(os.path.join(GAME, 'plants.js'), 'w').write('ZONEDATA("plants","%s");' % base64.b64encode(z).decode()); log('plants', {k: v[0]['n']//3 for k, v in kinds.items()}, '%.1f MB' % (len(z)*4/3e6))
if __name__ == '__main__':
    for a in sys.argv[sys.argv.index('--')+1:]: n, _, z = a.partition(':'); plants() if n == 'plants' else run(n, int(z or 2048))
