#!/bin/bash
# drop2md - 生成拖拽用 App
# MIT License, Copyright (c) 2026 Lai-Ken
#
# 原理：把模板里的 __DROP2MD_HOME__ 换成仓库的真实绝对路径，再用 osacompile 编译。
# 必须烧死绝对路径，因为编译出的 .app 装在 ~/Applications，运行时找不到仓库位置。

set -u

BASE=$(cd "$(dirname "$0")/.." && pwd -P)
TPL="$BASE/droplet/drop2md.applescript"
APPNAME="拾字"
APP="$HOME/Applications/$APPNAME.app"
LINK="$HOME/Desktop/$APPNAME"
TMPSCRIPT="${TMPDIR:-/tmp}/drop2md_build.applescript"
ICON_DIR="$BASE/build"
ICNS="$ICON_DIR/AppIcon.icns"

die() { printf '构建失败：%s\n' "$*" >&2; exit 1; }

[ -f "$TPL" ] || die "找不到模板 $TPL"

mkdir -p "$HOME/Applications"

# 用 | 作分隔符，避免路径里的 / 干扰；路径里若本身有 | 极少见，这里做一次校验
case "$BASE" in
  *"|"*) die "仓库路径里含竖线，无法写入模板" ;;
esac
sed "s|__DROP2MD_HOME__|$BASE|g" "$TPL" > "$TMPSCRIPT" || die "生成脚本失败"

# 图标现生成，仓库里不放二进制资源
if [ ! -f "$ICNS" ]; then
  PY=""
  [ -x "$BASE/venv/bin/python" ] && PY="$BASE/venv/bin/python"
  if [ -z "$PY" ]; then PY=$(command -v python3 2>/dev/null || true); fi
  if [ -n "$PY" ]; then
    mkdir -p "$ICON_DIR"
    if "$PY" "$BASE/tools/make_icon.py" "$ICON_DIR" >/dev/null 2>&1; then
      iconutil -c icns "$ICON_DIR/AppIcon.iconset" -o "$ICNS" 2>/dev/null || true
    fi
  fi
fi

rm -rf "$APP"
osacompile -o "$APP" "$TMPSCRIPT" || die "osacompile 编译失败，模板语法可能有误"

# 改掉 Finder 里显示的名字
PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleName $APPNAME" "$PLIST" 2>/dev/null
/usr/libexec/PlistBuddy -c "Delete :CFBundleDisplayName" "$PLIST" 2>/dev/null
/usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string $APPNAME" "$PLIST" 2>/dev/null

# 换图标。模板自带的铅笔图标在 Assets.car 里，删掉它才会回落到 droplet.icns
if [ -f "$ICNS" ]; then
  cp "$ICNS" "$APP/Contents/Resources/droplet.icns"
  rm -f "$APP/Contents/Resources/Assets.car"
fi

# 清掉旧名字的残留，免得桌面上摆着两个图标
for old in "Drop2MD" "喂给AI"; do
  [ "$old" = "$APPNAME" ] && continue
  if [ -d "$HOME/Applications/$old.app" ]; then
    rm -rf "$HOME/Applications/$old.app"
    printf '  已移除旧应用 %s\n' "$old.app"
  fi
  if [ -L "$HOME/Desktop/$old" ]; then
    rm -f "$HOME/Desktop/$old"
    printf '  已移除旧快捷方式 %s\n' "$old"
  fi
done

rm -f "$TMPSCRIPT"

# 桌面放符号链接，可重复执行且不会覆盖已有实体文件
if [ -e "$LINK" ] && [ ! -L "$LINK" ]; then
  printf '  已有同名桌面项目（非链接），未覆盖：%s\n' "$LINK"
else
  ln -sfn "$APP" "$LINK"
fi

# 让 Finder 立刻认出新名字和新图标
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP" 2>/dev/null || true

printf '  已安装 %s\n' "$APP"
printf '  桌面快捷方式 %s\n' "$LINK"
printf '  仓库路径已写入 App：%s\n' "$BASE"
