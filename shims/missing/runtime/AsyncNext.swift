// AsyncIteratorProtocol.next(isolation:) (iOS 18) of the library's own sequences, which apps call by name. On iOS 16 the plain
// next() does the work; it hops to the sequence's own closures' actors by itself. `Failure` reads as `any Error` there (see
// ../../mobile/AssociatedWitness.c).

private func plainNext<I: AsyncIteratorProtocol, E: Error>(_ iterator: inout I, _: E.Type) async throws(E) -> I.Element? {
    do { return try await iterator.next() } catch { throw error as! E }
}

extension AsyncMapSequence.Iterator {
    @_silgen_name("$ss16AsyncMapSequenceV8IteratorV4next9isolationq_SgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> Transformed? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncFilterSequence.Iterator {
    @_silgen_name("$ss19AsyncFilterSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> Base.Element? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncPrefixSequence.Iterator {
    @_silgen_name("$ss19AsyncPrefixSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> Base.Element? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncFlatMapSequence.Iterator {
    @_silgen_name("$ss20AsyncFlatMapSequenceV8IteratorV4next9isolation7ElementQy_SgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> SegmentOfResult.Element? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncDropFirstSequence.Iterator {
    @_silgen_name("$ss22AsyncDropFirstSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> Base.Element? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncDropWhileSequence.Iterator {
    @_silgen_name("$ss22AsyncDropWhileSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> Base.Element? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncCompactMapSequence.Iterator {
    @_silgen_name("$ss23AsyncCompactMapSequenceV8IteratorV4next9isolationq_SgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> ElementOfResult? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncPrefixWhileSequence.Iterator {
    @_silgen_name("$ss24AsyncPrefixWhileSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYa7FailureQzYKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws(Base.Failure) -> Base.Element? { try await plainNext(&self, Base.Failure.self) }
}

extension AsyncThrowingMapSequence.Iterator {
    @_silgen_name("$ss24AsyncThrowingMapSequenceV8IteratorV4next9isolationq_SgScA_pSgYi_tYaKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws -> Transformed? { try await next() }
}

extension AsyncThrowingFilterSequence.Iterator {
    @_silgen_name("$ss27AsyncThrowingFilterSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYaKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws -> Base.Element? { try await next() }
}

extension AsyncThrowingFlatMapSequence.Iterator {
    @_silgen_name("$ss28AsyncThrowingFlatMapSequenceV8IteratorV4next9isolation7ElementQy_SgScA_pSgYi_tYaKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws -> SegmentOfResult.Element? { try await next() }
}

extension AsyncThrowingDropWhileSequence.Iterator {
    @_silgen_name("$ss30AsyncThrowingDropWhileSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYaKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws -> Base.Element? { try await next() }
}

extension AsyncThrowingCompactMapSequence.Iterator {
    @_silgen_name("$ss31AsyncThrowingCompactMapSequenceV8IteratorV4next9isolationq_SgScA_pSgYi_tYaKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws -> ElementOfResult? { try await next() }
}

extension AsyncThrowingPrefixWhileSequence.Iterator {
    @_silgen_name("$ss32AsyncThrowingPrefixWhileSequenceV8IteratorV4next9isolation7ElementQzSgScA_pSgYi_tYaKF")
    public mutating func encoreNext(isolation actor: isolated (any Actor)?) async throws -> Base.Element? { try await next() }
}
