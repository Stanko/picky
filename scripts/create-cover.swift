// Generates a cover image (e.g. for GitHub's social preview).
// Run: swift scripts/create-cover.swift [width] [height] [output]
// Defaults: 1280 640 cover.png
import AppKit

let args = CommandLine.arguments
let width = args.count > 1 ? Int(args[1])! : 1280
let height = args.count > 2 ? Int(args[2])! : 640
let output = args.count > 3 ? args[3] : "cover.png"

let W = CGFloat(width)
let H = CGFloat(height)
// Everything is sized relative to the default 640px height.
let k = H / 640

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .calibratedRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Background: the same gradient as the picker preview in settings.
NSGradient(
    colors: [
        NSColor(srgbRed: 1.00, green: 0.55, blue: 0.30, alpha: 1),
        NSColor(srgbRed: 0.98, green: 0.25, blue: 0.55, alpha: 1),
        NSColor(srgbRed: 0.52, green: 0.33, blue: 0.98, alpha: 1),
        NSColor(srgbRed: 0.15, green: 0.70, blue: 0.98, alpha: 1),
    ],
    atLocations: [0, 0.35, 0.7, 1],
    colorSpace: .sRGB
)!.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -atan2(H, W) * 180 / .pi)
NSGraphicsContext.current?.flushGraphics()

// Text, left aligned and vertically centered.
let left = (96 * k).rounded()
let textShadow = NSShadow()
textShadow.shadowColor = NSColor(white: 0, alpha: 0.15)
textShadow.shadowOffset = NSSize(width: 0, height: -2 * k)
textShadow.shadowBlurRadius = 12 * k
let title = NSAttributedString(
    string: "Picky",
    attributes: [
        .font: NSFont.systemFont(ofSize: 128 * k, weight: .light),
        .foregroundColor: NSColor.white,
        .shadow: textShadow,
        .kern: -2 * k,
    ])
let subtitle = NSAttributedString(
    string: "A lightweight color picker\nfor macOS.",
    attributes: [
        .font: NSFont.systemFont(ofSize: 40 * k, weight: .regular),
        .foregroundColor: NSColor(white: 1, alpha: 0.8),
        .shadow: textShadow,
        .paragraphStyle: {
            let p = NSMutableParagraphStyle()
            p.lineHeightMultiple = 1.1
            return p
        }(),
    ])
let titleSize = title.size()
let subtitleSize = subtitle.size()
let spacing = 12 * k
let blockHeight = titleSize.height + spacing + subtitleSize.height
let blockTop = (H + blockHeight) / 2
title.draw(at: NSPoint(x: left - 6 * k, y: blockTop - titleSize.height))
subtitle.draw(at: NSPoint(x: left, y: blockTop - titleSize.height - spacing - subtitleSize.height))

// Picker, drawn like LoupeView in light mode, scaled up.
let s = 2.5 * k
let diameter = (152 * s).rounded()
let cell = (10 * s).rounded()
var count = Int(ceil(diameter / cell))
if count % 2 == 0 { count += 1 }
let half = count / 2
let badgeFont = NSFont.monospacedSystemFont(ofSize: 12 * s, weight: .medium)
let badgeHeight = (ceil(max(badgeFont.ascender - badgeFont.descender + badgeFont.leading, 12 * s)) + 8 * s).rounded()
let badgeGap = 8 * s
// Loupe and badge centered together on the right.
let cx = (W - left - diameter / 2).rounded()
let cy = (H / 2 + (badgeGap + badgeHeight) / 2).rounded()
let loupe = NSRect(x: cx - diameter / 2, y: cy - diameter / 2, width: diameter, height: diameter)

// Cells sample the background around the center. Coarser than real pixels,
// so the gradient shows up inside the loupe.
let step = 22 * k
func sample(_ i: Int, _ j: Int) -> NSColor {
    let x = Int((cx + CGFloat(i) * step).rounded()).clamped(0, width - 1)
    let y = Int((H - cy - CGFloat(j) * step).rounded()).clamped(0, height - 1)
    return rep.colorAt(x: x, y: y)!
}
extension Int {
    func clamped(_ lo: Int, _ hi: Int) -> Int { Swift.min(Swift.max(self, lo), hi) }
}
// Read all cells now, before anything is drawn over the background.
let cells: [[NSColor]] = (-half...half).map { i in (-half...half).map { j in sample(i, j) } }
let picked = cells[half][half]

let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.18)
shadow.shadowOffset = NSSize(width: 0, height: -6 * k)
shadow.shadowBlurRadius = 24 * k
NSGraphicsContext.saveGraphicsState()
shadow.set()
NSColor.white.setFill()
NSBezierPath(ovalIn: loupe).fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
NSBezierPath(ovalIn: loupe).addClip()
let gridOrigin = CGPoint(x: cx - CGFloat(count) * cell / 2, y: cy - CGFloat(count) * cell / 2)
func cellRect(_ i: Int, _ j: Int) -> NSRect {
    NSRect(
        x: gridOrigin.x + CGFloat(i + half) * cell, y: gridOrigin.y + CGFloat(j + half) * cell, width: cell,
        height: cell)
}
for i in -half...half {
    for j in -half...half {
        cells[i + half][j + half].setFill()
        cellRect(i, j).fill()
    }
}
let gridColor = NSColor(srgbRed: 0, green: 0.04, blue: 0.16, alpha: 0.1)
let line = max(1, (k).rounded())
let grid = NSBezierPath()
for n in 0...count {
    let o = CGFloat(n) * cell
    grid.append(
        NSBezierPath(rect: NSRect(x: gridOrigin.x + o, y: gridOrigin.y, width: line, height: CGFloat(count) * cell)))
    grid.append(
        NSBezierPath(rect: NSRect(x: gridOrigin.x, y: gridOrigin.y + o, width: CGFloat(count) * cell, height: line)))
}
gridColor.setFill()
grid.fill()

// Center cell: dark outer line, white inner line.
let center = cellRect(0, 0)
let mark = max(1, (k * 1.5).rounded())
let outer = NSBezierPath(rect: center.insetBy(dx: -mark / 2, dy: -mark / 2))
outer.lineWidth = mark
NSColor(white: 0, alpha: 0.8).setStroke()
outer.stroke()
let inner = NSBezierPath(rect: center.insetBy(dx: mark / 2, dy: mark / 2))
inner.lineWidth = mark
NSColor.white.setStroke()
inner.stroke()

// Ring with outlines on its outer and inner edge.
let ringWidth = 5 * s
let outlineWidth = max(1, (1 * s).rounded())
func circle(_ inset: CGFloat, _ width: CGFloat, _ color: NSColor) {
    let p = NSBezierPath(ovalIn: loupe.insetBy(dx: inset, dy: inset))
    p.lineWidth = width
    color.setStroke()
    p.stroke()
}
circle(ringWidth / 2, ringWidth, .white)
circle(outlineWidth / 2, outlineWidth, gridColor)
circle(ringWidth - outlineWidth / 2, outlineWidth, gridColor)
NSGraphicsContext.restoreGraphicsState()

// Badge under the loupe: swatch + hex value.
let hex = String(
    format: "#%02X%02X%02X",
    Int((picked.redComponent * 255).rounded()),
    Int((picked.greenComponent * 255).rounded()),
    Int((picked.blueComponent * 255).rounded()))
let label = NSAttributedString(
    string: hex, attributes: [.font: badgeFont, .foregroundColor: NSColor(white: 0.1, alpha: 1)])
let labelSize = label.size()
let pad = CGSize(width: 6 * s, height: 4 * s)
let swatchSize = 12 * s
let badgeWidth = (pad.width * 2 + swatchSize + 6 * s + ceil(labelSize.width)).rounded()
let badge = NSRect(
    x: (cx - badgeWidth / 2).rounded(), y: loupe.minY - badgeGap - badgeHeight, width: badgeWidth, height: badgeHeight)
let separator = NSColor(white: 0, alpha: 0.1)

NSGraphicsContext.saveGraphicsState()
shadow.set()
NSColor.white.setFill()
NSBezierPath(roundedRect: badge, xRadius: 4 * s, yRadius: 4 * s).fill()
NSGraphicsContext.restoreGraphicsState()
let border = NSBezierPath(
    roundedRect: badge.insetBy(dx: outlineWidth / 2, dy: outlineWidth / 2), xRadius: 4 * s, yRadius: 4 * s)
border.lineWidth = outlineWidth
separator.setStroke()
border.stroke()

let swatch = NSRect(x: badge.minX + pad.width, y: badge.midY - swatchSize / 2, width: swatchSize, height: swatchSize)
let swatchPath = NSBezierPath(roundedRect: swatch, xRadius: 2 * s, yRadius: 2 * s)
picked.setFill()
swatchPath.fill()
let swatchBorder = NSBezierPath(
    roundedRect: swatch.insetBy(dx: outlineWidth / 2, dy: outlineWidth / 2), xRadius: 2 * s, yRadius: 2 * s)
swatchBorder.lineWidth = outlineWidth
separator.setStroke()
swatchBorder.stroke()
label.draw(at: NSPoint(x: swatch.maxX + 6 * s, y: badge.midY - labelSize.height / 2))

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print("Saved \(output) (\(width)×\(height))")
