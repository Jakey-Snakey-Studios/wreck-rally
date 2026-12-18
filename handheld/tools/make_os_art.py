# Jakey Snakey Studios look for ArkOS: boot logo, loading screen, EmulationStation theme art.
# Brand from the Showcase: Monoton neon (white, #3fd0ff glow) on #05060a, Sora for text.
import os, io, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from fontTools.ttLib import TTFont
REPO = '/home/user/jakey-snakey-studios.github.io/arcade/fonts/'
OUT = sys.argv[1]
TH = OUT + '/roms/themes/jakey-snakey'
for d in [OUT + '/BOOT', OUT + '/roms/launchimages', TH + '/assets', TH + '/art', OUT + '/roms/bgmusic']:
    os.makedirs(d, exist_ok=True)
for src, dst in [('monoton-latin-400-normal.woff2', 'monoton.ttf'), ('sora-latin-400-normal.woff2', 'sora.ttf'), ('sora-latin-700-normal.woff2', 'sora-bold.ttf')]:
    f = TTFont(REPO + src); f.flavor = None; f.save(TH + '/assets/' + dst)
F = lambda n, s: ImageFont.truetype(TH + '/assets/' + n, s)
BG = (5, 6, 10); CY = (63, 208, 255); RED = (227, 38, 27)

def backdrop(w, h, grid=True):
    im = Image.new('RGB', (w, h), BG)
    d = ImageDraw.Draw(im)
    if grid:
        for x in range(0, w, 32): d.line([(x, 0), (x, h)], fill=(14, 18, 28))
        for y in range(0, h, 32): d.line([(0, y), (w, y)], fill=(14, 18, 28))
    # soft cyan pool of light behind the mark
    glow = Image.new('L', (w, h), 0); ImageDraw.Draw(glow).ellipse([w * .12, h * .2, w * .88, h * .72], fill=60)
    glow = glow.filter(ImageFilter.GaussianBlur(70))
    im = Image.composite(Image.new('RGB', (w, h), (10, 40, 60)), im, glow)
    return im

def neon(im, xy, text, font, anchor='mm', col=(255, 255, 255), glow=CY):
    w, h = im.size
    layer = Image.new('L', (w, h), 0); ImageDraw.Draw(layer).text(xy, text, font=font, fill=255, anchor=anchor)
    for r, a in [(18, 0.55), (7, 0.9), (2, 1.0)]:
        g = layer.filter(ImageFilter.GaussianBlur(r)).point(lambda v: min(255, int(v * a * 2.2)))
        im.paste(Image.new('RGB', (w, h), glow), (0, 0), g)
    im.paste(Image.new('RGB', (w, h), col), (0, 0), layer)

def lockup(im, cy, big=58):
    w = im.size[0]
    neon(im, (w // 2, cy - 30), 'JAKEY  SNAKEY', F('monoton.ttf', big))
    d = ImageDraw.Draw(im)
    s = F('sora-bold.ttf', max(12, big // 3))
    txt = ' '.join('STUDIOS')
    d.text((w // 2, cy + big * 0.55), txt, font=s, fill=(233, 242, 255), anchor='mm')

# Boot logo: 640x480, 24-bit BMP, on the BOOT partition.
im = backdrop(640, 480); lockup(im, 215)
d = ImageDraw.Draw(im)
d.text((320, 430), 'Handheld Arcade', font=F('sora.ttf', 16), fill=(138, 151, 173), anchor='mm')
im.save(OUT + '/BOOT/logo.bmp')
im.save(OUT + '/preview_boot.png')
# Game loading picture.
im = backdrop(640, 480); lockup(im, 200, 46)
d = ImageDraw.Draw(im); d.text((320, 400), 'Loading', font=F('sora-bold.ttf', 22), fill=CY, anchor='mm')
im.save(OUT + '/roms/launchimages/loading.jpg', quality=92)
# Theme backgrounds.
bg = backdrop(640, 480, True); d = ImageDraw.Draw(bg)
d.rectangle([0, 0, 640, 46], fill=(8, 10, 16)); d.rectangle([0, 46, 640, 48], fill=CY)
bg.save(TH + '/assets/bg.png')
gl = Image.new('RGB', (640, 480), BG); d = ImageDraw.Draw(gl)
for x in range(0, 640, 32): d.line([(x, 0), (x, 480)], fill=(12, 15, 24))
for y in range(0, 480, 32): d.line([(0, y), (640, y)], fill=(12, 15, 24))
d.rectangle([0, 0, 640, 46], fill=(8, 10, 16)); d.rectangle([0, 46, 640, 48], fill=CY)
d.rounded_rectangle([352, 64, 624, 456], 10, fill=(10, 13, 20), outline=(30, 40, 58))
gl.save(TH + '/assets/gamelist.png')
# Selector bar and menu frame.
sel = Image.new('RGBA', (64, 16), CY + (255,)); sel.save(TH + '/assets/selector.png')
fr = Image.new('RGBA', (96, 96), (0, 0, 0, 0)); ImageDraw.Draw(fr).rounded_rectangle([0, 0, 95, 95], 28, fill=(255, 255, 255, 255)); fr.save(TH + '/assets/frame.png')
# System art: our studio system and Ports.
def sys_art(name, draw):
    a = Image.new('RGBA', (640, 240), (0, 0, 0, 0)); rgb = Image.new('RGB', (640, 240), (0, 0, 0))
    draw(rgb)
    alpha = rgb.convert('L').point(lambda v: min(255, v * 3))
    a.paste(rgb, (0, 0), alpha); a.save(TH + '/art/%s.png' % name)
sys_art('jss', lambda im: (neon(im, (320, 100), 'JAKEY  SNAKEY', F('monoton.ttf', 64)),
                           ImageDraw.Draw(im).text((320, 178), ' '.join('STUDIOS'), font=F('sora-bold.ttf', 24), fill=(233, 242, 255), anchor='mm')))
sys_art('ports', lambda im: neon(im, (320, 120), 'PORTS', F('monoton.ttf', 84), glow=(255, 166, 43)))
print('ok')
