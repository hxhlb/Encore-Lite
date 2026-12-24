// Compile against the SDK's iOS 18 declarations, independently from the backport.
import Synchronization

// Keep this generic to exercise the protocol witness and its associated type.
@inline(never)
@_optimize(none)
func roundTrip<T: AtomicRepresentable>(_ value: consuming T) -> T {
    T.decodeAtomicRepresentation(T.encodeAtomicRepresentation(value))
}

final class Register {
    let count = Atomic<UInt64>(0)
    let latch = Atomic<Bool>(false)
    let mutex = Mutex<UInt64>(0)
}

@_cdecl("makeRegister")
public func makeRegister() -> UnsafeMutableRawPointer {
    Unmanaged.passRetained(Register()).toOpaque()
}

@_cdecl("exercise")
public func exercise(_ pointer: UnsafeMutableRawPointer) {
    let reg = Unmanaged<Register>.fromOpaque(pointer).takeUnretainedValue()
    for _ in 0..<10000 {
        reg.count.wrappingAdd(1, ordering: .relaxed)
        reg.mutex.withLock { $0 &+= 1 }
    }
}

@_cdecl("verify")
public func verify(_ pointer: UnsafeMutableRawPointer) -> Int32 {
    let reg = Unmanaged<Register>.fromOpaque(pointer).takeRetainedValue()
    guard roundTrip(UInt64.max) == UInt64.max,
          roundTrip(true), !roundTrip(false),
          MemoryLayout<Atomic<UInt64>>.stride == 8,
          MemoryLayout<Atomic<Bool>>.stride == 1,
          reg.count.load(ordering: .acquiring) == 40000,
          reg.mutex.withLock({ $0 }) == 40000,
          reg.count.exchange(9, ordering: .acquiringAndReleasing) == 40000,
          reg.count.load(ordering: .relaxed) == 9,
          !reg.latch.exchange(true, ordering: .sequentiallyConsistent),
          reg.latch.load(ordering: .relaxed) else { return 1 }
    return 0
}

// MARK: - Every kind of value

enum Phase: UInt8, AtomicRepresentable { case idle, running, done }
final class Shared {}
final class Everything {
    let i8 = Atomic<Int8>(-3), u8 = Atomic<UInt8>(3), i16 = Atomic<Int16>(-300), u16 = Atomic<UInt16>(300)
    let i32 = Atomic<Int32>(-70000), u32 = Atomic<UInt32>(70000), i64 = Atomic<Int64>(-5), u = Atomic<UInt>(5), i = Atomic<Int>(-1)
    let f16 = Atomic<Float16>(1.5), f = Atomic<Float>(2.5), d = Atomic<Double>(3.5)
    let phase = Atomic<Phase>(.idle), pair = Atomic<WordPair>(WordPair(first: 1, second: 2)), time = Atomic<Duration>(.seconds(3))
    let raw = Atomic<UnsafeRawPointer?>(nil), id = Atomic<ObjectIdentifier?>(nil), typed = Atomic<UnsafeMutablePointer<Int>?>(nil)
    let lazy = AtomicLazyReference<Shared>()
}

@_cdecl("exerciseAll")
public func exerciseAll() -> Int32 {
    let all = Everything(), one = Shared(), two = Shared()
    all.i8.wrappingAdd(-1, ordering: .relaxed); all.u8.wrappingAdd(255, ordering: .relaxed)
    all.i32.wrappingSubtract(1, ordering: .acquiringAndReleasing); all.u32.bitwiseXor(1, ordering: .relaxed)
    guard all.i8.load(ordering: .relaxed) == -4, all.u8.load(ordering: .relaxed) == 2, all.i16.load(ordering: .relaxed) == -300, all.u16.load(ordering: .relaxed) == 300 else { return 1 }
    guard all.i32.load(ordering: .relaxed) == -70001, all.u32.load(ordering: .relaxed) == 70001, all.i64.load(ordering: .relaxed) == -5, all.u.load(ordering: .relaxed) == 5, all.i.load(ordering: .relaxed) == -1 else { return 2 }
    guard all.f16.load(ordering: .relaxed) == 1.5, all.f.load(ordering: .relaxed) == 2.5, all.d.exchange(4, ordering: .relaxed) == 3.5 else { return 3 }
    guard all.phase.compareExchange(expected: .idle, desired: .running, ordering: .sequentiallyConsistent).exchanged, all.phase.load(ordering: .relaxed) == .running else { return 4 }
    let swap = all.pair.compareExchange(expected: WordPair(first: 1, second: 2), desired: WordPair(first: 9, second: 8), ordering: .acquiringAndReleasing)
    guard swap.exchanged, all.pair.load(ordering: .relaxed) == WordPair(first: 9, second: 8) else { return 5 }
    guard all.time.exchange(.milliseconds(1500), ordering: .relaxed) == .seconds(3), all.time.load(ordering: .relaxed) == .milliseconds(1500) else { return 6 }
    guard all.id.load(ordering: .relaxed) == nil, all.id.exchange(ObjectIdentifier(one), ordering: .relaxed) == nil, all.id.load(ordering: .relaxed) == ObjectIdentifier(one) else { return 7 }
    guard all.typed.load(ordering: .acquiring) == nil, all.raw.load(ordering: .acquiring) == nil else { return 8 }
    guard all.lazy.load() == nil, all.lazy.storeIfNil(one) === one, all.lazy.storeIfNil(two) === one, all.lazy.load() === one else { return 9 }
    // Through the witnesses, as generic code goes.
    guard roundTrip(Int32(-9)) == -9, roundTrip(UInt(7)) == 7, roundTrip(Double.pi) == .pi, roundTrip(Phase.done) == .done, roundTrip(Duration.seconds(-2)) == .seconds(-2),
          roundTrip(ObjectIdentifier(two)) == ObjectIdentifier(two), roundTrip(Optional(ObjectIdentifier(two))) == ObjectIdentifier(two),
          roundTrip(WordPair(first: 3, second: 4)) == WordPair(first: 3, second: 4), roundTrip(Float16(0.25)) == 0.25, roundTrip(Int16(-2)) == -2 else { return 10 }
    let bytes = UnsafeRawBufferPointer(start: UnsafeRawPointer(bitPattern: 64), count: 5)
    guard roundTrip(bytes).count == 5, roundTrip(bytes).baseAddress == bytes.baseAddress else { return 11 }
    var pairs = Set<WordPair>()
    for _ in 0..<2 { pairs.insert(WordPair(first: 1, second: 2)) }
    guard pairs.count == 1 else { return 12 }
    return 0
}
