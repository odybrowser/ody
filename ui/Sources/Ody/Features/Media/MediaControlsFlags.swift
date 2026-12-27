import Foundation

package enum MediaControlsFlags {
    package static var miniPlayerMarqueeTitleEnabled: Bool {
        UserDefaults.standard.bool(forKey: "miniPlayerMarqueeTitleEnabled")
    }

    package static var mediaTrayForRecordingTabsEnabled: Bool {
        UserDefaults.standard.object(forKey: "mediaTrayForRecordingTabsEnabled") as? Bool ?? true
    }
}
