#!/bin/bash
# drop2md - 一键安装 / 修复
# MIT License, Copyright (c) 2026 Lai-Ken
#
# 用法：
#   bash install.sh              安装（已装好则只补缺的部分）
#   bash install.sh --repair     强制重建 Python 环境并重编 OCR
#   bash install.sh --offline    只允许从本地 wheels 目录安装，不联网
#   bash install.sh --skip-app   只装转换环境，不安装桌面图标
#   bash install.sh --force      在非 arm64 或旧系统上强行继续

set -u

BASE=$(cd "$(dirname "$0")" && pwd -P)
PY=""
REPAIR=0
OFFLINE=0
SKIP_APP=0
FORCE=0

for arg in "$@"; do
  case "$arg" in
    --repair)   REPAIR=1 ;;
    --offline)  OFFLINE=1 ;;
    --skip-app) SKIP_APP=1 ;;
    --force)    FORCE=1 ;;
    -h|--help)  sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数：${arg}（用 --help 看用法）" >&2; exit 2 ;;
  esac
done

say() { printf '%s\n' "$*"; }
step() { printf '\n[%s] %s\n' "$1" "$2"; }
warn() { printf '  注意：%s\n' "$*"; }
die()  { printf '\n安装失败：%s\n' "$*" >&2; exit 1; }

printf 'drop2md 安装程序\n==================================\n'
say "目录：$BASE"

# ---------- 0. 预检 ----------
step 1/6 "环境预检"
ARCH=$(uname -m)
OSVER=$(sw_vers -productVersion 2>/dev/null || echo "0")
OSMAJOR=${OSVER%%.*}
say "  芯片 ${ARCH}　系统 macOS ${OSVER}"
if [ "$ARCH" != "arm64" ] && [ "$FORCE" -eq 0 ]; then
  die "目前只支持 Apple Silicon（M 系列）。Intel 机器无法使用系统 Vision 编译出的 OCR，加 --force 可强行继续，但扫描件识别会不可用。"
fi
case "$OSMAJOR" in
  ''|*[!0-9]*) warn "读不到系统版本号，继续。" ;;
  *) [ "$OSMAJOR" -lt 13 ] && warn "macOS 13 以下未测试，OCR 可能不可用。" ;;
esac

# ---------- 1. 可执行位 ----------
step 2/6 "补可执行位"
chmod 755 "$BASE/install.sh" "$BASE/convert.sh" 2>/dev/null
chmod 755 "$BASE/selftest.command" "$BASE/repair.command" 2>/dev/null
chmod 755 "$BASE/tools/tidy.py" 2>/dev/null
chmod 755 "$BASE/droplet/build-app.sh" 2>/dev/null
say "  完成（从 GitHub 下载的压缩包会丢失可执行位，这一步补回来）"

# ---------- 2. Python ----------
step 3/6 "查找 Python 3.11 以上"
if [ "$REPAIR" -eq 0 ] && [ -x "$BASE/venv/bin/markitdown" ]; then
  say "  已有可用环境，跳过 Python 安装（要重建请用 --repair）"
else
  for c in "$HOME/.local/bin/python3" /opt/homebrew/bin/python3 /usr/local/bin/python3 \
           "$(command -v python3.13 2>/dev/null)" "$(command -v python3 2>/dev/null)" /usr/bin/python3; do
    [ -n "$c" ] && [ -x "$c" ] || continue
    if "$c" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 11) else 1)' 2>/dev/null; then
      PY=$c
      break
    fi
  done
  [ -n "$PY" ] || die "没找到 Python 3.11 以上。装一个再重跑：
  · 官网 https://www.python.org/downloads/
  · 或 Homebrew：brew install python@3.13
  · 或 uv：uv python install 3.13"
  say "  使用 ${PY}（$("$PY" --version 2>&1)）"

  step 4/6 "建立独立环境并安装依赖"
  if [ "$REPAIR" -eq 1 ] && [ -d "$BASE/venv" ]; then
    say "  --repair：删除旧环境"
    rm -rf "$BASE/venv"
  fi
  if [ ! -d "$BASE/venv" ]; then
    "$PY" -m venv "$BASE/venv" || die "创建虚拟环境失败：$BASE/venv"
  fi
  VPY="$BASE/venv/bin/python"
  if [ ! -x "$BASE/venv/bin/pip" ]; then
    say "  初始化 pip（有些 Python 发行版不自带）"
    "$VPY" -m ensurepip --upgrade >/dev/null 2>&1
  fi

  WHEELS=""
  for d in "$BASE/vendor/wheels" "$BASE/wheels"; do
    [ -d "$d" ] && WHEELS=$d && break
  done

  if [ -n "$WHEELS" ]; then
    say "  从本地 wheel 包安装（${WHEELS}）"
    "$VPY" -m pip install --no-index --find-links "$WHEELS" -r "$BASE/requirements.lock" \
      || die "本地 wheel 安装失败。删掉 $BASE/venv 后联网重跑：bash install.sh --repair"
  elif [ "$OFFLINE" -eq 1 ]; then
    die "要求离线安装，但没找到 wheels 目录。
  生成方法见 README「离线安装」一节，或去掉 --offline 联网安装。"
  else
    say "  联网安装依赖，约 100-150MB，需要访问 pypi.org，可能要 1-3 分钟"
    if ! "$VPY" -m pip install --retries 2 --timeout 20 -r "$BASE/requirements.lock"; then
      warn "官方源失败，改用清华镜像重试"
      "$VPY" -m pip install --retries 2 --timeout 20 \
        -i https://pypi.tuna.tsinghua.edu.cn/simple -r "$BASE/requirements.lock" \
        || die "依赖安装失败。可换网络后重跑：bash install.sh --repair"
    fi
  fi

  [ -x "$BASE/venv/bin/markitdown" ] || die "依赖装完了但找不到 markitdown 命令，环境不完整。删掉 $BASE/venv 重跑 --repair"
  say "  完成：$("$BASE/venv/bin/markitdown" --version 2>&1 | head -1)"
fi

# ---------- 3. OCR 与进度窗口 ----------
# 没有 swiftc、或者编译失败时，从最新 Release 下载预编译二进制兜底。
# curl 下载不会带上 quarantine 属性，所以拿到就能跑，用户不用再敲 xattr。
PREBUILT_URL="https://github.com/Lai-Ken/drop2md/releases/latest/download"
fetch_prebuilt() {  # $1 文件名  $2 目标路径
  _name=$1; _dest=$2
  [ "$OFFLINE" -eq 1 ] && return 1
  command -v curl >/dev/null 2>&1 || return 1
  say "  下载预编译的 ${_name}"
  curl -fsSL --retry 2 --connect-timeout 15 "$PREBUILT_URL/$_name" -o "$_dest.part" 2>/dev/null \
    || { rm -f "$_dest.part"; return 1; }
  # 只认 Mach-O 头，防止把出错页面存成二进制
  _magic=$(head -c 4 "$_dest.part" 2>/dev/null | od -An -tx1 | tr -d ' \n')
  if [ "$_magic" != "cffaedfe" ]; then
    rm -f "$_dest.part"
    return 1
  fi
  mv "$_dest.part" "$_dest"
  chmod 755 "$_dest"
  say "  已下载：${_name}"
  return 0
}

step 5/6 "准备 OCR 组件"
if [ "$REPAIR" -eq 0 ] && [ -x "$BASE/tools/ocr" ]; then
  say "  已存在，跳过（要重编请用 --repair）"
elif ! command -v swiftc >/dev/null 2>&1; then
  warn "没找到 swiftc（未安装 Xcode Command Line Tools）"
  if fetch_prebuilt ocr "$BASE/tools/ocr"; then
    say "  扫描件识别可用，不需要再装命令行工具"
  else
    warn "下载失败：OCR 不可用；Word/PPT/Excel/HTML/文字版 PDF 仍可转换"
    warn "装上命令行工具后重跑：xcode-select --install"
  fi
else
  SRC="$BASE/tools/ocr.swift"
  OUT="$BASE/tools/ocr"
  FRAMEWORKS="-framework Vision -framework PDFKit -framework AppKit -framework CoreGraphics"
  rm -f "$OUT"
  say "  编译中（约 10-30 秒）"
  # 第一档：默认 SDK
  if swiftc -O "$SRC" -o "$OUT" $FRAMEWORKS 2>/tmp/drop2md_swiftc.log; then
    say "  完成（默认 SDK）"
  else
    # 第二档：显式指定当前 SDK
    SDK=$(xcrun --show-sdk-path 2>/dev/null || echo "")
    if [ -n "$SDK" ] && swiftc -O "$SRC" -o "$OUT" -sdk "$SDK" $FRAMEWORKS 2>/tmp/drop2md_swiftc.log; then
      say "  完成（SDK ${SDK}）"
    else
      # 第三档：遍历所有已装 SDK，解决编译器与 SDK 版本不匹配
      OK=0
      for s in /Library/Developer/CommandLineTools/SDKs/MacOSX*.sdk; do
        [ -d "$s" ] || continue
        if swiftc -O "$SRC" -o "$OUT" -sdk "$s" $FRAMEWORKS 2>/tmp/drop2md_swiftc.log; then
          say "  完成（SDK ${s}）"
          OK=1
          break
        fi
      done
      if [ "$OK" -eq 0 ]; then
        warn "本机编译失败（完整报错在 /tmp/drop2md_swiftc.log）"
        if fetch_prebuilt ocr "$BASE/tools/ocr"; then
          say "  已改用下载的预编译版"
        else
          warn "下载也失败：OCR 不可用；文档类文件仍可转换"
        fi
      fi
    fi
  fi
fi

# 进度窗口程序：没有它也能转换，只是没有进度条
if [ -x "$BASE/tools/drop2md-ui" ] && [ "$REPAIR" -eq 0 ]; then
  :
elif ! command -v swiftc >/dev/null 2>&1; then
  fetch_prebuilt drop2md-ui "$BASE/tools/drop2md-ui" \
    || warn "进度窗口不可用，拖拽时会退化为无进度模式"
else
  say "  编译进度窗口"
  UISRC="$BASE/tools/progress.swift"
  UIOUT="$BASE/tools/drop2md-ui"
  UIFR="-framework AppKit -framework Foundation"
  rm -f "$UIOUT"
  UI_OK=0
  if swiftc -O "$UISRC" -o "$UIOUT" $UIFR 2>/tmp/drop2md_ui.log; then
    UI_OK=1
  else
    for s in $(xcrun --show-sdk-path 2>/dev/null) /Library/Developer/CommandLineTools/SDKs/MacOSX*.sdk; do
      [ -d "$s" ] || continue
      if swiftc -O "$UISRC" -o "$UIOUT" -sdk "$s" $UIFR 2>/tmp/drop2md_ui.log; then
        UI_OK=1
        break
      fi
    done
  fi
  if [ "$UI_OK" -eq 1 ]; then
    say "  进度窗口 完成"
  else
    warn "进度窗口编译失败（报错在 /tmp/drop2md_ui.log）"
    fetch_prebuilt drop2md-ui "$BASE/tools/drop2md-ui" \
      || warn "下载也失败，拖拽时会退化为无进度模式"
  fi
fi

# ---------- 4. 桌面图标 ----------
step 6/6 "安装拖拽图标"
if [ "$SKIP_APP" -eq 1 ]; then
  say "  已跳过（--skip-app）"
elif [ ! -f "$BASE/droplet/build-app.sh" ]; then
  warn "找不到 droplet/build-app.sh，跳过；可直接用命令：./convert.sh 文件名"
else
  bash "$BASE/droplet/build-app.sh" || warn "图标安装失败，不影响命令行使用：./convert.sh 文件名"
fi

# ---------- 收尾 ----------
printf '\n==================================\n安装完成\n'
say "  目录      $BASE"
say "  日志      ${DROP2MD_LOG:-$HOME/Library/Logs/drop2md.log}"
[ -x "$BASE/venv/bin/markitdown" ] && say "  文档引擎  $("$BASE/venv/bin/markitdown" --version 2>&1 | head -1)"
if [ -x "$BASE/tools/ocr" ]; then say "  OCR      可用"; else say "  OCR      不可用（见上方提示）"; fi
if [ -x "$BASE/tools/drop2md-ui" ]; then say "  进度窗口 可用"; fi
[ -d "$HOME/Applications/拾字.app" ] && say "  图标      ~/Applications/拾字.app"
printf '\n下一步：双击 selftest.command 做一次自检，或把文件拖到桌面「拾字」图标上。\n'
