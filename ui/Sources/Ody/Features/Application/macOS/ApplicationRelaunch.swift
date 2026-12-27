import AppKit
import OdyApplication

@MainActor
enum ApplicationRelaunch {
    static func relaunch() {
        startHelper()
        NSApplication.shared.terminate(nil)
    }

    static func startHelper() {
        var open = ["open", "-n", Bundle.main.bundlePath]
        if let value = AppEngine.environment("DATA_DIRECTORY") { open += ["--env", "ODY_DATA_DIRECTORY=\(value)"] }
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments =
            [
                "-c",
                "while kill -0 \(ProcessInfo.processInfo.processIdentifier) 2>/dev/null; do sleep 0.1; done; exec \"$@\"",
                "sh",
            ]
            + open
        try? shell.run()
    }
}
