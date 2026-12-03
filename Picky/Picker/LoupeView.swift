import AppKit
import QuartzCore

/// Draws the magnifier circle and the info badge next to it.
final class LoupeView: NSView {
    struct Model {
        /// Loupe center in view coordinates.
        var center: CGPoint
        var image: CGImage?
        var pixelCount: Int
        var cellSize: CGFloat
        var diameter: CGFloat
        var scale: CGFloat
        var text: String
        var swatch: CGColor
    }

    private let loupe = CALayer()
    private let pixels = CALayer()
    private let grid = CAShapeLayer()
    private let centerOuter = CAShapeLayer()
    private let centerInner = CAShapeLayer()
    private let ring = CAShapeLayer()
    private let outline = CAShapeLayer()
    private let innerLine = CAShapeLayer()

    private let badge = CALayer()
    private let swatch = CALayer()
    private let label = CATextLayer()

    /// The ring (frame) band at the edge, covering the grid. Both outlines are drawn
    /// on top of its outer and inner edge, so they are never see-through; the solid
    /// ring visible between them is `ringWidth - 2 * outlineWidth` (3px).
    private static let ringWidth: CGFloat = 5
    private static let outlineWidth: CGFloat = 1
    /// Very dark gray with a slight blue tint, used for the ring in dark mode.
    private static let darkRing = NSColor(srgbRed: 0x1a / 255, green: 0x1b / 255, blue: 0x1e / 255, alpha: 1)
    /// Dark-mode outlines: opaque, blend with the ring but separate it from the background.
    private static let darkOutline = NSColor(srgbRed: 0x2c / 255, green: 0x2e / 255, blue: 0x33 / 255, alpha: 1)

    /// Visible pixels across the loupe: always odd, so there is a true center pixel.
    static func pixelCount(diameter: CGFloat, cellSize: CGFloat) -> Int {
        var count = Int(ceil(diameter / max(cellSize, 1)))
        if count % 2 == 0 { count += 1 }
        return count
    }
    private static let badgeGap: CGFloat = 8
    /// Black at 10%, tinted slightly blue. Also both outlines in light mode.
    private static let gridColor = NSColor(srgbRed: 0, green: 0.04, blue: 0.16, alpha: 0.1)
    private static let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)

    private var lastGridKey: (CGFloat, CGFloat, Int, CGFloat)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer = CALayer()

        loupe.masksToBounds = true
        loupe.backgroundColor = NSColor.black.cgColor
        pixels.magnificationFilter = .nearest
        grid.fillColor = nil
        grid.strokeColor = Self.gridColor.cgColor
        centerOuter.fillColor = nil
        centerOuter.strokeColor = NSColor.black.withAlphaComponent(0.8).cgColor
        centerInner.fillColor = nil
        centerInner.strokeColor = NSColor.white.cgColor
        ring.fillColor = nil
        ring.lineWidth = Self.ringWidth
        outline.fillColor = nil
        outline.lineWidth = Self.outlineWidth
        innerLine.fillColor = nil
        innerLine.lineWidth = Self.outlineWidth

        // Bottom to top: pixels, grid, center cell, ring over the grid, outlines over the ring.
        [pixels, grid, centerOuter, centerInner, ring, outline, innerLine].forEach(loupe.addSublayer)

        badge.cornerRadius = 4
        badge.borderWidth = 1
        swatch.cornerRadius = 2
        swatch.borderWidth = 1
        label.font = Self.font
        label.fontSize = Self.font.pointSize
        [swatch, label].forEach(badge.addSublayer)

        layer?.addSublayer(loupe)
        layer?.addSublayer(badge)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        updateColors()
        CATransaction.commit()
    }

    func render(_ model: Model) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let d = model.diameter
        let snap = { (v: CGFloat) in (v * model.scale).rounded() / model.scale }
        let origin = CGPoint(x: snap(model.center.x - d / 2), y: snap(model.center.y - d / 2))

        [loupe, pixels, grid, centerOuter, centerInner, innerLine, ring, outline, badge, swatch, label].forEach {
            $0.contentsScale = model.scale
        }

        loupe.frame = CGRect(origin: origin, size: CGSize(width: d, height: d))
        loupe.cornerRadius = d / 2

        let span = CGFloat(model.pixelCount) * model.cellSize
        let gridOrigin = CGPoint(x: (d - span) / 2, y: (d - span) / 2)
        let gridRect = CGRect(origin: gridOrigin, size: CGSize(width: span, height: span))
        pixels.frame = gridRect
        pixels.contents = model.image

        let key = (d, model.cellSize, model.pixelCount, model.scale)
        if lastGridKey.map({ $0 != key }) ?? true {
            lastGridKey = key
            layoutStatics(gridRect: gridRect, model: model)
        }

        updateColors()
        layoutBadge(loupeFrame: loupe.frame, model: model)
    }

    private func layoutStatics(gridRect: CGRect, model: Model) {
        let d = model.diameter
        let hairline = 1 / model.scale
        let path = CGMutablePath()
        for i in 0...model.pixelCount {
            let offset = CGFloat(i) * model.cellSize + hairline / 2
            path.move(to: CGPoint(x: gridRect.minX + offset, y: gridRect.minY))
            path.addLine(to: CGPoint(x: gridRect.minX + offset, y: gridRect.maxY))
            path.move(to: CGPoint(x: gridRect.minX, y: gridRect.minY + offset))
            path.addLine(to: CGPoint(x: gridRect.maxX, y: gridRect.minY + offset))
        }
        grid.frame = loupe.bounds
        grid.path = path
        grid.lineWidth = hairline

        let cell = model.cellSize
        let centerRect = CGRect(x: d / 2 - cell / 2, y: d / 2 - cell / 2, width: cell, height: cell)
        centerOuter.frame = loupe.bounds
        centerOuter.lineWidth = 1
        centerOuter.path = CGPath(rect: centerRect.insetBy(dx: -0.5, dy: -0.5), transform: nil)
        centerInner.frame = loupe.bounds
        centerInner.lineWidth = 1
        centerInner.path = CGPath(rect: centerRect.insetBy(dx: 0.5, dy: 0.5), transform: nil)

        // Ring band at the edge; outlines on its outer and inner edge.
        func circle(inset: CGFloat) -> CGPath {
            CGPath(ellipseIn: loupe.bounds.insetBy(dx: inset, dy: inset), transform: nil)
        }
        ring.frame = loupe.bounds
        ring.path = circle(inset: Self.ringWidth / 2)
        outline.frame = loupe.bounds
        outline.path = circle(inset: Self.outlineWidth / 2)
        innerLine.frame = loupe.bounds
        innerLine.path = circle(inset: Self.ringWidth - Self.outlineWidth / 2)
    }

    private func updateColors() {
        let isDark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        // Ring matches the theme's surface; the outlines on it keep the picker
        // visible on white and black backgrounds.
        ring.strokeColor = (isDark ? Self.darkRing : NSColor.white).cgColor
        outline.strokeColor = (isDark ? Self.darkOutline : Self.gridColor).cgColor
        innerLine.strokeColor = (isDark ? Self.darkOutline : Self.gridColor).cgColor
        effectiveAppearance.performAsCurrentDrawingAppearance {
            badge.backgroundColor = NSColor.windowBackgroundColor.cgColor
            badge.borderColor = NSColor.separatorColor.cgColor
            swatch.borderColor = NSColor.separatorColor.cgColor
            label.foregroundColor = NSColor.labelColor.cgColor
        }
    }

    private func layoutBadge(loupeFrame: CGRect, model: Model) {
        let padding = CGSize(width: 6, height: 4)
        let swatchSize: CGFloat = 12
        let spacing: CGFloat = 6
        let textSize = (model.text as NSString).size(withAttributes: [.font: Self.font])
        let textWidth = ceil(textSize.width)
        let height = ceil(max(textSize.height, swatchSize)) + padding.height * 2
        let width = padding.width * 2 + swatchSize + spacing + textWidth

        swatch.backgroundColor = model.swatch
        swatch.frame = CGRect(x: padding.width, y: (height - swatchSize) / 2, width: swatchSize, height: swatchSize)
        label.string = model.text
        label.frame = CGRect(
            x: padding.width + swatchSize + spacing,
            y: (height - textSize.height) / 2,
            width: textWidth,
            height: ceil(textSize.height)
        )

        // Centered under the loupe; above it near the bottom screen edge,
        // and shifted sideways to stay on screen.
        let x = (loupeFrame.midX - width / 2).clamped(to: bounds.minX...max(bounds.minX, bounds.maxX - width))
        var y = loupeFrame.minY - Self.badgeGap - height
        if y < bounds.minY { y = loupeFrame.maxY + Self.badgeGap }
        badge.frame = CGRect(x: x, y: y, width: width, height: height)
    }
}
