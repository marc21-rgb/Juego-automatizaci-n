# Genera el icono (normal y adaptativo) y la imagen de arranque con Pillow.
from PIL import Image, ImageDraw, ImageFilter
import math
BG = (7, 11, 24)
CY = (61, 224, 255)

def cube(size, scale, transparent):
    S = size * 4
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0) if transparent else BG + (255,))
    cx, cy = S / 2, S / 2 + S * 0.02 * scale
    r = S * 0.30 * scale
    h = r * 0.5
    top = [(cx, cy - r), (cx + r * 0.866, cy - h), (cx, cy), (cx - r * 0.866, cy - h)]
    left = [(cx - r * 0.866, cy - h), (cx, cy), (cx, cy + r), (cx - r * 0.866, cy + h)]
    right = [(cx + r * 0.866, cy - h), (cx, cy), (cx, cy + r), (cx + r * 0.866, cy + h)]
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    g = ImageDraw.Draw(glow)
    g.ellipse([cx - r * 1.25, cy - r * 1.25, cx + r * 1.25, cy + r * 1.25], fill=CY + (90,))
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.08))
    im.alpha_composite(glow)
    d = ImageDraw.Draw(im)
    d.polygon(top, fill=(150, 240, 255, 255))
    d.polygon(left, fill=(30, 140, 190, 255))
    d.polygon(right, fill=(20, 95, 150, 255))
    w = max(2, int(S * 0.012 * scale))
    for poly in (top, left, right):
        d.line(poly + [poly[0]], fill=(220, 250, 255, 255), width=w, joint="curve")
    # núcleo de luz
    core = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    c = ImageDraw.Draw(core)
    k = 0.38
    ty = cy - h
    c.polygon([(cx, ty - h * k * 2 / 2 * 1.0), (cx + r * 0.866 * k, ty), (cx, ty + h * k), (cx - r * 0.866 * k, ty)], fill=(255, 255, 255, 235))
    core = core.filter(ImageFilter.GaussianBlur(S * 0.006))
    im.alpha_composite(core)
    return im.resize((size, size), Image.LANCZOS)

cube(192, 1.1, False).save("assets/icon/icon_192.png")
cube(432, 0.85, True).save("assets/icon/icon_fg_432.png")
Image.new("RGBA", (432, 432), BG + (255,)).save("assets/icon/icon_bg_432.png")
cube(256, 1.1, False).save("assets/icon/icon_256.png")
sp = cube(320, 0.9, True)
sp.save("assets/icon/splash.png")
