import SwiftUI
struct Header: ScrollTargetBehavior { func updateTarget(_ target: inout ScrollTarget, context: TargetContext) { NSLog("ZZ target %f v %f from %f size %f", target.rect.minY, context.velocity.dy, context.originalTarget.rect.minY, context.contentSize.height); if target.rect.minY < 200 { target.rect.origin.y = target.rect.minY < 100 ? 0 : 200 } } }
struct Root: View { var body: some View { ScrollView { VStack { Color.orange.frame(height: 200); ForEach(0..<60) { Text("Row \($0)").frame(maxWidth: .infinity, minHeight: 40).background(.blue.opacity(0.1)) } } }.scrollTargetBehavior(Header()) } }
@main struct N: App { var body: some Scene { WindowGroup { Root() } } }
