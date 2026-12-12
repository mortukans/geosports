"""Imports the designer's Special art into the asset catalog.
   python -I tools/import-special-art.py <folder with <id>.png / <id>-hero.png (and optional @2x/@3x)>
Each file becomes an imageset named after the file (the app looks up `<id>` and `<id>-hero`).
The image is resized to the expected @2x/@3x pixel sizes so a single large export is enough."""
import json, sys, pathlib
from PIL import Image

SIZES = {'card': (240, 170), 'hero': (390, 330)}
src = pathlib.Path(sys.argv[1])
assets = pathlib.Path(__file__).resolve().parent.parent / 'app' / 'GeoSports' / 'Assets.xcassets'
content = json.loads((assets.parent / 'Resources' / 'content.json').read_text(encoding='utf-8'))
ids = {s['id'] for s in content['specials']}
done = []
for f in sorted(src.iterdir()):
    if f.suffix.lower() not in ('.png', '.jpg', '.jpeg'):
        continue
    name = f.stem.replace('@3x', '').replace('@2x', '')
    base = name[:-5] if name.endswith('-hero') else name
    if base not in ids:
        print('skip (not a Special id):', f.name); continue
    if name in done:
        continue
    kind = 'hero' if name.endswith('-hero') else 'card'
    w, h = SIZES[kind]
    im = Image.open(f).convert('RGB')
    if abs(im.width / im.height - w / h) > 0.02:
        print(f'warning: {f.name} is {im.width}x{im.height}, expected ratio {w}:{h}; centre-cropping')
        r = w / h
        if im.width / im.height > r:
            nw = int(im.height * r); x = (im.width - nw) // 2; im = im.crop((x, 0, x + nw, im.height))
        else:
            nh = int(im.width / r); y = (im.height - nh) // 2; im = im.crop((0, y, im.width, y + nh))
    folder = assets / f'{name}.imageset'
    folder.mkdir(exist_ok=True)
    for old in list(folder.glob('*.png')) + list(folder.glob('*.jpg')):
        old.unlink()
    images = []
    for scale in (2, 3):
        out = f'{name}@{scale}x.jpg'            # photos: JPEG keeps the app small
        im.resize((w * scale, h * scale), Image.LANCZOS).save(folder / out, quality=88, optimize=True, progressive=False)
        images.append({'idiom': 'universal', 'filename': out, 'scale': f'{scale}x'})
    images.insert(0, {'idiom': 'universal', 'scale': '1x'})
    (folder / 'Contents.json').write_text(json.dumps({'images': images, 'info': {'author': 'xcode', 'version': 1}}, indent=2))
    done.append(name)
print('imported:', ', '.join(done) or 'nothing')
