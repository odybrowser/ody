import Foundation
import ODKLive
import Ody

AppEngine.run(recovery: .live) { directory in
    // The stub is its own product: this one never starts without Chromium, on a profile Chromium owns.
    if AppEngine.environment("ENGINE") == "stub" {
        let reason =
            "ODY_ENGINE=stub asks for the stub engine, which this app does not have; "
            + "scripts/run.sh --stub builds the stub app"
        FileHandle.standardError.write(Data("ody: \(reason)\n".utf8))
        exit(1)
    }
    return ChromiumBrowserApplication(
        userDataDirectory: directory.appendingPathComponent("Chromium", isDirectory: true))
}
