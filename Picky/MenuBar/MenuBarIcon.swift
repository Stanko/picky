import AppKit

enum MenuBarIcon {
    /// A filled circle with an outline. With no color yet (nothing picked), it is a
    /// solid circle in the menu bar's label color, matching other menu bar icons.
    /// The image is drawn lazily, so colors resolve against the status button's
    /// effective appearance (which follows the menu bar, not the app).
    static func image(fill: NSColor?) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1.5, dy: 1.5))
            guard let fill else {
                NSColor.labelColor.setFill()
                circle.fill()
                return true
            }
            fill.setFill()
            circle.fill()
            outlineColor.setStroke()
            circle.lineWidth = 1
            circle.stroke()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// Semi-transparent (50%) on the translucent menu bar; with Reduce
    /// Transparency or Increase Contrast the menu bar is solid, so use a solid one.
    private static var outlineColor: NSColor {
        let workspace = NSWorkspace.shared
        let solid =
            workspace.accessibilityDisplayShouldReduceTransparency
            || workspace.accessibilityDisplayShouldIncreaseContrast
        return .labelColor.withAlphaComponent(solid ? 1 : 0.5)
    }
}
