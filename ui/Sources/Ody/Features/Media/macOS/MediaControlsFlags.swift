import Foundation

enum MediaControlsFlags {
    static var miniPlayerMarqueeTitleEnabled: Bool {
        UserDefaults.standard.bool(forKey: "miniPlayerMarqueeTitleEnabled")
    }

    static var mediaTrayForRecordingTabsEnabled: Bool {
        UserDefaults.standard.object(forKey: "mediaTrayForRecordingTabsEnabled") as? Bool ?? true
    }
}
