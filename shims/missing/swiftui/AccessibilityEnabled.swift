// The iOS 18 forms of the accessibility modifiers with `isEnabled`, on iOS 16's own. Their result is built in the caller's
// memory, so leaving them unanswered hands the caller garbage (Claude crashed copying its first button's label).
import SwiftUI

extension View {
    // Attaches nothing, with the same type as the modifiers.
    private var encoreUnchanged: ModifiedContent<Self, AccessibilityAttachmentModifier> { accessibilityAddTraits([]) }

    @_silgen_name("$s7SwiftUI4ViewPAAE17accessibilityHint_9isEnabledAA15ModifiedContentVyxAA31AccessibilityAttachmentModifierVGAA4TextV_SbtF")
    public func encoreHint(_ hint: Text, isEnabled: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        isEnabled ? accessibilityHint(hint) : encoreUnchanged
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE24accessibilityInputLabels_9isEnabledAA15ModifiedContentVyxAA31AccessibilityAttachmentModifierVGSayAA4TextVG_SbtF")
    public func encoreInputLabels(_ labels: [Text], isEnabled: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        isEnabled ? accessibilityInputLabels(labels) : encoreUnchanged
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE28accessibilityActivationPoint_9isEnabledAA15ModifiedContentVyxAA31AccessibilityAttachmentModifierVGAA04UnitF0V_SbtF")
    public func encoreActivationPoint(_ point: UnitPoint, isEnabled: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        isEnabled ? accessibilityActivationPoint(point) : encoreUnchanged
    }
    @_silgen_name("$s7SwiftUI4ViewPAAE38accessibilityRespondsToUserInteraction_9isEnabledAA15ModifiedContentVyxAA31AccessibilityAttachmentModifierVGSb_SbtF")
    public func encoreResponds(_ responds: Bool, isEnabled: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        isEnabled ? accessibilityRespondsToUserInteraction(responds) : encoreUnchanged
    }
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    @_silgen_name("$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE17accessibilityHint_9isEnabledACyxAEGAA4TextV_SbtF")
    public func encoreHint(_ hint: Text, isEnabled: Bool) -> ModifiedContent<Content, Modifier> {
        isEnabled ? accessibilityHint(hint) : self
    }
    @_silgen_name("$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE18accessibilityLabel_9isEnabledACyxAEGAA4TextV_SbtF")
    public func encoreLabel(_ label: Text, isEnabled: Bool) -> ModifiedContent<Content, Modifier> {
        isEnabled ? accessibilityLabel(label) : self
    }
    @_silgen_name("$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE19accessibilityHidden_9isEnabledACyxAEGSb_SbtF")
    public func encoreHidden(_ hidden: Bool, isEnabled: Bool) -> ModifiedContent<Content, Modifier> {
        isEnabled ? accessibilityHidden(hidden) : self
    }
    @_silgen_name("$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE23accessibilityIdentifier_9isEnabledACyxAEGSS_SbtF")
    public func encoreIdentifier(_ identifier: String, isEnabled: Bool) -> ModifiedContent<Content, Modifier> {
        isEnabled ? accessibilityIdentifier(identifier) : self
    }
    @_silgen_name("$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE24accessibilityInputLabels_9isEnabledACyxAEGSayAA4TextVG_SbtF")
    public func encoreInputLabels(_ labels: [Text], isEnabled: Bool) -> ModifiedContent<Content, Modifier> {
        isEnabled ? accessibilityInputLabels(labels) : self
    }
    @_silgen_name("$s7SwiftUI15ModifiedContentVA2A31AccessibilityAttachmentModifierVRs_rlE38accessibilityRespondsToUserInteraction_9isEnabledACyxAEGSb_SbtF")
    public func encoreResponds(_ responds: Bool, isEnabled: Bool) -> ModifiedContent<Content, Modifier> {
        isEnabled ? accessibilityRespondsToUserInteraction(responds) : self
    }
}
