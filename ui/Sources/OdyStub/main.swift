import ODKStub
import Ody

#if DEBUG
    AppEngine.engineControl = StubControls.perform
#endif
AppEngine.run(recovery: .stub) { StubBrowserApplication(directory: $0) }
