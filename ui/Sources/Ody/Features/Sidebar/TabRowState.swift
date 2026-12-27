import OdyIdentity

package struct TabRowState: Equatable, Sendable {
    package enum CloseControl: Equatable, Sendable {
        case keepsPinned
        case archives
    }

    package enum Highlight: Equatable, Sendable {
        case capturing
        case developer
    }

    package var content: ContentID
    package var title: String
    package var savedTitle: String
    package var hasCustomTitle = false
    package var icon: String?
    package var subtitle: String?
    package var isPinned = false
    package var isCurrent = false
    package var isSelected = false
    package var isMultiSelected = false
    package var closeControl = CloseControl.archives
    package var hasPeek = false
    package var isAudible = false
    package var isMuted = false
    package var isRecording = false
    package var highlight: Highlight?
    package var canShare = false
    package var isInShownSpace = false
    package var allowsMenu = false
    package var allowsCardMenu = false
    package var wantsRename = false

    package init(content: ContentID, title: String, savedTitle: String) {
        self.content = content
        self.title = title
        self.savedTitle = savedTitle
    }
}
