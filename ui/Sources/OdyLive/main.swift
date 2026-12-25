import Foundation
import ODKLive
import Ody

// The stub is its own product: this one never starts without Chromium, on a profile Chromium owns.
func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data("ody: \(reason)\n".utf8))
    exit(1)
}

AppEngine.run { directory in
    if AppEngine.environment("ENGINE") == "stub" {
        fail("ODY_ENGINE=stub is no longer read by the app; scripts/run.sh --stub builds the stub app")
    }
    let chromium = directory.appendingPathComponent("Chromium", isDirectory: true)
    guard let engine = ChromiumBrowserApplication.bundled(userDataDirectory: chromium) else {
        fail("no usable Chromium framework in \(Bundle.main.privateFrameworksPath ?? Bundle.main.bundlePath)")
    }
    return engine
}
