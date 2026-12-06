#!/usr/bin/env python3
"""菜单栏模板图标：键位 + 灵犀电流的极简单色标记（template image，自动适配深浅色）。"""
import os
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "Resources", "Host")
os.makedirs(OUT, exist_ok=True)

S = 88  # 44pt @2x, used at 22pt
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
BLACK = (0, 0, 0, 255)

# 键位：圆角方形轮廓
d.rounded_rectangle([16, 40, 72, 82], radius=14, outline=BLACK, width=8)
# 键内两个小圆点（暗示键位，不抢主体）
d.ellipse([30, 56, 40, 66], fill=BLACK)
d.ellipse([48, 56, 58, 66], fill=BLACK)

# 灵犀电流：从键右上角引出的曲线 + 发光节点
def quad(p0, p1, p2, n=30):
    pts = []
    for i in range(n + 1):
        t = i / n
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        pts.append((x, y))
    return pts

d.line(quad((62, 40), (66, 22), (74, 16)), fill=BLACK, width=7, joint="curve")
d.ellipse([66, 8, 82, 24], fill=BLACK)

img.save(os.path.join(OUT, "MenuIcon.png"))
print("saved", os.path.join(OUT, "MenuIcon.png"))