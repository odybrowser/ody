import Foundation
import ODK
import ODYCore

extension PageLifecycle {
    init(core: ODYPageLifecycle) {
        switch core {
        case .frozen: self = .frozen
        case .discarded: self = .discarded
        default: self = .active
        }
    }
}

extension LifecycleOutcome {
    init(core: ODYPageLifecycleOutcome, blocks: NSIndexSet?) {
        switch core {
        case .done: self = .done
        case .refused: self = .refused(Set((blocks ?? NSIndexSet()).compactMap(LifecycleBlock.init(rawValue:))))
        case .failed: self = .failed
        default: self = .unknown
        }
    }
}
