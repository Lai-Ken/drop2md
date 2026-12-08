# 拾字 · drop2md

Drag a PDF, a Word file, or a photo of a lecture slide onto the icon on your desktop — you get a plain-text `.md` file right next to it. Everything runs on your Mac; nothing is uploaded.

*拾字* (shí zì) — "picking up the characters". The repo keeps its old name `drop2md`.

![drop2md progress window while converting a 580-page scan](docs/progress.png)

![platform](https://img.shields.io/badge/platform-macOS%2013%2B%20Apple%20Silicon-lightgrey)
![python](https://img.shields.io/badge/python-3.11%2B-blue)
![markitdown](https://img.shields.io/badge/MarkItDown-0.1.9%20pinned-green)
![license](https://img.shields.io/badge/license-MIT-yellow)

[English](#english) · [中文说明](#中文说明)

## English

### Why this exists

Feeding a scanned textbook, a photo of the blackboard, or a 200-page PDF to an LLM is painful: there is no text layer to extract, or the file is too large to upload. This tool turns those files into clean Markdown, using macOS's built-in Vision OCR. Locally — the file never leaves the machine.

### What it handles

| Your file | Route | Speed |
|---|---|---|
| Scanned PDF, photo of a page, screenshot | Vision OCR (Simplified Chinese + English, accurate mode) | ~0.3 s / page |
| PDF with a text layer, Word, PPT, Excel, HTML, EPUB | MarkItDown | seconds |
| Images (jpg / png / heic / tif / webp) | Vision OCR | 1–3 s |

It decides on its own: extracted text divided by page count, fewer than 100 characters per page means "this is a scan", so it re-runs the file through OCR.

After OCR a cleanup pass removes running headers and page numbers, restores `Chapter N` / `Section N` as headings, and strips table-of-contents dot leaders.

### The part that is different

Most converters just say "done". This one also tells you whether converting was worth it:

- scanned file → *"recognised 50 pages — AI can read it now"
- a few pages the OCR could not read → *"done, but 3 pages are missing"* — never plain *"done"*
- bulky text PDF → *"compressed to plain text — saves tokens"*
- small text file → *"converted. AI could already read this one."*

### Requirements

- macOS 13 or newer, Apple Silicon
- Xcode Command Line Tools — **optional now**. Without them the installer falls back to the prebuilt binaries in `prebuilt/`, which are arm64 builds with a macOS 13 deployment target.
- Python 3.11+ on the machine

There is **no signed `.app` yet** — the installer builds the desktop app on your machine and pulls 100–150 MB of Python dependencies the first time. The OCR helper and the progress window come either from `swiftc`, if you have it, or from the prebuilt binaries in `prebuilt/`.

### Install

**[Download the latest release](https://github.com/Lai-Ken/drop2md/releases/latest)** — grab `Source code (zip)`, unzip it, then run the installer from inside the unzipped folder (its name carries the version):

```bash
bash install.sh
```

`bash install.sh`, not `./install.sh` — a downloaded zip loses the executable bit.

That creates a private Python environment, installs MarkItDown, compiles the OCR helper and the progress window, and places `拾字.app` in `~/Applications` with a shortcut on your desktop.

### Self-test

```bash
bash selftest.command   # four checks, exit code 0 means all good
bash repair.command     # rebuild the environment
```

### Known limitations, short version

1. Apple Silicon only. OCR relies on the system Vision framework; Intel Macs and Windows are out.
2. OCR preserves reading order only. Tables, multi-column layouts and formulas will be mangled.
3. Output is a draft. Digits, decimals, `l` vs `1`, and similar CJK characters come out wrong — proofread anything that matters.
4. The app is not notarised. First launch: right-click the icon → Open.
5. MarkItDown is pinned at 0.1.9 for reproducible behaviour.

### License

MIT — see [LICENSE](LICENSE).

---

## 中文说明

把文件拖到桌面图标上，本机转成一份纯文本，紧挨着原文件放。全程离线，文件不上传任何服务器。

仓库名沿用了 `drop2md`，桌面上的应用名是**拾字**。

### 判断标准：AI 读这个文件费不费劲

| 你的文件 | AI 读起来怎么样 | 该不该转 |
|---|---|---|
| 扫描版 PDF、手机拍的讲义、截图 | 读不出字，一个字符都提取不到 | **必须转**，这是它的主场 |
| 大体积文档（原始 1MB 以上，转出来小很多） | 能读，但上传慢、吃上下文 | **值得转**，压成纯文本省 token |
| 小体积文字版 PDF、Word、PPT | 直接就能读 | 不必转 |
| 网页、HTML | 直接就能读 | 不必转 |

四类它都会处理，只是转完会直接告诉你这一次值不值：

| 判定 | 窗口和通知里的话 |
|---|---|
| 扫描件 | 已识别 50 页，现在 AI 能读了 |
| 大体积 | 已压成纯文本，喂给 AI 更省 token |
| 小体积 | 转好了。这文件 AI 本来就能直接读 |

```
学习资料/讲义扫描件.pdf  ──拖──▶  学习资料/讲义扫描件.md
```

### 安装

**[下载最新版](https://github.com/Lai-Ken/drop2md/releases/latest)** —— 点 `Source code (zip)`，解压，进到解压出来的那个目录（名字后面带版本号）里执行：

```bash
bash install.sh
```

也可以用 git：

```bash
git clone https://github.com/Lai-Ken/drop2md.git
cd drop2md
bash install.sh
```

必须用 `bash install.sh`，不要用 `./install.sh`。从 GitHub 下载的压缩包会丢失可执行位，直接运行会报 `Permission denied`，脚本内部会自己补回权限。

安装过程会做五件事：建一个独立的 Python 环境、装 MarkItDown 依赖、用 `swiftc` 编译 OCR 组件、编译进度窗口、生成图标并把 `拾字.app` 装到 `~/Applications`（同时建一个桌面快捷方式）。首次安装需要联网下载约 100-150MB。没有 `swiftc` 时，直接用仓库里 `prebuilt/` 下的预编译版，跳过编译，也不联网。

需要 macOS 13 以上、Apple Silicon 芯片。有 `swiftc` 就在本机编译，没有就用仓库内置的预编译二进制——**不再必须先装 Xcode 命令行工具**。

### 使用

三种用法，任选：

| 方式 | 操作 |
|---|---|
| 拖拽 | 把文件拖到桌面的 `拾字` 图标上，可以一次拖多个 |
| 右键 | 选中文件，右键「打开方式」→ 拾字 |
| 命令行 | `./convert.sh 报告.pdf` |

输出落在源文件旁边，同名加 `.md` 后缀。原文件不会被改动。如果已有同名 md，新文件叫 `报告-1.md`，不会覆盖你的笔记。

**转换期间屏幕上有一个小窗口**，贴在右上角，显示当前文件名、进度条和「第 12 / 320 页」这样的计数。它有几条设计上的约束：

| 行为 | 说明 |
|---|---|
| 缺页会直说 | 多数页面认出来了、但有几页没认出字（空白页、整页插图、手写页）时，结论不是「完成」，而是「完成了，但有缺 3 页」，进度条也不会打满。日志里记着是哪几页 |
| 进度来自转换进程本身 | 每识别完一页就更新，不是按时间瞎猜。Word、PPT 这类无法按页计的工作量显示流动条纹 |
| 想让它消失就点「隐藏窗口」或窗口左上角的红点 | 只是隐藏，转换照常在后台跑完，结束后弹一条系统通知 |
| 完成后自动关闭 | 结果汇总显示 3 秒后窗口自己消失，不用手动关 |
| 会直说这一次值不值 | 扫描件报「已识别 N 页，现在 AI 能读了」；大体积报「已压成纯文本，喂给 AI 更省 token」；小体积报「转好了。这文件 AI 本来就能直接读」。有页面没认出来时，不说「完成」而说「完成了，但有缺 N 页」。系统通知里同样如此 |
| 不想等就点「停止转换」 | 立即中断当前文件，不再二次确认，剩余文件也不处理 |
| 不抢焦点、不挡操作 | 窗口不置灰、不是模态框，可以随时切到别的程序继续干活 |

### 工作原理

转换分成两条路径，程序自动判断走哪条。

**第一条，文字版文件。** 用 [MarkItDown](https://github.com/microsoft/markitdown) 直接抽取文字。Word、PPT、Excel、CSV、HTML、EPUB 以及带文字层的 PDF 都走这条，速度是秒级。

**第二条，扫描件。** 程序把 MarkItDown 的抽取结果除以页数，每页少于 100 字符就判定为扫描件，改走 OCR：逐页渲染成 200dpi 图片，交给 macOS Vision 框架识别（中文简体 + 英文，精确模式）。每页约 1-4 秒，300 页的书大约 10-30 分钟。

判断依据用「每页平均字符数」而不是总字符数，是因为扫描书经常在首尾夹几页带文字的说明页，用总字数会被骗过去，结果是全书只输出那几行通知。

**识别之后还有一次整理。** OCR 的原始输出是逐页的，带着每页的书名页眉和页码。`tools/tidy.py` 会按三条规则清理：

1. 每页首尾两行里，长度不超过 40 字、在全书中出现 3 次以上的，判定为页眉页脚并删除。
2. `第X章` 变二级标题，`第X节` 变三级标题，`一、xxx` 变四级标题，标题被折行拆开的会合并回去。
3. 目录页的引导点（`⋯⋯`）删掉，页码行丢弃。

整理失败不影响转换，会自动退回逐页原文。

### 能力范围

主力是扫描件，大体积文档值得用，小体积的转完会告诉你下次不必。

| 类型 | 扩展名 | 引擎 | 速度 | 定位 |
|---|---|---|---|---|
| 扫描版 PDF | pdf | Vision OCR | 每页约 0.3 秒 | `scan`，必须转 |
| 图片 | jpg、jpeg、png、tif、tiff、heic、bmp、webp | Vision OCR | 1-3 秒 | `scan`，必须转 |
| 大体积文档 | pdf、docx、pptx、xlsx 等 | MarkItDown | 秒级 | `bulky`，值得转 |
| 小体积文档 | pdf、docx、pptx、xlsx、html 等 | MarkItDown | 秒级 | `light`，AI 本来就能读 |

大体积的判定是：原始文件至少 1MB，且转成纯文本后不到它的一半。达到这两条才算「转得有收益」。

实测速度（M 系列芯片）：50 页扫描件约 14 秒，500 页约 100 秒。

不支持：加密文档、整页手写笔记（识别率很低）、纯图形无文字的页面。

### 自检与修复

```bash
bash selftest.command      # 五项体检，退出码 0 表示全部通过
bash repair.command        # 重建环境，等价 install.sh --repair
```

自检检查五件事：MarkItDown 是否可用、OCR 组件是否可用、一次真实的 HTML 转换、一次真实的图片识别，以及**缺页是否被如实报告**。第四项会在运行时用 Pillow 现画一张中文样张再识别，第五项现造一份有一页空白的 PDF，必须返回退出码 5 才算通过——这一条守的是「它敢告诉你值不值」这个卖点。仓库里不放任何测试图片。

`install.sh` 支持的参数：

| 参数 | 作用 |
|---|---|
| `--repair` | 删掉 Python 环境重装，并强制重编 OCR |
| `--offline` | 只用本地 `wheels/` 目录安装，没有就报错退出，不联网 |
| `--skip-app` | 只装转换环境，不碰 `~/Applications` 和桌面 |
| `--force` | 在非 arm64 或旧系统上强行继续 |

日志在 `~/Library/Logs/drop2md.log`，可以用环境变量 `DROP2MD_LOG` 改位置。

### 已知限制

这一段请认真读，它决定了这个工具适合做什么。

1. **只支持 Apple Silicon 和 macOS 13 以上。** OCR 依赖系统的 Vision 框架，Windows 和 Intel Mac 无法使用。Intel 机器加 `--force` 后文档转换仍可用，扫描件识别不可用。
2. **没有 `swiftc` 时用仓库内置的预编译二进制。** 那两个文件是 arm64 + macOS 13 目标的产物，随仓库分发。
3. **扫描件的表格、多栏排版、公式会走形。** OCR 只保留文字的阅读顺序，不重建版面。一张三列表格转出来是竖着排列的词条，双栏论文会串行，化学式下标会掉位置。需要表格数据时请回原 PDF 看。
4. **MarkItDown 锁死在 0.1.9。** 版本固定换来行为稳定，代价是新格式支持拿不到。想升级就删掉 `venv/` 后联网重装，但更高的版本未经验证。
5. **转换结果是草稿，不是成品。** 数字、小数点、字母 l 与数字 1、中文「己」与「已」这类都会出错，涉及数据时要人眼校对。
6. **进度窗口只显示到页级。** 单页里的识别进度看不到，超大单页（例如整页大图）会停在同一个数字上一段时间。
7. **首次安装需要联网。** 约 100-150MB。弱网环境建议先在有网的地方生成离线包，见下一节。
8. **`mdls` 被禁用时页数估算会失真。** 判定扫描件依赖 Spotlight 的元数据，若系统关闭了 Spotlight 索引，页数会退化成 1，带水印说明页的扫描书可能被误判成文字版。

### 常见问题

**为什么它说「这文件 AI 本来就能直接读」**

说明这个文件带文字层、体积也不大，直接把原文件丢给 AI 就能读，不必先转成纯文本。结果仍然生成了，提示只是告诉你下次可以省这一步。

**为什么同是 PDF，有时说「省 token」有时说「不必转」**

看体积。原始文件 1MB 以上、转成纯文本后不到一半，才算「转得有收益」，这时会报省 token；否则体积本来就小，转了也省不下什么。

**双击图标提示「无法打开，因为无法验证开发者」**
右键点图标选「打开」，或执行 `xattr -dr com.apple.quarantine ~/Applications/拾字.app`。这是本地编译应用没有公证的正常现象，不是恶意软件。

**拖了文件没有任何反应**

先看屏幕右上角有没有出现 `拾字` 窗口。没有窗口就先跑 `bash selftest.command` 看四项，多半是环境没装好，或仓库目录被移动过（App 里烧死了安装时的绝对路径，移动后要重跑 `bash install.sh`）。窗口出现了但进度一直不动、日志也停在旧时间，说明转换进程被杀，重拖一次即可。

**进度窗口被我关掉了，转换还在跑吗**

在跑。窗口只负责显示，转换是独立进程，关闭、隐藏、切到别的桌面都不影响。完成后会弹系统通知告诉你结果。

**扫描件识别不出来，输出是空的**
确认 `tools/ocr` 存在。跑 `bash install.sh --repair` 重编。系统大版本升级后 OCR 失效也走这一步。

**输出里没有页眉页码，是不是漏了内容**
页眉页脚是故意删的。正文里的每一页都在，只是不再按页分隔。要按页引用时回原 PDF 看。

**想让 OCR 更准**
默认 200dpi。可以手动指定：`./tools/ocr 书.pdf 300`，代价是更慢。

### 目录结构

```
drop2md/
├── install.sh              安装与修复的唯一入口
├── convert.sh              转换主入口，拖拽和命令行都调它
├── selftest.command        四项自检
├── repair.command          修复，等价 install.sh --repair
├── requirements.lock       依赖的精确版本
├── prebuilt/
│   ├── ocr                 Vision OCR 的预编译产物（arm64, macOS 13+）
│   └── drop2md-ui          进度窗口的预编译产物（同上）
├── tools/
│   ├── ocr.swift           Vision OCR，PDF 逐页渲染识别，边识别边报进度
│   ├── progress.swift      转换进度窗口，读进度文件画进度条
│   ├── tidy.py             OCR 结果整理，去页眉页脚、还原标题
│   ├── make_test_page.py   自检用的中文样张，运行时现画
│   └── make_icon.py        生成应用图标，仓库里不放二进制图片
└── droplet/
    ├── drop2md.applescript 拖拽应用的源码模板
    └── build-app.sh        把模板编译成 .app 并装到 ~/Applications
```

安装后生成的目录（不在仓库里）：`venv/`（Python 环境）、`tools/ocr` 与 `tools/drop2md-ui`（编译或复制出来的产物）、`wheels/`（可选的离线包）。

进度窗口的接口很简单，第三方脚本也能用：设置环境变量 `DROP2MD_PROGRESS=/tmp/p`，往该文件写「已完成 总数 类别」。类别可以省略，取值 `scan`（扫描件）、`bulky`（大体积）、`light`（小体积）、`img`（图片），决定窗口最后说什么话。总数写 0 表示正在判断类型，写负数表示处理中但无法按页计。

### 离线安装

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

### 卸载

```bash
rm -rf ~/Applications/拾字.app ~/Desktop/拾字
rm -rf ~/Library/Logs/drop2md.log
rm -rf /path/to/drop2md          # 仓库目录，含 venv
```

### 依赖与许可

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

### 免责

转换结果是机器识别的产物，不保证准确。涉及实验数据、医学信息、法律文件、财务数字的内容，务必对照原件核对后再使用。
