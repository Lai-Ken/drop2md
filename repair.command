#!/bin/bash
# drop2md - 修复入口，等价于 install.sh --repair
# MIT License, Copyright (c) 2026 Lai-Ken
# 重建 Python 环境、重编 OCR、重装桌面图标，全过程不需要联网（有 wheels 目录时）

BASE=$(cd "$(dirname "$0")" && pwd -P)
bash "$BASE/install.sh" --repair
echo ""
if [ -t 0 ]; then
  read -n 1 -s -r -p "按任意键关闭"
fi
