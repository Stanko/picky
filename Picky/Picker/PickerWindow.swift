import AppKit

@MainActor
protocol PickerInputDelegate: AnyObject {
    func pickerMouseMoved()
    func pickerClicked(shift: Bool)
    func pickerKeyDown(_ event: NSEvent)
    func pickerScrolled(_ event: NSEvent)
}

/// Transparent, borderless window covering one screen, above everything,
/// that takes all mouse and keyboard input while the picker is open.
/// A non-activating panel, so it gets key events even when macOS declines to
/// activate the app (e.g. when opened with the global shortcut from another app).
final class PickerWindow: NSPanel {
    let loupe = LoupeView()

    init(screen: NSScreen, input: PickerInputDelegate) {
        super.init(
            contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        hidesOnDeactivate = false
        level = .screenSaver
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let content = PickerContentView(frame: NSRect(origin: .zero, size: screen.frame.size))
        content.input = input
        loupe.frame = content.bounds
        loupe.autoresizingMask = [.width, .height]
        content.addSubview(loupe)
        contentView = content
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

private final class PickerContentView: NSView {
    weak var input: PickerInputDelegate?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        // `.inVisibleRect` follows the view's bounds, so one area is enough.
        addTrackingArea(
            NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func mouseMoved(with event: NSEvent) { input?.pickerMouseMoved() }
    override func mouseDragged(with event: NSEvent) { input?.pickerMouseMoved() }
    override func mouseDown(with event: NSEvent) {
        input?.pickerClicked(shift: event.modifierFlags.contains(.shift))
    }
    override func keyDown(with event: NSEvent) { input?.pickerKeyDown(event) }
    override func scrollWheel(with event: NSEvent) { input?.pickerScrolled(event) }
}
