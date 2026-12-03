import AppKit
import SwiftUI

/// A static, non-interactive preview of the picker over a sample image,
/// drawn by the same `LoupeView` the real picker uses.
struct PickerPreview: NSViewRepresentable {
    /// Full settings width; tall enough for the largest picker and its label underneath.
    static let size = CGSize(
        width: SettingsRootView.width,
        height: Prefs.pickerSizeRange.upperBound + PickerPreviewView.labelSpace + 2 * PickerPreviewView.padding
    )

    var diameter: Double
    var zoom: Double
    var format: ColorFormat
    var profile: ColorProfile

    func makeNSView(context: Context) -> PickerPreviewView {
        PickerPreviewView(frame: CGRect(origin: .zero, size: Self.size))
    }

    func updateNSView(_ view: PickerPreviewView, context: Context) {
        view.configure(diameter: diameter, zoom: zoom, format: format, profile: profile)
    }
}

final class PickerPreviewView: NSView {
    static let padding: CGFloat = 20
    /// Room for the color label under the loupe (gap + label height).
    static let labelSpace: CGFloat = 32

    private let loupe = LoupeView()
    private var background: CGContext?
    private var settings: (diameter: Double, zoom: Double, format: ColorFormat, profile: ColorProfile)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer = CALayer()
        layer?.masksToBounds = true
        loupe.frame = bounds
        loupe.autoresizingMask = [.width, .height]
        loupe.isHidden = false
        addSubview(loupe)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private var scale: CGFloat {
        window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        background = nil
        render()
    }

    func configure(diameter: Double, zoom: Double, format: ColorFormat, profile: ColorProfile) {
        settings = (diameter, zoom, format, profile)
        render()
    }

    override func setFrameSize(_ newSize: NSSize) {
        let changed = newSize != frame.size
        super.setFrameSize(newSize)
        if changed {
            background = nil
            render()
        }
    }

    private func render() {
        // SwiftUI may hand us a zero-size frame before layout.
        guard let settings, bounds.width >= 1, bounds.height >= 1 else { return }
        let scale = scale
        guard let context = background ?? makeBackground(scale: scale) else { return }
        background = context
        guard let image = context.makeImage(), let data = context.data else { return }
        layer?.contents = image
        layer?.contentsScale = scale

        let diameter = CGFloat(Prefs.validPickerSize(settings.diameter))
        let cell = CGFloat(Prefs.validZoom(settings.zoom).rounded())
        let count = LoupeView.pixelCount(diameter: diameter, cellSize: cell)

        // Loupe and label below it, centered together.
        let center = CGPoint(x: bounds.midX, y: bounds.midY + Self.labelSpace / 2)
        let px = Int(center.x * scale)
        let pyTop = Int((bounds.height - center.y) * scale)
        let crop = image.cropping(to: CGRect(x: px - count / 2, y: pyTop - count / 2, width: count, height: count))

        let pixel = data.advanced(by: pyTop * context.bytesPerRow + px * 4).assumingMemoryBound(to: UInt8.self)
        let color = PickedColor(
            red: Double(pixel[0]) / 255,
            green: Double(pixel[1]) / 255,
            blue: Double(pixel[2]) / 255,
            colorSpace: context.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        )

        loupe.render(
            .init(
                center: center,
                image: crop,
                pixelCount: count,
                cellSize: cell,
                diameter: diameter,
                scale: scale,
                text: ColorFormatter.string(for: color, format: settings.format, profile: settings.profile),
                swatch: color.cgColor
            ))
    }

    /// Placeholder background: a diagonal color gradient.
    private func makeBackground(scale: CGFloat) -> CGContext? {
        let width = Int(bounds.width * scale)
        let height = Int(bounds.height * scale)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard
            let context = CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }
        let colors =
            [
                CGColor(srgbRed: 1.00, green: 0.55, blue: 0.30, alpha: 1),
                CGColor(srgbRed: 0.98, green: 0.25, blue: 0.55, alpha: 1),
                CGColor(srgbRed: 0.52, green: 0.33, blue: 0.98, alpha: 1),
                CGColor(srgbRed: 0.15, green: 0.70, blue: 0.98, alpha: 1),
            ] as CFArray
        let gradient = CGGradient(colorsSpace: space, colors: colors, locations: [0, 0.35, 0.7, 1])!
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: height),
            end: CGPoint(x: width, y: 0),
            options: []
        )
        return context
    }
}
