// SwiftUI of iOS 16.1: a widget inside `if #available` in a WidgetBundle, whose type the bundle's may not name. Without it the bundle
// asked for the body of a widget without a type, and every widget extension built like that ended at launch.
//
// Module SwiftUI (module-abi-name).
import SwiftUI

public class LimitedAvailabilityConfigurationBase {
    func make(_ widget: _GraphValue<LimitedAvailabilityConfiguration>, _ inputs: _WidgetInputs) -> _WidgetOutputs { fatalError() }
}

private final class ConfigurationBox<Base: WidgetConfiguration>: LimitedAvailabilityConfigurationBase {
    let base: Base
    init(_ base: Base) { self.base = base }
    override func make(_ widget: _GraphValue<LimitedAvailabilityConfiguration>, _ inputs: _WidgetInputs) -> _WidgetOutputs {
        Base._makeWidgetConfiguration(widget: widget[\.[BoxContent<Base>()]], inputs: inputs)
    }
}

private struct BoxContent<Base: WidgetConfiguration>: Hashable {}

@frozen public struct LimitedAvailabilityConfiguration: WidgetConfiguration {
    @usableFromInline nonisolated(unsafe) var storage: LimitedAvailabilityConfigurationBase
    nonisolated init<Base: WidgetConfiguration>(_ base: Base) { storage = ConfigurationBox(base) }
    nonisolated fileprivate subscript<Base: WidgetConfiguration>(content: BoxContent<Base>) -> Base { (storage as! ConfigurationBox<Base>).base }

    // The type is only in the value. SwiftUI hands over the attribute that holds it, and AttributeGraph has it computed.
    nonisolated public static func _makeWidgetConfiguration(widget: _GraphValue<LimitedAvailabilityConfiguration>, inputs: _WidgetInputs) -> _WidgetOutputs {
        graphValue(widget).storage.make(widget, inputs)
    }
    public typealias Body = Never
    public var body: Never { fatalError() }
}

@_silgen_name("encore_graph_value") private func getValue(_ attribute: UInt32, _ type: Any.Type) -> UnsafeRawPointer      // Later.c

private func graphValue<Value>(_ value: _GraphValue<Value>) -> Value {
    precondition(MemoryLayout<_GraphValue<Value>>.size == 4)
    return getValue(unsafeBitCast(value, to: UInt32.self), Value.self).assumingMemoryBound(to: Value.self).pointee
}

@frozen public struct LimitedAvailabilityWidget: Widget {
    @usableFromInline var configuration: LimitedAvailabilityConfiguration
    nonisolated public init() { configuration = LimitedAvailabilityConfiguration(EmptyWidgetConfiguration()) }
    @MainActor public init<Base: Widget>(_ widget: Base) { configuration = LimitedAvailabilityConfiguration(widget.body) }
    public var body: some WidgetConfiguration { configuration }
}

// iOS 16.1 can change a font's design alone. Earlier the design is part of the font, and the text keeps the one it has.
extension View {
    public func fontDesign(_ design: Font.Design?) -> some View { self }
}
extension Text {
    public func fontDesign(_ design: Font.Design?) -> Text { self }
}
