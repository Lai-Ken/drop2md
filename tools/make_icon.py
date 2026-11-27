#!/usr/bin/env python3
# drop2md - 生成应用图标
# MIT License, Copyright (c) 2026 Lai-Ken
#
# 用法: python3 tools/make_icon.py <输出目录>
# 产出 <输出目录>/AppIcon.iconset 全套尺寸，可直接交给 iconutil 打包
# 设计：米白底 + 墨线勾出的一页纸 + 四行正文，第二行换成青色，表示这一行被读了出来
# 内容只占画布中心 824px，四周留透明边，符合 macOS 图标规范，放进 Dock 不会比别的图标大一圈
import os
import sys

from PIL import Image, ImageDraw, ImageOps

SIZE = 1024
BODY = (100, 100, 924, 924)
BODY_R = 185

BG_FROM = (250, 249, 246)
BG_TO = (236, 234, 228)
INK = (26, 28, 34, 255)
ACCENT = (14, 165, 233, 255)


def diag(c1, c2, angle=-28):
    """对角线性渐变：造一条渐变再旋转裁切，比逐像素快得多"""
    big = 1600
    g = Image.linear_gradient("L").resize((big, big))
    g = g.rotate(angle, resample=Image.BICUBIC, expand=False)
    left = (big - SIZE) // 2
    g = g.crop((left, left, left + SIZE, left + SIZE))
    return ImageOps.colorize(g, black=c1, white=c2).convert("RGBA")


def body_mask():
    m = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(m).rounded_rectangle(BODY, radius=BODY_R, fill=255)
    return m


def build():
    base = diag(BG_FROM, BG_TO)
    d = ImageDraw.Draw(base)

    # 一页纸的轮廓，只描边不填充，留白本身就是主体
    box = (258, 178, 766, 846)
    d.rounded_rectangle(box, radius=38, outline=INK, width=20)

    # 四行正文，第二行换成青色，标出"这一行被识别出来了"
    for i, w in enumerate((384, 312, 352, 268)):
        y = 374 + i * 94
        color = ACCENT if i == 1 else INK
        d.rounded_rectangle([344, y, 344 + w, y + 22], radius=11, fill=color)

    base.putalpha(body_mask())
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
