# Builds the Play Store feature graphic (1024x500) from the title background. Run from the repo root.
from PIL import Image, ImageDraw, ImageFont
out = 'store/google-play/graphics/'
bg = Image.open('art/bg/bg_title.jpg').convert('RGB')
W, H = 1024, 500
TEAL = (10, 28, 32)
GOLD = (232, 196, 120)
PAPER = (226, 214, 190)
sc = 900 / bg.width
s = bg.resize((900, int(bg.height * sc)), Image.LANCZOS)
ox, oy = 340, -520
for lang, title, sub in [('ru', 'ЛИЧИНА', 'карнавал, который не кончается'), ('en', 'GUISE', 'the carnival that never ends')]:
    im = Image.new('RGB', (W, H), TEAL)
    im.paste(s, (ox, oy))
    # fade the picture into the night on the left, where the title sits
    shade = Image.new('L', (W, H))
    d = ImageDraw.Draw(shade)
    for x in range(W):
        a = int(255 * max(0.0, min(1.0, (620 - x) / 320)) ** 1.2)
        d.line([(x, 0), (x, H)], fill=a)
    im = Image.composite(Image.new('RGB', (W, H), TEAL), im, shade)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype("art/type/Alegreya.ttf", 104)
    f.set_variation_by_name('Bold')
    fs = ImageFont.truetype('art/type/Alegreya.ttf', 30)
    fs.set_variation_by_name('Medium')
    d.text((54, 166), title, font=f, fill=GOLD, stroke_width=5, stroke_fill=(6, 12, 14))
    d.text((58, 298), sub, font=fs, fill=PAPER, stroke_width=2, stroke_fill=(6, 12, 14))
    im.save(out + f'feature-graphic-{lang}.png')
