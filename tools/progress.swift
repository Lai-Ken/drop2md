// drop2md - 转换进度窗口
// MIT License, Copyright (c) 2026 Lai-Ken
//
// 用法: drop2md-ui <convert.sh 路径> <文件1> [文件2 ...]
// 职责: 逐个调用 convert.sh，读取它写出的进度文件，显示进度条。
// 交互: 关闭窗口只是隐藏，转换继续；完成后自动隐藏并通知。
import AppKit
import Foundation

let progPath = (NSTemporaryDirectory() as NSString)
    .appendingPathComponent("drop2md-progress-\(getpid())")

func logLine(_ text: String) {
    let path = (NSHomeDirectory() as NSString).appendingPathComponent("Library/Logs/drop2md.log")
    let line = "\(text)\n"
    guard let h = FileHandle(forWritingAtPath: path) else {
        try? line.write(toFile: path, atomically: true, encoding: .utf8)
        return
    }
    h.seekToEndOfFile()
    h.write(line.data(using: .utf8)!)
    h.closeFile()
}

func notify(_ text: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    let msg = text.replacingOccurrences(of: "\"", with: "'")
    p.arguments = ["-e", "display notification \"\(msg)\" with title \"拾字\""]
    try? p.run()
}

final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var window: NSWindow!
    var titleLabel: NSTextField!
    var statusLabel: NSTextField!
    var bar: NSProgressIndicator!
    var hideButton: NSButton!
    var stopButton: NSButton!

    var converter = ""
    var files: [(String, String)] = []
    var index = 0
    var okCount = 0
    var failCount = 0
    // 有结果但缺页的文件：退出码 5。单独计数，绝不能并进 okCount，
    // 否则「完成」会把漏页说成转好了。
    var partialCount = 0
    var missingPages = 0
    var finished = false
    var hiddenByUser = false
    var stopped = false
    var task: Process?
    var poll: Timer?
    var closeTimer: Timer?
    // 每个文件被判定成的类别，收尾时用来讲清楚哪些本来不必转
    var kinds: [String] = []
    var lastTotal = 0
    // OCR 自己上报页数时不带类别，所以要记住上一次判定出的类别
    var currentKind = ""

    // 读进度文件第三段。scan 扫描件 / text 本身有文字 / img 图片 / 空 未知
    func readKind() -> String {
        guard let text = try? String(contentsOfFile: progPath, encoding: .utf8) else { return "" }
        let parts = text.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
        return parts.count >= 3 ? String(parts[2]) : ""
    }

    func buildWindow() {
        let rect = NSRect(x: 0, y: 0, width: 470, height: 186)
        window = NSWindow(contentRect: rect,
                          styleMask: [.titled, .closable],
                          backing: .buffered,
                          defer: false)
        window.title = "拾字"
        window.delegate = self
        window.isReleasedWhenClosed = false
        // 浮在普通窗口之上，避免被浏览器、微信等盖住；不是模态，别处照常操作
        window.level = .floating
        window.hidesOnDeactivate = false
        // 贴屏幕右上角，少挡正文；放在可见区域内，接 Docked 或双显示器也成立
        if let screen = NSScreen.main {
            let vis = screen.visibleFrame
            let x = vis.maxX - rect.width - 24
            let y = vis.maxY - rect.height - 24
            window.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            window.center()
        }

        let v = NSView(frame: rect)
        window.contentView = v

        titleLabel = NSTextField(labelWithString: "准备中")
        titleLabel.frame = NSRect(x: 22, y: 136, width: 424, height: 20)
        titleLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        titleLabel.lineBreakMode = .byTruncatingMiddle
        v.addSubview(titleLabel)

        statusLabel = NSTextField(labelWithString: "")
        statusLabel.frame = NSRect(x: 22, y: 112, width: 424, height: 18)
        statusLabel.font = NSFont.systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        v.addSubview(statusLabel)

        bar = NSProgressIndicator(frame: NSRect(x: 22, y: 78, width: 424, height: 14))
        bar.style = .bar
        bar.isIndeterminate = false
        bar.minValue = 0
        bar.maxValue = 1
        bar.doubleValue = 0
        v.addSubview(bar)

        hideButton = NSButton(title: "隐藏窗口", target: self, action: #selector(hideWindow))
        hideButton.frame = NSRect(x: 252, y: 22, width: 96, height: 32)
        hideButton.bezelStyle = .rounded
        hideButton.keyEquivalent = "\r"
        v.addSubview(hideButton)

        stopButton = NSButton(title: "停止转换", target: self, action: #selector(stopTask))
        stopButton.frame = NSRect(x: 356, y: 22, width: 96, height: 32)
        stopButton.bezelStyle = .rounded
        v.addSubview(stopButton)
    }

    @objc func hideWindow() {
        hiddenByUser = true
        window.orderOut(nil)
        if finished { NSApp.terminate(nil) }
    }

    @objc func stopTask() {
        guard !finished else { return }
        // 点了就停，不再弹二次确认——用户已经明确点了这个按钮
        task?.terminate()
        stopped = true
        statusLabel.stringValue = "已停止，当前文件未生成结果"
        if bar.isIndeterminate { bar.stopAnimation(nil) }
        bar.isIndeterminate = false
        bar.doubleValue = 0
        stopButton.isHidden = true
        hideButton.title = "关闭"
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        hideWindow()
        return false
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        buildWindow()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        poll = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { _ in
            self.refresh()
        }
        startNext()
    }

    func startNext() {
        if index >= files.count {
            complete()
            return
        }
        try? FileManager.default.removeItem(atPath: progPath)
        currentKind = ""
        missingPages = 0
        titleLabel.stringValue = files[index].0
        let prefix = files.count > 1 ? "文件 \(index + 1)/\(files.count) · " : ""
        statusLabel.stringValue = prefix + "正在解析…"
        // 一开始还不知道总量，先转圈；收到页数后再切成确定进度
        bar.isIndeterminate = true
        bar.startAnimation(nil)
        bar.doubleValue = 0

        let p = Process()
        p.executableURL = URL(fileURLWithPath: converter)
        p.arguments = [files[index].1]
        var e = ProcessInfo.processInfo.environment
        e["DROP2MD_PROGRESS"] = progPath
        p.environment = e
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        p.terminationHandler = { proc in
            DispatchQueue.main.async {
                if self.stopped {
                    // 用户点了停止：剩余文件一律不处理，直接进入收尾
                    self.index = self.files.count
                    self.startNext()
                    return
                }
                // OCR 报的进度不带类别，退回用最后一次判定出的类别
                let k = self.readKind()
                self.kinds.append(k.isEmpty ? self.currentKind : k)
                if proc.terminationStatus == 0 {
                    self.okCount += 1
                } else if proc.terminationStatus == 5 {
                    // 转了但缺页：结果留在原地，同时如实说出缺了几页
                    self.partialCount += 1
                } else {
                    self.failCount += 1
                    logLine("\(Date()) 转换失败 退出码 \(proc.terminationStatus): \(self.files[self.index].1)")
                }
                self.index += 1
                self.startNext()
            }
        }
        do {
            try p.run()
            task = p
        } catch {
            failCount += 1
            logLine("\(Date()) 无法启动转换进程: \(error)")
            index += 1
            startNext()
        }
    }

    func refresh() {
        guard !finished, !stopped else { return }
        guard let text = try? String(contentsOfFile: progPath, encoding: .utf8) else { return }
        // 必须按任意空白切分：文件末尾带换行，直接 split(separator:" ") 会让 "50\n" 解析失败
        let tokens = text.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
        let kind = tokens.count >= 3 ? String(tokens[2]) : ""
        if !kind.isEmpty && kind != "-" { currentKind = kind }
        // 第四段：OCR 自己报出缺了几页。只有真缺页时才存在。
        if tokens.count >= 4, let miss = Int(tokens[3]) { missingPages = miss }
        let parts = tokens.compactMap { Int($0) }
        guard parts.count >= 2 else { return }
        let prefix = files.count > 1 ? "文件 \(index + 1)/\(files.count) · " : ""

        // 总数为 0：还没判定出页数（在探测 PDF 有无文字层）；负数：工作量不可按页计（Word/PPT/网页）
        if parts[1] <= 0 {
            if !bar.isIndeterminate {
                bar.isIndeterminate = true
                bar.startAnimation(nil)
            }
            let what: String
            if parts[1] == 0 {
                what = currentKind == "scan" ? "正在读取页数…" : "正在提取文字…"
            } else {
                what = "正在转换…"
            }
            statusLabel.stringValue = prefix + what
            return
        }
        if bar.isIndeterminate {
            bar.stopAnimation(nil)
            bar.isIndeterminate = false
        }
        let done = min(parts[0], parts[1])
        let total = parts[1]
        lastTotal = total
        bar.doubleValue = Double(done) / Double(total)
        if done >= total {
            statusLabel.stringValue = prefix + "正在整理结果…"
        } else if done == 0 {
            statusLabel.stringValue = prefix + "共 \(total) 页，开始识别…"
        } else {
            statusLabel.stringValue = prefix + "第 \(done) / \(total) 页"
        }
    }

    // 收尾文案。判据是「AI 读这个文件有多费劲」，所以说法都落在喂给 AI 这件事上。
    func summaryText() -> String {
        if stopped {
            return "已停止：成功 \(okCount) 个，其余未处理"
        }
        // 缺页要压过一切漂亮话：先说缺口，再说生成了什么
        if partialCount > 0 {
            let miss = missingPages > 0 ? missingPages : 0
            let gap = miss > 0 ? "缺 \(miss) 页" : "有页面没认出来"
            let total = okCount + partialCount
            if total == 1 && failCount == 0 {
                return "完成了，但有 \(gap)（结果已保存，日志里记着）"
            }
            var s = "完成 \(total) 个，其中 \(partialCount) 个有缺页"
            if failCount > 0 { s += "，失败 \(failCount) 个" }
            return s
        }
        if okCount == 1, let k = kinds.first {
            switch k {
            case "scan":
                return lastTotal > 1
                    ? "已识别 \(lastTotal) 页，现在 AI 能读了"
                    : "识别完成，现在 AI 能读了"
            case "bulky":
                return "已压成纯文本，喂给 AI 更省 token"
            case "light":
                return "转好了。这文件 AI 本来就能直接读"
            case "img":
                return "图片已转成文字，可以喂给 AI 了"
            default:
                break
            }
        }
        let light = kinds.filter { $0 == "light" }.count
        var s = "完成 \(okCount) 个"
        if failCount > 0 { s += "，失败 \(failCount) 个" }
        if light > 0 {
            if light == okCount {
                s = "完成 \(okCount) 个。这些 AI 本来就能直接读"
            } else {
                s += "，其中 \(light) 个本来就能直接读"
            }
        }
        return s
    }

    func complete() {
        finished = true
        if bar.isIndeterminate { bar.stopAnimation(nil) }
        bar.isIndeterminate = false
        // 缺页时不打满进度条：视觉上也不能暗示「全好了」
        bar.doubleValue = stopped ? 0 : (partialCount > 0 ? 0.99 : 1)
        let summary = summaryText()
        statusLabel.stringValue = summary
        hideButton.title = "关闭"
        stopButton.isHidden = true

        if hiddenByUser {
            notify(summary)
            NSApp.terminate(nil)
            return
        }
        notify(summary)
        closeTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { _ in
            NSApp.terminate(nil)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool {
        return finished
    }

    // 退出时清掉自己的进度文件，避免临时目录里越攒越多
    func applicationWillTerminate(_ n: Notification) {
        poll?.invalidate()
        closeTimer?.invalidate()
        try? FileManager.default.removeItem(atPath: progPath)
    }
}

let args = CommandLine.arguments
guard args.count >= 3 else {
    FileHandle.standardError.write("用法: drop2md-ui <convert.sh> <文件...>\n".data(using: .utf8)!)
    exit(2)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = Controller()
controller.converter = args[1]
for p in args.dropFirst(2) {
    controller.files.append(((p as NSString).lastPathComponent, p))
}
app.delegate = controller
app.run()
