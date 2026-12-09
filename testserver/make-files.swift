// 產生測試伺服器提供下載的 wolf.jpg 與 LinuxFun.pdf（自己畫的替代檔，不是課本原檔）
import AppKit
let out = CommandLine.arguments[1]
let w = 320, h = 240
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(calibratedRed: 0.2, green: 0.3, blue: 0.5, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: w, height: h).fill()
NSColor.lightGray.setFill(); NSBezierPath(ovalIn: NSRect(x: 100, y: 50, width: 120, height: 120)).fill()
("wolf (test image)" as NSString).draw(at: NSPoint(x: 100, y: 20), withAttributes: [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 16)])
NSGraphicsContext.current = nil
try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8])!.write(to: URL(fileURLWithPath: out + "/wolf.jpg"))
var box = CGRect(x: 0, y: 0, width: 595, height: 842)
let ctx = CGContext(URL(fileURLWithPath: out + "/LinuxFun.pdf") as CFURL, mediaBox: &box, [kCGPDFContextTitle as String: "Linux Fundamentals (test file)"] as CFDictionary)!
for page in 1...3 {
    ctx.beginPDFPage(nil)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
    ("Linux Fundamentals - test file, page \(page)" as NSString).draw(at: NSPoint(x: 72, y: 760), withAttributes: [.font: NSFont.systemFont(ofSize: 18)])
    NSGraphicsContext.current = nil
    ctx.endPDFPage()
}
ctx.closePDF()
