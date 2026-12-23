"""Christmas Specials art, drawn entirely in code (no stock photos): scene.frag is ray-marched in headless Chrome,
then graded like the photo set (brand duotone keeping some colour, halftone, grain, map graticule, calm top, card-colour fade).
   python render.py [scale] [scene]      scale 1 = final size, 0.4 = quick look; scene 0-2 renders only that one"""
import base64, io, math, pathlib, sys
import cv2, numpy as np
from PIL import Image
from playwright.sync_api import sync_playwright
here = pathlib.Path(__file__).resolve().parent
scale = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0
hx = lambda c: np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
INK, TURF, PITCH, GOLD, CHALK = map(hx, ('#0A1A10', '#0C6B37', '#1E9A52', '#F5B400', '#F3F5EE'))
JOBS = [('christmas-day-classics', 0, (INK, PITCH * .75 + INK * .25, CHALK), INK, .72),
        ('boxing-day-blockbusters', 1, (INK, GOLD * .85 + INK * .15, hx('#FFF6DA')), GOLD, .6),
        ('christmas-on-the-map', 2, (INK, PITCH, hx('#F1FFD0')), TURF, .6)]
HTML = '''<canvas id=c></canvas><script>function go(src,w,h,s){const c=document.getElementById('c');c.width=w;c.height=h;
const g=c.getContext('webgl',{preserveDrawingBuffer:true});const p=g.createProgram();for(const[t,x]of[[g.VERTEX_SHADER,'attribute vec2 p;void main(){gl_Position=vec4(p,0.,1.);}'],[g.FRAGMENT_SHADER,src]]){
const k=g.createShader(t);g.shaderSource(k,x);g.compileShader(k);if(!g.getShaderParameter(k,g.COMPILE_STATUS))throw g.getShaderInfoLog(k);g.attachShader(p,k);}
g.linkProgram(p);g.useProgram(p);g.bindBuffer(g.ARRAY_BUFFER,g.createBuffer());g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),g.STATIC_DRAW);g.enableVertexAttribArray(0);g.vertexAttribPointer(0,2,g.FLOAT,false,0,0);
g.viewport(0,0,w,h);g.uniform2f(g.getUniformLocation(p,'R'),w,h);g.uniform1i(g.getUniformLocation(p,'S'),s);g.uniform1f(g.getUniformLocation(p,'SEED'),s*.37+.1);
g.enable(g.SCISSOR_TEST);const T=64;for(let y=0;y<h;y+=T)for(let x=0;x<w;x+=T){g.scissor(x,y,T,T);g.drawArrays(g.TRIANGLES,0,3);g.finish();}return c.toDataURL('image/png');}</script>'''
def grade(img, stops, frame, keep, seed):
    h, w = img.shape[:2]; s = w / (1170 if h / w > .8 else 720)
    L = (img @ np.array([.2126, .7152, .0722], np.float32))[..., None]
    a, b, c = stops
    duo = np.where(L < .55, a + (b - a) * np.clip(L / .55, 0, 1), b + (c - b) * np.clip((L - .55) / .45, 0, 1))
    out = duo * (1 - keep) + img * keep
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); cell = 4.2 * s
    u, v = (xx + yy) / math.sqrt(2) / cell, (xx - yy) / math.sqrt(2) / cell
    d = np.hypot(u - np.round(u), v - np.round(v)); r = np.sqrt(np.clip(1 - L[..., 0], 0, 1)) * .62
    out *= 1 - .13 * np.clip((r - d) * cell * .9 + .5, 0, 1)[..., None]
    lay = np.zeros((h, w), np.uint8)
    for k in range(-3, 4): cv2.circle(lay, (w // 2, int(h * 2.1)), int(h * 2.3 - k * h * .17), 40, max(1, round(1.6 * s)), cv2.LINE_AA)
    for k in range(-6, 7): cv2.line(lay, (int(w / 2 + k * w * .04), int(-h * .6)), (int(w / 2 + k * w * .256), int(h * 1.1)), 28, max(1, round(1.6 * s)), cv2.LINE_AA)
    out = out + (1 - out) * (lay[..., None] / 255.)
    out += np.random.default_rng(seed).normal(0, .022, (h, w, 1))
    y = yy[..., None] / h
    out *= 1 - .28 * np.clip(1 - y / .28, 0, 1)
    f = np.clip((y - .82) / .18, 0, 1) ** 1.6 * .75
    return np.clip(out * (1 - f) + frame * f, 0, 1)
out = here / 'out'; out.mkdir(exist_ok=True)
with sync_playwright() as p:
    b = p.chromium.launch(channel='chrome', args=['--use-angle=d3d11', '--enable-gpu', '--ignore-gpu-blocklist'])
    pg = b.new_page(); pg.set_content(HTML); src = (here / 'scene.frag').read_text()
    for name, s, stops, frame, keep in JOBS:
        if len(sys.argv) > 2 and str(s) != sys.argv[2]: continue
        for suffix, w, h in (('', 720, 510), ('-hero', 1170, 990)):
            url = pg.evaluate('([a,w,h,s])=>go(a,w,h,s)', [src, int(w * scale), int(h * scale), s])
            im = np.asarray(Image.open(io.BytesIO(base64.b64decode(url.split(',')[1]))).convert('RGB'), np.float32) / 255
            Image.fromarray((grade(im, stops, frame, keep, s) * 255).astype(np.uint8)).save(out / f'{name}{suffix}.png')
    b.close()
if not all((out / f'{n[0]}-hero.png').exists() for n in JOBS): sys.exit()
ims = [Image.open(out / f'{n[0]}{x}.png').resize((468, 332 if not x else 396)) for x in ('', '-hero') for n in JOBS]
sheet = Image.new('RGB', (468 * 3 + 40, 760), '#F3F5EE')
for i, im in enumerate(ims): sheet.paste(im, (10 + i % 3 * 478, 10 if i < 3 else 352))
sheet.save(out / 'sheet.png')
