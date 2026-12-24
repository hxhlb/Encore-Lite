// TaskLocal.withValue without iOS 16's check that it is not inside the body of a task group: TaskLocalValues.c makes that work.
import Foundation

@_silgen_name("swift_task_localValuePush") private func push<Value>(_ key: UnsafeRawPointer, _ value: __owned Value)
@_silgen_name("swift_task_localValuePop") private func pop()

extension TaskLocal {
    private var key: UnsafeRawPointer { UnsafeRawPointer(Unmanaged.passUnretained(self).toOpaque()) }

    @_silgen_name("$ss9TaskLocalC9withValue_9operation4file4lineqd__x_qd__yKXESSSutKlF")
    public func encoreWithValue<R>(_ value: Value, operation: () throws -> R, file: String, line: UInt) rethrows -> R {
        push(key, value)
        defer { pop() }
        return try operation()
    }
    @_silgen_name("$ss9TaskLocalC9withValue_9operation4file4lineqd__x_qd__yYaKXESSSutYaKlF")
    public func encoreWithValue<R>(_ value: Value, operation: () async throws -> R, file: String, line: UInt) async rethrows -> R {
        push(key, value)
        defer { pop() }
        return try await operation()
    }
}
