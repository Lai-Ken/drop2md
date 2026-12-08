#!/bin/bash
# drop2md - 五项自检
# MIT License, Copyright (c) 2026 Lai-Ken
# 双击运行；也可在终端执行 ./selftest.command，退出码 0 表示全部通过

SELF=$0
while [ -h "$SELF" ]; do
  L=$(readlink "$SELF")
  case "$L" in
    /*) SELF=$L ;;
    *)  SELF=$(dirname "$SELF")/$L ;;
  esac
done
BASE=$(CDPATH= cd -- "$(dirname -- "$SELF")" && pwd -P)
LOG="${DROP2MD_LOG:-$HOME/Library/Logs/drop2md.log}"

echo "=================================="
echo "  drop2md 自检"
echo "  目录 $BASE"
echo "=================================="
echo ""

ok=1

if [ -x "$BASE/venv/bin/markitdown" ]; then
  echo "[1/5] 解析引擎  正常  $("$BASE/venv/bin/markitdown" --version 2>&1 | head -1)"
else
  echo "[1/5] 解析引擎  缺失"
  ok=0
fi

if [ -x "$BASE/tools/ocr" ]; then
  echo "[2/5] OCR 引擎  正常"
else
  echo "[2/5] OCR 引擎  缺失"
  ok=0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

printf '<h1>自检标题</h1><p>正文</p>' > "$TMP/t.html"
if "$BASE/convert.sh" "$TMP/t.html" >/dev/null 2>&1 && grep -q "自检标题" "$TMP/t.md" 2>/dev/null; then
  echo "[3/5] 普通转换  通过"
else
  echo "[3/5] 普通转换  失败"
  ok=0
fi

PY="$BASE/venv/bin/python"
[ -x "$PY" ] || PY=$(command -v python3 2>/dev/null)
TOKEN=""
if [ -x "$BASE/tools/ocr" ] && [ -n "$PY" ] && [ -f "$BASE/tools/make_test_page.py" ]; then
  TOKEN=$("$PY" "$BASE/tools/make_test_page.py" "$TMP/t.png" 2>/dev/null)
fi
if [ -z "$TOKEN" ]; then
  echo "[4/5] OCR 识别  跳过（缺 Pillow 或绘图脚本，可重跑 bash install.sh）"
elif "$BASE/tools/ocr" "$TMP/t.png" > "$TMP/o.md" 2>/dev/null && grep -q "$TOKEN" "$TMP/o.md" 2>/dev/null; then
  echo "[4/5] OCR 识别  通过"
else
  echo "[4/5] OCR 识别  失败"
  ok=0
fi

# 缺页必须被如实报成「不完整」。这条是 2026-12-08 加的第 5 项自检：
# 以前 convert.sh 只看输出非空，100 页缺 5 页也说「完成」。
if [ ! -x "$BASE/tools/ocr" ] || [ -z "$PY" ] || [ ! -f "$BASE/tools/make_test_pdf.py" ]; then
  echo "[5/5] 缺页报告  跳过（缺 OCR 或绘图脚本）"
elif "$PY" "$BASE/tools/make_test_pdf.py" "$TMP/gap.pdf" 2>/dev/null; then
  "$BASE/convert.sh" "$TMP/gap.pdf" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = "5" ] && [ -s "$TMP/gap.md" ]; then
    echo "[5/5] 缺页报告  通过（缺页返回 5，结果保留）"
  elif [ "$rc" = "0" ]; then
    echo "[5/5] 缺页报告  失败（缺页却报成功，这是卖点崩塌的那条缺陷）"
    ok=0
  else
    echo "[5/5] 缺页报告  失败（退出码 $rc，期望 5）"
    ok=0
  fi
else
  echo "[5/5] 缺页报告  跳过（样张生成失败）"
fi

echo ""
if [ "$ok" = "1" ]; then
  echo "结论：一切正常，可以把文件拖到桌面「拾字」图标上。"
else
  echo "结论：有问题。双击同目录的 repair.command 修复。"
  echo "日志：$LOG"
fi
echo ""

# 双击运行时窗口会立刻关掉，所以等一下；在终端或 CI 里调用则不阻塞
if [ -t 0 ]; then
  read -n 1 -s -r -p "按任意键关闭"
fi
[ "$ok" = "1" ] || exit 1
