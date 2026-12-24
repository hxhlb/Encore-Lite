import SwiftUI
import UIKit

// What iOS 17 and 18 added to searching: whether the search field is open and whether it is typed in can be read and set. iOS 16 opens a
// search when it is tapped and can only be told to end it, so the rest is asked of UIKit's search controller, which SwiftUI uses.
private struct SearchActivity: View {
    @Binding var presented: Bool
    @Environment(\.isSearching) private var active
    @Environment(\.dismissSearch) private var dismissSearch

    var body: some View {
        SearchDriver(open: presented && !active, focus: nil).onChange(of: active) { value in
            if presented != value { presented = value }
        }.onChange(of: presented) { value in
            if !value && active { dismissSearch() }
        }
    }
}

/// Finds the search controller of the screen it is on. Bound to a focus value it also stands for the search field: SwiftUI gives it the
/// keyboard and asks it whether it has it, and it passes both on.
private struct SearchDriver: UIViewRepresentable {
    let open: Bool, focus: Binding<Bool>?

    func makeUIView(context: Context) -> SearchFinder { SearchFinder() }
    func updateUIView(_ view: SearchFinder, context: Context) {
        view.focus = focus
        view.apply(open: open)
    }
}
private final class SearchFinder: UIView {
    var focus: Binding<Bool>?
    private var open = false, tries = 0, observers: [NSObjectProtocol] = [], wants = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        for (name, value) in [(UITextField.textDidBeginEditingNotification, true), (UITextField.textDidEndEditingNotification, false)] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
                guard let self, focus != nil, let field = note.object as? UITextField, field === self.controller?.searchBar.searchTextField else { return }
                wants = false
                // At the end of editing the field still has the keyboard, and SwiftUI would take it away once more later.
                if value { tell(self) } else { DispatchQueue.main.async { if !self.isFirstResponder { self.tell(nil) } } }
            })
        }
    }
    required init?(coder: NSCoder) { nil }
    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    override var canBecomeFirstResponder: Bool { focus != nil }
    private var isTyping: Bool { controller?.searchBar.searchTextField.isFirstResponder == true }
    override var isFirstResponder: Bool { super.isFirstResponder || focus != nil && (wants || isTyping) }
    override func becomeFirstResponder() -> Bool {
        guard focus != nil else { return false }
        if isTyping { return true }
        (wants, tries) = (true, 0)
        // It has the keyboard for a moment, by which SwiftUI knows that the focus went where it was sent.
        _ = super.becomeFirstResponder()
        act()
        return true
    }
    override func resignFirstResponder() -> Bool {
        if super.isFirstResponder { return super.resignFirstResponder() }
        wants = false
        return controller?.searchBar.resignFirstResponder() ?? true
    }

    /// UIKit tells the SwiftUI view around a view who has the keyboard now, in this way. It is told that this one has it for as long as
    /// the search field does.
    private func tell(_ responder: UIResponder?) {
        let told = NSSelectorFromString("_didChangeToFirstResponder:")
        var view = superview
        while let found = view {
            if found.responds(to: told), class_getInstanceMethod(type(of: found), told) != class_getInstanceMethod(UIView.self, told) {
                found.perform(told, with: responder)
                return
            }
            view = found.superview
        }
    }

    /// The one of the screen the view is in; or, when searching is asked for around a whole navigation view, of a screen in that.
    private var controller: UISearchController? {
        var next: UIResponder? = self, last: UIViewController?
        while let responder = next {
            if let screen = responder as? UIViewController {
                if let found = screen.navigationItem.searchController { return found }
                last = last ?? screen
                if screen is UINavigationController { break }
            }
            next = responder.next
        }
        func inside(_ screen: UIViewController, _ depth: Int) -> UISearchController? {
            if let found = screen.navigationItem.searchController { return found }
            return depth > 6 ? nil : screen.children.reversed().lazy.compactMap { inside($0, depth + 1) }.first
        }
        return last.flatMap { inside($0, 0) }
    }

    func apply(open: Bool) {
        let opens = open && !self.open
        self.open = open
        guard opens else { return }
        tries = 0
        act()
    }
    private func act() {
        guard window != nil, let controller, controller.searchBar.window != nil || controller.viewIfLoaded != nil else {
            // The bar is made after the view that asks for it.
            tries += 1
            if tries < 20 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in self?.act() } } else if wants {
                wants = false
                _ = super.resignFirstResponder()
            }
            return
        }
        DispatchQueue.main.async {
            if !controller.isActive { controller.isActive = true }
            DispatchQueue.main.async { controller.searchBar.becomeFirstResponder() }
        }
    }
}

extension View {
    nonisolated private func encorePresented(_ isPresented: Binding<Bool>) -> some View {
        background { SearchActivity(presented: isPresented).allowsHitTesting(false).accessibilityHidden(true) }
    }

    nonisolated public func searchFocused(_ binding: FocusState<Bool>.Binding) -> some View {
        background { SearchDriver(open: false, focus: Binding { binding.wrappedValue } set: { binding.wrappedValue = $0 }).focused(binding).allowsHitTesting(false).accessibilityHidden(true) }
    }
    nonisolated public func searchFocused<V: Hashable>(_ binding: FocusState<V>.Binding, equals value: V) -> some View {
        background {
            SearchDriver(open: false, focus: Binding { binding.wrappedValue == value } set: { isOn in
                if isOn { binding.wrappedValue = value } else if binding.wrappedValue == value, let none = Optional<Any>.none as? V { binding.wrappedValue = none }
            }).focused(binding, equals: value).allowsHitTesting(false).accessibilityHidden(true)
        }
    }

    nonisolated public func searchable(text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil) -> some View {
        encorePresented(isPresented).searchable(text: text, placement: placement, prompt: prompt)
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil, @ViewBuilder token: @escaping (C.Element) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: tokens, placement: placement, prompt: prompt, token: token)
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil, @ViewBuilder token: @escaping (Binding<C.Element>) -> T) -> some View where C.Element: Identifiable {
        searchable(text: text, tokens: editableTokens, placement: placement, prompt: prompt) { token(encoreElement(editableTokens, $0)) }
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil, @ViewBuilder token: @escaping (Binding<C.Element>) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: editableTokens, placement: placement, prompt: prompt) { token(encoreElement(editableTokens, $0)) }
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection & MutableCollection, T: View>(text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil, @ViewBuilder token: @escaping (C.Element) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: tokens, suggestedTokens: suggestedTokens, placement: placement, prompt: prompt, token: token)
    }
    nonisolated public func searchable(text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey) -> some View {
        encorePresented(isPresented).searchable(text: text, placement: placement, prompt: Text(prompt))
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey, @ViewBuilder token: @escaping (C.Element) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: tokens, placement: placement, prompt: Text(prompt), token: token)
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey, @ViewBuilder token: @escaping (Binding<C.Element>) -> T) -> some View where C.Element: Identifiable {
        searchable(text: text, tokens: editableTokens, placement: placement, prompt: Text(prompt)) { token(encoreElement(editableTokens, $0)) }
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey, @ViewBuilder token: @escaping (Binding<C.Element>) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: editableTokens, placement: placement, prompt: Text(prompt)) { token(encoreElement(editableTokens, $0)) }
    }
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection & MutableCollection, T: View>(text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: LocalizedStringKey, @ViewBuilder token: @escaping (C.Element) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: tokens, suggestedTokens: suggestedTokens, placement: placement, prompt: Text(prompt), token: token)
    }
    @_disfavoredOverload nonisolated public func searchable<P: StringProtocol>(text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: P) -> some View {
        encorePresented(isPresented).searchable(text: text, placement: placement, prompt: Text(prompt))
    }
    @_disfavoredOverload nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, P: StringProtocol>(text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: P, @ViewBuilder token: @escaping (C.Element) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: tokens, placement: placement, prompt: Text(prompt), token: token)
    }
    @_disfavoredOverload nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, P: StringProtocol>(text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic, prompt: P, @ViewBuilder token: @escaping (Binding<C.Element>) -> T) -> some View where C.Element: Identifiable {
        searchable(text: text, tokens: editableTokens, placement: placement, prompt: Text(prompt)) { token(encoreElement(editableTokens, $0)) }
    }
    @_disfavoredOverload nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, P: StringProtocol>(text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: P, @ViewBuilder token: @escaping (Binding<C.Element>) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: editableTokens, placement: placement, prompt: Text(prompt)) { token(encoreElement(editableTokens, $0)) }
    }
    @_disfavoredOverload nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection & MutableCollection, T: View, P: StringProtocol>(text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: P, @ViewBuilder token: @escaping (C.Element) -> T) -> some View where C.Element: Identifiable {
        encorePresented(isPresented).searchable(text: text, tokens: tokens, suggestedTokens: suggestedTokens, placement: placement, prompt: Text(prompt), token: token)
    }
}

nonisolated private func encoreElement<C: RandomAccessCollection & RangeReplaceableCollection>(_ list: Binding<C>, _ element: C.Element) -> Binding<C.Element> where C.Element: Identifiable {
    Binding { list.wrappedValue.first { $0.id == element.id } ?? element } set: { new in
        var all = list.wrappedValue
        guard let at = all.firstIndex(where: { $0.id == element.id }) else { return }
        all.replaceSubrange(at..<all.index(after: at), with: CollectionOfOne(new))
        list.wrappedValue = all
    }
}
