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
# 日志写不了不能连累转换：所有 >>"$LOG" 的重定向一旦打不开文件，
# 整条命令都不会执行，转换会莫名失败。先探一次，不行就退到 /dev/null。
if ! ( : >> "$LOG" ) 2>/dev/null; then
  LOG=/dev/null
fi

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
# 源文件字节数，用来判断转成纯文本后能省多少
SRC_BYTES=$(wc -c < "$M" | tr -d ' ')

# 文件类别，随进度一起报给窗口。判据是「AI 读这个文件有多费劲」：
#   scan  没有文字层，AI 提取不出内容，必须识别   → 本工具的主场
#   bulky 有文字层但体量大，上传慢或超限，压成纯文本更省 token
#   light 有文字层且体量小，AI 直接就能读，不必转
#   img   图片，要转成文字才能喂给纯文本模型
KIND=light

# 收尾不写进度：窗口靠进程退出判断完成，页数由 OCR 自己报（mdls 读不到 /tmp 等未索引位置）
# 但「有输出」不等于「转对了」：缺页的结果必须让窗口看见，否则卖点就是假话。
# 退出码约定：0 完整成功 / 5 有结果但缺 N 页 / 2 彻底失败
MISSING=0
OCR_RC=0
finish() {
  # 只有空白（含只有一个换行）也算没转出东西：别把空壳却说成成功
  if [ ! -s "$OUT" ] || [ -z "$(tr -d '[:space:]' < "$OUT" 2>/dev/null)" ]; then
    rm -f "$OUT"
    echo "$STAMP 转换失败（无有效内容）: $M" >> "$LOG"
    exit 2
  fi
  # 引擎自己报了缺页，或引擎中途以非零码退出：都算「有结果但不完整」。
  # 以前这里只看输出非空，100 页缺 5 页也退出 0，界面就说「完成」——这是假话。
  if [ "$MISSING" -gt 0 ] || [ "$OCR_RC" -ne 0 ]; then
    [ "$MISSING" -gt 0 ] || MISSING=1
    # 变量紧贴中文标点时必须加花括号：${OCR_RC}，否则 sh 会把标点的第一个字节
    # 当成变量名的一部分，日志里就会缺字（原来这行就踩了这个坑）
    echo "$STAMP 已生成但不完整，缺 ${MISSING} 页（引擎退出码 ${OCR_RC}）: $M" >> "$LOG"
    exit 5
  fi
  exit 0
}

# 进度上报：写「已完成 总数 类别」到窗口进程指定的文件，没有该变量就什么都不做
prog() {
  if [ -n "${DROP2MD_PROGRESS:-}" ]; then
    printf '%s %s %s\n' "$1" "$2" "${3:-}" > "$DROP2MD_PROGRESS" 2>/dev/null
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
        OUT_BYTES=$(wc -c < "$OUT" | tr -d ' ')
        # 体积大幅缩小才值得转：原文件至少 1MB，且纯文本不到它的一半
        if [ "$SRC_BYTES" -ge 1048576 ] && [ "$OUT_BYTES" -lt $((SRC_BYTES / 2)) ]; then
          KIND=bulky
        else
          KIND=light
        fi
        echo "$STAMP 文字版 PDF，每页约 $PER 字符，$SRC_BYTES → $OUT_BYTES 字节，类别 $KIND: $M" >> "$LOG"
        prog 1 1 "$KIND"
        exit 0
      fi
    fi
    rm -f "$OUT.tmp"
    echo "$STAMP 每页文字约 $PER 字符，判定为扫描件，改用 OCR: $M" >> "$LOG"
    KIND=scan
    # 先报「页数未知」让窗口转圈，OCR 一开口就会报出真实页数
    prog 0 0 scan
    ERR="$OUT.err"
    if [ -x "$OCR" ]; then
      # 把类别一并传给 OCR，让它每条进度都带上，窗口就不会漏判
      # stderr 单独接一份：缺页标记在里面，既要进日志，也要能数出来
      DROP2MD_KIND=scan "$OCR" "$M" > "$OUT.raw" 2>"$ERR" || OCR_RC=$?
      [ -s "$ERR" ] && cat "$ERR" >> "$LOG" 2>/dev/null
      if [ "$OCR_RC" -eq 6 ]; then
        MISSING=$(sed -n 's/^DROP2MD_MISSING \([0-9][0-9]*\).*/\1/p' "$ERR" | head -1)
        case "$MISSING" in ''|*[!0-9]*) MISSING=1 ;; esac
      fi
      [ "$OCR_RC" -eq 0 ] || echo "$STAMP OCR 退出码 ${OCR_RC}，结果可能缺页: $M" >> "$LOG"
    else
      echo "$STAMP OCR 组件缺失" >> "$LOG"
      rm -f "$ERR"
      exit 2
    fi
    rm -f "$ERR"
    # 去掉页眉页脚、还原章节标题；失败就退回逐页原文
    PY="$BASE/venv/bin/python"
    [ -x "$PY" ] || PY=$(command -v python3 2>/dev/null)
    if [ -s "$OUT.raw" ] && [ -n "$PY" ] && [ -f "$BASE/tools/tidy.py" ] \
       && "$PY" "$BASE/tools/tidy.py" "$OUT.raw" "$OUT" >>"$LOG" 2>&1; then
      rm -f "$OUT.raw"
    else
      [ -s "$OUT.raw" ] && mv "$OUT.raw" "$OUT"
      # 识别为空或整理失败时，别把空壳留在用户文件夹里
      rm -f "$OUT.raw"
    fi
    finish
    ;;
  jpg|jpeg|png|tif|tiff|heic|bmp|webp)
    KIND=img
    prog 0 1 img
    if [ -x "$OCR" ]; then
      "$OCR" "$M" > "$OUT" 2>>"$LOG" || OCR_RC=$?
      prog 1 1 img
      finish
    fi
    "$MD" "$M" > "$OUT" 2>>"$LOG"
    prog 1 1 img
    finish
    ;;
  *)
    # 页数无法拆分的工作量，用负数通知窗口切到不确定态，避免进度条卡在 0% 像死机
    prog 0 -1
    "$MD" "$M" > "$OUT" 2>>"$LOG"
    OUT_BYTES=$(wc -c < "$OUT" 2>/dev/null | tr -d ' ')
    case "$OUT_BYTES" in ''|*[!0-9]*) OUT_BYTES=0 ;; esac
    if [ "$SRC_BYTES" -ge 1048576 ] && [ "$OUT_BYTES" -lt $((SRC_BYTES / 2)) ]; then
      KIND=bulky
    else
      KIND=light
    fi
    echo "$STAMP 文档，$SRC_BYTES → $OUT_BYTES 字节，类别 $KIND: $M" >> "$LOG"
    prog 1 1 "$KIND"
    finish
    ;;
esac
