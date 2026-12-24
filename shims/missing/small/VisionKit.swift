// Kinds of Live Text interaction that iOS 17 told apart. iOS 16 finds text; it does not lift subjects from here.
import VisionKit

extension ImageAnalysisInteraction.InteractionTypes {
    public static var automaticTextOnly: Self { .automatic }
    public static var imageSubject: Self { [] }
    public static var visualLookUp: Self { [] }
}
