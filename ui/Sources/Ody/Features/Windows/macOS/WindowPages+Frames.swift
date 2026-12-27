import AppKit
import ODK
import OdyIdentity

extension WindowPages {
    func keepFrame(of page: any Page, for content: ContentID) {
        guard presents(content) else { return }
        page.snapshot { [weak self] image in
            Task { @MainActor [weak self] in
                guard let self, awaits(content) else { return }
                if let image { placeholders[content] = image } else { keepFrameLater(of: page, for: content) }
            }
        }
    }

    func keepFrameLater(of page: any Page, for content: ContentID, attempts: Int = 2) {
        guard attempts > 0, placeholders[content] == nil, awaits(content) else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard let self, placeholders[content] == nil, awaits(content) else { return }
            page.snapshot { [weak self] image in
                guard let self, awaits(content) else { return }
                if let image {
                    placeholders[content] = image
                } else {
                    keepFrameLater(of: page, for: content, attempts: attempts - 1)
                }
            }
        }
    }
}
