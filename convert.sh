#!/bin/sh
# drop2md - 把文件转成 Markdown，输出到源文件同目录
# MIT License, Copyright (c) 2026 Lai-Ken
# 定位脚本自身所在目录，跟随符号链接，保证仓库可以放在任意路径
SELF=$0
while [ -h "$SELF" ]; do
  L=$(readlink "$SELF")
  case "$L" in
    /*) SELF=$L ;;
    *)  SELF=$(dirname "$SELF")/$L ;;
  esac
done
BASE=$(CDPATH= cd -- "$(dirname -- "$SELF")" && pwd -P)

MD="$BASE/venv/bin/markitdown"
OCR="$BASE/tools/ocr"
LOG="${DROP2MD_LOG:-$HOME/Library/Logs/drop2md.log}"
STAMP=$(date '+%F %T')
mkdir -p "$(dirname "$LOG")" 2>/dev/null

if [ ! -x "$MD" ]; then
  echo "$STAMP 环境缺失: $MD" >> "$LOG" 2>/dev/null
  echo "转换环境未安装：$MD" >&2
  echo "修复方法：bash \"$BASE/install.sh\"" >&2
  exit 3
fi

M="$1"
[ -f "$M" ] || exit 1

DIR=$(dirname "$M")
if [ ! -w "$DIR" ]; then
  echo "$STAMP 目标目录不可写: $DIR" >> "$LOG" 2>/dev/null
  echo "无法写入目标目录：$DIR" >&2
  echo "把文件复制到可写的位置再转换。" >&2
  exit 4
fi
BASE_NAME=$(basename "$M")
case "$BASE_NAME" in
  *.*) NAME="${BASE_NAME%.*}" ;;
  *)   NAME="$BASE_NAME" ;;
esac

OUT="$DIR/$NAME.md"
n=1
while [ -e "$OUT" ]; do
  OUT="$DIR/$NAME-$n.md"
  n=$((n+1))
done

EXT=$(printf '%s' "${BASE_NAME##*.}" | tr 'A-Z' 'a-z')

finish() {
  prog 1 1
  if [ -s "$OUT" ]; then exit 0; fi
  rm -f "$OUT"
  echo "$STAMP 转换失败: $M" >> "$LOG"
  exit 2
}

# 进度上报：写「已完成 总数」到窗口进程指定的文件，没有该变量就什么都不做
prog() {
  if [ -n "${DROP2MD_PROGRESS:-}" ]; then
    printf '%s %s\n' "$1" "$2" > "$DROP2MD_PROGRESS" 2>/dev/null
  fi
}

case "$EXT" in
  pdf)
    PER=0
    prog 0 0
    if "$MD" "$M" > "$OUT.tmp" 2>>"$LOG"; then
      SIZE=$(wc -c < "$OUT.tmp" | tr -d ' ')
      PAGES=$(mdls -name kMDItemNumberOfPages -raw "$M" 2>/dev/null)
      case "$PAGES" in ''|*[!0-9]*) PAGES=1 ;; esac
      [ "$PAGES" -ge 1 ] || PAGES=1
      PER=$((SIZE / PAGES))
      # 正常文字版每页至少几百字符；扫描版只有零星水印或通知页
      if [ "$PER" -ge 100 ]; then
        mv "$OUT.tmp" "$OUT"
        prog 1 1
        exit 0
      fi
    fi
    rm -f "$OUT.tmp"
    echo "$STAMP 每页文字约 $PER 字符，判定为扫描件，改用 OCR: $M" >> "$LOG"
    case "$PAGES" in ''|*[!0-9]*) PAGES=1 ;; esac
    prog 0 "$PAGES"
    if [ -x "$OCR" ]; then
      "$OCR" "$M" > "$OUT.raw" 2>>"$LOG"
    else
      echo "$STAMP OCR 组件缺失" >> "$LOG"
      exit 2
    fi
    # 去掉页眉页脚、还原章节标题；失败就退回逐页原文
    PY="$BASE/venv/bin/python"
    [ -x "$PY" ] || PY=$(command -v python3 2>/dev/null)
    if [ -s "$OUT.raw" ] && [ -n "$PY" ] && [ -f "$BASE/tools/tidy.py" ] \
       && "$PY" "$BASE/tools/tidy.py" "$OUT.raw" "$OUT" >>"$LOG" 2>&1; then
      rm -f "$OUT.raw"
    else
      [ -s "$OUT.raw" ] && mv "$OUT.raw" "$OUT"
    fi
    finish
    ;;
  jpg|jpeg|png|tif|tiff|heic|bmp|webp)
    prog 0 1
    if [ -x "$OCR" ]; then
      "$OCR" "$M" > "$OUT" 2>>"$LOG"
      finish
    fi
    "$MD" "$M" > "$OUT" 2>>"$LOG"
    finish
    ;;
  *)
    # 页数无法拆分的工作量，用负数通知窗口切到不确定态，避免进度条卡在 0% 像死机
    prog 0 -1
    "$MD" "$M" > "$OUT" 2>>"$LOG"
    finish
    ;;
esac
