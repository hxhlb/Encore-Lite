// UIContentUnavailableConfiguration (iOS 17): what a view controller shows when it has nothing to show. iOS 16 has the
// protocol for content configurations, so the configuration makes a view of its own like any other.
import UIKit

public struct UIContentUnavailableConfiguration: UIContentConfiguration, Hashable {
    public struct ImageProperties: Hashable {
        public var preferredSymbolConfiguration: UIImage.SymbolConfiguration? = .init(pointSize: 48)
        public var tintColor: UIColor? = .secondaryLabel
        public var cornerRadius: CGFloat = 0
        public var maximumSize: CGSize = .zero
        public var accessibilityIgnoresInvertColors = false
    }
    public struct TextProperties: Hashable {
        public var font: UIFont
        public var color: UIColor
        public var lineBreakMode: NSLineBreakMode = .byWordWrapping
        public var numberOfLines = 0
        public var adjustsFontSizeToFitWidth = false
        public var minimumScaleFactor: CGFloat = 0
        public var allowsDefaultTighteningForTruncation = false
    }
    public struct ButtonProperties: Hashable {
        public var primaryAction: UIAction?
        public var menu: UIMenu?
        public var isEnabled = true
        public var role: UIButton.Role = .normal
    }
    public enum Alignment: Hashable { case natural, center }

    public var image: UIImage?
    public var imageProperties = ImageProperties()
    public var text: String? { didSet { if text != nil { attributedText = nil } } }
    public var attributedText: NSAttributedString? { didSet { if attributedText != nil { text = nil } } }
    public var textProperties = TextProperties(font: .systemFont(ofSize: UIFont.preferredFont(forTextStyle: .title2).pointSize, weight: .bold), color: .label)
    public var secondaryText: String? { didSet { if secondaryText != nil { secondaryAttributedText = nil } } }
    public var secondaryAttributedText: NSAttributedString? { didSet { if secondaryAttributedText != nil { secondaryText = nil } } }
    public var secondaryTextProperties = TextProperties(font: .preferredFont(forTextStyle: .subheadline), color: .secondaryLabel)
    public var button: UIButton.Configuration = .plain()
    public var buttonProperties = ButtonProperties()
    public var secondaryButton: UIButton.Configuration = .plain()
    public var secondaryButtonProperties = ButtonProperties()
    public var alignment: Alignment = .center
    public var axesPreservingSuperviewLayoutMargins: UIAxis = .both
    public var directionalLayoutMargins = NSDirectionalEdgeInsets(top: 20, leading: 16, bottom: 20, trailing: 16)
    public var imageToTextPadding: CGFloat = 12
    public var textToSecondaryTextPadding: CGFloat = 6
    public var textToButtonPadding: CGFloat = 20
    public var buttonToSecondaryButtonPadding: CGFloat = 12
    public var background: UIBackgroundConfiguration = .clear()
    var isLoading = false
    public func hash(into hasher: inout Hasher) {
        hasher.combine(image)
        hasher.combine(text)
        hasher.combine(attributedText)
        hasher.combine(secondaryText)
        hasher.combine(secondaryAttributedText)
        hasher.combine(isLoading)
    }

    public static func empty() -> UIContentUnavailableConfiguration { UIContentUnavailableConfiguration() }
    public static func loading() -> UIContentUnavailableConfiguration {
        var made = UIContentUnavailableConfiguration()
        made.isLoading = true
        made.text = UIKitText.of("Loading…")
        made.textProperties = TextProperties(font: .preferredFont(forTextStyle: .subheadline), color: .secondaryLabel)
        return made
    }
    public static func search() -> UIContentUnavailableConfiguration {
        var made = UIContentUnavailableConfiguration()
        made.image = UIImage(systemName: "magnifyingglass")
        made.text = UIKitText.of("No Results")
        made.secondaryText = UIKitText.of("Check the spelling or try a new search.")
        return made
    }
    @MainActor public func makeContentView() -> any UIView & UIContentView { EncoreEmptyStateView(self) }
    public func updated(for state: any UIConfigurationState) -> UIContentUnavailableConfiguration {
        guard let query = (state as? UIContentUnavailableConfigurationState)?.searchText, !query.isEmpty, text == UIKitText.of("No Results") else { return self }
        var made = self
        made.text = "\(UIKitText.of("No Results")) “\(query)”"
        return made
    }
}
extension UIContentUnavailableConfiguration: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "UIContentUnavailableConfiguration(text: \(text ?? attributedText?.string ?? "nil"))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["text": text as Any, "secondaryText": secondaryText as Any, "image": image as Any]) }
}

/// Words that iOS 16 has a translation of, or else as they are.
private enum UIKitText {
    static func of(_ text: String) -> String { Bundle(for: UIView.self).localizedString(forKey: text, value: text, table: "Localizable") }
}

@objc(EncoreEmptyStateView) final class EncoreEmptyStateView: UIView, UIContentView {
    private var shown: UIContentUnavailableConfiguration
    var configuration: any UIContentConfiguration {
        get { shown }
        set { if let new = newValue as? UIContentUnavailableConfiguration, new != shown { shown = new; build() } }
    }
    private let stack = UIStackView()
    private var backgroundView: UIView?
    private var margins: [NSLayoutConstraint] = []

    init(_ configuration: UIContentUnavailableConfiguration) {
        shown = configuration
        super.init(frame: .zero)
        stack.axis = .vertical
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        let guide = safeAreaLayoutGuide, centre = stack.centerYAnchor.constraint(equalTo: guide.centerYAnchor)
        centre.priority = .defaultHigh
        margins = [stack.leadingAnchor.constraint(equalTo: guide.leadingAnchor), guide.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
                   stack.topAnchor.constraint(greaterThanOrEqualTo: guide.topAnchor), guide.bottomAnchor.constraint(greaterThanOrEqualTo: stack.bottomAnchor), centre]
        NSLayoutConstraint.activate(margins)
        build()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func label(_ text: String?, _ attributed: NSAttributedString?, _ look: UIContentUnavailableConfiguration.TextProperties, title: Bool) -> UILabel? {
        guard text?.isEmpty == false || attributed?.length ?? 0 > 0 else { return nil }
        let label = UILabel()
        label.font = look.font
        label.textColor = look.color
        label.lineBreakMode = look.lineBreakMode
        label.numberOfLines = look.numberOfLines
        label.adjustsFontSizeToFitWidth = look.adjustsFontSizeToFitWidth
        label.minimumScaleFactor = look.minimumScaleFactor
        label.allowsDefaultTighteningForTruncation = look.allowsDefaultTighteningForTruncation
        label.adjustsFontForContentSizeCategory = true
        label.textAlignment = shown.alignment == .center ? .center : .natural
        if let attributed { label.attributedText = attributed } else { label.text = text }
        if title { label.accessibilityTraits.insert(.header) }
        return label
    }
    private func button(_ look: UIButton.Configuration, _ does: UIContentUnavailableConfiguration.ButtonProperties) -> UIButton? {
        guard look.title?.isEmpty == false || look.attributedTitle != nil || look.image != nil else { return nil }
        let button = UIButton(configuration: look, primaryAction: nil)
        button.role = does.role
        button.isEnabled = does.isEnabled
        button.menu = does.menu
        if let action = does.primaryAction {
            // The configuration's title and picture count, not the action's.
            button.addAction(UIAction(identifier: action.identifier) { _ in _ = button.sendAction(action) }, for: .primaryActionTriggered)
        } else if does.menu != nil { button.showsMenuAsPrimaryAction = true }
        return button
    }
    private func build() {
        for view in stack.arrangedSubviews { view.removeFromSuperview() }
        stack.alignment = shown.alignment == .center ? .center : .leading
        let inset = shown.directionalLayoutMargins
        for (margin, value) in zip(margins, [inset.leading, inset.trailing, inset.top, inset.bottom]) { margin.constant = value }
        func add(_ view: UIView?, after space: CGFloat) {
            guard let view else { return }
            if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(space, after: last) }
            stack.addArrangedSubview(view)
        }
        if shown.isLoading {
            let spinner = UIActivityIndicatorView(style: .medium)
            spinner.startAnimating()
            add(spinner, after: 0)
        }
        if let image = shown.image {
            let look = shown.imageProperties, view = UIImageView(image: image)
            view.preferredSymbolConfiguration = look.preferredSymbolConfiguration
            view.tintColor = look.tintColor
            view.contentMode = .scaleAspectFit
            view.layer.cornerRadius = look.cornerRadius
            view.clipsToBounds = look.cornerRadius > 0
            view.accessibilityIgnoresInvertColors = look.accessibilityIgnoresInvertColors
            if look.maximumSize.width > 0 { view.widthAnchor.constraint(lessThanOrEqualToConstant: look.maximumSize.width).isActive = true }
            if look.maximumSize.height > 0 { view.heightAnchor.constraint(lessThanOrEqualToConstant: look.maximumSize.height).isActive = true }
            add(view, after: shown.imageToTextPadding)
        }
        let hasText = shown.text != nil || shown.attributedText != nil
        add(label(shown.text, shown.attributedText, shown.textProperties, title: true), after: shown.imageToTextPadding)
        add(label(shown.secondaryText, shown.secondaryAttributedText, shown.secondaryTextProperties, title: false), after: hasText ? shown.textToSecondaryTextPadding : shown.imageToTextPadding)
        add(button(shown.button, shown.buttonProperties), after: shown.textToButtonPadding)
        add(button(shown.secondaryButton, shown.secondaryButtonProperties), after: shown.buttonToSecondaryButtonPadding)
        backgroundView?.removeFromSuperview()
        backgroundView = nil
        if let color = shown.background.backgroundColor, color != .clear {
            let view = UIView(frame: bounds)
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.backgroundColor = color
            view.layer.cornerRadius = shown.background.cornerRadius
            insertSubview(view, at: 0)
            backgroundView = view
        }
    }
    // Touches outside of the buttons belong to what is behind, such as a list that can be pulled to refresh.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self || hit === stack ? nil : hit
    }
}

// MARK: The view controller's own

private let placedKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)
private final class Placed { let configuration: any UIContentConfiguration; let view: UIView & UIContentView
    init(_ configuration: any UIContentConfiguration, _ view: UIView & UIContentView) { self.configuration = configuration; self.view = view } }

extension UIViewController {
    @MainActor public var contentUnavailableConfiguration: (any UIContentConfiguration)? {
        get { (objc_getAssociatedObject(self, placedKey) as? Placed)?.configuration }
        set(config) {
            let placed = objc_getAssociatedObject(self, placedKey) as? Placed
            guard let config else {
                placed?.view.removeFromSuperview()
                objc_setAssociatedObject(self, placedKey, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                return
            }
            let current = config.updated(for: UIContentUnavailableConfigurationState(of: self))
            if let placed, type(of: placed.configuration) == type(of: config) {
                placed.view.configuration = current
                objc_setAssociatedObject(self, placedKey, Placed(config, placed.view), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
                return
            }
            placed?.view.removeFromSuperview()
            let made = current.makeContentView()
            objc_setAssociatedObject(self, placedKey, Placed(config, made), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
            made.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(made)
            // In a list the view must not scroll away with the rows.
            let edges: UILayoutGuide? = (view as? UIScrollView)?.frameLayoutGuide
            NSLayoutConstraint.activate([
                made.topAnchor.constraint(equalTo: edges?.topAnchor ?? view.topAnchor), made.bottomAnchor.constraint(equalTo: edges?.bottomAnchor ?? view.bottomAnchor),
                made.leadingAnchor.constraint(equalTo: edges?.leadingAnchor ?? view.leadingAnchor), made.trailingAnchor.constraint(equalTo: edges?.trailingAnchor ?? view.trailingAnchor),
            ])
        }
    }
}

public struct UIContentUnavailableConfigurationState: UIConfigurationState, Hashable {
    public var traitCollection: UITraitCollection
    public var searchText: String?
    private var custom: [UIConfigurationStateCustomKey: AnyHashable] = [:]
    public init(traitCollection: UITraitCollection) { self.traitCollection = traitCollection }
    @MainActor init(of controller: UIViewController) {
        traitCollection = controller.traitCollection
        searchText = controller.navigationItem.searchController.flatMap { $0.isActive ? $0.searchBar.text : nil }
    }
    public subscript(key: UIConfigurationStateCustomKey) -> AnyHashable? { get { custom[key] } set { custom[key] = newValue } }
}
extension UIContentUnavailableConfigurationState: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "UIContentUnavailableConfigurationState(searchText: \(searchText ?? "nil"))" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: ["searchText": searchText as Any]) }
}
/// The object UIKit passes to `updateContentUnavailableConfiguration(using:)`, which Swift apps override (EmptyStates.m).
extension UIContentUnavailableConfigurationState: _ObjectiveCBridgeable {
    public typealias _ObjectiveCType = __UIContentUnavailableConfigurationState
    public func _bridgeToObjectiveC() -> __UIContentUnavailableConfigurationState {
        let object = __UIContentUnavailableConfigurationState(traitCollection: traitCollection)
        object.searchText = searchText
        return object
    }
    public static func _forceBridgeFromObjectiveC(_ input: __UIContentUnavailableConfigurationState, result: inout UIContentUnavailableConfigurationState?) {
        result = _unconditionallyBridgeFromObjectiveC(input)
    }
    public static func _conditionallyBridgeFromObjectiveC(_ input: __UIContentUnavailableConfigurationState, result: inout UIContentUnavailableConfigurationState?) -> Bool {
        result = _unconditionallyBridgeFromObjectiveC(input)
        return true
    }
    public static func _unconditionallyBridgeFromObjectiveC(_ source: __UIContentUnavailableConfigurationState?) -> UIContentUnavailableConfigurationState {
        var made = UIContentUnavailableConfigurationState(traitCollection: source?.traitCollection ?? .current)
        made.searchText = source?.searchText
        return made
    }
}

extension UIContentUnavailableView {
    private var content: EncoreEmptyStateView? { subviews.lazy.compactMap { $0 as? EncoreEmptyStateView }.first }
    @MainActor public convenience init(configuration: UIContentUnavailableConfiguration) {
        self.init(frame: .zero)
        show(configuration)
    }
    @MainActor public var configuration: any UIContentConfiguration {
        get { content?.configuration ?? UIContentUnavailableConfiguration.empty() }
        set(config) { if let config = config as? UIContentUnavailableConfiguration { show(config) } }
    }
    @MainActor public func supports(_ configuration: any UIContentConfiguration) -> Bool { configuration is UIContentUnavailableConfiguration }
    @MainActor private func show(_ configuration: UIContentUnavailableConfiguration) {
        if let content { content.configuration = configuration; return }
        let view = EncoreEmptyStateView(configuration)
        view.frame = bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(view)
    }
}

@_cdecl("encoreUpdateEmptyState") public func updateEmptyState(_ controller: UnsafeRawPointer) {
    MainActor.assumeIsolated {
        let controller = Unmanaged<UIViewController>.fromOpaque(controller).takeUnretainedValue()
        let update = NSSelectorFromString("updateContentUnavailableConfigurationUsingState:")
        controller.perform(update, with: UIContentUnavailableConfigurationState(of: controller)._bridgeToObjectiveC())
    }
}
