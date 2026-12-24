import SwiftUI

// iOS 18's iteration over the subviews and sections of a view. iOS 16 hands out resolved subviews only inside a variadic view
// (GroupElementsOfContent in Subview.swift). ForEach(subviews:) needs them earlier, so there the view's structure is taken
// apart; a view with a body of its own counts as one subview. Sections are not told apart: everything is in one.

private protocol EncoreExpandable { func encoreParts(_ values: ContainerValues) -> [(AnyView, ContainerValues)] }
private protocol EncoreValueWriter { func encoreWrite(_ values: inout ContainerValues) }

@MainActor private func parts(_ view: Any, _ values: ContainerValues) -> [(AnyView, ContainerValues)] {
    if let group = view as? any EncoreExpandable { return group.encoreParts(values) }
    if view is EmptyView { return [] }
    guard let view = view as? any View else { return [] }
    if String(describing: type(of: view)).hasPrefix("TupleView<"), let tuple = Mirror(reflecting: view).children.first?.value {
        let children = Mirror(reflecting: tuple)
        if children.displayStyle == .tuple { return children.children.flatMap { parts($0.value, values) } }
        return parts(tuple, values)
    }
    return [(AnyView(view), values)]
}
extension ForEach: EncoreExpandable where Content: View {
    fileprivate func encoreParts(_ values: ContainerValues) -> [(AnyView, ContainerValues)] {
        data.flatMap { element in MainActor.assumeIsolated { parts(content(element), values) } }
    }
}
extension Group: EncoreExpandable where Content: View {
    fileprivate func encoreParts(_ values: ContainerValues) -> [(AnyView, ContainerValues)] {
        guard let content = Mirror(reflecting: self).children.first?.value else { return [] }
        return MainActor.assumeIsolated { parts(content, values) }
    }
}
extension Optional: EncoreExpandable where Wrapped: View {
    fileprivate func encoreParts(_ values: ContainerValues) -> [(AnyView, ContainerValues)] {
        guard let self else { return [] }
        return MainActor.assumeIsolated { parts(self, values) }
    }
}
extension _ConditionalContent: EncoreExpandable where TrueContent: View, FalseContent: View {
    fileprivate func encoreParts(_ values: ContainerValues) -> [(AnyView, ContainerValues)] {
        for storage in Mirror(reflecting: self).children {
            for branch in Mirror(reflecting: storage.value).children { return MainActor.assumeIsolated { parts(branch.value, values) } }
        }
        return []
    }
}
extension _ContainerValueWritingModifier: EncoreValueWriter {
    fileprivate func encoreWrite(_ values: inout ContainerValues) { values[keyPath: keyPath] = value }
}
extension ModifiedContent: EncoreExpandable where Content: View, Modifier: ViewModifier {
    fileprivate func encoreParts(_ values: ContainerValues) -> [(AnyView, ContainerValues)] {
        guard let writer = modifier as? any EncoreValueWriter else { return [(AnyView(self), values)] }
        var values = values
        writer.encoreWrite(&values)
        return MainActor.assumeIsolated { parts(content, values) }
    }
}

@MainActor private func subviews(of view: some View) -> [Subview] {
    parts(view, ContainerValues()).enumerated().map { Subview(index: $0.offset, content: $0.element.0, values: $0.element.1) }
}

public struct ForEachSubviewCollection<Content: View>: RandomAccessCollection {
    let elements: [Subview]
    public var startIndex: Int { 0 }
    public var endIndex: Int { elements.count }
    public subscript(index: Int) -> Subview { elements[index] }
}

public struct SectionConfiguration: Identifiable {
    public struct ID: Hashable { let index: Int }
    public let id: ID
    public let header: SubviewsCollection
    public let content: SubviewsCollection
    public let footer: SubviewsCollection
    public var containerValues: ContainerValues { ContainerValues() }
    init(_ content: SubviewsCollection) {
        id = ID(index: 0)
        header = SubviewsCollection([])
        self.content = content
        footer = SubviewsCollection([])
    }
}

public struct SectionCollection: RandomAccessCollection {
    let elements: [SectionConfiguration]
    public var startIndex: Int { 0 }
    public var endIndex: Int { elements.count }
    public subscript(index: Int) -> SectionConfiguration { elements[index] }
}

public struct ForEachSectionCollection<Content: View>: RandomAccessCollection {
    let elements: [SectionConfiguration]
    public var startIndex: Int { 0 }
    public var endIndex: Int { elements.count }
    public subscript(index: Int) -> SectionConfiguration { elements[index] }
}

public struct GroupSectionsOfContent<Sections: View, Content: View>: View {
    let base: Sections
    let transform: (SectionCollection) -> Content
    public var body: some View {
        GroupElementsOfContent(base: base) { transform(SectionCollection(elements: $0.isEmpty ? [] : [SectionConfiguration($0)])) }
    }
}

extension Group {
    public init<Base: View, Result: View>(sections view: Base, transform: @escaping (SectionCollection) -> Result)
        where Content == GroupSectionsOfContent<Base, Result> {
        self.init { GroupSectionsOfContent(base: view, transform: transform) }
    }
}
extension ForEach {
    public init<V: View>(subviews view: V, content: @escaping (Subview) -> Content)
        where Data == ForEachSubviewCollection<Content>, ID == Subview.ID, Content: View {
        self.init(ForEachSubviewCollection<Content>(elements: MainActor.assumeIsolated { subviews(of: view) }), id: \.id, content: content)
    }
    public init<V: View>(sections view: V, content: @escaping (SectionConfiguration) -> Content)
        where Data == ForEachSectionCollection<Content>, ID == SectionConfiguration.ID, Content: View {
        let all = MainActor.assumeIsolated { subviews(of: view) }
        self.init(ForEachSectionCollection<Content>(elements: all.isEmpty ? [] : [SectionConfiguration(SubviewsCollection(all))]), id: \.id, content: content)
    }
}
