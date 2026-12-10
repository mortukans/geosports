"""Contact sheets of a screenshot run: python tools/sheets.py design-review/run2 <outdir> [per_row]"""
from PIL import Image
import glob, sys, os
run, out = sys.argv[1], sys.argv[2]
n = int(sys.argv[3]) if len(sys.argv) > 3 else 5
fs = sorted(glob.glob(run + '/screens/*.png'))
for k in range(0, len(fs), n):
    g = fs[k:k+n]; ims = [Image.open(f).convert('RGB') for f in g]
    w = 360; hs = [int(i.height*w/i.width) for i in ims]
    im = Image.new('RGB', (w*len(g), max(hs)), 'white')
    for i, (x, h) in enumerate(zip(ims, hs)): im.paste(x.resize((w, h)), (w*i, 0))
    im.save(f'{out}/{os.path.basename(run)}_{k//n}.png'); print(k//n, [os.path.basename(x)[:-4] for x in g])
