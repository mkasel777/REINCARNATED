import bpy, sys, numpy as np
a = sys.argv[sys.argv.index('--')+1:]; out, cols = a[0], int(a[1]); I = []
for p in a[2:]:
    im = bpy.data.images.load(p); im.colorspace_settings.name = 'Non-Color'; W, H = im.size; A = np.empty(W*H*4, np.float32); im.pixels.foreach_get(A); I.append(A.reshape(H, W, 4)[::max(1, W//960), ::max(1, W//960)])
h, w = I[0].shape[:2]; R = -(-len(I)//cols); S = np.ones((R*h, cols*w, 4), np.float32)
for i, q in enumerate(I): r = R-1-i//cols; S[r*h:(r+1)*h, (i % cols)*w:(i % cols+1)*w] = q
o = bpy.data.images.new('s', cols*w, R*h); o.pixels.foreach_set(S.ravel()); o.filepath_raw = out; o.file_format = 'PNG'; o.save()
