#!/usr/bin/env python3
"""LingType 品牌视觉渲染（Quiet Current 哲学）。输出 logo 与品牌海报 PNG。"""
import math, os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "docs", "design", "brand")
FONTS = "/Users/wangzhen/.claude/skills/canvas-design/canvas-fonts"
os.makedirs(OUT, exist_ok=True)

WARM_BLACK = (23, 19, 16)
CHAR = (36, 28, 21)
BONE = (242, 236, 226)
GOLD = (232, 163, 61)
GOLD_DIM = (232, 163, 61, 90)

def font(path, size, index=0):
    return ImageFont.truetype(path, size, index=index)

OUTFIT_B = os.path.join(FONTS, "Outfit-Bold.ttf")
OUTFIT_R = os.path.join(FONTS, "Outfit-Regular.ttf")
MONO = os.path.join(FONTS, "GeistMono-Regular.ttf")
CJK = "/System/Library/Fonts/Hiragino Sans GB.ttc"

def gradient_bg(w, h, radius=0):
    img = Image.new("RGB", (w, h), WARM_BLACK)
    d = ImageDraw.Draw(img)
    for y in range(h):
        t = y / h
        c = tuple(int(CHAR[i] + (WARM_BLACK[i] - CHAR[i]) * t) for i in range(3))
        d.line([(0, y), (w, y)], fill=c)
    # grain
    rnd = random.Random(7)
    px = img.load()
    for _ in range(int(w * h * 0.02)):
        x, y = rnd.randrange(w), rnd.randrange(h)
        r, g, b = px[x, y]
        n = rnd.randint(-6, 6)
        px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)))
    if radius:
        mask = Image.new("L", (w, h), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=255)
        img.putalpha(mask)
    return img

def glow(layer, draw_fn, blur, color):
    g = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(g))
    g = g.filter(ImageFilter.GaussianBlur(blur))
    layer.alpha_composite(g)

def current_line(d, p0, p1, p2, width, color):
    # quadratic bezier sampled
    pts = []
    for i in range(61):
        t = i / 60
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    d.line(pts, fill=color, width=width, joint="curve")

# ---------------- LOGO ----------------
def make_logo(size=1024):
    img = gradient_bg(size, size, radius=int(size * 0.225)).convert("RGBA")
    d = ImageDraw.Draw(img)
    s = size / 1024.0
    # key grid 5x3
    kw, gap = 118 * s, 34 * s
    cols, rows = 5, 3
    gw = cols * kw + (cols - 1) * gap
    gh = rows * kw + (rows - 1) * gap
    x0 = (size - gw) / 2
    y0 = (size - gh) / 2 + 120 * s
    for r in range(rows):
        for c in range(cols):
            x = x0 + c * (kw + gap); y = y0 + r * (kw + gap)
            d.rounded_rectangle([x, y, x + kw, y + kw], radius=26 * s, fill=(46, 38, 30, 255))
    # highlight center key outline
    cx = x0 + 2 * (kw + gap); cy = y0 + 1 * (kw + gap)
    d.rounded_rectangle([cx, cy, cx + kw, cy + kw], radius=26 * s, outline=GOLD, width=int(6 * s))
    # current arc above grid connecting two nodes
    n0 = (size * 0.24, size * 0.30)
    n1 = (size * 0.76, size * 0.30)
    ctrl = (size * 0.5, size * 0.10)
    glow(img, lambda gd: current_line(gd, n0, ctrl, n1, int(26 * s), (232, 163, 61, 120)), 18 * s, GOLD)
    d = ImageDraw.Draw(img)
    current_line(d, n0, ctrl, n1, int(12 * s), GOLD)
    for n in (n0, n1):
        glow(img, lambda gd, n=n: gd.ellipse([n[0] - 40 * s, n[1] - 40 * s, n[0] + 40 * s, n[1] + 40 * s], fill=(232, 163, 61, 140)), 16 * s, GOLD)
        d = ImageDraw.Draw(img)
        d.ellipse([n[0] - 22 * s, n[1] - 22 * s, n[0] + 22 * s, n[1] + 22 * s], fill=GOLD)
    return img

# ---------------- MODULE ICONS ----------------
def icon_keyboard(d, cx, cy, r, col, w):
    d.rounded_rectangle([cx - r, cy - r * 0.7, cx + r, cy + r * 0.7], radius=r * 0.25, outline=col, width=w)
    for i in range(3):
        for j in range(4):
            x = cx - r * 0.62 + j * r * 0.42
            y = cy - r * 0.32 + i * r * 0.32
            d.rounded_rectangle([x, y, x + r * 0.2, y + r * 0.16], radius=r * 0.05, fill=col)

def icon_wave(d, cx, cy, r, col, w):
    hs = [0.3, 0.6, 1.0, 0.7, 0.45, 0.8, 0.35]
    n = len(hs)
    for i, h in enumerate(hs):
        x = cx - r + (2 * r) * i / (n - 1)
        d.line([(x, cy - r * h), (x, cy + r * h)], fill=col, width=w)

def icon_shot(d, cx, cy, r, col, w):
    L = r * 0.5
    for sx, sy in [(-1, -1), (1, -1), (-1, 1), (1, 1)]:
        d.line([(cx + sx * r, cy + sy * r), (cx + sx * r - sx * L, cy + sy * r)], fill=col, width=w)
        d.line([(cx + sx * r, cy + sy * r), (cx + sx * r, cy + sy * r - sy * L)], fill=col, width=w)
    d.rounded_rectangle([cx - r * 0.4, cy - r * 0.3, cx + r * 0.4, cy + r * 0.3], radius=r * 0.1, outline=col, width=w)

def icon_clip(d, cx, cy, r, col, w):
    d.rounded_rectangle([cx - r * 0.7, cy - r * 0.85, cx + r * 0.7, cy + r * 0.9], radius=r * 0.2, outline=col, width=w)
    d.rounded_rectangle([cx - r * 0.3, cy - r * 1.0, cx + r * 0.3, cy - r * 0.65], radius=r * 0.12, fill=col)
    for i, yy in enumerate([-0.25, 0.1, 0.45]):
        d.line([(cx - r * 0.4, cy + r * yy), (cx + r * (0.4 if i < 2 else 0.1), cy + r * yy)], fill=col, width=w)

def icon_chat(d, cx, cy, r, col, w):
    d.rounded_rectangle([cx - r, cy - r * 0.8, cx + r, cy + r * 0.5], radius=r * 0.35, outline=col, width=w)
    d.polygon([(cx - r * 0.3, cy + r * 0.5), (cx - r * 0.1, cy + r * 0.9), (cx + r * 0.1, cy + r * 0.5)], fill=col)
    for i in range(3):
        x = cx - r * 0.45 + i * r * 0.45
        d.ellipse([x - r * 0.08, cy - r * 0.2, x + r * 0.08, cy - r * 0.04], fill=col)

# ---------------- POSTER ----------------
def make_poster(w=2000, h=2500):
    img = gradient_bg(w, h).convert("RGBA")
    d = ImageDraw.Draw(img)
    logo = make_logo(420)
    img.alpha_composite(logo, ((w - 420) // 2, 200))
    d = ImageDraw.Draw(img)
    # wordmark
    f_word = font(OUTFIT_B, 168)
    tw = d.textlength("LingType", font=f_word)
    d.text(((w - tw) / 2, 700), "LingType", font=f_word, fill=BONE)
    # mono kicker
    f_kick = font(MONO, 34)
    kick = "L O C A L   A I   I N P U T   S U I T E   ·   m a c O S"
    kw = d.textlength(kick, font=f_kick)
    d.text(((w - kw) / 2, 900), kick, font=f_kick, fill=(232, 163, 61))
    # tagline CJK
    f_tag = font(CJK, 52, index=0)
    tag = "打字、说话、截图、复制，汇入同一条本地 AI 流水线。"
    tgw = d.textlength(tag, font=f_tag)
    d.text(((w - tgw) / 2, 1010), tag, font=f_tag, fill=(242, 236, 226, 210))
    # divider
    d.line([(w * 0.2, 1180), (w * 0.8, 1180)], fill=(70, 58, 45), width=2)
    # module row
    icons = [("输入法", icon_keyboard), ("语音", icon_wave), ("截图", icon_shot), ("剪贴板", icon_clip), ("Chat", icon_chat)]
    n = len(icons)
    tile = 240
    total = n * tile + (n - 1) * 60
    x0 = (w - total) / 2
    y0 = 1330
    f_lab = font(CJK, 40, index=0)
    for i, (label, fn) in enumerate(icons):
        cx = x0 + i * (tile + 60) + tile / 2
        cy = y0 + tile / 2
        d.rounded_rectangle([cx - tile / 2, cy - tile / 2, cx + tile / 2, cy + tile / 2],
                            radius=48, fill=(30, 24, 19), outline=(58, 47, 37), width=2)
        fn(d, cx, cy, tile * 0.28, GOLD, 8)
        lw = d.textlength(label, font=f_lab)
        d.text((cx - lw / 2, y0 + tile + 34), label, font=f_lab, fill=(242, 236, 226, 200))
    # bottom current motif + markers
    glow(img, lambda gd: current_line(gd, (w * 0.3, 2050), (w * 0.5, 1980), (w * 0.7, 2050), 16, (232, 163, 61, 110)), 12, GOLD)
    d = ImageDraw.Draw(img)
    current_line(d, (w * 0.3, 2050), (w * 0.5, 1980), (w * 0.7, 2050), 7, GOLD)
    f_bot = font(MONO, 32)
    bot = "GPL-3.0  ·  ON-DEVICE  ·  NO TELEMETRY  ·  NO ACCOUNT"
    bw = d.textlength(bot, font=f_bot)
    d.text(((w - bw) / 2, 2180), bot, font=f_bot, fill=(150, 130, 105))
    return img

if __name__ == "__main__":
    logo = make_logo(1024)
    logo.save(os.path.join(OUT, "logo-1024.png"))
    poster = make_poster()
    poster.convert("RGB").save(os.path.join(OUT, "poster.png"))
    # iconset sizes
    iconset = os.path.join(OUT, "AppIcon.iconset")
    os.makedirs(iconset, exist_ok=True)
    for px in [16, 32, 64, 128, 256, 512, 1024]:
        logo.resize((px, px), Image.LANCZOS).save(os.path.join(iconset, f"icon_{px}x{px}.png"))
        if px <= 512:
            logo.resize((px * 2, px * 2), Image.LANCZOS).save(os.path.join(iconset, f"icon_{px}x{px}@2x.png"))
    print("rendered:", OUT)