# drop2md

**扫描件专用工具。** 把扫描版 PDF 或图片拖到图标上，本机识别成中文文本，同目录得到一份 Markdown。全程离线，文件不上传任何服务器。

![platform](https://img.shields.io/badge/platform-macOS%2013%2B%20Apple%20Silicon-lightgrey)
![python](https://img.shields.io/badge/python-3.11%2B-blue)
![markitdown](https://img.shields.io/badge/MarkItDown-0.1.9%20pinned-green)
![license](https://img.shields.io/badge/license-MIT-yellow)

## 什么时候该用它

只有一种情况值得动用它：**文件里没有文字层，选中复制不出来**。

| 你的文件 | 该怎么做 |
|---|---|
| 扫描版 PDF、手机拍的讲义、截图 | 用它。手工完全做不到 |
| 文字版 PDF | 直接打开，⌘A ⌘C 更快 |
| Word / PPT / Excel | 直接打开就能读，转换只是留个备份 |
| 网页 / HTML | 浏览器里存成文本更快 |

后三类它照样能转，但转完会在窗口里写明「这类文件本身能直接打开读，其实不必转」。这不是委婉推脱，是提醒下次省掉这一步。

```
学习资料/讲义扫描件.pdf  ──拖──▶  学习资料/讲义扫描件.md
```

## 安装

```bash
git clone https://github.com/Lai-Ken/drop2md.git
cd drop2md
bash install.sh
```

必须用 `bash install.sh`，不要用 `./install.sh`。从 GitHub 下载的压缩包会丢失可执行位，直接运行会报 `Permission denied`，脚本内部会自己补回权限。

安装过程会做四件事：建一个独立的 Python 环境、装 MarkItDown 依赖、用 `swiftc` 编译 OCR 组件、把 `Drop2MD.app` 装到 `~/Applications` 并在桌面建一个快捷方式。首次安装需要联网下载约 100-150MB。

需要 macOS 13 以上、Apple Silicon 芯片。需要命令行工具：如果提示缺 `swiftc`，执行 `xcode-select --install` 后重跑。

## 使用

三种用法，任选：

| 方式 | 操作 |
|---|---|
| 拖拽 | 把文件拖到桌面的 `Drop2MD` 图标上，可以一次拖多个 |
| 右键 | 选中文件，右键「打开方式」→ Drop2MD |
| 命令行 | `./convert.sh 报告.pdf` |

输出落在源文件旁边，同名加 `.md` 后缀。原文件不会被改动。如果已有同名 md，新文件叫 `报告-1.md`，不会覆盖你的笔记。

**转换期间屏幕上有一个小窗口**，贴在右上角，显示当前文件名、进度条和「第 12 / 320 页」这样的计数。它有几条设计上的约束：

| 行为 | 说明 |
|---|---|
| 进度来自转换进程本身 | 每识别完一页就更新，不是按时间瞎猜。Word、PPT 这类无法按页计的工作量显示流动条纹 |
| 想让它消失就点「隐藏窗口」或窗口左上角的红点 | 只是隐藏，转换照常在后台跑完，结束后弹一条系统通知 |
| 完成后自动关闭 | 结果汇总显示 3 秒后窗口自己消失，不用手动关 |
| 会直说这一次该不该用它 | 扫描件报「提取完成，共 50 页」；本身带文字的文件报「这类文件本身能直接打开读，其实不必转」，系统通知里也一样 |
| 不想等就点「停止转换」 | 立即中断当前文件，不再二次确认，剩余文件也不处理 |
| 不抢焦点、不挡操作 | 窗口不置灰、不是模态框，可以随时切到别的程序继续干活 |

## 工作原理

转换分成两条路径，程序自动判断走哪条。

**第一条，文字版文件。** 用 [MarkItDown](https://github.com/microsoft/markitdown) 直接抽取文字。Word、PPT、Excel、CSV、HTML、EPUB 以及带文字层的 PDF 都走这条，速度是秒级。

**第二条，扫描件。** 程序把 MarkItDown 的抽取结果除以页数，每页少于 100 字符就判定为扫描件，改走 OCR：逐页渲染成 200dpi 图片，交给 macOS Vision 框架识别（中文简体 + 英文，精确模式）。每页约 1-4 秒，300 页的书大约 10-30 分钟。

判断依据用「每页平均字符数」而不是总字符数，是因为扫描书经常在首尾夹几页带文字的说明页，用总字数会被骗过去，结果是全书只输出那几行通知。

**识别之后还有一次整理。** OCR 的原始输出是逐页的，带着每页的书名页眉和页码。`tools/tidy.py` 会按三条规则清理：

1. 每页首尾两行里，长度不超过 40 字、在全书中出现 3 次以上的，判定为页眉页脚并删除。
2. `第X章` 变二级标题，`第X节` 变三级标题，`一、xxx` 变四级标题，标题被折行拆开的会合并回去。
3. 目录页的引导点（`⋯⋯`）删掉，页码行丢弃。

整理失败不影响转换，会自动退回逐页原文。

## 能力范围

主力是扫描件，其余格式属于顺带支持。

| 类型 | 扩展名 | 引擎 | 速度 | 定位 |
|---|---|---|---|---|
| 扫描版 PDF | pdf | Vision OCR | 每页约 0.3 秒 | **主力场景** |
| 图片 | jpg、jpeg、png、tif、tiff、heic、bmp、webp | Vision OCR | 1-3 秒 | 主力场景 |
| 文字版 PDF | pdf | MarkItDown | 秒级 | 顺带，转完会提示不必转 |
| 文档 | docx、pptx、xlsx、xls、csv、html、epub、json、xml | MarkItDown | 秒级 | 顺带，转完会提示不必转 |

实测速度（M 系列芯片）：50 页扫描件约 14 秒，500 页约 100 秒。

不支持：加密文档、整页手写笔记（识别率很低）、纯图形无文字的页面。

## 自检与修复

```bash
bash selftest.command      # 四项体检，退出码 0 表示全部通过
bash repair.command        # 重建环境，等价 install.sh --repair
```

自检检查四件事：MarkItDown 是否可用、OCR 组件是否可用、一次真实的 HTML 转换、一次真实的图片识别。第四项会在运行时用 Pillow 现画一张中文样张再识别，仓库里不放任何测试图片。

`install.sh` 支持的参数：

| 参数 | 作用 |
|---|---|
| `--repair` | 删掉 Python 环境重装，并强制重编 OCR |
| `--offline` | 只用本地 `wheels/` 目录安装，没有就报错退出，不联网 |
| `--skip-app` | 只装转换环境，不碰 `~/Applications` 和桌面 |
| `--force` | 在非 arm64 或旧系统上强行继续 |

日志在 `~/Library/Logs/drop2md.log`，可以用环境变量 `DROP2MD_LOG` 改位置。

## 已知限制

这一段请认真读，它决定了这个工具适合做什么。

1. **只支持 Apple Silicon 和 macOS 13 以上。** OCR 依赖系统的 Vision 框架，Windows 和 Intel Mac 无法使用。Intel 机器加 `--force` 后文档转换仍可用，扫描件识别不可用。
2. **必须装命令行工具。** 没装 Xcode Command Line Tools 时没有 `swiftc`，OCR 编译不出来，只能转文档类文件。
3. **扫描件的表格、多栏排版、公式会走形。** OCR 只保留文字的阅读顺序，不重建版面。一张三列表格转出来是竖着排列的词条，双栏论文会串行，化学式下标会掉位置。需要表格数据时请回原 PDF 看。
4. **MarkItDown 锁死在 0.1.9。** 版本固定换来行为稳定，代价是新格式支持拿不到。想升级就删掉 `venv/` 后联网重装，但更高的版本未经验证。
5. **转换结果是草稿，不是成品。** 数字、小数点、字母 l 与数字 1、中文「己」与「已」这类都会出错，涉及数据时要人眼校对。
6. **进度窗口只显示到页级。** 单页里的识别进度看不到，超大单页（例如整页大图）会停在同一个数字上一段时间。
7. **首次安装需要联网。** 约 100-150MB。弱网环境建议先在有网的地方生成离线包，见下一节。
8. **`mdls` 被禁用时页数估算会失真。** 判定扫描件依赖 Spotlight 的元数据，若系统关闭了 Spotlight 索引，页数会退化成 1，带水印说明页的扫描书可能被误判成文字版。

## 常见问题

**完成后提示「这类文件本身能直接打开读」是什么意思**

说明这个文件带文字层，用不上 OCR。比如能选中文字的 PDF，或者一份 Word，直接打开就能读、就能复制，走这一趟只是多花几秒。结果仍然生成了，提示只是告诉你下次可以省掉这一步。

**双击图标提示「无法打开，因为无法验证开发者」**
右键点图标选「打开」，或执行 `xattr -dr com.apple.quarantine ~/Applications/Drop2MD.app`。这是本地编译应用没有公证的正常现象，不是恶意软件。

**拖了文件没有任何反应**

先看屏幕右上角有没有出现 `drop2md 转换` 窗口。没有窗口就先跑 `bash selftest.command` 看四项，多半是环境没装好，或仓库目录被移动过（App 里烧死了安装时的绝对路径，移动后要重跑 `bash install.sh`）。窗口出现了但进度一直不动、日志也停在旧时间，说明转换进程被杀，重拖一次即可。

**进度窗口被我关掉了，转换还在跑吗**

在跑。窗口只负责显示，转换是独立进程，关闭、隐藏、切到别的桌面都不影响。完成后会弹系统通知告诉你结果。

**扫描件识别不出来，输出是空的**
确认 `tools/ocr` 存在。跑 `bash install.sh --repair` 重编。系统大版本升级后 OCR 失效也走这一步。

**输出里没有页眉页码，是不是漏了内容**
页眉页脚是故意删的。正文里的每一页都在，只是不再按页分隔。要按页引用时回原 PDF 看。

**想让 OCR 更准**
默认 200dpi。可以手动指定：`./tools/ocr 书.pdf 300`，代价是更慢。

## 目录结构

```
drop2md/
├── install.sh              安装与修复的唯一入口
├── convert.sh              转换主入口，拖拽和命令行都调它
├── selftest.command        四项自检
├── repair.command          修复，等价 install.sh --repair
├── requirements.lock       依赖的精确版本
├── tools/
│   ├── ocr.swift           Vision OCR，PDF 逐页渲染识别，边识别边报进度
│   ├── progress.swift      转换进度窗口，读进度文件画进度条
│   ├── tidy.py             OCR 结果整理，去页眉页脚、还原标题
│   └── make_test_page.py   自检用的中文样张，运行时现画
└── droplet/
    ├── drop2md.applescript 拖拽应用的源码模板
    └── build-app.sh        把模板编译成 .app 并装到 ~/Applications
```

安装后生成的目录（不在仓库里）：`venv/`（Python 环境）、`tools/ocr` 与 `tools/drop2md-ui`（编译产物）、`wheels/`（可选的离线包）。

进度窗口的接口很简单，第三方脚本也能用：设置环境变量 `DROP2MD_PROGRESS=/tmp/p`，往该文件写「已完成 总数」，总数写 0 表示正在判断类型，写负数表示处理中但无法按页计。

## 离线安装

在有网的机器上，先生成离线包：

```bash
./venv/bin/pip download -r requirements.lock -d wheels \
  --only-binary=:all: --platform macosx_11_0_arm64 --python-version 3.13
```

把 `wheels/` 目录连同仓库一起拷到目标机器，然后：

```bash
bash install.sh --offline
```

`wheels/` 已被 `.gitignore` 排除，不会误提交。

## 卸载

```bash
rm -rf ~/Applications/Drop2MD.app ~/Desktop/Drop2MD
rm -rf ~/Library/Logs/drop2md.log
rm -rf /path/to/drop2md          # 仓库目录，含 venv
```

## 依赖与许可

本项目本身以 MIT 许可证发布，见 `LICENSE`。

依赖的开源项目：

| 项目 | 用途 | 许可证 |
|---|---|---|
| [MarkItDown](https://github.com/microsoft/markitdown) | 文档抽取 | MIT |
| [pdfminer.six](https://github.com/pdfminer/pdfminer.six) | PDF 文字解析 | MIT |
| [Pillow](https://python-pillow.org) | 自检样张绘制 | MIT-CMU (HPND) |
| [onnxruntime](https://github.com/microsoft/onnxruntime) | 文档结构识别 | MIT |
| [mammoth](https://github.com/mwilliamson/python-mammoth) | docx 转换 | BSD-2-Clause |
| pandas / numpy / lxml | 表格与 XML 处理 | BSD-3-Clause |
| openpyxl | xlsx 读取 | MIT |

Apple Vision、PDFKit、AppKit 是 macOS 系统框架，随系统提供，不涉及再分发。

依赖通过 pip 安装在用户自己的机器上，仓库不包含这些库的二进制文件。

## 免责

转换结果是机器识别的产物，不保证准确。涉及实验数据、医学信息、法律文件、财务数字的内容，务必对照原件核对后再使用。
