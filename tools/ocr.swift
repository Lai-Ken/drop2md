// drop2md - 扫描件与图片的本地 OCR，基于 macOS Vision 框架
// MIT License, Copyright (c) 2026 Lai-Ken
// 用法: ocr <文件> [dpi]
import Foundation
import Vision
import PDFKit
import CoreGraphics
import ImageIO
import AppKit

func recognize(_ image: CGImage) -> [String] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.recognitionLanguages = ["zh-Hans", "en-US"]
    request.usesLanguageCorrection = true
    let handler = VNImageRequestHandler(cgImage: image, options: [:])
    do {
        try handler.perform([request])
    } catch {
        return []
    }
    guard let results = request.results else { return [] }
    var lines: [String] = []
    for obs in results {
        if let top = obs.topCandidates(1).first {
            lines.append(top.string)
        }
    }
    return lines
}

func renderPage(_ page: PDFPage, scale: CGFloat) -> CGImage? {
    guard let ref = page.pageRef else { return nil }
    let box = ref.getBoxRect(.mediaBox)
    let w = Int(box.width * scale)
    let h = Int(box.height * scale)
    guard w > 0, h > 0 else { return nil }
    guard let ctx = CGContext(data: nil,
                              width: w,
                              height: h,
                              bitsPerComponent: 8,
                              bytesPerRow: 0,
                              space: CGColorSpaceCreateDeviceRGB(),
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
    ctx.scaleBy(x: scale, y: scale)
    ctx.translateBy(x: -box.minX, y: -box.minY)
    ctx.drawPDFPage(ref)
    return ctx.makeImage()
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write("用法: ocr <文件> [dpi]\n".data(using: .utf8)!)
    exit(2)
}

let path = args[1]
var dpi: CGFloat = 200
if args.count >= 3, let v = Double(args[2]), v >= 72, v <= 600 {
    dpi = CGFloat(v)
}
let scale = dpi / 72.0
let url = URL(fileURLWithPath: path)

func emit(_ text: String) {
    FileHandle.standardOutput.write(text.data(using: .utf8)!)
}

let isPDF = path.lowercased().hasSuffix(".pdf")

if isPDF, let doc = PDFDocument(url: url) {
    let total = doc.pageCount
    if total == 0 {
        FileHandle.standardError.write("PDF 无页面\n".data(using: .utf8)!)
        exit(3)
    }
    for i in 0..<total {
        autoreleasepool {
            guard let page = doc.page(at: i) else { return }
            // 有文字层的页直接取文字，比识别更准也更快；没有才渲染识别
            let layer = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if layer.count >= 80 {
                emit("## 第 \(i + 1) 页\n\n")
                emit(layer)
                emit("\n\n")
                return
            }
            guard let img = renderPage(page, scale: scale) else {
                FileHandle.standardError.write("第 \(i + 1) 页渲染失败\n".data(using: .utf8)!)
                return
            }
            let lines = recognize(img)
            if lines.isEmpty {
                FileHandle.standardError.write("第 \(i + 1) 页无可识别文字\n".data(using: .utf8)!)
                return
            }
            emit("## 第 \(i + 1) 页\n\n")
            emit(lines.joined(separator: "\n"))
            emit("\n\n")
        }
    }
} else if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) {
    let lines = recognize(img)
    if lines.isEmpty {
        FileHandle.standardError.write("图片无可识别文字\n".data(using: .utf8)!)
        exit(4)
    }
    emit(lines.joined(separator: "\n"))
    emit("\n")
} else {
    FileHandle.standardError.write("无法读取文件: \(path)\n".data(using: .utf8)!)
    exit(5)
}
