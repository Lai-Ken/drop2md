#!/usr/bin/env python3
# drop2md - 生成一份「有一页认不出字」的测试 PDF，用来验证缺页不会被报成成功
# MIT License, Copyright (c) 2026 Lai-Ken
"""造一个 3 页 PDF：第 1、3 页有字，第 2 页空白。

用法: make_test_pdf.py <输出 PDF 路径>

空白页在 OCR 里必然失败，所以 ocr 会退出 6、convert.sh 会退出 5。
自检用这个退出码判断「缺页是否被如实报告」，而不是只看输出文件非空。
不依赖外部素材，只需要 Pillow。
"""
import sys


def main():
    if len(sys.argv) < 2:
        sys.stderr.write("用法: make_test_pdf.py <输出 PDF 路径>\n")
        return 2

    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        sys.stderr.write("缺少 Pillow\n")
        return 3

    font = None
    for path in [
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/Supplemental/Songti.ttc",
    ]:
        try:
            font = ImageFont.truetype(path, 64, index=0)
            break
        except Exception:
            continue
    if font is None:
        font = ImageFont.load_default()

    pages = []
    for i in (1, 2, 3):
        img = Image.new("RGB", (1240, 1754), "white")
        if i != 2:                      # 第 2 页刻意留白
            draw = ImageDraw.Draw(img)
            draw.text((120, 220), "DROP2MD SELFTEST page %d" % i, fill="black", font=font)
            draw.text((120, 340), "yield 76.9 g", fill="black", font=font)
        pages.append(img)

    pages[0].save(sys.argv[1], save_all=True, append_images=pages[1:])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
