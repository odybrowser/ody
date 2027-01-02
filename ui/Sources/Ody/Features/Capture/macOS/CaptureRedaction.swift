import CoreImage

enum CaptureRedaction {
    private static let filters = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])

    static func pixelated(_ context: CGContext, block: Int) -> CGImage? {
        guard let data = context.data, block > 0, context.bitsPerPixel == 32 else { return nil }
        let width = context.width
        let height = context.height
        let row = context.bytesPerRow
        let pixels = data.bindMemory(to: UInt8.self, capacity: row * height)
        for top in stride(from: 0, to: height, by: block) {
            let bottom = min(top + block, height)
            for left in stride(from: 0, to: width, by: block) {
                let right = min(left + block, width)
                var sum = [0, 0, 0, 0]
                for y in top..<bottom {
                    for x in left..<right {
                        for channel in 0..<4 { sum[channel] += Int(pixels[y * row + x * 4 + channel]) }
                    }
                }
                let count = (bottom - top) * (right - left)
                let mean = sum.map { UInt8($0 / count) }
                for y in top..<bottom {
                    for x in left..<right {
                        for channel in 0..<4 { pixels[y * row + x * 4 + channel] = mean[channel] }
                    }
                }
            }
        }
        return context.makeImage()
    }

    static func blurred(_ context: CGContext, radius: CGFloat) -> CGImage? {
        guard let image = context.makeImage() else { return nil }
        let input = CIImage(cgImage: image, options: [.colorSpace: NSNull()])
        let output = input.clampedToExtent().applyingGaussianBlur(sigma: radius).cropped(to: input.extent)
        return filters.createCGImage(output, from: input.extent, format: .RGBA8, colorSpace: image.colorSpace)
    }
}
