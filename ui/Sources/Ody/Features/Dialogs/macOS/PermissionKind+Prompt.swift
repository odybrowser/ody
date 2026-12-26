import ODK

extension PermissionKind {
    var promptName: String {
        switch self {
        case .ambientLogin: "ambient login"
        case .ar: "AR session"
        case .cameraPanTiltZoom: "camera pan and tilt"
        case .camera: "camera"
        case .capturedSurfaceControl: "captured surface control"
        case .clipboard: "clipboard"
        case .storageAccess, .quota: "storage"
        case .fileSystemAccess: "file system access"
        case .geolocation: "location"
        case .handTracking: "hand tracking"
        case .identityProvider: "identity provider"
        case .idleDetection: "idle detection"
        case .localFonts: "font access"
        case .localNetwork: "local network"
        case .loopbackNetwork: "loopback network"
        case .microphone: "microphone"
        case .midiSysex: "MIDI sysex"
        case .multipleDownloads: "automatic downloads"
        case .notifications: "notifications"
        case .keyboardLock: "keyboard lock"
        case .pointerLock: "pointer lock"
        case .protocolHandler: "protocol handlers"
        case .sensors: "sensors"
        case .vr: "VR session"
        case .webAppInstallation: "web app installation"
        case .windowManagement: "window management"
        }
    }

    var symbol: String {
        switch self {
        case .notifications: "bell.fill"
        case .geolocation: "location.fill"
        case .clipboard: "clipboard.fill"
        case .camera, .cameraPanTiltZoom: "camera.fill"
        case .microphone: "mic.fill"
        case .multipleDownloads: "arrow.down.circle.fill"
        case .midiSysex: "pianokeys"
        case .sensors: "sensor.fill"
        case .localFonts: "textformat"
        case .windowManagement: "macwindow.on.rectangle"
        default: "hand.raised.fill"
        }
    }
}
