import AppKit
import CoreMedia
import ScreenCaptureKit

/// The latest captured frame of a display.
struct CapturedFrame {
    let buffer: CVPixelBuffer
    /// The color space the buffer is tagged with, if any (normally the display's own).
    let colorSpace: CGColorSpace?
}

/// Latest captured frame per display. Written on the capture queue, read on main.
/// Once closed, late frames from stopping streams are dropped instead of kept.
final class FrameStore: @unchecked Sendable {
    private let lock = NSLock()
    private var frames: [CGDirectDisplayID: CapturedFrame] = [:]
    private var isClosed = false

    func set(_ frame: CapturedFrame, for display: CGDirectDisplayID) {
        lock.withLock {
            guard !isClosed else { return }
            frames[display] = frame
        }
    }

    func frame(for display: CGDirectDisplayID) -> CapturedFrame? {
        lock.withLock { frames[display] }
    }

    func close() {
        lock.withLock {
            isClosed = true
            frames.removeAll()
        }
    }
}

/// Live capture of every display, excluding Picky's own windows.
/// Output buffers keep the display's own color space (no conversion).
/// One instance per picker session; it can't be restarted after `stop()`.
@MainActor
final class ScreenCapture {
    let frames = FrameStore()

    private var streams: [SCStream] = []
    private var outputs: [StreamOutput] = []
    private var isStopped = false
    private let queue = DispatchQueue(label: "picky.capture", qos: .userInteractive)

    /// `onFrame` is called on the capture queue with the display that got a new frame.
    /// `onError` is called on the capture queue if a stream stops on its own
    /// (display removed, permission revoked, …).
    func start(
        onFrame: @escaping @Sendable (CGDirectDisplayID) -> Void,
        onError: @escaping @Sendable (Error) -> Void
    ) async throws {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard !isStopped else { return }
        let pid = ProcessInfo.processInfo.processIdentifier
        let ownApp = content.applications.filter { $0.processID == pid }

        for display in content.displays {
            let filter = SCContentFilter(display: display, excludingApplications: ownApp, exceptingWindows: [])
            let scale = CGFloat(filter.pointPixelScale)

            let config = SCStreamConfiguration()
            config.width = Int(filter.contentRect.width * scale)
            config.height = Int(filter.contentRect.height * scale)
            config.pixelFormat = kCVPixelFormatType_32BGRA
            config.showsCursor = false
            config.minimumFrameInterval = CMTime(value: 1, timescale: 120)
            // The minimum. Only the latest frame is used, and each one is a
            // full-resolution surface (~59 MB on a 5K display).
            config.queueDepth = 3

            let output = StreamOutput(displayID: display.displayID, store: frames, onFrame: onFrame, onError: onError)
            let stream = SCStream(filter: filter, configuration: config, delegate: output)
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: queue)
            streams.append(stream)
            outputs.append(output)
            try await stream.startCapture()
            // Stopped while this stream was starting: `stop()` couldn't stop it yet.
            if isStopped {
                try? await stream.stopCapture()
                return
            }
        }
    }

    func stop() {
        isStopped = true
        frames.close()
        for stream in streams {
            stream.stopCapture { _ in }
        }
        streams.removeAll()
        outputs.removeAll()
    }
}

private final class StreamOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    let displayID: CGDirectDisplayID
    let store: FrameStore
    let onFrame: @Sendable (CGDirectDisplayID) -> Void
    let onError: @Sendable (Error) -> Void

    init(
        displayID: CGDirectDisplayID,
        store: FrameStore,
        onFrame: @escaping @Sendable (CGDirectDisplayID) -> Void,
        onError: @escaping @Sendable (Error) -> Void
    ) {
        self.displayID = displayID
        self.store = store
        self.onFrame = onFrame
        self.onError = onError
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        // Idle frames (nothing changed on screen) carry no image; keep the last one.
        guard type == .screen,
            sampleBuffer.isValid,
            let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false)
                as? [[SCStreamFrameInfo: Any]],
            let rawStatus = attachments.first?[.status] as? Int,
            SCFrameStatus(rawValue: rawStatus) == .complete,
            let buffer = sampleBuffer.imageBuffer
        else { return }

        store.set(CapturedFrame(buffer: buffer, colorSpace: Self.colorSpace(of: buffer)), for: displayID)
        onFrame(displayID)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onError(error)
    }

    private static func colorSpace(of buffer: CVPixelBuffer) -> CGColorSpace? {
        if let space = CVImageBufferGetColorSpace(buffer)?.takeUnretainedValue() { return space }
        guard let attachments = CVBufferCopyAttachments(buffer, .shouldPropagate) else { return nil }
        return CVImageBufferCreateColorSpaceFromAttachments(attachments)?.takeRetainedValue()
    }
}
