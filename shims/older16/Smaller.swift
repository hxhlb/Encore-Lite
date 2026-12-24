// Single functions of iOS 16.1 to 16.4 in frameworks that iOS 16.0 has.
import AppIntents
import CoreGraphics
import Foundation
@_weakLinked import PencilKit
import StoreKit

// ---- StoreKit (16.4)

// A subscription period is its unit and its count; the initializer that takes them came later.
@_silgen_name("encore_make_period")
public func encoreMakePeriod(unit: Product.SubscriptionPeriod.Unit, value: Int) -> Product.SubscriptionPeriod {
    typealias Period = Product.SubscriptionPeriod
    let count = (MemoryLayout<Period.Unit>.size + 7) & ~7
    precondition(MemoryLayout<Period>.size == count + MemoryLayout<Int>.size)
    let period = UnsafeMutableRawPointer.allocate(byteCount: MemoryLayout<Period>.stride, alignment: 8)
    defer { period.deallocate() }
    period.initializeMemory(as: UInt8.self, repeating: 0, count: MemoryLayout<Period>.stride)
    period.storeBytes(of: unit, as: Period.Unit.self)
    period.storeBytes(of: value, toByteOffset: count, as: Int.self)
    return period.load(as: Period.self)
}

@_silgen_name("$s8StoreKit7ProductV18SubscriptionPeriodV4unit5valueA2E4UnitO_SitcfC")
public func encoreSubscriptionPeriod(unit: Product.SubscriptionPeriod.Unit, value: Int) -> Product.SubscriptionPeriod {
    encoreMakePeriod(unit: unit, value: value)
}

@_silgen_name("$s8StoreKit7MessageV6ReasonV12billingIssueAEvgZ")
public func encoreBillingIssue() -> StoreKit.Message.Reason { StoreKit.Message.Reason(rawValue: 2) }

// ---- PencilKit (16.4): erasers had one width. Eraser.c has the eraser type.

@_silgen_name("$s9PencilKit12PKEraserToolV_5widthA2C10EraserTypeO_12CoreGraphics7CGFloatVtcfC")
public func encoreEraser(_ type: PKEraserTool.EraserType, width: CGFloat) -> PKEraserTool { PKEraserTool(type) }

extension PKEraserTool.EraserType {
    @_silgen_name("$s9PencilKit12PKEraserToolV10EraserTypeO15validWidthRangeSNy12CoreGraphics7CGFloatVGvg")
    public func encoreValidWidthRange() -> ClosedRange<CGFloat> { 1...100 }
}

// ---- AppIntents (16.4)

@_silgen_name("$s10AppIntents10IntentItemVyACyxGxcfC")
public func encoreIntentItem<Value: _IntentValue>(_ value: Value) -> IntentItem<Value> {
    let shown = (value as? any DisplayRepresentable)?.displayRepresentation
    return IntentItem(value, title: shown?.title ?? "\(String(describing: value))", subtitle: shown?.subtitle, image: shown?.image)
}

@_silgen_name("$s10AppIntents17IntentItemSectionV_5itemsACyxG10Foundation23LocalizedStringResourceV_SayAA0cD0VyxGGtcfC")
public func encoreIntentItemSection<Result: _IntentValue>(_ title: LocalizedStringResource, items: [IntentItem<Result>]) -> IntentItemSection<Result> {
    IntentItemSection(title, subtitle: nil, image: nil, itemsBuilder: { return items })
}

// ---- MusicKit (16.4): nothing on an earlier system throws these. MusicError.s has Apple's names.

public enum EncoreMusicError: Error {
    case unknown, permissionDenied, itemAlreadyAdded, playlistNotInLibrary, createPlaylistFailed, addToPlaylistFailed, editPlaylistFailed
    case unableToAddItem
}
