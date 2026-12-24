// Only an app that has PencilKit calls these: the rest need not load it.
@_weakLinked import PencilKit

extension PKToolPickerInkingItem {
    public convenience init(type: PKInkingTool.InkType, color: UIColor? = nil, width: CGFloat? = nil, identifier: String? = nil) {
        self.init(__inkType: __PKInkType(rawValue: type.rawValue), color: color ?? .black, width: width ?? 0, identifier: identifier)
    }
    public var inkingTool: PKInkingTool { __inkingTool as PKInkingTool }
}
extension PKToolPickerEraserItem {
    public convenience init(type: PKEraserTool.EraserType) { self.init(__eraserType: type == .vector ? .vector : .bitmap) }
    public convenience init(type: PKEraserTool.EraserType, width: CGFloat) { self.init(__eraserType: type == .vector ? .vector : .bitmap, width: width) }
}
