// Generates the placeholder AppIcon.appiconset. Run: swift scripts/make-placeholder-icon.swift
import AppKit

let out = URL(fileURLWithPath: "Picky/Resources/Assets.xcassets/AppIcon.appiconset")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px)
    // macOS icon grid: 824/1024 body, centered.
    let body = NSRect(x: s * 100 / 1024, y: s * 100 / 1024, width: s * 824 / 1024, height: s * 824 / 1024)
    let bg = NSBezierPath(roundedRect: body, xRadius: body.width * 0.225, yRadius: body.width * 0.225)
    NSGradient(colors: [
        NSColor(srgbRed: 0.16, green: 0.18, blue: 0.23, alpha: 1),
        NSColor(srgbRed: 0.07, green: 0.08, blue: 0.10, alpha: 1),
    ])!.draw(in: bg, angle: -90)

    // Loupe spans 75% of the body, on whole pixels; pixel cells are 0.8 × the old 1/7-of-60% size.
    let d = (body.width * 0.75).rounded()
    let loupe = NSRect(x: (body.midX - d / 2).rounded(), y: (body.midY - d / 2).rounded(), width: d, height: d)
    let cell = body.width * 0.6 / 7 * 0.8
    // Grid centered on the loupe so one cell sits exactly in the middle; enough cells to cover the circle.
    let n = Int((loupe.width / 2 / cell - 0.5).rounded(.up))
    // Cell edges snapped to whole pixels: neighbours share an edge exactly, so no
    // anti-aliased seams (the "grid") and no overlap.
    func edge(_ origin: CGFloat, _ k: Int) -> CGFloat { (origin + (CGFloat(k) - 0.5) * cell).rounded() }
    func cellRect(_ i: Int, _ j: Int) -> NSRect {
        let x0 = edge(loupe.midX, i), x1 = edge(loupe.midX, i + 1)
        let y0 = edge(loupe.midY, j), y1 = edge(loupe.midY, j + 1)
        return NSRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
    let clip = NSBezierPath(ovalIn: loupe)
    NSGraphicsContext.saveGraphicsState()
    clip.addClip()
    for i in -n...n {
        for j in -n...n {
            let t = CGFloat(i + j + 2 * n) / CGFloat(4 * n)
            NSColor(hue: 0.55 + t * 0.45, saturation: 0.65, brightness: 0.95, alpha: 1).setFill()
            let r = cellRect(i, j)
            if r.width > 0, r.height > 0 { r.fill() }
        }
    }
    // Grid lines on the snapped cell edges, as whole-pixel bars so they stay crisp.
    let line = max(1, (body.width * 0.003).rounded())
    let half = (line / 2).rounded(.down)
    // One path, filled once, so crossings aren't darker than the lines.
    let grid = NSBezierPath()
    for k in -n...(n + 1) {
        let x = edge(loupe.midX, k) - half, y = edge(loupe.midY, k) - half
        grid.append(NSBezierPath(rect: NSRect(x: x, y: loupe.minY, width: line, height: loupe.height)))
        grid.append(NSBezierPath(rect: NSRect(x: loupe.minX, y: y, width: loupe.width, height: line)))
    }
    grid.windingRule = .nonZero
    NSColor(white: 0, alpha: 0.22).setFill()
    grid.fill()
    NSGraphicsContext.restoreGraphicsState()
    let ring = NSBezierPath(ovalIn: loupe)
    ring.lineWidth = body.width * 0.03
    NSColor.white.setStroke()
    ring.stroke()
    let center = cellRect(0, 0)
    let mark = NSBezierPath(rect: center)
    mark.lineWidth = max(1, body.width * 0.012)
    mark.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try! render(size * scale).write(to: out.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
    }
}
let json: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try! JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys])
    .write(to: out.appendingPathComponent("Contents.json"))
print("ok")
