import AppKit

@MainActor
enum FolderIconImages {
    private static var iconCache: [String: CGImage] = [:]

    static let ellipsis: CGImage? = {
        let config = NSImage.SymbolConfiguration(pointSize: 10, weight: .heavy)
        guard
            let symbol = NSImage(systemSymbolName: "ellipsis", accessibilityDescription: nil)?
                .withSymbolConfiguration(config)
        else { return nil }
        return renderMask(from: symbol, size: CGSize(width: 13, height: 13))
    }()

    static func custom(for icon: String) -> CGImage? {
        if let cached = iconCache[icon] { return cached }
        let image: CGImage?
        if icon == "github", let url = Bundle.module.url(forResource: "mark-github", withExtension: "svg"),
            let mark = NSImage(contentsOf: url)
        {
            image = renderMask(from: mark, size: CGSize(width: 16, height: 16))
        } else if icon.allSatisfy(\.isASCII) {
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
            if let symbol = NSImage(systemSymbolName: icon, accessibilityDescription: nil)?
                .withSymbolConfiguration(config)
            {
                image = renderMask(from: symbol, size: CGSize(width: 16, height: 16))
            } else {
                image = nil
            }
        } else {
            let size = CGSize(width: 16, height: 16)
            let rendered = NSImage(size: size, flipped: false) { rect in
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 13),
                    .foregroundColor: NSColor.black,
                ]
                let text = NSAttributedString(string: icon, attributes: attrs)
                let textSize = text.size()
                text.draw(
                    at: NSPoint(x: (rect.width - textSize.width) / 2, y: (rect.height - textSize.height) / 2))
                return true
            }
            image = rendered.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
        if let image { iconCache[icon] = image }
        return image
    }

    private static func renderMask(from image: NSImage, size: CGSize) -> CGImage? {
        let rendered = NSImage(size: size, flipped: false) { rect in
            let aspect = image.size.height > 0 ? image.size.width / image.size.height : 1
            let drawSize =
                aspect >= 1
                ? CGSize(width: rect.width, height: rect.width / aspect)
                : CGSize(width: rect.height * aspect, height: rect.height)
            let target = CGRect(
                x: (rect.width - drawSize.width) / 2, y: (rect.height - drawSize.height) / 2, width: drawSize.width,
                height: drawSize.height)
            image.draw(in: target)
            return true
        }
        return rendered.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}
