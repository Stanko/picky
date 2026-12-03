import AppKit
import KeyboardShortcuts
import ScreenCaptureKit

/// Runs the picker: one overlay window per screen, live capture, input handling.
@MainActor
final class PickerController: PickerInputDelegate {
    var onPick: ((PickedColor) -> Void)?
    var onPermissionMissing: (() -> Void)?

    /// One capture per picker session, so a slow start from an earlier session
    /// can never add streams to, or close, a newer one.
    private var capture: ScreenCapture?
    private var windows: [PickerWindow] = []
    private var observers: [NSObjectProtocol] = []
    private var current: PickedColor?
    private var scrollAccumulator: CGFloat = 0
    /// The picker's own cursor position (Cocoa global coordinates). Arrow keys
    /// move it by exact physical pixels; reading `NSEvent.mouseLocation` back
    /// right after a warp can return a stale or rounded position.
    private var cursor: CGPoint = .zero

    private(set) var isActive = false

    func open() {
        guard !isActive else { return }
        ScreenRecordingPermission.shared.refresh()
        guard ScreenRecordingPermission.shared.isGranted else {
            onPermissionMissing?()
            return
        }
        isActive = true
        cursor = NSEvent.mouseLocation
        // A partial scroll from the last session shouldn't count toward a zoom step.
        scrollAccumulator = 0

        windows = NSScreen.screens.map { PickerWindow(screen: $0, input: self) }
        windows.forEach { $0.orderFrontRegardless() }
        NSApp.activate()
        window(for: screen(containing: cursor))?.makeKey()
        NSCursor.hide()

        let center = NotificationCenter.default
        observers = [
            // Switching apps (e.g. ⌘Tab) cancels, and so does a display change
            // (the overlay windows and streams no longer match the screens).
            center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) {
                [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            },
            center.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.close() }
            },
        ]

        let capture = ScreenCapture()
        self.capture = capture
        Task { [weak self] in
            do {
                try await capture.start(
                    onFrame: { [weak self] display in
                        DispatchQueue.main.async {
                            MainActor.assumeIsolated { self?.frameArrived(on: display) }
                        }
                    },
                    onError: { [weak self] error in
                        DispatchQueue.main.async {
                            MainActor.assumeIsolated { self?.captureStopped(capture, error: error) }
                        }
                    }
                )
            } catch {
                self?.captureStopped(capture, error: error)
            }
        }
    }

    func close() {
        guard isActive else { return }
        isActive = false
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
        capture?.stop()
        capture = nil
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        current = nil
        NSCursor.unhide()
        MemoryRelief.soon()
    }

    /// A capture failed to start or stopped on its own. Only the current
    /// session's capture closes the picker.
    private func captureStopped(_ stopped: ScreenCapture, error: Error) {
        guard stopped === capture else {
            stopped.stop()
            return
        }
        NSLog("Picky: screen capture stopped: \(error)")
        close()
        let permission = ScreenRecordingPermission.shared
        if (error as? SCStreamError)?.code == .userDeclined {
            permission.markRevoked()
        }
        permission.refresh()
        if !permission.isGranted {
            onPermissionMissing?()
        }
    }

    // MARK: - Rendering

    private func frameArrived(on display: CGDirectDisplayID) {
        guard isActive, screen(containing: cursor)?.displayID == display else { return }
        render()
    }

    private func screen(containing point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) }
    }

    private func window(for screen: NSScreen?) -> PickerWindow? {
        windows.first { $0.screen == screen } ?? windows.first
    }

    private func render() {
        guard isActive, let screen = screen(containing: cursor) ?? NSScreen.main else { return }
        let scale = screen.backingScaleFactor
        let frame = screen.frame
        let diameter = CGFloat(Prefs.pickerSize)
        let cell = CGFloat(Prefs.zoom.rounded())
        let count = LoupeView.pixelCount(diameter: diameter, cellSize: cell)

        var image: CGImage?
        // No frame for this display (yet): show nothing and pick nothing,
        // rather than the previous display's color.
        current = nil
        if let captured = capture?.frames.frame(for: screen.displayID) {
            let buffer = captured.buffer
            let width = CVPixelBufferGetWidth(buffer)
            let height = CVPixelBufferGetHeight(buffer)
            // Map points to buffer pixels (normally exactly `scale`, but be safe).
            let px = Int(((cursor.x - frame.minX) / frame.width * CGFloat(width)).rounded(.down))
            let py = Int(((frame.maxY - cursor.y) / frame.height * CGFloat(height)).rounded(.down))
            let colorSpace = captured.colorSpace ?? screen.nativeColorSpace
            if let sample = PixelSampler.sample(
                buffer,
                centerX: px.clamped(to: 0...(width - 1)),
                centerY: py.clamped(to: 0...(height - 1)),
                count: count,
                colorSpace: colorSpace
            ) {
                image = sample.image
                current = sample.color
            }
        }

        let text = current.map(ColorFormatter.string(for:)) ?? "…"

        for window in windows {
            guard window.screen == screen else {
                window.loupe.isHidden = true
                continue
            }
            window.loupe.isHidden = image == nil
            window.loupe.render(
                .init(
                    center: CGPoint(x: cursor.x - frame.minX, y: cursor.y - frame.minY),
                    image: image,
                    pixelCount: count,
                    cellSize: cell,
                    diameter: diameter,
                    scale: scale,
                    text: text,
                    swatch: current?.cgColor ?? NSColor.clear.cgColor
                ))
        }
    }

    // MARK: - Input

    func pickerMouseMoved() {
        cursor = NSEvent.mouseLocation
        render()
    }

    func pickerClicked(shift: Bool) {
        pick(keepOpen: shift)
    }

    func pickerKeyDown(_ event: NSEvent) {
        let shift = event.modifierFlags.contains(.shift)
        let step = shift ? 10 : 1
        switch KeyboardShortcuts.Key(rawValue: Int(event.keyCode)) {
        case .escape: close()
        case .return, .keypadEnter: pick(keepOpen: shift)
        case .leftArrow: nudge(dx: -step, dy: 0)
        case .rightArrow: nudge(dx: step, dy: 0)
        case .downArrow: nudge(dx: 0, dy: -step)
        case .upArrow: nudge(dx: 0, dy: step)
        default:
            switch event.charactersIgnoringModifiers {
            case "+", "=": zoom(by: 1)
            case "-", "_": zoom(by: -1)
            default: break
            }
        }
    }

    func pickerScrolled(_ event: NSEvent) {
        guard event.modifierFlags.contains(.command) else { return }
        guard event.hasPreciseScrollingDeltas else {
            if event.scrollingDeltaY != 0 { zoom(by: event.scrollingDeltaY > 0 ? 1 : -1) }
            return
        }
        let threshold: CGFloat = 6
        scrollAccumulator += event.scrollingDeltaY
        let steps = (scrollAccumulator / threshold).rounded(.towardZero)
        guard steps != 0 else { return }
        scrollAccumulator -= steps * threshold
        zoom(by: steps)
    }

    private func zoom(by delta: Double) {
        let zoom = Prefs.validZoom(Prefs.zoom.rounded() + delta)
        // Already at the limit: nothing to save or redraw.
        guard zoom != Prefs.zoom else { return }
        Prefs.zoom = zoom
        render()
    }

    /// Moves the picked pixel by whole physical pixels (up is +dy), staying on
    /// the current screen, and moves the system cursor along with it.
    private func nudge(dx: Int, dy: Int) {
        guard let screen = screen(containing: cursor) ?? NSScreen.main else { return }
        cursor = PixelGrid(frame: screen.frame, scale: screen.backingScaleFactor).nudged(cursor, dx: dx, dy: dy)

        // CG global coordinates have their origin at the primary screen's top-left.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        CGWarpMouseCursorPosition(CGPoint(x: cursor.x, y: primaryHeight - cursor.y))
        CGAssociateMouseAndMouseCursorPosition(1)
        render()
    }

    private func pick(keepOpen: Bool) {
        guard let color = current else { return }
        NSPasteboard.general.copy(ColorFormatter.string(for: color))
        onPick?(color)
        if !keepOpen { close() }
    }
}

/// Physical pixels of one screen, indexed from its top-left like the capture buffer.
struct PixelGrid {
    let frame: CGRect
    let scale: CGFloat

    var columns: Int { Int((frame.width * scale).rounded()) }
    var rows: Int { Int((frame.height * scale).rounded()) }

    /// The pixel under a point (Cocoa global coordinates).
    func pixel(at point: CGPoint) -> (x: Int, y: Int) {
        (
            Int(((point.x - frame.minX) * scale).rounded(.down)),
            Int(((frame.maxY - point.y) * scale).rounded(.down))
        )
    }

    /// The center of a pixel, in Cocoa global coordinates.
    func center(x: Int, y: Int) -> CGPoint {
        CGPoint(x: frame.minX + (CGFloat(x) + 0.5) / scale, y: frame.maxY - (CGFloat(y) + 0.5) / scale)
    }

    /// The center of the pixel `dx` right and `dy` up from the one under `point`,
    /// kept on this screen.
    func nudged(_ point: CGPoint, dx: Int, dy: Int) -> CGPoint {
        let pixel = pixel(at: point)
        return center(
            x: (pixel.x + dx).clamped(to: 0...(columns - 1)),
            y: (pixel.y - dy).clamped(to: 0...(rows - 1))
        )
    }
}
