import ODKStub
import Ody

AppEngine.run(recovery: .stub) { StubBrowserApplication(directory: $0) }
