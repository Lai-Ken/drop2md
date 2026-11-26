#!/usr/bin/env python3
# drop2md - 生成一张自检用样张，避免把个人文档放进仓库
# MIT License, Copyright (c) 2026 Lai-Ken
"""画一张含中文的测试图，把期望被识别出的关键词打到 stdout。

用法: make_test_page.py <输出图片路径>

成功时输出期望 token（如「硫酸铜」或「DROP2MD」），调用方用它 grep OCR 结果。
不依赖任何外部素材，只需要 Pillow。
"""
import sys

FONTS = [
    ("/System/Library/Fonts/Supplemental/Songti.ttc", 0),
    ("/System/Library/Fonts/STHeiti Medium.ttc", 0),
    ("/System/Library/Fonts/Hiragino Sans GB.ttc", 0),
    ("/System/Library/Fonts/STHeiti Light.ttc", 0),
    ("/Library/Fonts/Arial Unicode.ttf", 0),
]

LINES_CN = ["硫酸铜提纯实验 自检样张", "第 4 页 数据记录 5.02 g", "产率 76.9%"]
LINES_EN = ["DROP2MD SELFTEST 2026", "page 4 data 5.02 g", "yield 76.9%"]


def pick_font(size):
    from PIL import ImageFont

    for path, idx in FONTS:
        try:
            return ImageFont.truetype(path, size, index=idx), True
        except Exception:
            continue
    return ImageFont.load_default(), False


def main():
    if len(sys.argv) < 2:
        sys.stderr.write("用法: make_test_page.py <输出图片路径>\n")
        return 2

    try:
        from PIL import Image, ImageDraw
    except ImportError:
        sys.stderr.write("缺少 Pillow\n")
        return 3

    font, cjk = pick_font(96)
    lines = LINES_CN if cjk else LINES_EN
    img = Image.new("RGB", (1600, 1000), "white")
    draw = ImageDraw.Draw(img)
    y = 180
    for text in lines:
        draw.text((140, y), text, fill="black", font=font)
        y += 190

    img.save(sys.argv[1])
    sys.stdout.write("硫酸铜\n" if cjk else "DROP2MD\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
