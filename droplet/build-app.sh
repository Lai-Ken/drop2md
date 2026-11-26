#!/bin/bash
# drop2md - 生成拖拽用 App
# MIT License, Copyright (c) 2026 Lai-Ken
#
# 原理：把模板里的 __DROP2MD_HOME__ 换成仓库的真实绝对路径，再用 osacompile 编译。
# 必须烧死绝对路径，因为编译出的 .app 装在 ~/Applications，运行时找不到仓库位置。

set -u

BASE=$(cd "$(dirname "$0")/.." && pwd -P)
TPL="$BASE/droplet/drop2md.applescript"
APP="$HOME/Applications/Drop2MD.app"
LINK="$HOME/Desktop/Drop2MD"
TMPSCRIPT="${TMPDIR:-/tmp}/drop2md_build.applescript"

die() { printf '构建失败：%s\n' "$*" >&2; exit 1; }

[ -f "$TPL" ] || die "找不到模板 $TPL"

mkdir -p "$HOME/Applications"

# 用 | 作分隔符，避免路径里的 / 干扰；路径里若本身有 | 极少见，这里做一次校验
case "$BASE" in
  *"|"*) die "仓库路径里含竖线，无法写入模板" ;;
esac
sed "s|__DROP2MD_HOME__|$BASE|g" "$TPL" > "$TMPSCRIPT" || die "生成脚本失败"

rm -rf "$APP"
osacompile -o "$APP" "$TMPSCRIPT" || die "osacompile 编译失败，模板语法可能有误"
rm -f "$TMPSCRIPT"

# 桌面放符号链接，可重复执行且不会覆盖已有实体文件
if [ -e "$LINK" ] && [ ! -L "$LINK" ]; then
  printf '  已有同名桌面项目（非链接），未覆盖：%s\n' "$LINK"
else
  ln -sfn "$APP" "$LINK"
fi

printf '  已安装 %s\n' "$APP"
printf '  桌面快捷方式 %s\n' "$LINK"
printf '  仓库路径已写入 App：%s\n' "$BASE"
