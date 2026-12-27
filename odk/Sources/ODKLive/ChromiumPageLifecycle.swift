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
