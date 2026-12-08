#!/usr/bin/env python3
# drop2md - 把逐页 OCR 结果整理成可读的 Markdown
# MIT License, Copyright (c) 2026 Lai-Ken
"""把逐页 OCR 结果整理成 md：去页眉页脚、还原标题层级、清理目录引导点。"""
import re
import sys
from collections import Counter

if len(sys.argv) < 3:
    sys.stderr.write("用法: tidy.py <逐页原文> <输出文件>\n")
    raise SystemExit(2)

src, dst = sys.argv[1], sys.argv[2]
raw = open(src, encoding="utf-8").read()
parts = re.split(r"^## 第 (\d+) 页\s*$", raw, flags=re.M)

pages = {}
for i in range(1, len(parts) - 1, 2):
    pages[int(parts[i])] = [l.strip() for l in parts[i + 1].splitlines() if l.strip()]

def norm(s):
    s = re.sub(r"\s+", "", s)
    return re.sub(r"\d+$", "", s)

def dup(key, seen):
    """同一标题被折行拆开时，前后缀相同也算重复。"""
    if key in seen:
        return True
    return any(key.startswith(k) or k.startswith(key) for k in seen if len(k) > 3)

# 页眉页脚只出现在每页首尾，按位置统计更准
edge = Counter()
for lines in pages.values():
    for l in lines[:2] + lines[-2:]:
        if len(l) <= 40:
            edge[norm(l)] += 1
n = len(pages)
thr = 3
heads = {k for k, v in edge.items() if k and v >= thr}

chap = re.compile(r"^第\s*[一二三四五六七八九十百零〇]+\s*章")
sect = re.compile(r"^第\s*[一二三四五六七八九十百零〇]+\s*节")
num2 = re.compile(r"^[一二三四五六七八九十]+\s*[、.]")
leader = re.compile(r"[⋯…·•.．]{2,}\s*\d*\s*$")
# 只用于目录行：去掉引导点和目录条目末尾的页码/标点；
# 不要作用到正文行，否则「请注意：」会被改成「请注意」。
tail = re.compile(r"[⋯…·•．:：,，]\s*$")
pageno = re.compile(r"^\d{1,4}$")
# 以这些符号收尾的行是一句话的结束，不是标题的折行续写
tail_punct = re.compile(r"[。！？：；，、…]$")

out, seen = [], set()
for no in sorted(pages):
    lines = pages[no]
    marks = sum(1 for l in lines if chap.match(l) or sect.match(l))
    is_toc = marks >= 3          # 正文页最多只有本页页眉一个章标题，≥3 基本是目录
    skip = -1
    for idx, l in enumerate(lines):
        if idx == skip:
            continue
        if pageno.match(l):
            continue
        if leader.search(l):                       # 目录行
            t = tail.sub("", leader.sub("", l)).strip()
            if t:
                out.append(t)
            continue
        if is_toc:
            out.append(l)
            continue
        # 正文行一律原样保留：行尾的「：」，。「、」是作者写的标点，
        # 不能当成 OCR 噪声删掉。只有目录行和页眉页脚才允许清理。
        key = norm(l)
        is_head = chap.match(l) and len(l) <= 30
        is_sub = sect.match(l) and len(l) <= 40
        if key in heads:
            if not ((is_head or is_sub) and not dup(key, seen)):
                continue                           # 页眉页脚，整行丢弃
        if is_head:
            if dup(key, seen):
                continue                           # 章标题只保留首次
            seen.add(key)
            title = re.sub(r"\s*\d+$", "", l).strip()
            nxt = lines[idx + 1] if idx + 1 < len(lines) else ""
            # 折行续写才合并。以标点收尾的短行是正文第一句（「请注意：」「如下：」），
            # 合并会把正文吞进标题。
            joinable = 0 < len(nxt) <= 12 and not tail_punct.search(nxt) and (
                (len(title) <= 12 and len(nxt) <= 8) or norm(title + nxt) in heads)
            if joinable:
                title = title + nxt
                seen.add(norm(title))                 # 标题被折成两行
                skip = idx + 1
            title = re.sub(r"^(第[一二三四五六七八九十百零〇]+[章节])\s*", r"\1 ", title)
            out.append("\n## " + title + "\n")
        elif is_sub:
            if dup(key, seen):
                continue
            seen.add(key)
            out.append("\n### " + re.sub(r"\s*\d+$", "", l).strip() + "\n")
        elif num2.match(l) and len(l) <= 22:
            out.append("\n#### " + l + "\n")
        else:
            out.append(l)

text = "\n".join(out)
text = re.sub(r"\n{3,}", "\n\n", text)

# 折行把一个章标题拆成两段时，合并为较长的那句
lines = text.split("\n")
merged, last = [], -1
for l in lines:
    if l.strip().startswith("## ") and last >= 0:
        a, b = norm(merged[last][3:]), norm(l.strip()[3:])
        if a.startswith(b) or b.startswith(a):
            if len(b) > len(a):
                merged[last] = "## " + l.strip()[3:]
            continue
    merged.append(l)
    if l.strip().startswith("## "):
        last = len(merged) - 1
text = "\n".join(merged).strip() + "\n"
open(dst, "w", encoding="utf-8").write(text)
print(f"页数 {n}，判定页眉页脚 {len(heads)} 种，输出 {len(text)} 字符")
print("页眉样本:", sorted(heads)[:10])
