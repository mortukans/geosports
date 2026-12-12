"""Composes the App Store screenshots (6.9-inch, 1320 x 2868) from the raw simulator shots.
   python -I tools/store/compose.py <folder with store_*.png> <out folder>
Brand turf background with mown stripes, a Big Shoulders headline, a short line under it, and the real
screen below in a rounded frame."""
import sys, pathlib
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parents[2]
FONT = ROOT / 'app' / 'GeoSports' / 'Resources' / 'Fonts' / 'BigShouldersDisplay-Black.ttf'
W, H = 1320, 2868
TURF, PITCH, INK, LIME, CHALK = (12, 107, 55), (30, 154, 82), (10, 26, 16), (215, 255, 63), (243, 245, 238)

SHOTS = [  # file, headline (2 lines max), sub line
    ('store_01_clue', 'FIVE SPORT CLUES\nA DAY', 'Read the clue. Where in the world did it happen?'),
    ('store_03_reveal', 'PLANT YOUR FLAG.\nSCORE UP TO 1,000', 'The closer your flag, the bigger the score.'),
    ('store_04_story', 'EVERY PLACE HAS\nA TRUE STORY', 'Short, surprising and linked to the source.'),
    ('store_06_full_time', 'BEAT YOUR\nBEST DAY', 'Keep your run going and share your score.'),
    ('store_07_table', 'TAKE ON\nYOUR FRIENDS', 'Daily, weekly and season tables.'),
    ('store_08_special', 'SPECIALS FOR SPORT’S\nBIG MOMENTS', 'World Cup, Ali, the Tour climbs, F1 and more.'),
]


def sans(size):
    for f in ('C:/Windows/Fonts/segoeuib.ttf', '/System/Library/Fonts/SFNS.ttf'):
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default()


def background():
    bg = Image.new('RGB', (W, H), TURF)
    d = ImageDraw.Draw(bg)
    stripe = 150
    for i in range(-H // stripe, W // stripe + H // stripe + 2):
        if i % 2 == 0:
            x = i * stripe
            d.polygon([(x, 0), (x + stripe, 0), (x + stripe - H * 0.18, H), (x - H * 0.18, H)], fill=(16, 116, 61))
    return bg


def compose(src: pathlib.Path, out: pathlib.Path, n: int, name: str, head: str, sub: str):
    img = background()
    d = ImageDraw.Draw(img)
    hf = ImageFont.truetype(str(FONT), 132)
    y = 150
    for line in head.split('\n'):
        tw = d.textlength(line, font=hf)
        d.text(((W - tw) / 2, y), line, font=hf, fill='white')
        y += 138
    sf = sans(50)
    tw = d.textlength(sub, font=sf)
    d.text(((W - tw) / 2, y + 26), sub, font=sf, fill=LIME)
    top = y + 140

    shot = Image.open(src / f'{name}.png').convert('RGB')
    sw = int(W * 0.80)
    sh = int(shot.height * sw / shot.width)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    x = (W - sw) // 2
    radius = 70
    mask = Image.new('L', (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], radius=radius, fill=255)
    shadow = Image.new('L', (sw + 120, sh + 120), 0)
    ImageDraw.Draw(shadow).rounded_rectangle([60, 70, sw + 60, sh + 70], radius=radius, fill=120)
    shadow = shadow.filter(ImageFilter.GaussianBlur(30))
    img.paste((5, 40, 20), (x - 60, top - 60), shadow)
    frame = Image.new('RGB', (sw + 24, sh + 24), INK)
    fmask = Image.new('L', (sw + 24, sh + 24), 0)
    ImageDraw.Draw(fmask).rounded_rectangle([0, 0, sw + 23, sh + 23], radius=radius + 12, fill=255)
    img.paste(frame, (x - 12, top - 12), fmask)
    img.paste(shot, (x, top), mask)     # the bottom runs off the canvas, like a phone rising into view
    out.mkdir(parents=True, exist_ok=True)
    img.save(out / f'{n:02d}-{name.replace("store_", "")[3:]}.png', optimize=True)


if __name__ == '__main__':
    src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
    for i, (name, head, sub) in enumerate(SHOTS, 1):
        compose(src, out, i, name, head, sub)
    print('composed', len(SHOTS), 'into', out)
