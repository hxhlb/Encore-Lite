// iOS 17's names for handing a queue work that the compiler cannot check for safety.
import Dispatch
import Foundation

extension DispatchQueue {
    public func asyncUnsafe(group: DispatchGroup? = nil, qos: DispatchQoS = .unspecified, flags: DispatchWorkItemFlags = [], execute work: @escaping @convention(block) () -> Void) {
        let item = DispatchWorkItem(qos: qos, flags: flags, block: work)
        if let group { async(group: group, execute: item) } else { async(execute: item) }
    }
    public func asyncAfterUnsafe(deadline: DispatchTime, qos: DispatchQoS = .unspecified, flags: DispatchWorkItemFlags = [], execute work: @escaping @convention(block) () -> Void) {
        asyncAfter(deadline: deadline, execute: DispatchWorkItem(qos: qos, flags: flags, block: work))
    }
    public func asyncAfterUnsafe(wallDeadline: DispatchWallTime, qos: DispatchQoS = .unspecified, flags: DispatchWorkItemFlags = [], execute work: @escaping @convention(block) () -> Void) {
        asyncAfter(wallDeadline: wallDeadline, execute: DispatchWorkItem(qos: qos, flags: flags, block: work))
    }
}

extension DispatchQueue {
    /// Runs the work in its turn, on this thread if the queue is idle: what sync() does, apart from which thread that is.
    public func asyncAndWait<T>(execute work: () throws -> T) rethrows -> T { try sync(execute: work) }
    public func asyncAndWait<T>(flags: DispatchWorkItemFlags, execute work: () throws -> T) rethrows -> T { try sync(flags: flags, execute: work) }
}
