// MeshGradient (iOS 18): colors at the points of a grid that can be pulled out of shape, blended in between. iOS 16 cannot draw
// one, so the grid is painted into a small picture that is stretched over the view; the blend is smooth enough not to show it.
// As a style for another shape, where only what iOS 16 knows can be used, it becomes the nearest straight gradient.
import SwiftUI
import UIKit

@available(iOS 17.0, *)
public struct MeshGradient: ShapeStyle, Equatable, @unchecked Sendable {
    @frozen public struct BezierPoint: Equatable, Sendable {
        public var position: SIMD2<Float>
        public var leadingControlPoint: SIMD2<Float>
        public var topControlPoint: SIMD2<Float>
        public var trailingControlPoint: SIMD2<Float>
        public var bottomControlPoint: SIMD2<Float>
        init(_ point: SIMD2<Float>) { position = point; leadingControlPoint = point; topControlPoint = point; trailingControlPoint = point; bottomControlPoint = point }
    }
    public enum Locations: Equatable, Sendable { case points([SIMD2<Float>]), bezierPoints([EncoreSwiftUIMissing::MeshGradient.BezierPoint]) }
    public enum Colors: Equatable, Sendable { case colors([Color]), resolvedColors([Color.EncoreSwiftUIMissing::Resolved]) }
    public var width: Int
    public var height: Int
    public var locations: EncoreSwiftUIMissing::MeshGradient.Locations
    public var colors: EncoreSwiftUIMissing::MeshGradient.Colors
    public var background: Color
    public var smoothsColors: Bool
    public var colorSpace: Gradient.ColorSpace
    public init(width: Int, height: Int, locations: EncoreSwiftUIMissing::MeshGradient.Locations, colors: EncoreSwiftUIMissing::MeshGradient.Colors, background: Color = .clear, smoothsColors: Bool = true,
                colorSpace: Gradient.ColorSpace = .device) {
        self.width = width
        self.height = height
        self.locations = locations
        self.colors = colors
        self.background = background
        self.smoothsColors = smoothsColors
        self.colorSpace = colorSpace
    }
    public static func == (a: Self, b: Self) -> Bool {
        a.width == b.width && a.height == b.height && a.locations == b.locations && a.colors == b.colors && a.background == b.background && a.smoothsColors == b.smoothsColors
    }

    fileprivate var points: [SIMD2<Float>] {
        switch locations { case .points(let points): return points; case .bezierPoints(let points): return points.map(\.position) }
    }
    fileprivate func rgba(_ dark: Bool) -> [SIMD4<Float>] {
        switch colors {
        case .colors(let colors): return colors.map { encoreRGBA($0, dark) }
        case .resolvedColors(let colors): return colors.map { SIMD4($0.red, $0.green, $0.blue, $0.opacity) }
        }
    }

    /// Top to bottom or side to side, whichever differs more.
    private var straight: LinearGradient {
        let all = rgba(false)
        guard width > 0, height > 0, all.count >= width * height else { return LinearGradient(colors: [background], startPoint: .top, endPoint: .bottom) }
        func mean(_ picked: [Int]) -> SIMD4<Float> { picked.map { all[$0] }.reduce(SIMD4(repeating: 0), +) / Float(picked.count) }
        let rows = (0..<height).map { y in mean((0..<width).map { y * width + $0 }) }, columns = (0..<width).map { x in mean((0..<height).map { $0 * width + x }) }
        func spread(_ line: [SIMD4<Float>]) -> Float { zip(line, line.dropFirst()).map { let d = $0 - $1; return (d * d).sum() }.reduce(0, +) }
        let down = spread(rows) >= spread(columns), line = down ? rows : columns
        return LinearGradient(colors: line.map { Color(.sRGB, red: Double($0.x), green: Double($0.y), blue: Double($0.z), opacity: Double($0.w)) }, startPoint: down ? .top : .leading, endPoint: down ? .bottom : .trailing)
    }
    public func _apply(to shape: inout _ShapeStyle_Shape) { AnyShapeStyle(straight)._apply(to: &shape) }
    public static func _apply(to type: inout _ShapeStyle_ShapeType) { AnyShapeStyle._apply(to: &type) }
}

private func encoreRGBA(_ color: Color, _ dark: Bool) -> SIMD4<Float> {
    var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
    UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: dark ? .dark : .light)).getRed(&r, green: &g, blue: &b, alpha: &a)
    return SIMD4(Float(r), Float(g), Float(b), Float(a))
}

@available(iOS 17.0, *)
extension EncoreSwiftUIMissing::MeshGradient: View {
    public var body: some View { EncoreMeshView(mesh: self) }
}
@available(iOS 17.0, *)
private struct EncoreMeshView: View {
    let mesh: EncoreSwiftUIMissing::MeshGradient
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let dark = scheme == .dark
        EncoreMeshPicture(width: mesh.width, height: mesh.height, smooth: mesh.smoothsColors, back: encoreRGBA(mesh.background, dark), points: mesh.points, colors: mesh.rgba(dark))
    }
}
/// Points and colors as one list of numbers, so that a change to them can be animated.
private struct EncoreNumbers: VectorArithmetic {
    var values: [Float] = []
    static var zero: Self { Self() }
    private static func both(_ a: Self, _ b: Self, _ f: (Float, Float) -> Float) -> Self {
        if a.values.isEmpty { return Self(values: b.values.map { f(0, $0) }) }
        if b.values.isEmpty { return Self(values: a.values.map { f($0, 0) }) }
        return a.values.count == b.values.count ? Self(values: zip(a.values, b.values).map(f)) : b
    }
    static func + (a: Self, b: Self) -> Self { both(a, b, +) }
    static func - (a: Self, b: Self) -> Self { both(a, b, -) }
    mutating func scale(by factor: Double) { for i in values.indices { values[i] *= Float(factor) } }
    var magnitudeSquared: Double { values.reduce(0) { $0 + Double($1 * $1) } }
}
private struct EncoreMeshPicture: View, Animatable {
    let width: Int, height: Int, smooth: Bool, back: SIMD4<Float>
    var points: [SIMD2<Float>], colors: [SIMD4<Float>]
    var animatableData: EncoreNumbers {
        get { EncoreNumbers(values: points.flatMap { [$0.x, $0.y] } + colors.flatMap { [$0.x, $0.y, $0.z, $0.w] }) }
        set {
            guard newValue.values.count == points.count * 2 + colors.count * 4 else { return }
            for i in points.indices { points[i] = SIMD2(newValue.values[i * 2], newValue.values[i * 2 + 1]) }
            let base = points.count * 2
            for i in colors.indices { colors[i] = SIMD4(newValue.values[base + i * 4], newValue.values[base + i * 4 + 1], newValue.values[base + i * 4 + 2], newValue.values[base + i * 4 + 3]) }
        }
    }
    var body: some View {
        // The layout is a Rectangle's: all the space there is.
        Rectangle().fill(Color.clear).overlay {
            if let picture = paint() { Image(decorative: picture, scale: 1).resizable().interpolation(.high) }
        }.clipped()
    }

    private func paint() -> CGImage? {
        guard width >= 2, height >= 2, points.count >= width * height, colors.count >= width * height else { return nil }
        let size = 72, steps = max(4, min(16, 40 / max(width, height)))
        // Premultiplied, so that a clear color does not darken its neighbours.
        let ink = colors.map { SIMD4($0.x * $0.w, $0.y * $0.w, $0.z * $0.w, $0.w) }
        var pixels = [SIMD4<Float>](repeating: SIMD4(back.x * back.w, back.y * back.w, back.z * back.w, back.w), count: size * size)
        func at(_ x: Int, _ y: Int) -> Int { min(max(y, 0), height - 1) * width + min(max(x, 0), width - 1) }
        // Through the points of the grid without corners (Catmull-Rom), first along the rows, then down.
        func weights(_ t: Float) -> SIMD4<Float> {
            SIMD4(((-0.5 * t + 1) * t - 0.5) * t, (1.5 * t - 2.5) * t * t + 1, ((-1.5 * t + 2) * t + 0.5) * t, (0.5 * t - 0.5) * t * t)
        }
        let columns = (width - 1) * steps + 1, rows = (height - 1) * steps + 1
        var place = [SIMD2<Float>](repeating: .zero, count: columns * rows), shade = [SIMD4<Float>](repeating: .zero, count: columns * rows)
        for row in 0..<rows {
            let y = min(row / steps, height - 2), v = Float(row - y * steps) / Float(steps), down = weights(v)
            for column in 0..<columns {
                let x = min(column / steps, width - 2), u = Float(column - x * steps) / Float(steps), along = weights(u)
                var p = SIMD2<Float>.zero, c = SIMD4<Float>.zero
                for j in 0..<4 {
                    var q = SIMD2<Float>.zero, d = SIMD4<Float>.zero
                    for i in 0..<4 {
                        let k = at(x + i - 1, y + j - 1)
                        // Beyond the edge the grid goes on as it was.
                        var point = points[k]
                        if x + i - 1 < 0 { point = 2 * points[at(0, y + j - 1)] - points[at(1, y + j - 1)] } else if x + i - 1 > width - 1 { point = 2 * points[at(width - 1, y + j - 1)] - points[at(width - 2, y + j - 1)] }
                        q += point * along[i]
                        if smooth { d += ink[k] * along[i] }
                    }
                    if y + j - 1 < 0 { q = 2 * edge(0, x, along) - edge(1, x, along) } else if y + j - 1 > height - 1 { q = 2 * edge(height - 1, x, along) - edge(height - 2, x, along) }
                    p += q * down[j]
                    c += d * down[j]
                }
                if !smooth {
                    let top = ink[at(x, y)] * (1 - u) + ink[at(x + 1, y)] * u, bottom = ink[at(x, y + 1)] * (1 - u) + ink[at(x + 1, y + 1)] * u
                    c = top * (1 - v) + bottom * v
                }
                place[row * columns + column] = p * Float(size)
                shade[row * columns + column] = c
            }
        }
        for row in 0..<rows - 1 {
            for column in 0..<columns - 1 {
                let a = row * columns + column, b = a + 1, c = a + columns, d = c + 1
                triangle(place[a], place[b], place[c], shade[a], shade[b], shade[c], size, &pixels)
                triangle(place[b], place[d], place[c], shade[b], shade[d], shade[c], size, &pixels)
            }
        }
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        for i in pixels.indices {
            let p = pixels[i].clamped(lowerBound: .zero, upperBound: SIMD4(repeating: 1)), alpha = p.w
            bytes[i * 4] = UInt8(min(p.x, alpha) * 255 + 0.5)
            bytes[i * 4 + 1] = UInt8(min(p.y, alpha) * 255 + 0.5)
            bytes[i * 4 + 2] = UInt8(min(p.z, alpha) * 255 + 0.5)
            bytes[i * 4 + 3] = UInt8(alpha * 255 + 0.5)
        }
        guard let data = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
    private func edge(_ y: Int, _ x: Int, _ along: SIMD4<Float>) -> SIMD2<Float> {
        var q = SIMD2<Float>.zero
        for i in 0..<4 {
            let column = x + i - 1, inside = min(max(column, 0), width - 1)
            var point = points[y * width + inside]
            if column < 0 { point = 2 * points[y * width] - points[y * width + 1] } else if column > width - 1 { point = 2 * points[y * width + width - 1] - points[y * width + width - 2] }
            q += point * along[i]
        }
        return q
    }
    private func triangle(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ ca: SIMD4<Float>, _ cb: SIMD4<Float>, _ cc: SIMD4<Float>, _ size: Int, _ pixels: inout [SIMD4<Float>]) {
        let area = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        guard abs(area) > 1e-6, area.isFinite else { return }
        let low = SIMD2(min(a.x, b.x, c.x), min(a.y, b.y, c.y)), high = SIMD2(max(a.x, b.x, c.x), max(a.y, b.y, c.y)), limit = Float(size)
        guard high.x >= 0, high.y >= 0, low.x <= limit, low.y <= limit else { return }
        let x0 = max(0, Int(low.x - 1)), x1 = min(size - 1, Int(high.x + 1)), y0 = max(0, Int(low.y - 1)), y1 = min(size - 1, Int(high.y + 1))
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 {
            for x in x0...x1 {
                let p = SIMD2(Float(x) + 0.5, Float(y) + 0.5)
                let u = ((b.x - p.x) * (c.y - p.y) - (b.y - p.y) * (c.x - p.x)) / area, v = ((c.x - p.x) * (a.y - p.y) - (c.y - p.y) * (a.x - p.x)) / area, w = 1 - u - v
                if u >= -0.02, v >= -0.02, w >= -0.02 { pixels[y * size + x] = ca * u + cb * v + cc * w }
            }
        }
    }
}
