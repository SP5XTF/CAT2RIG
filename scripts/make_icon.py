# Generuje ikony CAT2RIG:  python3 scripts/make_icon.py   (wymaga: pip install pillow)
#
#  Resources/AppIcon.icon/       – ikona w formacie Icon Composer dla macOS 26+ (Tahoe i nowsze):
#                                  pełne kwadratowe warstwy, system sam przycina je do swojego kształtu
#                                  i wypełnia nimi cały kafelek (bez białej ramki w Docku).
#  Resources/AppIcon.icns        – klasyczna ikona dla macOS 13–15 (siatka 824 px na płótnie 1024).
#  Resources/AppIcon-1024.png    – podgląd klasycznej ikony.
#  docs/icon.png                 – podgląd, jak ikona wygląda w macOS 26+.
import json
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

S = 4
N = 1024 * S
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def s(v):
    return int(v * S)


TOP, BOT = (9, 26, 52), (28, 82, 150)


def gradient():
    g = Image.new("RGBA", (N, N))
    gd = ImageDraw.Draw(g)
    for y in range(N):
        t = y / N
        gd.line([(0, y), (N, y)], fill=tuple(int(TOP[i] + (BOT[i] - TOP[i]) * t) for i in range(3)) + (255,))
    return g


def foreground():
    """Radio, antena i fale na przezroczystym tle, w układzie klasycznej siatki (kafelek 100–924)."""
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = 512, 292  # wierzchołek anteny

    for r, a in [(112, 255), (196, 215), (280, 165)]:  # fale radiowe
        box = [s(cx - r), s(cy - r), s(cx + r), s(cy + r)]
        col = (255, 176, 32, a)
        d.arc(box, start=-40, end=40, fill=col, width=s(34))
        d.arc(box, start=140, end=220, fill=col, width=s(34))

    d.rounded_rectangle([s(497), s(cy), s(527), s(505)], radius=s(15), fill=(240, 244, 250, 255))  # maszt
    d.ellipse([s(cx - 40), s(cy - 40), s(cx + 40), s(cy + 40)], fill=(255, 255, 255, 255))

    rx0, ry0, rx1, ry1 = 146, 492, 878, 868  # radio
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([s(rx0 + 6), s(ry0 + 22), s(rx1 - 6), s(ry1 + 12)],
                                             radius=s(60), fill=(0, 0, 0, 120))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(s(16))))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([s(rx0), s(ry0), s(rx1), s(ry1)], radius=s(60), fill=(206, 214, 225, 255))
    d.rounded_rectangle([s(rx0), s(ry0), s(rx1), s(ry1 - 26)], radius=s(60), fill=(238, 242, 247, 255))

    dx0, dy0, dx1, dy1 = 190, 540, 650, 790  # wyświetlacz
    d.rounded_rectangle([s(dx0), s(dy0), s(dx1), s(dy1)], radius=s(24), fill=(20, 38, 28, 255))
    d.rounded_rectangle([s(dx0 + 12), s(dy0 + 12), s(dx1 - 12), s(dy1 - 12)], radius=s(16),
                        fill=(120, 232, 160, 255))
    fonts = ["/System/Library/Fonts/SFNSMono.ttf", "/System/Library/Fonts/Menlo.ttc",
             "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf"]
    fpath = next(f for f in fonts if os.path.exists(f))
    size = 150
    while True:  # największa czcionka mieszcząca się w wyświetlaczu
        font = ImageFont.truetype(fpath, s(size))
        l, _, r_, _ = d.textbbox((0, 0), "14.074", font=font)
        if r_ - l <= s(dx1 - dx0 - 56) or size < 60:
            break
        size -= 4
    d.text((s((dx0 + dx1) / 2), s((dy0 + dy1) / 2)), "14.074", font=font, fill=(14, 58, 34, 255), anchor="mm")

    kx, ky, kr = 770, 665, 96  # gałka strojenia
    d.ellipse([s(kx - kr), s(ky - kr), s(kx + kr), s(ky + kr)], fill=(40, 46, 56, 255))
    d.ellipse([s(kx - kr + 14), s(ky - kr + 14), s(kx + kr - 14), s(ky + kr - 14)], fill=(64, 72, 86, 255))
    d.ellipse([s(kx + 22), s(ky - 62), s(kx + 50), s(ky - 34)], fill=(255, 176, 32, 255))
    return img


def scaled(layer, k):
    """Powiększenie warstwy k razy względem środka (z przycięciem do płótna)."""
    big = layer.resize((int(N * k), int(N * k)), Image.LANCZOS)
    off = (big.width - N) // 2
    return big.crop((off, off, off + N, off + N))


def squircle_mask(size, margin=0):
    """Przybliżenie kształtu ikony macOS (superelipsa) – tylko do podglądu."""
    m = Image.new("L", (size, size), 0)
    px = m.load()
    a = (size - 2 * margin) / 2
    c = size / 2
    for y in range(size):
        for x in range(size):
            u, v = abs(x - c + 0.5) / a, abs(y - c + 0.5) / a
            if u ** 5 + v ** 5 <= 1:
                px[x, y] = 255
    return m


fg = foreground()

# 1) klasyczna ikona (macOS 13–15): zaokrąglony kafelek 824 px + zawartość
legacy = Image.new("RGBA", (N, N), (0, 0, 0, 0))
mask = Image.new("L", (N, N), 0)
ImageDraw.Draw(mask).rounded_rectangle([s(100), s(100), s(924), s(924)], radius=s(185), fill=255)
legacy.paste(gradient(), (0, 0), mask)
legacy.alpha_composite(fg)
legacy = legacy.resize((1024, 1024), Image.LANCZOS)
legacy.save(os.path.join(ROOT, "Resources/AppIcon-1024.png"))
legacy.save(os.path.join(ROOT, "Resources/AppIcon.icns"),
            sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)])

# 2) Icon Composer (macOS 26+): pełne, kwadratowe warstwy 1024 px – system nakłada własny kształt.
#    Zawartość powiększona tak, by wypełniała cały kształt ikony (z marginesem na zaokrąglone rogi).
K = 1.12
icon_dir = os.path.join(ROOT, "Resources/AppIcon.icon")
os.makedirs(os.path.join(icon_dir, "Assets"), exist_ok=True)
front = scaled(fg, K).resize((1024, 1024), Image.LANCZOS)
back = gradient().resize((1024, 1024), Image.LANCZOS).convert("RGB")
front.save(os.path.join(icon_dir, "Assets/foreground.png"))
back.save(os.path.join(icon_dir, "Assets/background.png"))
with open(os.path.join(icon_dir, "icon.json"), "w") as f:
    json.dump({
        "groups": [
            {"layers": [{"image-name": "foreground.png", "name": "foreground"}]},
            {"layers": [{"image-name": "background.png", "name": "background"}]},
        ],
        "supported-platforms": {"squares": "shared"},
    }, f, indent=2)

# 3) podgląd wyglądu w macOS 26+ (docs/icon.png, README)
preview = back.convert("RGBA")
preview.alpha_composite(front)
canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
canvas.paste(preview, (0, 0), squircle_mask(1024))
canvas.save(os.path.join(ROOT, "docs/icon.png"))

print("OK: Resources/AppIcon.icon (macOS 26+), Resources/AppIcon.icns (macOS 13–15), docs/icon.png")
