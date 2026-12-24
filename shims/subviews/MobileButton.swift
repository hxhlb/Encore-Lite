#if ENCORE_MOBILE
import SwiftUI

// iOS 16 uses the opacity transition defined by encoreSymbolEffect. All
// replace variants preserve the image chosen by the original control.
extension ReplaceSymbolEffect {
    public var wholeSymbol: Self { self }
    public static var upUp: Self { Self() }
    public static var downUp: Self { Self() }
    public static var offUp: Self { Self() }
    public struct MagicReplace: SymbolEffect, ContentTransitionSymbolEffect {
        let fallback: ReplaceSymbolEffect
    }
    public func magic(fallback: Self) -> MagicReplace { MagicReplace(fallback: fallback) }
}
#endif
