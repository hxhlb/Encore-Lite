// CLMonitor (iOS 17): places and beacons watched by name, on iOS 16's region monitoring. What a monitor watches is kept in a file, so
// that a later launch finds it again; iOS itself goes on watching the regions meanwhile and starts the app for them.
import Foundation

public protocol CLCondition: Codable, Sendable {}

public actor CLMonitor {
    public struct CircularGeographicCondition: CLCondition, Sendable {
        public let center: CLLocationCoordinate2D
        public let radius: CLLocationDistance
        public init(center: CLLocationCoordinate2D, radius: CLLocationDistance) { (self.center, self.radius) = (center, radius) }
        private enum CodingKeys: String, CodingKey { case latitude, longitude, radius }
        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.init(center: CLLocationCoordinate2D(latitude: try c.decode(Double.self, forKey: .latitude), longitude: try c.decode(Double.self, forKey: .longitude)), radius: try c.decode(Double.self, forKey: .radius))
        }
        public func encode(to encoder: any Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(center.latitude, forKey: .latitude); try c.encode(center.longitude, forKey: .longitude); try c.encode(radius, forKey: .radius)
        }
    }
    public struct Event: @unchecked Sendable {
        public typealias State = __CLMonitoringState
        public let refinement: (any CLCondition)?
        public let identifier: String
        public let state: State
        public let date: Date
        var authorization = CLAuthorizationStatus.notDetermined, isAccurate = true, isUnsupported = false, isTooMany = false
        public var authorizationDenied: Bool { authorization == .denied }
        public var authorizationDeniedGlobally: Bool { authorization == .denied && !CLLocationManager.locationServicesEnabled() }
        public var authorizationRestricted: Bool { authorization == .restricted }
        public var insufficientlyInUse: Bool { false }
        public var accuracyLimited: Bool { !isAccurate }
        public var conditionUnsupported: Bool { isUnsupported }
        public var conditionLimitExceeded: Bool { isTooMany }
        public var persistenceUnavailable: Bool { false }
        public var serviceSessionRequired: Bool { false }
        public var authorizationRequestInProgress: Bool { authorization == .notDetermined }
    }
    public struct Record: Sendable {
        public let lastEvent: CLMonitor.Event
        public let condition: any CLCondition
    }
    public struct Events: AsyncSequence, Sendable {
        public typealias Element = CLMonitor.Event
        let source: MonitorEvents
        public struct Iterator: AsyncIteratorProtocol {
            var base: AsyncStream<CLMonitor.Event>.Iterator
            public mutating func next() async throws -> CLMonitor.Event? { await base.next() }
        }
        public func makeAsyncIterator() -> Iterator { Iterator(base: source.stream().makeAsyncIterator()) }
    }

    /// One monitor of a name serves all that ask for it.
    let core: MonitorCore
    public let events: Events
    public init(_ name: String) async {
        core = await MonitorCore.named(name)
        events = Events(source: core.events)
    }
    public var identifiers: [String] { core.identifiers }
    public func add(_ Condition: any CLCondition, identifier: String) { core.add(Condition, identifier, nil) }
    public func add(_ condition: any CLCondition, identifier: String, assuming state: CLMonitor.Event.State) { core.add(condition, identifier, state) }
    public func remove(_ identifier: String) { core.remove(identifier) }
    public func record(for identifier: String) -> Record? { core.record(identifier) }
}

extension CLMonitor {
    /// iOS 16 has no way to watch an altitude; such a condition is reported as unsupported.
    public struct MinimumAltitudeCondition: CLCondition, Codable, Sendable {
        public let altitude: Double
        public init(altitude: Double) { self.altitude = altitude }
    }
    public struct BeaconIdentityCondition: CLCondition, Sendable {
        public let uuid: UUID
        public let major: UInt16?
        public let minor: UInt16?
        public init(uuid: UUID) { (self.uuid, major, minor) = (uuid, nil, nil) }
        public init(uuid: UUID, major: UInt16) { (self.uuid, self.major, minor) = (uuid, major, nil) }
        public init(uuid: UUID, major: UInt16, minor: UInt16) { (self.uuid, self.major, self.minor) = (uuid, major, minor) }
    }
}

final class MonitorEvents: @unchecked Sendable {
    private let lock = NSLock()
    private var listeners: [UUID: AsyncStream<CLMonitor.Event>.Continuation] = [:], waiting: [CLMonitor.Event] = []
    func send(_ event: CLMonitor.Event) {
        lock.lock()
        defer { lock.unlock() }
        if listeners.isEmpty { waiting = (waiting + [event]).suffix(100) } else { listeners.values.forEach { $0.yield(event) } }
    }
    func stream() -> AsyncStream<CLMonitor.Event> {
        AsyncStream { continuation in
            let id = UUID()
            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                lock.lock()
                listeners[id] = nil
                lock.unlock()
            }
            lock.lock()
            waiting.forEach { continuation.yield($0) }
            waiting = []
            listeners[id] = continuation
            lock.unlock()
        }
    }
}

final class MonitorCore: NSObject, CLLocationManagerDelegate, @unchecked Sendable {
    private struct Saved: Codable {
        var circle: CLMonitor.CircularGeographicCondition?, beacon: CLMonitor.BeaconIdentityCondition?, altitude: CLMonitor.MinimumAltitudeCondition?
        var state: UInt, date: Date
        var condition: (any CLCondition)? { circle ?? beacon ?? altitude }
    }
    private static let gate = NSLock()
    private static var known: [String: MonitorCore] = [:]
    static func named(_ name: String) async -> MonitorCore {
        await MainActor.run {
            gate.lock()
            defer { gate.unlock() }
            if let found = known[name] { return found }
            let made = MonitorCore(name)
            known[name] = made
            return made
        }
    }

    private static let unmonitored = CLMonitor.Event.State(rawValue: 3)!      // named since iOS 17.2
    let events = MonitorEvents()
    private let name: String, manager = CLLocationManager(), lock = NSLock()
    private var saved: [String: Saved] = [:]
    private var file: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("CLMonitor-" + name.addingPercentEncoding(withAllowedCharacters: .alphanumerics)! + ".json")
    }
    private var prefix: String { "CLMonitor." + name + "." }

    @MainActor private init(_ name: String) {
        self.name = name
        super.init()
        if let data = try? Data(contentsOf: file), let found = try? JSONDecoder().decode([String: Saved].self, from: data) { saved = found }
        manager.delegate = self
        for (identifier, one) in saved { if let region = region(one, identifier) { manager.startMonitoring(for: region); manager.requestState(for: region) } }
    }
    private func region(_ one: Saved, _ identifier: String) -> CLRegion? {
        if let circle = one.circle, CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) {
            return CLCircularRegion(center: circle.center, radius: Swift.min(circle.radius, manager.maximumRegionMonitoringDistance), identifier: prefix + identifier)
        }
        if let beacon = one.beacon, CLLocationManager.isMonitoringAvailable(for: CLBeaconRegion.self) {
            if let major = beacon.major, let minor = beacon.minor { return CLBeaconRegion(uuid: beacon.uuid, major: major, minor: minor, identifier: prefix + identifier) }
            if let major = beacon.major { return CLBeaconRegion(uuid: beacon.uuid, major: major, identifier: prefix + identifier) }
            return CLBeaconRegion(uuid: beacon.uuid, identifier: prefix + identifier)
        }
        return nil
    }
    private func keep() {
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(saved).write(to: file)
    }

    var identifiers: [String] { lock.lock(); defer { lock.unlock() }; return saved.keys.sorted() }
    func record(_ identifier: String) -> CLMonitor.Record? {
        lock.lock()
        defer { lock.unlock() }
        guard let one = saved[identifier], let condition = one.condition else { return nil }
        return CLMonitor.Record(lastEvent: event(identifier, CLMonitor.Event.State(rawValue: one.state) ?? .unknown, one.date), condition: condition)
    }
    func add(_ condition: any CLCondition, _ identifier: String, _ state: CLMonitor.Event.State?) {
        let one = Saved(circle: condition as? CLMonitor.CircularGeographicCondition, beacon: condition as? CLMonitor.BeaconIdentityCondition, altitude: condition as? CLMonitor.MinimumAltitudeCondition,
                        state: (state ?? .unknown).rawValue, date: Date())
        lock.lock()
        saved[identifier] = one
        keep()
        lock.unlock()
        DispatchQueue.main.async { [self] in
            guard let region = region(one, identifier) else {
                var event = event(identifier, Self.unmonitored)
                event.isUnsupported = true
                return events.send(event)
            }
            manager.startMonitoring(for: region)
            manager.requestState(for: region)
        }
    }
    func remove(_ identifier: String) {
        lock.lock()
        let had = saved.removeValue(forKey: identifier) != nil
        keep()
        lock.unlock()
        guard had else { return }
        DispatchQueue.main.async { [self] in
            for region in manager.monitoredRegions where region.identifier == prefix + identifier { manager.stopMonitoring(for: region) }
            events.send(event(identifier, Self.unmonitored))
        }
    }
    private func event(_ identifier: String, _ state: CLMonitor.Event.State, _ date: Date = Date()) -> CLMonitor.Event {
        CLMonitor.Event(refinement: nil, identifier: identifier, state: state, date: date, authorization: manager.authorizationStatus, isAccurate: manager.accuracyAuthorization == .fullAccuracy)
    }
    private func turned(_ region: CLRegion, _ state: CLMonitor.Event.State) {
        guard region.identifier.hasPrefix(prefix) else { return }
        let identifier = String(region.identifier.dropFirst(prefix.count))
        lock.lock()
        guard var one = saved[identifier], one.state != state.rawValue else { lock.unlock(); return }
        (one.state, one.date) = (state.rawValue, Date())
        saved[identifier] = one
        keep()
        lock.unlock()
        events.send(event(identifier, state, one.date))
    }
    func locationManager(_ manager: CLLocationManager, didDetermineState state: CLRegionState, for region: CLRegion) {
        if state != .unknown { turned(region, state == .inside ? .satisfied : .unsatisfied) }
    }
    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) { turned(region, .satisfied) }
    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) { turned(region, .unsatisfied) }
    func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: any Error) {
        guard let region, region.identifier.hasPrefix(prefix) else { return }
        var event = event(String(region.identifier.dropFirst(prefix.count)), .unknown)
        event.isTooMany = (error as? CLError)?.code == .regionMonitoringFailure
        events.send(event)
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        for region in manager.monitoredRegions where region.identifier.hasPrefix(prefix) { manager.requestState(for: region) }
    }
}
