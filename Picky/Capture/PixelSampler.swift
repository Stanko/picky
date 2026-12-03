import CoreGraphics
import CoreVideo

/// Copies an odd-sized square of pixels around a center pixel out of a BGRA
/// capture buffer. Pixels outside the buffer stay transparent.
enum PixelSampler {
    struct Sample {
        let image: CGImage
        /// Center pixel, 0–1, in the buffer's (display's) color space.
        let red: Double
        let green: Double
        let blue: Double
    }

    static func sample(
        _ buffer: CVPixelBuffer,
        centerX: Int,
        centerY: Int,
        count: Int,
        colorSpace: CGColorSpace
    ) -> Sample? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }

        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let width = CVPixelBufferGetWidth(buffer)
        let height = CVPixelBufferGetHeight(buffer)
        let srcRowBytes = CVPixelBufferGetBytesPerRow(buffer)

        let half = count / 2
        let dstRowBytes = count * 4
        var data = Data(count: dstRowBytes * count)

        let originX = centerX - half
        let originY = centerY - half
        let firstX = max(originX, 0)
        let lastX = min(originX + count, width)

        data.withUnsafeMutableBytes { dst in
            guard let dstBase = dst.baseAddress, firstX < lastX else { return }
            for row in 0..<count {
                let y = originY + row
                guard y >= 0, y < height else { continue }
                let src = base + y * srcRowBytes + firstX * 4
                let out = dstBase + row * dstRowBytes + (firstX - originX) * 4
                memcpy(out, src, (lastX - firstX) * 4)
            }
        }

        let centerOffset = half * dstRowBytes + half * 4
        let (blue, green, red) = data.withUnsafeBytes { bytes in
            (bytes[centerOffset], bytes[centerOffset + 1], bytes[centerOffset + 2])
        }

        guard let provider = CGDataProvider(data: data as CFData),
            let image = CGImage(
                width: count,
                height: count,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: dstRowBytes,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(
                    rawValue: CGBitmapInfo.byteOrder32Little.rawValue
                        | CGImageAlphaInfo.premultipliedFirst.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        else { return nil }

        return Sample(
            image: image,
            red: Double(red) / 255,
            green: Double(green) / 255,
            blue: Double(blue) / 255
        )
    }
}
