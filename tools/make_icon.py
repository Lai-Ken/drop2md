#!/usr/bin/env python3
# drop2md - 生成应用图标
# MIT License, Copyright (c) 2026 Lai-Ken
#
# 用法: python3 tools/make_icon.py <输出目录>
# 产出 <输出目录>/AppIcon.iconset 全套尺寸，可直接交给 iconutil 打包
# 设计：蓝青渐变圆角底 + 一页纸 + 纸上文字行 + 右下角的星芒（表示交给 AI）
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
RADIUS = int(SIZE * 0.2237)  # macOS Big Sur 之后的圆角比例

# 背景对角渐变，从靛蓝到亮青
C1 = (61, 90, 254)
C2 = (0, 194, 255)
# 纸面与文字
PAPER = (255, 255, 255)
INK_FROM = (71, 85, 105)
INK_TO = (190, 202, 218)
# 星芒
SPARK = (255, 214, 64)


def gradient(size):
    """左上到右下的线性渐变"""
    img = Image.new("RGB", (size, size))
    px = img.load()
    denom = (size - 1) * 2
    for y in range(size):
        for x in range(size):
            t = (x + y) / denom
            px[x, y] = (
                int(C1[0] + (C2[0] - C1[0]) * t),
                int(C1[1] + (C2[1] - C1[1]) * t),
                int(C1[2] + (C2[2] - C1[2]) * t),
            )
    return img


def rounded_mask(size, radius):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, size - 1, size - 1], radius=radius, fill=255)
    return m


def star(draw, cx, cy, r, inner_ratio=0.26, fill=SPARK):
    """四角星芒"""
    pts = []
    for i in range(4):
        a = -math.pi / 2 + i * math.pi / 2
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
        a2 = a + math.pi / 4
        ir = r * inner_ratio
        pts.append((cx + ir * math.cos(a2), cy + ir * math.sin(a2)))
    draw.polygon(pts, fill=fill)


def build():
    base = gradient(SIZE).convert("RGBA")

    # 纸的阴影：单独一层做模糊，再叠回去
    shadow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([232, 196, 748, 828], radius=44, fill=(12, 24, 64, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(26))
    base = Image.alpha_composite(base, shadow)

    d = ImageDraw.Draw(base)

    # 一页纸和纸上的文字一起画，再整体旋转，否则文字会浮在斜纸外面
    paper = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pd = ImageDraw.Draw(paper)
    pd.rounded_rectangle([216, 168, 732, 800], radius=44, fill=PAPER)

    # 文字行长度错落、颜色由深到浅，像一段被逐渐读出来的正文
    lines = [
        (292, 300, 368, 30),
        (292, 368, 300, 30),
        (292, 436, 340, 30),
        (292, 504, 250, 30),
        (292, 572, 320, 30),
        (292, 640, 210, 30),
    ]
    for i, (x, y, w, h) in enumerate(lines):
        t = i / (len(lines) - 1)
        color = (
            int(INK_FROM[0] + (INK_TO[0] - INK_FROM[0]) * t),
            int(INK_FROM[1] + (INK_TO[1] - INK_FROM[1]) * t),
            int(INK_FROM[2] + (INK_TO[2] - INK_FROM[2]) * t),
            255,
        )
        pd.rounded_rectangle([x, y, x + w, y + h], radius=h // 2, fill=color)

    paper = paper.rotate(-6, resample=Image.BICUBIC, center=(474, 484))
    base = Image.alpha_composite(base, paper)

    # 右下角的星芒：交给 AI 的那一下。位置避开纸角，避免压住纸边显乱
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([636, 576, 956, 896], fill=(255, 214, 64, 46))
    glow = glow.filter(ImageFilter.GaussianBlur(34))
    base = Image.alpha_composite(base, glow)
    d = ImageDraw.Draw(base)

    star(d, 796, 736, 120)
    star(d, 886, 592, 40)

    # 圆形裁切，外围透明
    base.putalpha(rounded_mask(SIZE, RADIUS))
    return base


def main():
    outdir = sys.argv[1] if len(sys.argv) > 1 else "build"
    iconset = os.path.join(outdir, "AppIcon.iconset")
    os.makedirs(iconset, exist_ok=True)

    icon = build()
    icon.save(os.path.join(outdir, "AppIcon-1024.png"))

    # iconutil 要求的尺寸组合
    specs = [
        (16, "icon_16x16.png"),
        (32, "icon_16x16@2x.png"),
        (32, "icon_32x32.png"),
        (64, "icon_32x32@2x.png"),
        (128, "icon_128x128.png"),
        (256, "icon_128x128@2x.png"),
        (256, "icon_256x256.png"),
        (512, "icon_256x256@2x.png"),
        (512, "icon_512x512.png"),
        (1024, "icon_512x512@2x.png"),
    ]
    for px, name in specs:
        icon.resize((px, px), Image.LANCZOS).save(os.path.join(iconset, name))

    print(f"已生成 {iconset}")
    print(f"预览图 {os.path.join(outdir, 'AppIcon-1024.png')}")


if __name__ == "__main__":
    main()
